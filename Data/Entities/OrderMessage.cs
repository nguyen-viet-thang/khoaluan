namespace PopPop.Data.Entities;

/// <summary>
/// One message in an order's support thread between the customer and the shop (any staff member answers).
/// </summary>
public class OrderMessage : IBaseEntity<int>
{
    public int Id { get; set; }

    public int OrderId { get; set; }

    public required string SenderUserId { get; set; }

    /// <summary>True when written by Admin/Staff, false when written by the customer.</summary>
    public bool FromStaff { get; set; }

    public required string Body { get; set; }

    public DateTime CreatedAt { get; set; }

    /// <summary>When the other side (customer for staff messages, any staff for customer messages) read it.</summary>
    public DateTime? ReadAt { get; set; }

    public virtual Order? Order { get; set; }
    public virtual User? Sender { get; set; }
}
