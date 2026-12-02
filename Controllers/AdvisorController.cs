using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using PopPop.Models;
using PopPop.Services.Interfaces;

namespace PopPop.Controllers;

/// <summary>
/// "Tư vấn sản phẩm": a hub of advisors, one per kind of product.
/// Rackets (<see cref="Racket"/>): a 4-question profile → ranked, explained racket matches; the answers are kept in a
/// cookie so every racket page can show how well it fits this player.
/// Other products (<see cref="Topic"/>): shoes, clothing, shuttlecocks, strings, grips, bags, accessories, starter kit.
/// </summary>
[AllowAnonymous]
public sealed class AdvisorController(IRacketAdvisorService advisor, IProductAdvisorService productAdvisor) : Controller
{
    public const string ProfileCookie = "pp_player";

    /// <summary>The hub: pick what to get advice on.</summary>
    [HttpGet]
    public async Task<IActionResult> Index(CancellationToken cancellationToken)
    {
        // Old racket-advisor links (/Advisor?level=...) keep working.
        if (Request.Query.ContainsKey("level"))
        {
            return Redirect(Url.Action(nameof(Racket))! + Request.QueryString);
        }

        var cards = await productAdvisor.GetHubAsync(slug => slug == IProductAdvisorService.RacketSlug
            ? Url.Action(nameof(Racket))!
            : Url.Action(nameof(Topic), new { id = slug })!, cancellationToken);
        return View(cards);
    }

    [HttpGet]
    public async Task<IActionResult> Racket(PlayerProfile profile, CancellationToken cancellationToken)
    {
        // No answers in the URL: continue from the saved profile, if any.
        if (!profile.IsComplete && Request.Query.Count == 0 && ReadSavedProfile(Request) is { } saved)
        {
            profile = saved;
        }

        AdvisorResult? result = null;
        if (profile.IsComplete)
        {
            result = await advisor.RecommendAsync(profile, cancellationToken);
            SaveProfile(profile);
        }

        return View(new AdvisorPageViewModel
        {
            Profile = profile,
            Result = result,
            Brands = await advisor.GetBrandsAsync(cancellationToken)
        });
    }

    /// <summary>Racket results only, for the instant update while the customer changes an answer.</summary>
    [HttpGet]
    public async Task<IActionResult> Results(PlayerProfile profile, CancellationToken cancellationToken)
    {
        if (!profile.IsComplete)
        {
            return PartialView("_AdvisorResults", null);
        }

        SaveProfile(profile);
        return PartialView("_AdvisorResults", await advisor.RecommendAsync(profile, cancellationToken));
    }

    [HttpGet]
    public IActionResult Reset()
    {
        Response.Cookies.Delete(ProfileCookie);
        return RedirectToAction(nameof(Racket), new { restart = 1 });
    }

    /// <summary>Advisor for one kind of product, e.g. /Advisor/Topic/giay.</summary>
    [HttpGet]
    public async Task<IActionResult> Topic(string id, CancellationToken cancellationToken)
    {
        var topic = await productAdvisor.GetTopicAsync(id, cancellationToken);
        if (topic is null)
        {
            return id == IProductAdvisorService.RacketSlug ? RedirectToAction(nameof(Racket)) : NotFound();
        }

        var answers = ReadAnswers();
        return View(new AdvisorTopicPageViewModel
        {
            Topic = topic,
            Answers = answers,
            Result = answers.IsComplete(topic) ? await productAdvisor.RecommendAsync(topic, answers, cancellationToken) : null
        });
    }

    /// <summary>Results only (instant update while answering).</summary>
    [HttpGet]
    public async Task<IActionResult> TopicResults(string id, CancellationToken cancellationToken)
    {
        var topic = await productAdvisor.GetTopicAsync(id, cancellationToken);
        if (topic is null)
        {
            return NotFound();
        }

        var answers = ReadAnswers();
        return PartialView("_TopicResults",
            answers.IsComplete(topic) ? await productAdvisor.RecommendAsync(topic, answers, cancellationToken) : null);
    }

    public static PlayerProfile? ReadSavedProfile(HttpRequest request) =>
        PlayerProfile.Parse(request.Cookies[ProfileCookie]);

    private AdvisorAnswers ReadAnswers() =>
        new(Request.Query.Where(pair => pair.Key != "id").Select(pair => new KeyValuePair<string, string>(pair.Key, pair.Value.ToString())));

    private void SaveProfile(PlayerProfile profile) =>
        Response.Cookies.Append(ProfileCookie, profile.ToQueryString(), new CookieOptions
        {
            HttpOnly = true,
            IsEssential = true,
            SameSite = SameSiteMode.Lax,
            Secure = Request.IsHttps,
            MaxAge = TimeSpan.FromDays(180)
        });
}
