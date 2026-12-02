using PopPop.Models;

namespace PopPop.Services.Interfaces;

public interface IHeaderBadgeService
{
    /// <summary>Cart size, unread shop messages, unread notifications and the latest notifications for the header bell.</summary>
    Task<HeaderBadges> GetCountsAsync(string userId, CancellationToken cancellationToken = default);

    /// <summary>Number of items in a signed-out visitor's cart (pp_cart cookie token).</summary>
    Task<int> GetGuestCartQuantityAsync(string guestToken, CancellationToken cancellationToken = default);

    /// <summary>Unread notifications, the latest ones and the number of claims waiting for review (back office).</summary>
    Task<StaffBadges> GetStaffBadgesAsync(string userId, CancellationToken cancellationToken = default);

    /// <summary>Active categories and brands that have products on sale (cached for a few minutes).</summary>
    Task<HeaderMenu> GetMenuAsync(CancellationToken cancellationToken = default);
}
