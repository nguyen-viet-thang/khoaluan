using PopPop.Data.Entities;

namespace PopPop.Models;

/// <summary>
/// Who is acting on customer orders and claims in this request, built by <c>IOrderAccessService</c>: the signed-in
/// account (<see cref="UserId"/>) and/or the guest orders this browser was granted (<see cref="GuestOrderIds"/>: it
/// placed them, or opened a link mailed to the order email).
/// </summary>
public sealed record OrderRequester(string? UserId, IReadOnlyCollection<int> GuestOrderIds)
{
    /// <summary>History / media actor id of a guest (no account), like "system" for automation.</summary>
    public const string GuestActorId = "guest";

    public static OrderRequester ForUser(string userId) => new(userId, []);

    /// <summary>Id written to claim history and evidence rows.</summary>
    public string ActorId => UserId ?? GuestActorId;

    /// <summary>An account owns its own orders; a guest grant only covers guest orders (never an account's order).</summary>
    public bool Owns(Order order) => OwnsOrder(order.Id, order.UserId);

    /// <summary>A claim belongs to the account that filed it, or (guest claim) to whoever may open its guest order.</summary>
    public bool Owns(WarrantyClaim claim) => OwnsOrder(claim.OrderId, claim.UserId);

    private bool OwnsOrder(int orderId, string? ownerUserId) => ownerUserId is null
        ? GuestOrderIds.Contains(orderId)
        : UserId is not null && ownerUserId == UserId;
}
