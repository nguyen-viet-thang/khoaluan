using PopPop.Data.Entities.Enums;
using PopPop.Models;

namespace PopPop.Services.Interfaces;

/// <summary>
/// Order flow for cash on delivery and VNPAY checkout.
/// Business-rule violations throw <see cref="InvalidOperationException"/> with a user-facing message;
/// missing orders throw <see cref="KeyNotFoundException"/>.
/// </summary>
public interface IOrderService
{
    ShippingOptions ShippingPolicy { get; }
    decimal CalculateShippingFee(decimal subtotal);

    /// <summary>
    /// Creates an order from the cart of <paramref name="owner"/> (an account, or a guest who must give
    /// <paramref name="guestEmail"/>) and returns its id and server-calculated total. A guest COD order waits for the
    /// email confirmation before staff see it.
    /// </summary>
    Task<(int OrderId, decimal TotalAmount)> PlaceOrderAsync(
        CartOwner owner,
        string? guestEmail,
        CheckoutViewModel checkout,
        PaymentMethod paymentMethod,
        CancellationToken cancellationToken = default);
    /// <summary>
    /// Applies a signature-checked VNPAY result (IPN or return URL; idempotent). Returns the VNPAY IPN code:
    /// 00 recorded, 01 order not found, 02 already handled, 04 wrong amount.
    /// </summary>
    Task<string> ProcessVnPayNotificationAsync(
        int orderId,
        long amount,
        bool paymentSucceeded,
        string? transactionNo,
        CancellationToken cancellationToken = default);
    /// <summary>Customer gives up online payment for an unpaid VNPAY order and pays cash on delivery instead.</summary>
    Task SwitchToCashOnDeliveryAsync(int orderId, OrderRequester requester, CancellationToken cancellationToken = default);
    /// <summary>
    /// Cancels (and restocks) orders the customer never settled in time: unpaid VNPAY orders and guest COD orders not
    /// confirmed by email. Returns how many.
    /// </summary>
    Task<int> CancelUnconfirmedOrdersAsync(CancellationToken cancellationToken = default);
    Task<CustomerOrdersViewModel> GetOrdersForUserAsync(string userId, CancellationToken cancellationToken = default);
    Task<OrderDetailsViewModel?> GetDetailsForCustomerAsync(int orderId, OrderRequester requester, CancellationToken cancellationToken = default);
    /// <summary>Fills recipient fields from the customer's most recent order, if any. Returns false when there is none.</summary>
    Task<bool> PrefillCheckoutFromLastOrderAsync(string userId, CheckoutViewModel checkout, CancellationToken cancellationToken = default);
    /// <summary>Customer cancels their own order while it is still waiting for confirmation.</summary>
    /// <summary>Cancels a not-yet-confirmed order; returns true when it was already paid online and now awaits a refund.</summary>
    Task<bool> CancelByCustomerAsync(int orderId, OrderRequester requester, string? reason, CancellationToken cancellationToken = default);

    /// <summary>Guest confirms their cash-on-delivery order from the emailed link; staff are told about it then.</summary>
    Task<GuestConfirmResult> ConfirmGuestOrderAsync(int orderId, CancellationToken cancellationToken = default);
    /// <summary>Id of the guest order with this code and contact email (order lookup), or null.</summary>
    Task<int?> FindGuestOrderIdAsync(string? orderCode, string? email, CancellationToken cancellationToken = default);
    /// <summary>Emails the guest a short-lived link to the order (or the confirmation again while it is unconfirmed).</summary>
    Task SendGuestOrderLinkAsync(int orderId, CancellationToken cancellationToken = default);
    /// <summary>
    /// After an account confirms <paramref name="email"/>: its earlier guest orders (and their claims) become the account's,
    /// so they show in "Đơn hàng của tôi" with the order chat. Orders still awaiting their own email confirmation stay guest orders.
    /// </summary>
    Task<int> AttachGuestOrdersAsync(string userId, string? email, CancellationToken cancellationToken = default);

    /// <summary>Staff confirm they returned the money of a paid-then-cancelled order (manual refund).</summary>
    Task MarkRefundedAsync(int orderId, string? refundReference, string actorName, CancellationToken cancellationToken = default);

    Task<AdminDashboardViewModel> GetAdminDashboardAsync(CancellationToken cancellationToken = default);
    Task<OrderManagementListViewModel> GetManagementOrdersAsync(OrderStatus? status, string? search, CancellationToken cancellationToken = default);
    Task<OrderManagementDetailsViewModel?> GetManagementOrderDetailsAsync(int orderId, CancellationToken cancellationToken = default);
    Task UpdateOrderStatusAsync(int orderId, OrderStatus nextStatus, string? cancelReason, string actorName, CancellationToken cancellationToken = default);
    /// <summary>Moves each order one step forward (Pending → Confirmed → … → Completed); never cancels.</summary>
    Task<BulkOrderUpdateResult> AdvanceOrdersAsync(IReadOnlyCollection<int> orderIds, string actorName, CancellationToken cancellationToken = default);
}

public enum GuestConfirmResult
{
    Confirmed,
    AlreadyConfirmed,
    /// <summary>The order was cancelled (by the guest or because the confirmation came too late).</summary>
    Cancelled,
    NotFound
}
