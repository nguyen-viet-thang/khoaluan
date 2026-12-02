using PopPop.Models;

namespace PopPop.Services.Interfaces;

public interface ICartService
{
    Task<CartViewModel> GetCartAsync(CartOwner owner, CancellationToken cancellationToken = default);
    /// <summary>Adds to the owner's cart, creating it on first use (a guest owner must already have its token).</summary>
    Task AddItemAsync(CartOwner owner, int productVariantId, int quantity, CancellationToken cancellationToken = default);
    Task<bool> UpdateQuantityAsync(CartOwner owner, int cartItemId, int quantity, CancellationToken cancellationToken = default);
    Task<bool> RemoveItemAsync(CartOwner owner, int cartItemId, CancellationToken cancellationToken = default);

    /// <summary>
    /// On sign-in: moves the guest cart's lines into the account cart (quantities added, capped at stock) and deletes
    /// the guest cart. Returns how many lines were moved.
    /// </summary>
    Task<int> MergeGuestCartAsync(string guestToken, string userId, CancellationToken cancellationToken = default);

    /// <summary>Deletes guest carts untouched for <see cref="GuestCartLifetime"/>.</summary>
    Task<int> DeleteStaleGuestCartsAsync(CancellationToken cancellationToken = default);

    /// <summary>How long a guest cart (and its cookie) is kept without changes.</summary>
    static TimeSpan GuestCartLifetime => TimeSpan.FromDays(30);
}
