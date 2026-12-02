using System.Security.Claims;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using PopPop.Data.Entities;
using PopPop.Models;
using PopPop.Services.Interfaces;

namespace PopPop.Areas.Identity.Pages.Account.Manage;

/// <summary>Address book: saved delivery addresses (with an optional map pin) reused at checkout.</summary>
public class AddressesModel(ICustomerAddressService addressService, UserManager<User> userManager) : PageModel
{
    public IReadOnlyList<AddressViewModel> Addresses { get; private set; } = [];

    [BindProperty]
    public AddressInputModel Input { get; set; } = new();

    /// <summary>True while the add/edit form is open.</summary>
    public bool Editing { get; private set; }

    public bool CanAdd => Addresses.Count < ICustomerAddressService.MaxAddresses;

    [TempData]
    public string? StatusMessage { get; set; }

    private string UserId => User.FindFirstValue(ClaimTypes.NameIdentifier) ?? string.Empty;

    public async Task<IActionResult> OnGetAsync(int? edit, bool add, CancellationToken cancellationToken)
    {
        Addresses = await addressService.GetForUserAsync(UserId, cancellationToken);
        if (edit is { } id)
        {
            var existing = await addressService.GetForEditAsync(id, UserId, cancellationToken);
            if (existing is null)
            {
                return NotFound();
            }

            Input = existing;
            Editing = true;
        }
        else if (add || Addresses.Count == 0)
        {
            // New entry: start from the account's name and phone.
            var user = await userManager.GetUserAsync(User);
            Input = new AddressInputModel
            {
                RecipientName = user?.FullName ?? string.Empty,
                PhoneNumber = user?.PhoneNumber ?? string.Empty,
                IsDefault = Addresses.Count == 0
            };
            Editing = true;
        }

        return Page();
    }

    public async Task<IActionResult> OnPostSaveAsync(CancellationToken cancellationToken)
    {
        if (!ModelState.IsValid)
        {
            Addresses = await addressService.GetForUserAsync(UserId, cancellationToken);
            Editing = true;
            return Page();
        }

        try
        {
            await addressService.SaveAsync(UserId, Input, cancellationToken);
            StatusMessage = Input.Id.HasValue ? "Đã cập nhật địa chỉ." : "Đã thêm địa chỉ mới.";
            return RedirectToPage();
        }
        catch (KeyNotFoundException)
        {
            return NotFound();
        }
        catch (InvalidOperationException exception)
        {
            ModelState.AddModelError(string.Empty, exception.Message);
            Addresses = await addressService.GetForUserAsync(UserId, cancellationToken);
            Editing = true;
            return Page();
        }
    }

    public async Task<IActionResult> OnPostDeleteAsync(int id, CancellationToken cancellationToken)
    {
        try
        {
            await addressService.DeleteAsync(id, UserId, cancellationToken);
            StatusMessage = "Đã xóa địa chỉ.";
        }
        catch (KeyNotFoundException)
        {
            return NotFound();
        }

        return RedirectToPage();
    }

    public async Task<IActionResult> OnPostDefaultAsync(int id, CancellationToken cancellationToken)
    {
        try
        {
            await addressService.SetDefaultAsync(id, UserId, cancellationToken);
            StatusMessage = "Đã đặt làm địa chỉ mặc định.";
        }
        catch (KeyNotFoundException)
        {
            return NotFound();
        }

        return RedirectToPage();
    }
}
