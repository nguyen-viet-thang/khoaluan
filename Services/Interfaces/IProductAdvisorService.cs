using PopPop.Models;

namespace PopPop.Services.Interfaces;

/// <summary>
/// "Tư vấn sản phẩm": rule-based, explainable advisors for every kind of product the shop sells
/// (shoes, clothing, shuttlecocks, strings, grips, bags, accessories and a starter kit for beginners).
/// Rackets keep their dedicated advisor (<see cref="IRacketAdvisorService"/>), which the starter kit reuses.
/// </summary>
public interface IProductAdvisorService
{
    /// <summary>Slug of the racket advisor in the hub (it has its own page).</summary>
    const string RacketSlug = "vot";

    /// <summary>Hub cards (racket first), with the number of products each advisor can recommend.</summary>
    Task<IReadOnlyList<AdvisorHubCard>> GetHubAsync(Func<string, string> urlForSlug, CancellationToken cancellationToken = default);

    /// <summary>The advisor and its questions (brand choices come from the catalog), or null for an unknown slug.</summary>
    Task<AdvisorTopicInfo?> GetTopicAsync(string? slug, CancellationToken cancellationToken = default);

    Task<ProductAdvisorResult> RecommendAsync(AdvisorTopicInfo topic, AdvisorAnswers answers, CancellationToken cancellationToken = default);

    /// <summary>The advisor that helps choose this product (for the call to action on its page), or null.</summary>
    Task<AdvisorTopicInfo?> GetTopicForProductAsync(int productId, CancellationToken cancellationToken = default);
}
