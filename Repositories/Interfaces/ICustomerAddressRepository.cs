using PopPop.Data.Entities;

namespace PopPop.Repositories.Interfaces;

public interface ICustomerAddressRepository : IRepository<CustomerAddress, int>
{
    /// <summary>The user's addresses, default first, then most recently used/edited.</summary>
    Task<IReadOnlyList<CustomerAddress>> GetForUserAsync(string userId, CancellationToken cancellationToken = default);

    /// <summary>Tracked address, only if it belongs to the user.</summary>
    Task<CustomerAddress?> GetForUserAsync(int id, string userId, CancellationToken cancellationToken = default);

    Task<int> CountForUserAsync(string userId, CancellationToken cancellationToken = default);
}
