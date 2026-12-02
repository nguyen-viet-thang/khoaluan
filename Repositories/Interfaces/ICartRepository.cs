using PopPop.Data.Entities;

namespace PopPop.Repositories.Interfaces;

public interface ICartRepository : IRepository<Cart, int>
{
    Task<Cart?> GetByUserIdAsync(string userId, CancellationToken cancellationToken = default);
    /// <summary>Tracked cart (with items, variants and products) of an account or a guest token.</summary>
    Task<Cart?> GetByOwnerAsync(PopPop.Models.CartOwner owner, CancellationToken cancellationToken = default);
    /// <summary>Deletes guest carts (and their items) not touched since <paramref name="olderThanUtc"/>. Returns how many.</summary>
    Task<int> DeleteStaleGuestCartsAsync(DateTime olderThanUtc, CancellationToken cancellationToken = default);
}
