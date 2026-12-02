using PopPop.Data.Entities.Enums;

namespace PopPop.Data.Entities;

/// <summary>
/// Order entity
/// </summary>
public class Order : IBaseEntity<int>
{
    public int Id { get; set; }

    /// <summary>
    /// Account that placed the order; null for a guest order (no account), which is identified by <see cref="CustomerEmail"/>.
    /// </summary>
    public string? UserId { get; set; }

    /// <summary>Contact email of a guest order (lower-cased). Order emails and the order lookup use it.</summary>
    public string? CustomerEmail { get; set; }

    /// <summary>
    /// When the guest confirmed a cash-on-delivery order from the link mailed to <see cref="CustomerEmail"/> (UTC).
    /// Until then staff cannot process it and it is cancelled after the payment timeout (anti fake orders).
    /// </summary>
    public DateTime? ConfirmedByEmailAt { get; set; }

    /// <summary>Guest COD order still waiting for its email confirmation.</summary>
    public bool AwaitingEmailConfirmation =>
        UserId is null && PaymentMethod == PaymentMethod.CashOnDelivery && ConfirmedByEmailAt is null && Status == OrderStatus.Pending;

    /// <summary>
    /// Order code - unique identifier
    /// </summary>
    public required string OrderCode { get; set; }

    /// <summary>
    /// Order status
    /// </summary>
    public OrderStatus Status { get; set; } = OrderStatus.Pending;

    public PaymentMethod PaymentMethod { get; set; } = PaymentMethod.CashOnDelivery;

    public PaymentStatus PaymentStatus { get; set; } = PaymentStatus.Unpaid;

    public DateTime? PaidAt { get; set; }

    /// <summary>
    /// When the order was delivered (status set to Completed, UTC). Warranty / receipt-defect windows and
    /// "revenue by delivery day" count from here. Not PaidAt: a VNPAY order is paid days before delivery.
    /// </summary>
    public DateTime? DeliveredAt { get; set; }

    /// <summary>When staff confirmed the refund of a paid-then-cancelled online order (UTC).</summary>
    public DateTime? RefundedAt { get; set; }

    /// <summary>Reference of the refund (VNPAY refund / bank transfer code) entered by staff.</summary>
    public string? RefundReference { get; set; }

    /// <summary>
    /// Set when the reserved stock was returned (order cancelled); prevents restocking twice.
    /// </summary>
    public DateTime? StockReleasedAt { get; set; }

    /// <summary>
    /// Total amount
    /// </summary>
    public decimal TotalAmount { get; set; }

    /// <summary>
    /// Shipping fee
    /// </summary>
    public decimal ShippingFee { get; set; }

    /// <summary>
    /// Order notes
    /// </summary>
    public string? Note { get; set; }

    /// <summary>
    /// Recipient name
    /// </summary>
    public string? RecipientName { get; set; }

    /// <summary>
    /// Recipient phone number
    /// </summary>
    public string? RecipientPhone { get; set; }

    /// <summary>
    /// Shipping address
    /// </summary>
    public string? ShippingAddress { get; set; }

    /// <summary>Exact delivery spot picked on the map at checkout (optional).</summary>
    public double? ShippingLatitude { get; set; }
    public double? ShippingLongitude { get; set; }

    /// <summary>
    /// Created timestamp
    /// </summary>
    public DateTime CreatedAt { get; set; }

    /// <summary>
    /// Last updated timestamp
    /// </summary>
    public DateTime UpdatedAt { get; set; }

    // Navigation properties
    public virtual User? User { get; set; }
    public virtual ICollection<OrderItem> OrderItems { get; set; } = new List<OrderItem>();
    public virtual ICollection<OrderMessage> Messages { get; set; } = new List<OrderMessage>();
}
