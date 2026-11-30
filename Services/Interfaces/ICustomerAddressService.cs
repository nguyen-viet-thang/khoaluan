using PopPop.Models;

namespace PopPop.Services.Interfaces;

/// <summary>
/// The customer's address book (max <see cref="MaxAddresses"/> entries, exactly one default when any exist).
/// Rule violations throw <see cref="InvalidOperationException"/>; another user's address throws <see cref="KeyNotFoundException"/>.
/// </summary>
public interface ICustomerAddressService
{
    const int MaxAddresses = 10;

    Task<IReadOnlyList<AddressViewModel>> GetForUserAsync(string userId, CancellationToken cancellationToken = default);

    Task<AddressInputModel?> GetForEditAsync(int id, string userId, CancellationToken cancellationToken = default);

    /// <summary>Creates (Id null) or updates an address. The first address is always the default.</summary>
    Task SaveAsync(string userId, AddressInputModel input, CancellationToken cancellationToken = default);

    /// <summary>Deletes an address; if it was the default, the most recent remaining one becomes default.</summary>
    Task DeleteAsync(int id, string userId, CancellationToken cancellationToken = default);

    Task SetDefaultAsync(int id, string userId, CancellationToken cancellationToken = default);

    /// <summary>Adds the checkout's delivery details to the book unless the same address is already saved (no-op when full).</summary>
    Task SaveFromCheckoutAsync(string userId, string recipientName, string phoneNumber, string addressLine,
        double? latitude, double? longitude, CancellationToken cancellationToken = default);
}
