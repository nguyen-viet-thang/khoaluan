namespace PopPop.Data.Entities.Enums;

public enum PaymentStatus
{
    Unpaid = 1,

    /// <summary>Money collected (for COD: set when the order is delivered).</summary>
    Paid = 3,

    /// <summary>
    /// The order was paid online (VNPAY) and then cancelled: the shop owes the customer the money back.
    /// Staff refund it manually (VNPAY merchant portal or bank transfer) and then mark it as refunded.
    /// </summary>
    RefundPending = 4,

    /// <summary>Staff confirmed the money was returned to the customer (see Order.RefundedAt / RefundReference).</summary>
    Refunded = 5
}
