using Microsoft.EntityFrameworkCore;
using PopPop.Data;
using PopPop.Data.Entities;
using PopPop.Models;
using PopPop.Repositories.Interfaces;

namespace PopPop.Repositories.Implementations;

public sealed class CartRepository : Repository<Cart, int>, ICartRepository
{
    public CartRepository(PopPopDbContext context)
        : base(context)
    {
    }

    public Task<Cart?> GetByUserIdAsync(string userId, CancellationToken cancellationToken = default) =>
        WithItems().FirstOrDefaultAsync(cart => cart.UserId == userId, cancellationToken);

    public Task<Cart?> GetByOwnerAsync(CartOwner owner, CancellationToken cancellationToken = default)
    {
        if (!string.IsNullOrEmpty(owner.UserId))
        {
            return GetByUserIdAsync(owner.UserId, cancellationToken);
        }

        return string.IsNullOrEmpty(owner.GuestToken)
            ? Task.FromResult<Cart?>(null)
            : WithItems().FirstOrDefaultAsync(cart => cart.GuestToken == owner.GuestToken, cancellationToken);
    }

    public Task<int> DeleteStaleGuestCartsAsync(DateTime olderThanUtc, CancellationToken cancellationToken = default) =>
        // Cart items are removed by the cascade on CartItem.CartId.
        DbSet.Where(cart => cart.GuestToken != null && cart.UpdatedAt < olderThanUtc).ExecuteDeleteAsync(cancellationToken);

    private IQueryable<Cart> WithItems()
    {
        return DbSet
            .AsSplitQuery()
            // Category/Brand are needed to know whether each product is still for sale.
            .Include(cart => cart.CartItems)
                .ThenInclude(item => item.ProductVariant)
                    .ThenInclude(variant => variant!.Product)
                        .ThenInclude(product => product!.Category)
            .Include(cart => cart.CartItems)
                .ThenInclude(item => item.ProductVariant)
                    .ThenInclude(variant => variant!.Product)
                        .ThenInclude(product => product!.Brand)
            .Include(cart => cart.CartItems)
                .ThenInclude(item => item.ProductVariant)
                    .ThenInclude(variant => variant!.Product)
                        .ThenInclude(product => product!.ProductImages
                            .OrderByDescending(image => image.IsPrimary)
                            .ThenBy(image => image.SortOrder));
    }
}
