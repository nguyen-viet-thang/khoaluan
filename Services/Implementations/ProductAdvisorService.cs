using System.Globalization;
using System.Text.RegularExpressions;
using Microsoft.Extensions.Caching.Memory;
using PopPop.Models;
using PopPop.Repositories.Interfaces;
using PopPop.Services.Interfaces;

namespace PopPop.Services.Implementations;

/// <summary>
/// Rule-based, explainable advisors for every product kind except rackets (which keep RacketAdvisorService).
/// Each advisor turns the customer's answers into a <see cref="Plan"/>: a hard filter (gender, type), a variant filter
/// (the right size / speed in stock) and weighted criteria. Every criterion returns a score in [0, 1] and a sentence,
/// so the customer always sees WHY a product is suggested. Specifications are read by attribute name
/// ("Size", "Màu", "Dành cho", "Loại", "Tốc độ", "Đường kính") as seeded in Data/Seed/SpecSeedData.
/// </summary>
public sealed partial class ProductAdvisorService(
    IAdvisorRepository repository,
    IRacketAdvisorService racketAdvisor,
    IMemoryCache cache) : IProductAdvisorService
{
    private const decimal BudgetTolerance = 1.15m;
    private static readonly TimeSpan CacheDuration = TimeSpan.FromMinutes(2);
    private const string Any = "any";

    // Specification names (Data/Seed/SpecSeedData).
    private const string SizeSpec = "Size", ColorSpec = "Màu", GenderSpec = "Dành cho", TypeSpec = "Loại",
        SpeedSpec = "Tốc độ", GaugeSpec = "Đường kính";

    #region Topics

    private const string ShoesSlug = "giay", ClothingSlug = "trang-phuc", ShuttleSlug = "qua-cau", StringSlug = "cuoc",
        GripSlug = "quan-can", BagSlug = "tui", AccessorySlug = "phu-kien", StarterSlug = "tron-bo";

    private static AdvisorChoice C(string value, string label, string? note = null, string? icon = null) => new(value, label, note, icon);

    private static readonly AdvisorChoice[] ShoeSizes =
        Enumerable.Range(36, 10).Select(size => C(size.ToString(CultureInfo.InvariantCulture), size.ToString(CultureInfo.InvariantCulture))).ToArray();

    private static readonly AdvisorQuestion ShoeSizeQuestion = new("size", "Cỡ giày bạn thường đi", ShoeSizes, Compact: true,
        Help: "Chưa chắc? Đo chiều dài bàn chân: 24 cm ≈ size 38, mỗi size thêm khoảng 0,6 cm (26,5 cm ≈ size 42).");

    private static readonly AdvisorQuestion FootQuestion = new("foot", "Dáng bàn chân",
    [
        C("normal", "Bình thường", "Giày vừa size là đi êm", "fa-check"),
        C("wide", "Bè ngang / mu cao", "Hay bị bó hai bên", "fa-arrows-h")
    ]);

    private static readonly AdvisorQuestion TemperatureQuestion = new("temp", "Sân bạn hay chơi",
    [
        C("hot", "Nóng, không điều hòa", "Trên ~27°C, mùa hè, miền Nam", "fa-sun-o"),
        C("cool", "Mát / có điều hòa", "Dưới ~27°C, mùa đông miền Bắc", "fa-snowflake-o")
    ]);

    private static AdvisorQuestion ColorQuestion(params string[] colors) =>
        new("color", "Màu bạn thích", [C(Any, "Bất kỳ"), .. colors.Select(color => C(color, color))], Optional: true, Compact: true);

    /// <summary>Topic definitions in hub order (the racket advisor card is added by <see cref="GetHubAsync"/>).</summary>
    private static readonly (AdvisorTopicInfo Topic, CatalogKind[] Kinds, bool AskBrand)[] Topics =
    [
        (new AdvisorTopicInfo(StarterSlug, "Trọn bộ cho người mới", "Vợt, giày, quả cầu và quấn cán vừa túi tiền, chọn một lần là đủ đi đánh.", "fa-gift",
        [
            ShoeSizeQuestion,
            FootQuestion,
            new("kitBudget", "Tổng ngân sách cho cả bộ",
            [
                C("k1", "Dưới 2,5 triệu", "Tiết kiệm", "fa-money"),
                C("k2", "2,5 – 4 triệu", "Phổ thông", "fa-money"),
                C("k3", "4 – 6 triệu", "Tầm trung", "fa-money"),
                C(Any, "Không giới hạn", "Chọn đồ tốt nhất", "fa-diamond")
            ]),
            TemperatureQuestion
        ]), [CatalogKind.Racket, CatalogKind.Shoes, CatalogKind.Shuttlecock, CatalogKind.Grip], false),

        (new AdvisorTopicInfo(ShoesSlug, "Giày cầu lông", "Đúng size, đúng dáng chân, đủ êm cho cường độ bạn chơi.", "fa-shopping-bag",
        [
            ShoeSizeQuestion,
            FootQuestion,
            new("level", "Bạn chơi ở mức nào",
            [
                C("beginner", "Mới chơi", "1–2 buổi/tuần", "fa-leaf"),
                C("regular", "Thường xuyên", "3 buổi/tuần trở lên", "fa-user"),
                C("competitive", "Thi đấu", "Đánh giải, cường độ cao", "fa-trophy")
            ]),
            new("budget", "Ngân sách cho đôi giày",
            [
                C("b1", "Dưới 1,5 triệu", null, "fa-money"),
                C("b2", "1,5 – 2,5 triệu", null, "fa-money"),
                C("b3", "2,5 – 3,5 triệu", null, "fa-money"),
                C(Any, "Không giới hạn", null, "fa-diamond")
            ]),
            ColorQuestion("Trắng", "Đen")
        ]), [CatalogKind.Shoes], true),

        (new AdvisorTopicInfo(ClothingSlug, "Áo, quần & váy", "Tự tính size theo chiều cao, cân nặng; lọc theo nam/nữ và màu.", "fa-user-circle",
        [
            new("need", "Bạn cần", [C("shirt", "Áo", null, "fa-square"), C("bottom", "Quần / váy", null, "fa-square-o"), C("set", "Cả bộ", "Áo + quần/váy", "fa-th-large")]),
            new("gender", "Dành cho", [C("Nam", "Nam", null, "fa-male"), C("Nữ", "Nữ", null, "fa-female")]),
            new("height", "Chiều cao", [C("h1", "Dưới 1m55"), C("h2", "1m55 – 1m62"), C("h3", "1m62 – 1m68"), C("h4", "1m68 – 1m75"), C("h5", "Trên 1m75")], Compact: true),
            new("weight", "Cân nặng", [C("w1", "Dưới 48 kg"), C("w2", "48 – 55 kg"), C("w3", "55 – 63 kg"), C("w4", "63 – 72 kg"), C("w5", "Trên 72 kg")], Compact: true),
            new("bottomType", "Kiểu quần / váy", [C(Any, "Bất kỳ"), C("Quần short", "Quần short"), C("Váy", "Váy")], Optional: true, Compact: true),
            ColorQuestion("Trắng", "Đen", "Đỏ", "Xanh navy", "Xanh dương")
        ]), [CatalogKind.Shirt, CatalogKind.Bottoms], false),

        (new AdvisorTopicInfo(ShuttleSlug, "Quả cầu lông", "Chọn tốc độ cầu theo nhiệt độ sân và loại cầu theo mục đích chơi.", "fa-circle-o",
        [
            new("purpose", "Bạn mua cầu để", [C("train", "Tập luyện", "Đánh nhiều, cần bền và rẻ", "fa-refresh"), C("club", "Giao lưu", "Chơi phong trào cuối tuần", "fa-users"), C("match", "Thi đấu", "Đường bay chuẩn, ổn định", "fa-trophy")]),
            TemperatureQuestion
        ]), [CatalogKind.Shuttlecock], true),

        (new AdvisorTopicInfo(StringSlug, "Cước đan vợt", "Độ dày cước và mức căng hợp trình độ; ưu tiên bền hay nảy.", "fa-bars",
        [
            new("level", "Trình độ", [C("beginner", "Mới chơi", null, "fa-leaf"), C("intermediate", "Phong trào", null, "fa-user"), C("advanced", "Khá / thi đấu", null, "fa-trophy")]),
            new("priority", "Bạn ưu tiên", [C("durable", "Bền", "Ít phải đan lại", "fa-shield"), C("balanced", "Cân bằng", "Vừa bền vừa nảy", "fa-balance-scale"), C("power", "Nảy, đanh tiếng", "Đập cầu uy lực", "fa-bolt")]),
            ColorQuestion("Trắng", "Vàng")
        ]), [CatalogKind.String], true),

        (new AdvisorTopicInfo(GripSlug, "Quấn cán", "Quấn cao su hay quấn khăn, mua lẻ hay mua vỉ.", "fa-hand-paper-o",
        [
            new("sweat", "Tay bạn ra mồ hôi", [C("heavy", "Nhiều", "Hay trơn tay", "fa-tint"), C("normal", "Bình thường", null, "fa-hand-paper-o")]),
            new("feel", "Bạn thích cán", [C("thin", "Mỏng, cảm giác rõ", null, "fa-minus"), C("cushion", "Dày, êm tay", null, "fa-plus")]),
            new("change", "Bạn thay quấn cán", [C("often", "Thường xuyên", "2–4 tuần một lần", "fa-refresh"), C("rarely", "Thỉnh thoảng", null, "fa-clock-o")]),
            ColorQuestion("Trắng", "Đen", "Vàng", "Đỏ")
        ]), [CatalogKind.Grip], false),

        (new AdvisorTopicInfo(BagSlug, "Túi & balo", "Đủ chỗ cho số vợt bạn mang, kiểu đeo bạn thích.", "fa-suitcase",
        [
            new("rackets", "Bạn mang theo", [C("few", "1 – 2 cây vợt", null, "fa-minus"), C("many", "3 – 6 cây vợt", "Kèm giày, quần áo", "fa-plus")]),
            new("carry", "Kiểu đeo", [C("bag", "Túi đeo vai", "Nhiều ngăn, rộng", "fa-suitcase"), C("backpack", "Balo hai quai", "Gọn, đi xe máy tiện", "fa-briefcase")]),
            ColorQuestion("Đen", "Nâu", "Hồng", "Xanh navy")
        ]), [CatalogKind.Bag], false),

        (new AdvisorTopicInfo(AccessorySlug, "Phụ kiện", "Tất, băng cổ tay, lưới: đúng loại, đúng cỡ.", "fa-puzzle-piece",
        [
            new("need", "Bạn cần", [C("Tất", "Tất thể thao", "Êm chân, chống phồng rộp", "fa-shopping-bag"), C("Băng cổ tay", "Băng cổ tay", "Chặn mồ hôi chảy xuống cán", "fa-circle-o-notch"), C("Lưới", "Lưới cầu lông", "Cho sân tự dựng", "fa-th")]),
            new("size", "Cỡ giày (để chọn cỡ tất)", [C(Any, "Không cần"), .. ShoeSizes.Where(choice => int.Parse(choice.Value, CultureInfo.InvariantCulture) >= 38)], Optional: true, Compact: true)
        ]), [CatalogKind.Accessory], false)
    ];

    private static readonly Dictionary<CatalogKind, string> SlugByKind = new()
    {
        [CatalogKind.Shoes] = ShoesSlug, [CatalogKind.Shirt] = ClothingSlug, [CatalogKind.Bottoms] = ClothingSlug,
        [CatalogKind.Shuttlecock] = ShuttleSlug, [CatalogKind.String] = StringSlug, [CatalogKind.Grip] = GripSlug,
        [CatalogKind.Bag] = BagSlug, [CatalogKind.Accessory] = AccessorySlug
    };

    #endregion

    #region Public API

    public async Task<IReadOnlyList<AdvisorHubCard>> GetHubAsync(Func<string, string> urlForSlug, CancellationToken cancellationToken = default)
    {
        var catalog = await GetCatalogAsync(cancellationToken);
        int Count(params CatalogKind[] kinds) => catalog.Count(product => kinds.Contains(product.Kind) && product.Variants.Any(variant => variant.Stock > 0));

        var cards = new List<AdvisorHubCard>
        {
            new("Vợt cầu lông", "Quy đổi trình độ, lối chơi, lực cổ tay thành thông số vợt; gợi ý 3U hay 4U và cước đan kèm.",
                "fa-magic", urlForSlug(IProductAdvisorService.RacketSlug), Count(CatalogKind.Racket))
        };
        cards.AddRange(Topics.Select(entry => new AdvisorHubCard(entry.Topic.Title, entry.Topic.Tagline, entry.Topic.Icon,
            urlForSlug(entry.Topic.Slug), Count(entry.Kinds))));
        return cards;
    }

    public async Task<AdvisorTopicInfo?> GetTopicAsync(string? slug, CancellationToken cancellationToken = default)
    {
        var entry = Topics.FirstOrDefault(item => string.Equals(item.Topic.Slug, slug, StringComparison.OrdinalIgnoreCase));
        if (entry.Topic is null)
        {
            return null;
        }

        if (!entry.AskBrand)
        {
            return entry.Topic;
        }

        // Optional brand preference: only brands that actually sell this kind of product.
        var brands = (await GetCatalogAsync(cancellationToken))
            .Where(product => entry.Kinds.Contains(product.Kind))
            .GroupBy(product => (product.BrandId, product.BrandName))
            .OrderByDescending(group => group.Count()).ThenBy(group => group.Key.BrandName)
            .Select(group => C(group.Key.BrandId.ToString(CultureInfo.InvariantCulture), group.Key.BrandName))
            .ToList();
        if (brands.Count < 2)
        {
            return entry.Topic;
        }

        var brandQuestion = new AdvisorQuestion("brand", "Thương hiệu yêu thích", [C(Any, "Bất kỳ"), .. brands], Optional: true, Compact: true);
        return entry.Topic with { Questions = [.. entry.Topic.Questions, brandQuestion] };
    }

    public async Task<AdvisorTopicInfo?> GetTopicForProductAsync(int productId, CancellationToken cancellationToken = default)
    {
        var product = (await GetCatalogAsync(cancellationToken)).FirstOrDefault(item => item.ProductId == productId);
        return product is not null && SlugByKind.TryGetValue(product.Kind, out var slug)
            ? await GetTopicAsync(slug, cancellationToken)
            : null;
    }

    public async Task<ProductAdvisorResult> RecommendAsync(AdvisorTopicInfo topic, AdvisorAnswers answers, CancellationToken cancellationToken = default)
    {
        var catalog = await GetCatalogAsync(cancellationToken);
        var brandId = answers.Int("brand");
        return topic.Slug switch
        {
            ShoesSlug => Single(topic, catalog, ShoesPlan(answers, brandId, take: 3), ShoeAddons(catalog, answers),
                "Điểm phù hợp = đúng size theo dáng chân (25%) + phân khúc theo mức độ chơi (30%) + giá so với ngân sách (30%) + màu (15%)."),
            ClothingSlug => new ProductAdvisorResult
            {
                Topic = topic,
                Sections = ClothingPlans(answers, catalog).Select(plan => Evaluate(plan, catalog)).ToList(),
                Method = "Size được tính từ chiều cao và cân nặng theo bảng size châu Á (lấy size lớn hơn khi hai số đo lệch nhau). "
                    + "Điểm phù hợp = đúng size còn hàng (60%) + màu (25%) + giá (15%)."
            },
            ShuttleSlug => Single(topic, catalog, ShuttlePlan(answers, catalog, brandId, take: 3), [],
                "Điểm phù hợp = tốc độ cầu theo nhiệt độ sân (45%) + phân khúc theo mục đích (45%) + thương hiệu yêu thích (10%)."),
            StringSlug => Single(topic, catalog, StringPlan(answers, catalog, brandId), [],
                "Điểm phù hợp = độ dày cước gần mức lý tưởng (70%) + màu (15%) + giá (15%)."),
            GripSlug => Single(topic, catalog, GripPlan(answers), [],
                "Điểm phù hợp = loại quấn theo mồ hôi tay và cảm giác cán (60%) + mua lẻ hay vỉ (20%) + màu (20%)."),
            BagSlug => Single(topic, catalog, BagPlan(answers), [],
                "Điểm phù hợp = kiểu đeo (45%) + sức chứa so với số vợt (35%) + màu (20%)."),
            AccessorySlug => Single(topic, catalog, AccessoryPlan(answers, catalog), [],
                "Gợi ý đúng loại phụ kiện bạn cần; với tất, ưu tiên cỡ khớp với cỡ giày của bạn."),
            StarterSlug => await StarterKitAsync(topic, answers, catalog, cancellationToken),
            _ => new ProductAdvisorResult { Topic = topic }
        };
    }

    private static ProductAdvisorResult Single(AdvisorTopicInfo topic, IReadOnlyList<CatalogCandidate> catalog, Plan plan,
        IReadOnlyList<AdvisorAddon> addons, string method) =>
        new() { Topic = topic, Sections = [Evaluate(plan, catalog)], Addons = addons, Method = method };

    private Task<IReadOnlyList<CatalogCandidate>> GetCatalogAsync(CancellationToken cancellationToken) =>
        cache.GetOrCreateAsync("advisor-catalog", entry =>
        {
            entry.AbsoluteExpirationRelativeToNow = CacheDuration;
            return repository.GetCatalogAsync(cancellationToken);
        })!;

    #endregion

    #region Scoring engine

    private sealed record Criterion(double Weight, Func<CatalogCandidate, CatalogVariantCandidate, (double Score, FitReason? Reason)> Evaluate);

    /// <summary>What to look for in one product kind.</summary>
    private sealed record Plan(
        string Title,
        string Icon,
        CatalogKind[] Kinds,
        IReadOnlyList<string> Ideal,
        IReadOnlyList<Criterion> Criteria,
        string EmptyText,
        Func<CatalogCandidate, bool>? Filter = null,
        Func<CatalogVariantCandidate, bool>? VariantFilter = null,
        decimal? MaxPrice = null,
        int? BrandId = null,
        Func<CatalogCandidate, CatalogVariantCandidate, IEnumerable<string>>? Tags = null,
        int Take = 3);

    private static AdvisorSection Evaluate(Plan plan, IReadOnlyList<CatalogCandidate> catalog)
    {
        var candidates = catalog.Where(product => plan.Kinds.Contains(product.Kind) && (plan.Filter?.Invoke(product) ?? true)).ToList();
        var matches = Score(plan, candidates, enforceBudget: true);
        string? notice = null;
        if (matches.Count == 0 && plan.MaxPrice is not null)
        {
            matches = Score(plan, candidates, enforceBudget: false);
            if (matches.Count > 0)
            {
                notice = "Chưa có sản phẩm còn hàng trong ngân sách này. Dưới đây là các lựa chọn gần nhất, đã ghi rõ phần vượt ngân sách.";
            }
        }

        return new AdvisorSection
        {
            Title = plan.Title,
            Icon = plan.Icon,
            Ideal = plan.Ideal,
            Matches = matches,
            Notice = notice,
            EmptyText = plan.EmptyText
        };
    }

    private static List<ProductRecommendation> Score(Plan plan, IEnumerable<CatalogCandidate> candidates, bool enforceBudget)
    {
        var results = new List<ProductRecommendation>();
        foreach (var product in candidates)
        {
            var variants = product.Variants
                .Where(variant => variant.Stock > 0 && (plan.VariantFilter?.Invoke(variant) ?? true))
                .Where(variant => !enforceBudget || plan.MaxPrice is null || variant.Price <= plan.MaxPrice.Value * BudgetTolerance)
                .ToList();
            if (variants.Count == 0)
            {
                continue;
            }

            var best = variants
                .Select(variant => (variant, parts: plan.Criteria.Select(criterion => (criterion.Weight, result: criterion.Evaluate(product, variant))).ToList()))
                .Select(item => (item.variant, item.parts, total: item.parts.Sum(part => part.Weight * part.result.Score)))
                .OrderByDescending(item => item.total)
                .ThenBy(item => item.variant.Price)
                .First();

            var reasons = best.parts.Select(part => part.result.Reason).OfType<FitReason>().ToList();
            var total = best.total;
            if (plan.BrandId == product.BrandId)
            {
                total += .05;
                reasons.Add(new FitReason(FitTone.Good, $"Đúng thương hiệu {product.BrandName} bạn yêu thích."));
            }

            results.Add(new ProductRecommendation
            {
                ProductId = product.ProductId,
                Name = product.Name,
                BrandName = product.BrandName,
                ImageUrl = product.ImageUrl,
                MatchPercent = (int)Math.Round(Math.Clamp(total, 0, .99) * 100),
                VariantId = best.variant.VariantId,
                VariantLabel = best.variant.Label,
                Price = best.variant.Price,
                OverBudget = plan.MaxPrice is { } max && best.variant.Price > max,
                Tags = plan.Tags?.Invoke(product, best.variant).Where(tag => !string.IsNullOrWhiteSpace(tag)).ToList() ?? [],
                Reasons = reasons.OrderBy(reason => reason.Tone).ToList()
            });
        }

        return results.OrderByDescending(match => match.MatchPercent).ThenBy(match => match.Price).Take(plan.Take).ToList();
    }

    private static string? Spec(CatalogCandidate product, CatalogVariantCandidate variant, string name) =>
        variant.Specs.TryGetValue(name, out var value) ? value
        : product.Specs.TryGetValue(name, out var productValue) ? productValue
        : null;

    private static bool Same(string? left, string? right) =>
        left is not null && right is not null && string.Equals(left.Trim(), right.Trim(), StringComparison.OrdinalIgnoreCase);

    private static Criterion BudgetCriterion(double weight, decimal? maxPrice) => new(weight, (_, variant) =>
    {
        if (maxPrice is null)
        {
            return (1, null);
        }

        if (variant.Price <= maxPrice.Value)
        {
            return (1, new FitReason(FitTone.Good, "Nằm trong ngân sách của bạn."));
        }

        var over = (int)Math.Ceiling((variant.Price - maxPrice.Value) / maxPrice.Value * 100);
        return (variant.Price <= maxPrice.Value * BudgetTolerance ? .5 : .1,
            new FitReason(FitTone.Warning, $"Vượt ngân sách khoảng {over}% ({variant.Price - maxPrice.Value:N0} ₫)."));
    });

    private static Criterion ColorCriterion(double weight, string? wanted) => new(weight, (product, variant) =>
    {
        if (wanted is null || wanted == Any)
        {
            return (1, null);
        }

        var color = Spec(product, variant, ColorSpec) ?? ColorFromLabel(variant.Label);
        return Same(color, wanted)
            ? (1, new FitReason(FitTone.Good, $"Đúng màu {wanted.ToLowerInvariant()} bạn thích."))
            : (.3, new FitReason(FitTone.Neutral, color is null ? "Màu khác lựa chọn của bạn." : $"Màu {color.ToLowerInvariant()} (khác màu bạn chọn)."));
    });

    /// <summary>"Màu xanh navy" → "xanh navy".</summary>
    private static string? ColorFromLabel(string? label) =>
        label is not null && label.StartsWith("Màu ", StringComparison.OrdinalIgnoreCase) ? label[4..] : null;

    /// <summary>Cheaper is slightly better among otherwise equal products (no sentence unless it is the cheapest).</summary>
    private static Criterion ValueCriterion(double weight, IReadOnlyList<CatalogCandidate> catalog, params CatalogKind[] kinds)
    {
        var prices = catalog.Where(product => kinds.Contains(product.Kind))
            .SelectMany(product => product.Variants).Where(item => item.Stock > 0 && item.Price > 0).Select(item => item.Price).ToList();
        var min = prices.Count == 0 ? 0 : prices.Min();
        return new(weight, (_, variant) => min <= 0 || variant.Price <= 0
            ? (1, null)
            : ((double)(min / variant.Price), variant.Price == min ? new FitReason(FitTone.Good, "Giá tốt nhất trong nhóm này.") : null));
    }

    private static decimal? BudgetOf(string? value) => value switch
    {
        "b1" => 1_500_000m,
        "b2" => 2_500_000m,
        "b3" => 3_500_000m,
        _ => null
    };

    private static string BudgetText(decimal? max) => max is { } value ? $"Dưới {value / 1_000_000m:0.#} triệu" : "Không giới hạn giá";

    #endregion

    #region Shoes

    private static Plan ShoesPlan(AdvisorAnswers answers, int? brandId, int take, decimal? maxPriceOverride = null, string level = "")
    {
        var size = answers.Int("size") ?? 41;
        var wide = answers.Is("foot", "wide");
        var target = wide ? size + 1 : size;
        level = answers["level"] ?? (level.Length > 0 ? level : "beginner");
        var maxPrice = maxPriceOverride ?? BudgetOf(answers["budget"]);

        var sizeCriterion = new Criterion(.25, (_, variant) =>
        {
            var variantSize = ShoeSize(variant);
            return variantSize == target
                ? (1, new FitReason(FitTone.Good, wide
                    ? $"Còn size {target}: chân bè nên lên 1 size so với size {size} bạn hay đi để không bị bó."
                    : $"Còn size {target}, đúng cỡ bạn đi."))
                : (.6, new FitReason(FitTone.Neutral, $"Hết size {target}, còn size {variantSize}: đúng size bạn hay đi nhưng có thể hơi bó với chân bè."));
        });

        var levelCriterion = new Criterion(.30, (_, variant) =>
        {
            var price = variant.Price;
            return level switch
            {
                "competitive" when price >= 2_600_000m => (1, new FitReason(FitTone.Good, "Dòng cao cấp: đệm và độ ổn định tốt cho cường độ thi đấu.")),
                "competitive" when price >= 1_800_000m => (.7, new FitReason(FitTone.Neutral, "Dòng tầm trung: đủ dùng, nhưng đệm không bằng dòng thi đấu.")),
                "competitive" => (.4, new FitReason(FitTone.Warning, "Dòng phổ thông: đệm mỏng, mau mòn nếu chơi cường độ cao.")),
                "regular" when price is >= 1_600_000m and <= 2_800_000m => (1, new FitReason(FitTone.Good, "Dòng tầm trung: êm và bám sân, bền cho người chơi đều đặn.")),
                "regular" => (.65, new FitReason(FitTone.Neutral, price < 1_600_000m
                    ? "Dòng phổ thông: dùng được, nhưng chơi nhiều sẽ mau mòn đế."
                    : "Dòng cao cấp: rất tốt nhưng hơi dư so với nhu cầu.")),
                _ when price <= 1_600_000m => (1, new FitReason(FitTone.Good, "Giá vừa phải, đủ bám sân và êm chân cho người mới.")),
                _ when price <= 2_400_000m => (.65, new FitReason(FitTone.Neutral, "Dòng tầm trung: êm hơn, nhưng người mới chưa cần đến.")),
                _ => (.35, new FitReason(FitTone.Neutral, "Dòng cao cấp: hơi dư so với nhu cầu khi mới chơi."))
            };
        });

        var ideal = new List<string>
        {
            wide ? $"Size {target} (lên 1 size vì chân bè)" : $"Size {target}",
            level switch { "competitive" => "Dòng thi đấu, đệm dày", "regular" => "Dòng tầm trung", _ => "Dòng phổ thông, dễ đi" },
            BudgetText(maxPrice)
        };
        if (answers["color"] is { } color && color != Any)
        {
            ideal.Add($"Màu {color.ToLowerInvariant()}");
        }

        return new Plan("Giày cầu lông", "fa-shopping-bag", [CatalogKind.Shoes], ideal,
            [sizeCriterion, levelCriterion, BudgetCriterion(.30, maxPrice), ColorCriterion(.15, answers["color"])],
            $"Hiện chưa có giày size {target} còn hàng. Bạn có thể nhắn cửa hàng để đặt trước.",
            VariantFilter: variant => ShoeSize(variant) is { } variantSize && (variantSize == target || (wide && variantSize == size)),
            MaxPrice: maxPrice,
            BrandId: brandId,
            Tags: (_, variant) => [$"Size {ShoeSize(variant)}"],
            Take: take);
    }

    private static int? ShoeSize(CatalogVariantCandidate variant) =>
        int.TryParse(variant.Specs.TryGetValue(SizeSpec, out var size) ? size : DigitsRegex().Match(variant.Label ?? string.Empty).Value,
            NumberStyles.None, CultureInfo.InvariantCulture, out var value) ? value : null;

    /// <summary>Socks whose size range ("Cỡ 39-42") covers the customer's shoe size.</summary>
    private static IReadOnlyList<AdvisorAddon> ShoeAddons(IReadOnlyList<CatalogCandidate> catalog, AdvisorAnswers answers)
    {
        var size = answers.Int("size");
        var socks = catalog.Where(product => product.Kind == CatalogKind.Accessory && Same(product.Specs.GetValueOrDefault(TypeSpec), "Tất"));
        foreach (var product in socks)
        {
            var variant = product.Variants.Where(item => item.Stock > 0)
                .FirstOrDefault(item => size is null || SockRangeCovers(item.Label, size.Value));
            if (variant is not null)
            {
                return
                [
                    new AdvisorAddon
                    {
                        Label = "Nên mua kèm",
                        ProductId = product.ProductId,
                        Name = product.Name,
                        ImageUrl = product.ImageUrl,
                        VariantId = variant.VariantId,
                        VariantLabel = variant.Label,
                        Price = variant.Price,
                        Why = "Tất thể thao dày đệm gót, giảm trượt trong giày và chống phồng rộp khi di chuyển nhiều."
                    }
                ];
            }
        }

        return [];
    }

    private static bool SockRangeCovers(string? label, int size)
    {
        var match = RangeRegex().Match(label ?? string.Empty);
        return match.Success
            && int.Parse(match.Groups[1].Value, CultureInfo.InvariantCulture) <= size
            && size <= int.Parse(match.Groups[2].Value, CultureInfo.InvariantCulture);
    }

    [GeneratedRegex(@"\d+")]
    private static partial Regex DigitsRegex();

    [GeneratedRegex(@"(\d{2})\s*[-–]\s*(\d{2})")]
    private static partial Regex RangeRegex();

    #endregion

    #region Clothing

    private static readonly string[] ClothingSizes = ["S", "M", "L", "XL"];

    private static IEnumerable<Plan> ClothingPlans(AdvisorAnswers answers, IReadOnlyList<CatalogCandidate> catalog)
    {
        var gender = answers["gender"] ?? "Nam";
        var female = gender == "Nữ";
        var heightIndex = (answers["height"] ?? "h3") switch { "h1" => 0, "h2" => 1, "h3" => 2, "h4" => 3, _ => 4 };
        var weightIndex = (answers["weight"] ?? "w3") switch { "w1" => 0, "w2" => 1, "w3" => 2, "w4" => 3, _ => 4 };
        // Asian size charts: women's sizes start one band lower than men's.
        int[] men = [0, 0, 1, 2, 3], women = [0, 1, 2, 3, 3];
        var chart = female ? women : men;
        var sizeIndex = Math.Max(chart[heightIndex], chart[weightIndex]);
        var size = ClothingSizes[sizeIndex];
        var need = answers["need"] ?? "set";

        var sizeCriterion = new Criterion(.60, (product, variant) =>
        {
            var variantSize = Spec(product, variant, SizeSpec);
            return Same(variantSize, size)
                ? (1, new FitReason(FitTone.Good, $"Còn size {size}, đúng số đo của bạn."))
                : (.6, new FitReason(FitTone.Neutral, $"Hết size {size}, còn size {variantSize}: rộng hơn một chút, thoải mái khi vận động."));
        });

        bool SizeOk(CatalogVariantCandidate variant)
        {
            var index = Array.FindIndex(ClothingSizes, item => Same(item, variant.Specs.GetValueOrDefault(SizeSpec)));
            return index == sizeIndex || index == sizeIndex + 1;
        }

        bool GenderOk(CatalogCandidate product) =>
            !product.Specs.TryGetValue(GenderSpec, out var forWhom) || Same(forWhom, gender);

        var ideal = new[] { $"Size {size}", gender == "Nữ" ? "Dành cho nữ" : "Dành cho nam" };
        var color = answers["color"];

        if (need is "shirt" or "set")
        {
            yield return new Plan("Áo cầu lông", "fa-square", [CatalogKind.Shirt], ideal,
                [sizeCriterion, ColorCriterion(.25, color), ValueCriterion(.15, catalog, CatalogKind.Shirt)],
                $"Hiện chưa có áo {gender.ToLowerInvariant()} size {size} còn hàng.",
                Filter: GenderOk, VariantFilter: SizeOk,
                Tags: (product, variant) => [$"Size {Spec(product, variant, SizeSpec)}", Spec(product, variant, ColorSpec) ?? string.Empty]);
        }

        if (need is "bottom" or "set")
        {
            var type = answers["bottomType"];
            yield return new Plan("Quần & váy", "fa-square-o", [CatalogKind.Bottoms],
                type is null or Any ? ideal : [.. ideal, type],
                [sizeCriterion, ColorCriterion(.25, color), ValueCriterion(.15, catalog, CatalogKind.Bottoms)],
                $"Hiện chưa có quần/váy {gender.ToLowerInvariant()} size {size} còn hàng.",
                Filter: product => GenderOk(product) && (type is null || type == Any || Same(product.Specs.GetValueOrDefault(TypeSpec), type)),
                VariantFilter: SizeOk,
                Tags: (product, variant) => [product.Specs.GetValueOrDefault(TypeSpec) ?? string.Empty, $"Size {Spec(product, variant, SizeSpec)}"]);
        }
    }

    #endregion

    #region Shuttlecocks

    private static Plan ShuttlePlan(AdvisorAnswers answers, IReadOnlyList<CatalogCandidate> catalog, int? brandId, int take, string? purposeOverride = null)
    {
        var hot = !answers.Is("temp", "cool");
        var targetSpeed = hot ? "76" : "77";
        var purpose = purposeOverride ?? answers["purpose"] ?? "train";

        var speedCriterion = new Criterion(.45, (product, variant) =>
        {
            var speed = Speed(product, variant);
            return Same(speed, targetSpeed)
                ? (1, new FitReason(FitTone.Good, hot
                    ? $"Tốc độ {targetSpeed}: cầu bay chậm hơn, bù lại không khí nóng làm cầu bay nhanh và xa."
                    : $"Tốc độ {targetSpeed}: cầu bay nhanh hơn, bù lại sân mát làm cầu bay chậm và ngắn."))
                : (.2, new FitReason(FitTone.Warning, $"Tốc độ {speed}: {(hot ? "sẽ bay quá xa" : "sẽ bay hơi ngắn")} ở sân của bạn."));
        });

        return new Plan("Quả cầu lông", "fa-circle-o", [CatalogKind.Shuttlecock],
            [$"Tốc độ {targetSpeed} ({(hot ? "sân nóng" : "sân mát / điều hòa")})",
             purpose switch { "match" => "Cầu thi đấu", "club" => "Cầu giao lưu", _ => "Cầu tập luyện" }],
            [speedCriterion, ShuttleTier(purpose, catalog)],
            "Hiện chưa có quả cầu còn hàng.",
            BrandId: brandId,
            Tags: (product, variant) => [$"Tốc độ {Speed(product, variant)}"],
            Take: take);
    }

    private static string? Speed(CatalogCandidate product, CatalogVariantCandidate variant) =>
        Spec(product, variant, SpeedSpec) ?? SpeedRegex().Match(variant.Label ?? string.Empty).Groups[1].Value;

    /// <summary>
    /// Quality tier, approximated by where the tube price sits between the cheapest and the dearest shuttle in stock:
    /// training wants the cheap end, tournaments the top end, club play the middle.
    /// </summary>
    private static Criterion ShuttleTier(string purpose, IReadOnlyList<CatalogCandidate> catalog)
    {
        var prices = catalog.Where(product => product.Kind == CatalogKind.Shuttlecock)
            .SelectMany(product => product.Variants).Where(variant => variant.Stock > 0).Select(variant => variant.Price).ToList();
        var min = prices.Count == 0 ? 0 : prices.Min();
        var max = prices.Count == 0 ? 0 : prices.Max();

        return new Criterion(.45, (_, variant) =>
        {
            var position = max > min ? (double)((variant.Price - min) / (max - min)) : .5;
            var score = Math.Clamp(purpose switch
            {
                "match" => position,
                "club" => 1 - Math.Abs(position - .5) * 2,
                _ => 1 - position
            }, 0, 1);
            var reason = (purpose, score >= .7) switch
            {
                ("match", true) => new FitReason(FitTone.Good, "Cầu cao cấp: lông đều, đường bay ổn định cho thi đấu."),
                ("club", true) => new FitReason(FitTone.Good, "Tầm trung: bay ổn định mà giá vẫn hợp lý cho giao lưu."),
                (_, true) => new FitReason(FitTone.Good, "Giá mềm, đủ bền cho tập luyện nhiều."),
                ("match", false) => new FitReason(FitTone.Neutral, "Cầu tập luyện: đường bay kém ổn định hơn cầu thi đấu."),
                ("club", false) => new FitReason(FitTone.Neutral, position > .5 ? "Cầu cao cấp: tốt nhưng chi phí mỗi ống cao." : "Cầu giá rẻ: đường bay kém ổn định hơn."),
                _ => new FitReason(FitTone.Neutral, "Cầu cao cấp hơn mức cần cho tập luyện, chi phí mỗi ống cao.")
            };
            return (score, reason);
        });
    }

    [GeneratedRegex(@"\((\d{2})\)")]
    private static partial Regex SpeedRegex();

    #endregion

    #region Strings

    private static Plan StringPlan(AdvisorAnswers answers, IReadOnlyList<CatalogCandidate> catalog, int? brandId)
    {
        var level = answers["level"] ?? "intermediate";
        var priority = answers["priority"] ?? "balanced";
        var target = priority switch
        {
            "durable" => .70m,
            "power" => level == "advanced" ? .63m : .65m,
            _ => level switch { "beginner" => .68m, _ => .66m }
        };
        var tension = level switch { "beginner" => "Căng 9–10 kg", "advanced" => "Căng 11–12 kg", _ => "Căng 10–11 kg" };

        var gaugeCriterion = new Criterion(.70, (product, variant) =>
        {
            if (ParseGauge(Spec(product, variant, GaugeSpec)) is not { } gauge)
            {
                return (.4, new FitReason(FitTone.Neutral, "Chưa có thông tin độ dày cước."));
            }

            var score = 1 - Math.Min(1, (double)Math.Abs(gauge - target) / .07);
            var text = $"Cước {gauge.ToString("0.00", CultureInfo.GetCultureInfo("vi-VN"))} mm: {GaugeText(gauge)}";
            if (level == "beginner" && gauge < .66m)
            {
                return (score * .7, new FitReason(FitTone.Warning, $"{text}; người mới dễ làm đứt cước mảnh."));
            }

            return (score, new FitReason(score >= .8 ? FitTone.Good : FitTone.Neutral, text + "."));
        });

        return new Plan("Cước đan vợt", "fa-bars", [CatalogKind.String],
            [$"Cước khoảng {target.ToString("0.00", CultureInfo.GetCultureInfo("vi-VN"))} mm", tension + " (báo thợ khi đan)"],
            [gaugeCriterion, ColorCriterion(.15, answers["color"]), ValueCriterion(.15, catalog, CatalogKind.String)],
            "Hiện chưa có cước còn hàng.",
            BrandId: brandId,
            Tags: (product, variant) => [Spec(product, variant, GaugeSpec) ?? string.Empty, variant.Label ?? string.Empty]);
    }

    private static string GaugeText(decimal gauge) => gauge switch
    {
        >= .69m => "dày, bền, ít đứt",
        >= .67m => "trung bình, cân bằng giữa bền và nảy",
        >= .65m => "mảnh vừa, nảy tốt mà vẫn đủ bền",
        _ => "rất mảnh, nảy và đanh tiếng nhưng nhanh đứt"
    };

    /// <summary>"0,65 mm" → 0.65.</summary>
    private static decimal? ParseGauge(string? value)
    {
        var number = (value ?? string.Empty).Replace("mm", string.Empty, StringComparison.OrdinalIgnoreCase).Trim().Replace(',', '.');
        return decimal.TryParse(number, NumberStyles.Number, CultureInfo.InvariantCulture, out var gauge) ? gauge : null;
    }

    #endregion

    #region Grips

    private static Plan GripPlan(AdvisorAnswers answers, string? sweatOverride = null)
    {
        var heavySweat = (sweatOverride ?? answers["sweat"]) == "heavy";
        var cushion = answers.Is("feel", "cushion");
        var often = !answers.Is("change", "rarely");
        // Preference for a towel grip: sweat matters most, feel a little.
        var towelPreference = .15 + (heavySweat ? .6 : 0) + (cushion ? .25 : 0);

        var typeCriterion = new Criterion(.60, (product, _) =>
        {
            var towel = (product.Specs.GetValueOrDefault(TypeSpec) ?? product.Name).Contains("Khăn", StringComparison.OrdinalIgnoreCase);
            var score = towel ? towelPreference : 1 - towelPreference;
            var reason = towel
                ? new FitReason(score >= .6 ? FitTone.Good : FitTone.Neutral, heavySweat
                    ? "Quấn khăn thấm mồ hôi tốt, không trơn tay khi đánh lâu."
                    : "Quấn khăn êm và dày tay, nhưng nhanh bẩn hơn quấn cao su.")
                : new FitReason(score >= .6 ? FitTone.Good : FitTone.Neutral, heavySweat
                    ? "Quấn cao su bám tay, nhưng sẽ trơn khi ra nhiều mồ hôi."
                    : "Quấn cao su mỏng, bám tay, cảm giác cán rõ.");
            return (score, reason);
        });

        var packCriterion = new Criterion(.20, (product, _) =>
        {
            var pack = product.Name.Contains("vỉ", StringComparison.OrdinalIgnoreCase);
            return (pack == often ? 1 : .5, pack
                ? new FitReason(often ? FitTone.Good : FitTone.Neutral, "Vỉ nhiều cuộn: rẻ hơn mỗi lần thay.")
                : new FitReason(often ? FitTone.Neutral : FitTone.Good, "Mua lẻ từng cuộn, không phải trữ nhiều."));
        });

        return new Plan("Quấn cán", "fa-hand-paper-o", [CatalogKind.Grip],
            [heavySweat ? "Quấn khăn thấm mồ hôi" : cushion ? "Quấn dày, êm" : "Quấn cao su mỏng, bám", often ? "Mua vỉ cho tiết kiệm" : "Mua lẻ"],
            [typeCriterion, packCriterion, ColorCriterion(.20, answers["color"])],
            "Hiện chưa có quấn cán còn hàng.",
            Tags: (product, variant) => [product.Specs.GetValueOrDefault(TypeSpec) ?? string.Empty, variant.Label ?? string.Empty]);
    }

    #endregion

    #region Bags

    private static Plan BagPlan(AdvisorAnswers answers)
    {
        var many = answers.Is("rackets", "many");
        var backpack = answers.Is("carry", "backpack");

        var typeCriterion = new Criterion(.45, (product, _) =>
        {
            var isBackpack = Same(product.Specs.GetValueOrDefault(TypeSpec), "Balo") || product.Name.StartsWith("Balo", StringComparison.OrdinalIgnoreCase);
            return isBackpack == backpack
                ? (1, new FitReason(FitTone.Good, isBackpack ? "Balo hai quai: gọn, đeo chắc khi đi xe máy." : "Túi đeo vai nhiều ngăn, lấy đồ nhanh."))
                : (.35, new FitReason(FitTone.Neutral, isBackpack ? "Balo (bạn thích túi đeo vai)." : "Túi đeo vai (bạn thích balo)."));
        });

        var capacityCriterion = new Criterion(.35, (product, _) =>
        {
            var capacity = Capacity(product);
            return (many, capacity) switch
            {
                (true, >= 6) => (1, new FitReason(FitTone.Good, $"Chứa tới {capacity} cây vợt, còn chỗ cho giày và quần áo.")),
                (true, >= 3) => (.6, new FitReason(FitTone.Neutral, $"Chứa khoảng {capacity} cây vợt.")),
                (true, _) => (.2, new FitReason(FitTone.Warning, $"Chỉ chứa khoảng {capacity} cây vợt, hơi chật với nhu cầu của bạn.")),
                (false, <= 3) => (1, new FitReason(FitTone.Good, $"Vừa đủ cho {capacity} cây vợt, gọn nhẹ.")),
                _ => (.7, new FitReason(FitTone.Neutral, $"Chứa tới {capacity} cây vợt: rộng rãi, dư chỗ."))
            };
        });

        return new Plan("Túi & balo", "fa-suitcase", [CatalogKind.Bag],
            [backpack ? "Balo hai quai" : "Túi đeo vai", many ? "Chứa 3–6 cây vợt" : "Chứa 1–2 cây vợt"],
            [typeCriterion, capacityCriterion, ColorCriterion(.20, answers["color"])],
            "Hiện chưa có túi hoặc balo còn hàng.",
            Tags: (product, variant) => [$"{Capacity(product)} cây vợt", variant.Label ?? string.Empty]);
    }

    /// <summary>"Túi vợt ... (6 cây)" → 6; a backpack without a number holds about 2 rackets.</summary>
    private static int Capacity(CatalogCandidate product)
    {
        var match = CapacityRegex().Match(product.Name);
        return match.Success ? int.Parse(match.Groups[1].Value, CultureInfo.InvariantCulture)
            : Same(product.Specs.GetValueOrDefault(TypeSpec), "Balo") ? 2 : 6;
    }

    [GeneratedRegex(@"(\d+)\s*cây", RegexOptions.IgnoreCase)]
    private static partial Regex CapacityRegex();

    #endregion

    #region Accessories

    private static Plan AccessoryPlan(AdvisorAnswers answers, IReadOnlyList<CatalogCandidate> catalog)
    {
        var need = answers["need"] ?? "Tất";
        var size = answers.Int("size");
        var sizeCriterion = new Criterion(.7, (_, variant) =>
        {
            if (need != "Tất" || size is null || !RangeRegex().IsMatch(variant.Label ?? string.Empty))
            {
                return (1, null);
            }

            return SockRangeCovers(variant.Label, size.Value)
                ? (1, new FitReason(FitTone.Good, $"{variant.Label} vừa chân size {size}."))
                : (.3, new FitReason(FitTone.Warning, $"{variant.Label} không khớp size {size}."));
        });

        return new Plan(need == "Tất" ? "Tất thể thao" : need, "fa-puzzle-piece", [CatalogKind.Accessory],
            size is null || need != "Tất" ? [need] : [need, $"Cỡ chân {size}"],
            [sizeCriterion, ValueCriterion(.3, catalog, CatalogKind.Accessory)],
            $"Hiện chưa có {need.ToLowerInvariant()} còn hàng.",
            Filter: product => Same(product.Specs.GetValueOrDefault(TypeSpec), need),
            Tags: (_, variant) => [variant.Label ?? string.Empty]);
    }

    #endregion

    #region Starter kit

    /// <summary>
    /// A complete first set for a beginner within one total budget: racket (via the racket advisor with a beginner,
    /// all-round profile), shoes, a tube of training shuttles and a grip. Budget split: racket 45%, shoes 40%, the rest 15%.
    /// </summary>
    private async Task<ProductAdvisorResult> StarterKitAsync(AdvisorTopicInfo topic, AdvisorAnswers answers,
        IReadOnlyList<CatalogCandidate> catalog, CancellationToken cancellationToken)
    {
        decimal? total = answers["kitBudget"] switch { "k1" => 2_500_000m, "k2" => 4_000_000m, "k3" => 6_000_000m, _ => null };
        var racketBudget = total * .45m;
        var shoesBudget = total * .40m;

        var racketResult = await racketAdvisor.RecommendAsync(new PlayerProfile
        {
            Level = PlayerLevel.Beginner,
            Style = PlayStyle.AllRound,
            Wrist = WristStrength.Normal,
            Budget = racketBudget switch
            {
                null => RacketBudget.Any,
                <= 1_000_000m => RacketBudget.Under1M,
                <= 2_000_000m => RacketBudget.To2M,
                <= 3_500_000m => RacketBudget.To3_5M,
                _ => RacketBudget.Any
            }
        }, cancellationToken);

        var racketSection = new AdvisorSection
        {
            Title = "Vợt cầu lông",
            Icon = "fa-magic",
            Ideal = racketResult.IdealSpecs,
            Notice = racketResult.BudgetRelaxed ? "Chưa có vợt còn hàng trong phần ngân sách dành cho vợt, đây là các cây gần nhất." : null,
            EmptyText = "Hiện chưa có vợt còn hàng.",
            Matches = racketResult.Matches.Take(2).Select(match => new ProductRecommendation
            {
                ProductId = match.ProductId,
                Name = match.Name,
                BrandName = match.BrandName,
                ImageUrl = match.ImageUrl,
                MatchPercent = match.MatchPercent,
                VariantId = match.VariantId,
                VariantLabel = match.VariantLabel,
                Price = match.Price,
                OverBudget = racketBudget is { } max && match.Price > max,
                Tags = new[] { match.Balance, match.Stiffness is null ? null : $"Thân {match.Stiffness.ToLowerInvariant()}" }.OfType<string>().ToList(),
                Reasons = match.Reasons
            }).ToList()
        };

        var sections = new List<AdvisorSection>
        {
            racketSection,
            Evaluate(ShoesPlan(answers, null, take: 2, shoesBudget, level: "beginner"), catalog),
            Evaluate(ShuttlePlan(answers, catalog, null, take: 1, purposeOverride: "train"), catalog),
            Evaluate(GripPlan(new AdvisorAnswers([new("change", "often"), new("feel", "thin")]), sweatOverride: "normal") with { Take = 1 }, catalog)
        };

        return new ProductAdvisorResult
        {
            Topic = topic,
            Sections = sections,
            KitTotal = sections.Sum(section => section.Matches.FirstOrDefault()?.Price ?? 0),
            Budget = total,
            Method = "Ngân sách được chia: vợt 45%, giày 40%, quả cầu và quấn cán 15%. Vợt được chọn theo hồ sơ người mới, lối chơi toàn diện "
                + "(thân dẻo, nhẹ đầu hoặc cân bằng, 4U); giày theo size và dáng chân; cầu tập luyện theo nhiệt độ sân."
        };
    }

    #endregion
}
