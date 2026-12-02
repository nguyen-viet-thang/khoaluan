namespace PopPop.Models;

/// <summary>Who a cart belongs to: a signed-in account, or a guest browser identified by its "pp_cart" cookie token.</summary>
public readonly record struct CartOwner(string? UserId, string? GuestToken)
{
    public static CartOwner ForUser(string userId) => new(userId, null);
    public static CartOwner ForGuest(string? guestToken) => new(null, guestToken);

    /// <summary>A guest without a cookie yet has no cart.</summary>
    public bool IsEmpty => string.IsNullOrEmpty(UserId) && string.IsNullOrEmpty(GuestToken);
}
