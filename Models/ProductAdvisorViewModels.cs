namespace PopPop.Models;

/// <summary>Kind of product a store category holds, resolved from the category name (see AdvisorCatalog).</summary>
public enum CatalogKind
{
    Other = 0,
    Racket = 1,
    Shoes = 2,
    Shirt = 3,
    Bottoms = 4,
    Shuttlecock = 5,
    Bag = 6,
    String = 7,
    Grip = 8,
    Accessory = 9
}

/// <summary>One answer choice of an advisor question.</summary>
public sealed record AdvisorChoice(string Value, string Label, string? Note = null, string? Icon = null);

/// <summary>
/// A question of a product advisor. <see cref="Compact"/> questions (sizes, colours, brands) render as chips;
/// optional ones do not block the recommendation.
/// </summary>
public sealed record AdvisorQuestion(
    string Key,
    string Title,
    IReadOnlyList<AdvisorChoice> Choices,
    bool Optional = false,
    bool Compact = false,
    string? Help = null);

/// <summary>A product advisor: what it helps choose and the questions it asks.</summary>
public sealed record AdvisorTopicInfo(
    string Slug,
    string Title,
    string Tagline,
    string Icon,
    IReadOnlyList<AdvisorQuestion> Questions)
{
    public IEnumerable<string> RequiredKeys => Questions.Where(question => !question.Optional).Select(question => question.Key);
}

/// <summary>The customer's answers (query string), keyed by <see cref="AdvisorQuestion.Key"/>.</summary>
public sealed class AdvisorAnswers
{
    private readonly Dictionary<string, string> _values;

    public AdvisorAnswers(IEnumerable<KeyValuePair<string, string>> values) =>
        _values = values
            .Where(pair => !string.IsNullOrWhiteSpace(pair.Value))
            .GroupBy(pair => pair.Key, StringComparer.OrdinalIgnoreCase)
            .ToDictionary(group => group.Key, group => group.First().Value.Trim(), StringComparer.OrdinalIgnoreCase);

    public string? this[string key] => _values.TryGetValue(key, out var value) ? value : null;

    public bool Is(string key, string value) => string.Equals(this[key], value, StringComparison.OrdinalIgnoreCase);

    public int? Int(string key) => int.TryParse(this[key], out var number) ? number : null;

    public bool IsComplete(AdvisorTopicInfo topic) => topic.RequiredKeys.All(key => this[key] is not null);
}

/// <summary>One recommended product with its explainable fit score (any category).</summary>
public sealed class ProductRecommendation
{
    public int ProductId { get; init; }
    public required string Name { get; init; }
    public string? BrandName { get; init; }
    public string? ImageUrl { get; init; }
    public int MatchPercent { get; init; }
    /// <summary>The variant (size, colour, speed...) that suits the customer and is in stock.</summary>
    public int? VariantId { get; init; }
    public string? VariantLabel { get; init; }
    public decimal Price { get; init; }
    public bool OverBudget { get; init; }
    public IReadOnlyList<string> Tags { get; init; } = [];
    public IReadOnlyList<FitReason> Reasons { get; init; } = [];
}

/// <summary>A block of results: e.g. "Áo" and "Quần & váy" for clothing, one block per item for the starter kit.</summary>
public sealed class AdvisorSection
{
    public required string Title { get; init; }
    public string? Icon { get; init; }
    /// <summary>The ideal product in plain words, e.g. "Size 42", "Tốc độ 76", "Cước 0,66 mm · căng 10–11 kg".</summary>
    public IReadOnlyList<string> Ideal { get; init; } = [];
    public IReadOnlyList<ProductRecommendation> Matches { get; init; } = [];
    /// <summary>Shown when nothing matched (out of stock in that size...).</summary>
    public string? EmptyText { get; init; }
    /// <summary>Shown above the matches, e.g. when the budget had to be ignored.</summary>
    public string? Notice { get; init; }
}

/// <summary>A small extra worth buying with the recommendation (socks for shoes, grip for a racket...).</summary>
public sealed class AdvisorAddon
{
    public required string Label { get; init; }
    public int ProductId { get; init; }
    public required string Name { get; init; }
    public string? ImageUrl { get; init; }
    public int VariantId { get; init; }
    public string? VariantLabel { get; init; }
    public decimal Price { get; init; }
    public required string Why { get; init; }
}

public sealed class ProductAdvisorResult
{
    public required AdvisorTopicInfo Topic { get; init; }
    public IReadOnlyList<AdvisorSection> Sections { get; init; } = [];
    public IReadOnlyList<AdvisorAddon> Addons { get; init; } = [];
    /// <summary>Starter kit: sum of the top pick of every section, compared with <see cref="Budget"/>.</summary>
    public decimal? KitTotal { get; init; }
    public decimal? Budget { get; init; }
    /// <summary>How the score is computed (shown under the results, keeps the advice transparent).</summary>
    public string? Method { get; init; }
}

public sealed class AdvisorTopicPageViewModel
{
    public required AdvisorTopicInfo Topic { get; init; }
    public required AdvisorAnswers Answers { get; init; }
    public ProductAdvisorResult? Result { get; init; }
}

/// <summary>Card of the advisor hub ("Tư vấn sản phẩm").</summary>
public sealed record AdvisorHubCard(string Title, string Tagline, string Icon, string Url, int ProductCount);

/// <summary>Catalog product as the advisors see it: specifications resolved to "attribute name → value".</summary>
public sealed record CatalogCandidate(
    int ProductId,
    string Name,
    CatalogKind Kind,
    int BrandId,
    string BrandName,
    string? ImageUrl,
    IReadOnlyDictionary<string, string> Specs,
    IReadOnlyList<CatalogVariantCandidate> Variants);

public sealed record CatalogVariantCandidate(
    int VariantId,
    string? Label,
    decimal Price,
    int Stock,
    IReadOnlyDictionary<string, string> Specs);

/// <summary>
/// Maps a store category to the kind of product it holds by its name (the seeded names, e.g. "Giày cầu lông",
/// "Quả cầu lông"). Admins may add categories; unknown names are <see cref="CatalogKind.Other"/> and simply not advised.
/// </summary>
public static class CatalogKindResolver
{
    private static readonly (string Prefix, CatalogKind Kind)[] Prefixes =
    [
        ("vợt", CatalogKind.Racket),
        ("giày", CatalogKind.Shoes),
        ("áo", CatalogKind.Shirt),
        ("quần", CatalogKind.Bottoms),
        ("váy", CatalogKind.Bottoms),
        ("quả cầu", CatalogKind.Shuttlecock),
        ("cầu lông", CatalogKind.Shuttlecock),
        ("túi", CatalogKind.Bag),
        ("balo", CatalogKind.Bag),
        ("cước", CatalogKind.String),
        ("quấn cán", CatalogKind.Grip),
        ("phụ kiện", CatalogKind.Accessory)
    ];

    public static CatalogKind Resolve(string? categoryName)
    {
        var name = (categoryName ?? string.Empty).Trim().ToLowerInvariant().Normalize();
        foreach (var (prefix, kind) in Prefixes)
        {
            if (name.StartsWith(prefix.Normalize(), StringComparison.Ordinal))
            {
                return kind;
            }
        }

        return CatalogKind.Other;
    }
}
