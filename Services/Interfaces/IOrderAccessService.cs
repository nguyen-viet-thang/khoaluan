using PopPop.Models;

namespace PopPop.Services.Interfaces;

/// <summary>
/// Decides who may act on a customer order in the current request: the signed-in owner, or a guest browser that was
/// granted that order (it placed the order, or opened a link mailed to the order email). Guest grants live in the
/// signed <c>pp_orders</c> cookie for <see cref="GuestGrantLifetime"/>.
/// </summary>
public interface IOrderAccessService
{
    /// <summary>The requester for <paramref name="orderId"/>, or null when this request may not see the order.</summary>
    OrderRequester? For(int orderId);

    /// <summary>The signed-in account and/or every guest order granted to this browser; null when there is neither.</summary>
    OrderRequester? Current();

    /// <summary>Lets this browser open the guest order <paramref name="orderId"/> (also while signed in to an account).</summary>
    void GrantGuest(int orderId);

    static TimeSpan GuestGrantLifetime => TimeSpan.FromHours(2);
}
