using Microsoft.EntityFrameworkCore;
using PopPop.Data;
using PopPop.Data.Entities;
using PopPop.Repositories.Interfaces;

namespace PopPop.Repositories.Implementations;

public sealed class CustomerAddressRepository(PopPopDbContext context)
    : Repository<CustomerAddress, int>(context), ICustomerAddressRepository
{
    public async Task<IReadOnlyList<CustomerAddress>> GetForUserAsync(string userId, CancellationToken cancellationToken = default) =>
        await DbSet.Where(address => address.UserId == userId)
            .OrderByDescending(address => address.IsDefault)
            .ThenByDescending(address => address.UpdatedAt)
            .ToListAsync(cancellationToken);

    public Task<CustomerAddress?> GetForUserAsync(int id, string userId, CancellationToken cancellationToken = default) =>
        DbSet.FirstOrDefaultAsync(address => address.Id == id && address.UserId == userId, cancellationToken);

    public Task<int> CountForUserAsync(string userId, CancellationToken cancellationToken = default) =>
        DbSet.CountAsync(address => address.UserId == userId, cancellationToken);
}
