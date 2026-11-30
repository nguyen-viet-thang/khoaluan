namespace PopPop.Data.Entities;

/// <summary>
/// A delivery address in the customer's address book. The optional coordinates come from the map picker and are
/// copied onto the order so the shop/courier can open the exact spot on a map.
/// </summary>
public class CustomerAddress : IBaseEntity<int>
{
    public int Id { get; set; }

    public required string UserId { get; set; }

    /// <summary>Short name shown in lists, e.g. "Nhà riêng", "Công ty".</summary>
    public required string Label { get; set; }

    public required string RecipientName { get; set; }

    public required string PhoneNumber { get; set; }

    /// <summary>Full text address (house number, street, ward, district, province).</summary>
    public required string AddressLine { get; set; }

    public double? Latitude { get; set; }
    public double? Longitude { get; set; }

    public bool IsDefault { get; set; }

    public DateTime CreatedAt { get; set; }
    public DateTime UpdatedAt { get; set; }

    public virtual User? User { get; set; }
}
