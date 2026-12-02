using System.Security.Claims;
using Microsoft.AspNetCore.Mvc;
using PopPop.Models;
using PopPop.Services.Interfaces;

namespace PopPop.Controllers;

/// <summary>Cart for both customers (account cart) and signed-out visitors (cart kept by the pp_cart cookie).</summary>
public class CartController : Controller
{
    private readonly ICartService _cartService;

    public CartController(ICartService cartService)
    {
        _cartService = cartService;
    }

    [HttpGet]
    public async Task<IActionResult> Index(CancellationToken cancellationToken)
    {
        var cart = await _cartService.GetCartAsync(CurrentOwner(), cancellationToken);
        ViewBag.IsGuest = !IsSignedIn;
        return View(cart);
    }

    [HttpPost]
    [ValidateAntiForgeryToken]
    public async Task<IActionResult> Add(int productVariantId, int quantity = 1, CancellationToken cancellationToken = default)
    {
        try
        {
            await _cartService.AddItemAsync(CurrentOwner(issueGuestToken: true), productVariantId, quantity, cancellationToken);
            TempData["CartSuccess"] = "Đã thêm sản phẩm vào giỏ hàng.";
        }
        catch (InvalidOperationException exception)
        {
            TempData["CartError"] = exception.Message;
        }

        return RedirectToAction(nameof(Index));
    }

    [HttpPost]
    [ValidateAntiForgeryToken]
    public async Task<IActionResult> UpdateQuantity(int cartItemId, int quantity, CancellationToken cancellationToken)
    {
        try
        {
            var updated = await _cartService.UpdateQuantityAsync(CurrentOwner(), cartItemId, quantity, cancellationToken);
            if (!updated)
            {
                TempData["CartError"] = "Không tìm thấy sản phẩm trong giỏ hàng.";
            }
        }
        catch (InvalidOperationException exception)
        {
            TempData["CartError"] = exception.Message;
        }

        return RedirectToAction(nameof(Index));
    }

    [HttpPost]
    [ValidateAntiForgeryToken]
    public async Task<IActionResult> Remove(int cartItemId, CancellationToken cancellationToken)
    {
        var removed = await _cartService.RemoveItemAsync(CurrentOwner(), cartItemId, cancellationToken);
        TempData[removed ? "CartSuccess" : "CartError"] = removed
            ? "Đã xóa sản phẩm khỏi giỏ hàng."
            : "Không tìm thấy sản phẩm trong giỏ hàng.";
        return RedirectToAction(nameof(Index));
    }

    private bool IsSignedIn => User.Identity?.IsAuthenticated == true;

    private CartOwner CurrentOwner(bool issueGuestToken = false)
    {
        var userId = User.FindFirstValue(ClaimTypes.NameIdentifier);
        if (IsSignedIn && !string.IsNullOrEmpty(userId))
        {
            return CartOwner.ForUser(userId);
        }

        return CartOwner.ForGuest(issueGuestToken
            ? GuestCartCookie.GetOrIssue(HttpContext)
            : GuestCartCookie.Read(HttpContext));
    }
}
