namespace PopPop.Services.Interfaces;

/// <summary>
/// Signed, expiring links for guest orders (ASP.NET Core Data Protection, nothing stored in the database):
/// "view this order" links in order emails and the order lookup, and the COD "confirm this order" link.
/// </summary>
public interface IGuestOrderLinks
{
    /// <summary>Relative URL that opens the order (grants this browser access to it); valid for <paramref name="lifetime"/>.</summary>
    string ViewUrl(int orderId, TimeSpan lifetime);

    /// <summary>Relative URL of the page where a guest confirms their cash-on-delivery order.</summary>
    string ConfirmUrl(int orderId, TimeSpan lifetime);

    bool TryReadView(string? token, out int orderId);
    bool TryReadConfirm(string? token, out int orderId);

    /// <summary>How long "view" links in order emails stay valid.</summary>
    static TimeSpan EmailLinkLifetime => TimeSpan.FromDays(14);

    /// <summary>How long the link mailed by the order lookup stays valid.</summary>
    static TimeSpan LookupLinkLifetime => TimeSpan.FromMinutes(30);
}
