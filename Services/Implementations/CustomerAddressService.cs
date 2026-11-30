using PopPop.Data.Entities;
using PopPop.Models;
using PopPop.Repositories.Interfaces;
using PopPop.Services.Interfaces;

namespace PopPop.Services.Implementations;

public sealed class CustomerAddressService(ICustomerAddressRepository repository, IUnitOfWork unitOfWork) : ICustomerAddressService
{
    public async Task<IReadOnlyList<AddressViewModel>> GetForUserAsync(string userId, CancellationToken cancellationToken = default) =>
        (await repository.GetForUserAsync(userId, cancellationToken)).Select(ToViewModel).ToList();

    public async Task<AddressInputModel?> GetForEditAsync(int id, string userId, CancellationToken cancellationToken = default)
    {
        var address = await repository.GetForUserAsync(id, userId, cancellationToken);
        return address is null
            ? null
            : new AddressInputModel
            {
                Id = address.Id,
                Label = address.Label,
                RecipientName = address.RecipientName,
                PhoneNumber = address.PhoneNumber,
                AddressLine = address.AddressLine,
                Latitude = Coordinates.Format(address.Latitude),
                Longitude = Coordinates.Format(address.Longitude),
                IsDefault = address.IsDefault
            };
    }

    public async Task SaveAsync(string userId, AddressInputModel input, CancellationToken cancellationToken = default)
    {
        var now = DateTime.UtcNow;
        var all = await repository.GetForUserAsync(userId, cancellationToken);
        CustomerAddress address;
        if (input.Id is { } id)
        {
            address = all.FirstOrDefault(item => item.Id == id) ?? throw new KeyNotFoundException("Không tìm thấy địa chỉ.");
        }
        else
        {
            if (all.Count >= ICustomerAddressService.MaxAddresses)
            {
                throw new InvalidOperationException($"Sổ địa chỉ tối đa {ICustomerAddressService.MaxAddresses} địa chỉ. Hãy xóa bớt địa chỉ cũ.");
            }

            address = new CustomerAddress
            {
                UserId = userId,
                Label = string.Empty,
                RecipientName = string.Empty,
                PhoneNumber = string.Empty,
                AddressLine = string.Empty,
                CreatedAt = now
            };
            await repository.AddAsync(address, cancellationToken);
        }

        address.Label = input.Label.Trim();
        address.RecipientName = input.RecipientName.Trim();
        address.PhoneNumber = PhoneNumberFormatter.Normalize(input.PhoneNumber) ?? input.PhoneNumber.Trim();
        address.AddressLine = input.AddressLine.Trim();
        // Coordinates only make sense as a pair.
        (address.Latitude, address.Longitude) = Coordinates.Parse(input.Latitude, input.Longitude);
        address.UpdatedAt = now;

        // Exactly one default: the first address, or the one the customer ticked.
        var makeDefault = input.IsDefault || all.Count == 0 || (all.Count == 1 && input.Id.HasValue);
        if (makeDefault)
        {
            foreach (var other in all.Where(item => item != address))
            {
                other.IsDefault = false;
            }

            address.IsDefault = true;
        }
        else if (address.IsDefault && !input.IsDefault)
        {
            // Unticking the current default hands it to the most recent other address.
            var next = all.Where(item => item != address).OrderByDescending(item => item.UpdatedAt).FirstOrDefault();
            if (next is not null)
            {
                address.IsDefault = false;
                next.IsDefault = true;
            }
        }

        await unitOfWork.SaveChangesAsync(cancellationToken);
    }

    public async Task DeleteAsync(int id, string userId, CancellationToken cancellationToken = default)
    {
        var all = await repository.GetForUserAsync(userId, cancellationToken);
        var address = all.FirstOrDefault(item => item.Id == id) ?? throw new KeyNotFoundException("Không tìm thấy địa chỉ.");
        repository.Delete(address);
        if (address.IsDefault && all.Where(item => item != address).OrderByDescending(item => item.UpdatedAt).FirstOrDefault() is { } next)
        {
            next.IsDefault = true;
        }

        await unitOfWork.SaveChangesAsync(cancellationToken);
    }

    public async Task SetDefaultAsync(int id, string userId, CancellationToken cancellationToken = default)
    {
        var all = await repository.GetForUserAsync(userId, cancellationToken);
        if (all.All(item => item.Id != id))
        {
            throw new KeyNotFoundException("Không tìm thấy địa chỉ.");
        }

        foreach (var item in all)
        {
            item.IsDefault = item.Id == id;
        }

        await unitOfWork.SaveChangesAsync(cancellationToken);
    }

    public async Task SaveFromCheckoutAsync(string userId, string recipientName, string phoneNumber, string addressLine,
        double? latitude, double? longitude, CancellationToken cancellationToken = default)
    {
        var all = await repository.GetForUserAsync(userId, cancellationToken);
        var phone = PhoneNumberFormatter.Normalize(phoneNumber) ?? phoneNumber.Trim();
        var line = addressLine.Trim();
        var existing = all.FirstOrDefault(item =>
            string.Equals(item.AddressLine, line, StringComparison.OrdinalIgnoreCase) && item.PhoneNumber == phone);
        if (existing is not null)
        {
            // Same place again: just remember the map pin if this time there is one.
            if (latitude.HasValue && longitude.HasValue && !existing.Latitude.HasValue)
            {
                existing.Latitude = Math.Round(latitude.Value, 6);
                existing.Longitude = Math.Round(longitude!.Value, 6);
                existing.UpdatedAt = DateTime.UtcNow;
                await unitOfWork.SaveChangesAsync(cancellationToken);
            }

            return;
        }

        if (all.Count >= ICustomerAddressService.MaxAddresses)
        {
            return;
        }

        await SaveAsync(userId, new AddressInputModel
        {
            Label = all.Count == 0 ? "Nhà riêng" : $"Địa chỉ {all.Count + 1}",
            RecipientName = recipientName,
            PhoneNumber = phone,
            AddressLine = line,
            Latitude = Coordinates.Format(latitude),
            Longitude = Coordinates.Format(longitude)
        }, cancellationToken);
    }

    private static AddressViewModel ToViewModel(CustomerAddress address) => new()
    {
        Id = address.Id,
        Label = address.Label,
        RecipientName = address.RecipientName,
        PhoneNumber = address.PhoneNumber,
        AddressLine = address.AddressLine,
        Latitude = address.Latitude,
        Longitude = address.Longitude,
        IsDefault = address.IsDefault
    };
}
