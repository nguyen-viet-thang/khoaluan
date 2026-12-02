namespace PopPop.Data.Entities;

/// <summary>
/// Cart entity
/// </summary>
public class Cart : IBaseEntity<int>
{
    public int Id { get; set; }

    /// <summary>
    /// Owner account (Foreign Key); null for a guest cart.
    /// </summary>
    public string? UserId { get; set; }

    /// <summary>
    /// Random token kept in the guest's "pp_cart" cookie; null for an account cart. Merged into the account cart on sign-in.
    /// </summary>
    public string? GuestToken { get; set; }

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
    public virtual ICollection<CartItem> CartItems { get; set; } = new List<CartItem>();
}
