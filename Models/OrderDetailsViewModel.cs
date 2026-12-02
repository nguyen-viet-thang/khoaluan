using PopPop.Data.Entities.Enums;

namespace PopPop.Models;

public sealed class OrderDetailsViewModel
{
    public int Id { get; init; }
    public required string OrderCode { get; init; }
    public bool CanCancel { get; init; }
    public OrderStatus Status { get; init; }
    public PaymentMethod PaymentMethod { get; init; }
    public PaymentStatus PaymentStatus { get; init; }
    public DateTime? PaidAt { get; init; }
    public DateTime? DeliveredAt { get; init; }
    public DateTime? RefundedAt { get; init; }
    public string? RefundReference { get; init; }
    public DateTime CreatedAt { get; init; }
    public DateTime UpdatedAt { get; init; }
    public required string RecipientName { get; init; }
    public required string RecipientPhone { get; init; }
    public required string ShippingAddress { get; init; }
    public double? ShippingLatitude { get; init; }
    public double? ShippingLongitude { get; init; }
    public string? Note { get; init; }
    public IReadOnlyList<OrderLineViewModel> Items { get; init; } = [];
    public decimal ShippingFee { get; init; }
    public decimal TotalAmount { get; init; }

    /// <summary>VNPAY order still waiting for payment: last moment the customer can pay (UTC), otherwise null.</summary>
    public DateTime? PaymentDeadline { get; init; }
    public bool AwaitingOnlinePayment => PaymentDeadline.HasValue;

    /// <summary>Guest order (no account): reached through a link mailed to <see cref="CustomerEmail"/>.</summary>
    public bool IsGuestOrder { get; init; }
    public string? CustomerEmail { get; init; }

    /// <summary>Guest COD order not confirmed by email yet: when it is cancelled automatically (UTC).</summary>
    public DateTime? EmailConfirmationDeadline { get; init; }
    public bool AwaitingEmailConfirmation => EmailConfirmationDeadline.HasValue;

    /// <summary>Warranty / receipt-defect claims filed for this order (set by the controller).</summary>
    public IReadOnlyList<ClaimRowViewModel> Claims { get; set; } = [];

    /// <summary>Support thread with the shop (set by the controller).</summary>
    public OrderChatViewModel? Chat { get; set; }
}
