using System.Security.Claims;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;
using System.Text.Json;
using PopPop.Data.Entities;
using PopPop.Data.Entities.Enums;
using PopPop.Models;
using PopPop.Services.Interfaces;

namespace PopPop.Controllers;

/// <summary>
/// Customer orders. Checkout, the order page and its actions (pay, switch to COD, cancel) also work without an
/// account: a guest reaches their order from the browser that placed it or from a link mailed to the order email
/// (<see cref="IOrderAccessService"/>). Order history and the support chat need an account.
/// </summary>
[Authorize]
public class OrdersController : Controller
{
    private readonly ICartService _cartService;
    private readonly IOrderService _orderService;
    private readonly UserManager<User> _userManager;
    private readonly IWarrantyClaimService _claimService;
    private readonly IVnPayPaymentService _vnPayPaymentService;
    private readonly IOrderMessageService _messageService;
    private readonly ICustomerAddressService _addressService;
    private readonly IOrderAccessService _access;
    private readonly IGuestOrderLinks _links;

    public OrdersController(
        ICartService cartService,
        IOrderService orderService,
        UserManager<User> userManager,
        IWarrantyClaimService claimService,
        IVnPayPaymentService vnPayPaymentService,
        IOrderMessageService messageService,
        ICustomerAddressService addressService,
        IOrderAccessService access,
        IGuestOrderLinks links)
    {
        _addressService = addressService;
        _messageService = messageService;
        _cartService = cartService;
        _orderService = orderService;
        _userManager = userManager;
        _claimService = claimService;
        _vnPayPaymentService = vnPayPaymentService;
        _access = access;
        _links = links;
    }

    [HttpGet]
    public async Task<IActionResult> Index(CancellationToken cancellationToken)
    {
        var orders = await _orderService.GetOrdersForUserAsync(GetUserId(), cancellationToken);
        var unread = await _messageService.CountUnreadAsync(orders.Orders.Select(order => order.Id).ToList(), fromStaff: true, cancellationToken);
        foreach (var order in orders.Orders)
        {
            order.UnreadMessages = unread.GetValueOrDefault(order.Id);
        }

        return View(orders);
    }

    [AllowAnonymous]
    [HttpGet]
    public async Task<IActionResult> Checkout(CancellationToken cancellationToken)
    {
        var model = new CheckoutViewModel();
        await LoadCartSummaryAsync(model, cancellationToken);
        if (model.Items.Count == 0 || !model.Items.All(item => item.StockQuantity >= item.Quantity))
        {
            TempData["CartError"] = model.Items.Count == 0
                ? "Giỏ hàng đang trống."
                : "Tồn kho đã thay đổi. Vui lòng kiểm tra lại giỏ hàng trước khi đặt hàng.";
            return RedirectToAction("Index", "Cart");
        }

        if (model.IsGuest)
        {
            model.SaveAddress = false;
            return View(model);
        }

        // Save the customer retyping: default saved address, else the last delivery details, else the profile.
        if (model.SavedAddresses.FirstOrDefault(address => address.IsDefault) is { } preferred)
        {
            model.RecipientName = preferred.RecipientName;
            model.RecipientPhone = preferred.PhoneNumber;
            model.ShippingAddress = preferred.AddressLine;
            model.Latitude = Coordinates.Format(preferred.Latitude);
            model.Longitude = Coordinates.Format(preferred.Longitude);
            model.SaveAddress = false;
        }
        else if (!await _orderService.PrefillCheckoutFromLastOrderAsync(GetUserId(), model, cancellationToken))
        {
            var user = await _userManager.GetUserAsync(User);
            model.RecipientName = user?.FullName ?? string.Empty;
            model.RecipientPhone = user?.PhoneNumber ?? string.Empty;
        }

        return View(model);
    }

    [AllowAnonymous]
    [HttpPost]
    [ValidateAntiForgeryToken]
    [EnableRateLimiting(RateLimits.Guest)]
    public async Task<IActionResult> Checkout(CheckoutViewModel model, CancellationToken cancellationToken)
    {
        model.IsGuest = !IsSignedIn;
        if (model.IsGuest)
        {
            model.SaveAddress = false;
            if (string.IsNullOrWhiteSpace(model.CustomerEmail))
            {
                ModelState.AddModelError(nameof(model.CustomerEmail), "Vui lòng nhập email để nhận xác nhận và theo dõi đơn hàng.");
            }
        }

        if (model.PaymentMethod == PaymentMethod.VnPay && !_vnPayPaymentService.IsConfigured)
        {
            ModelState.AddModelError(nameof(model.PaymentMethod), "Cổng VNPAY tạm thời không khả dụng, vui lòng chọn thanh toán khi nhận hàng.");
        }

        if (ModelState.IsValid)
        {
            try
            {
                var order = await _orderService.PlaceOrderAsync(
                    CurrentCartOwner(), model.IsGuest ? model.CustomerEmail : null, model, model.PaymentMethod, cancellationToken);
                if (model.IsGuest)
                {
                    // This browser placed the order: it may open it right away (the email link works anywhere).
                    _access.GrantGuest(order.OrderId);
                }
                else if (model.SaveAddress)
                {
                    var (latitude, longitude) = Coordinates.Parse(model.Latitude, model.Longitude);
                    await _addressService.SaveFromCheckoutAsync(GetUserId(), model.RecipientName, model.RecipientPhone,
                        model.ShippingAddress, latitude, longitude, cancellationToken);
                }

                if (model.PaymentMethod == PaymentMethod.VnPay)
                {
                    return RedirectToAction(nameof(Pay), new { id = order.OrderId });
                }

                TempData["OrderSuccess"] = model.IsGuest
                    ? $"Đã nhận đơn hàng! Vui lòng mở email {model.CustomerEmail!.Trim()} và bấm \"Xác nhận đơn hàng\" "
                        + $"trong {(int)_vnPayPaymentService.PaymentTimeout.TotalMinutes} phút, cửa hàng sẽ xử lý đơn ngay sau đó."
                    : "Đặt hàng thành công! Cửa hàng sẽ liên hệ xác nhận đơn trong thời gian sớm nhất.";
                return RedirectToAction(nameof(Details), new { id = order.OrderId });
            }
            catch (InvalidOperationException exception)
            {
                ModelState.AddModelError(string.Empty, exception.Message);
            }
        }

        await LoadCartSummaryAsync(model, cancellationToken);
        return View(model);
    }

    [AllowAnonymous]
    [HttpGet]
    public async Task<IActionResult> Pay(int id, CancellationToken cancellationToken)
    {
        var order = await GetCustomerOrderAsync(id, cancellationToken);
        if (order is null)
        {
            return NoAccess();
        }

        if (order.PaymentStatus == PaymentStatus.Paid)
        {
            TempData["OrderSuccess"] = "Đơn hàng đã được thanh toán.";
            return RedirectToAction(nameof(Details), new { id });
        }

        if (order.PaymentDeadline is not { } deadline || deadline <= DateTime.UtcNow)
        {
            TempData["OrderError"] = order.Status == OrderStatus.Cancelled
                ? "Đơn hàng đã bị hủy nên không thể thanh toán."
                : "Đơn hàng không còn chờ thanh toán VNPAY.";
            return RedirectToAction(nameof(Details), new { id });
        }

        if (!_vnPayPaymentService.IsConfigured)
        {
            TempData["OrderError"] = "Cổng VNPAY tạm thời không khả dụng. Bạn có thể chuyển sang thanh toán khi nhận hàng.";
            return RedirectToAction(nameof(Details), new { id });
        }

        var returnUrl = Url.Action(nameof(VnPayReturn), "Orders", values: null, protocol: Request.Scheme)
            ?? throw new InvalidOperationException("Không thể tạo địa chỉ nhận kết quả VNPAY.");
        var paymentUrl = _vnPayPaymentService.CreatePaymentUrl(
            id, order.OrderCode, order.TotalAmount, GetClientIpAddress(), returnUrl, deadline);
        return Redirect(paymentUrl);
    }

    /// <summary>
    /// The customer's browser comes back from VNPAY. The signed result is applied right away (the same idempotent
    /// handler as the IPN), so the order shows "paid" immediately even when VNPAY cannot reach the IPN URL (e.g. localhost).
    /// </summary>
    [AllowAnonymous]
    [HttpGet]
    public async Task<IActionResult> VnPayReturn(CancellationToken cancellationToken)
    {
        var callback = _vnPayPaymentService.ParseCallback(Request.Query);
        if (!callback.IsValid)
        {
            TempData["OrderError"] = "Không thể xác thực kết quả trả về từ VNPAY. Nếu tài khoản đã bị trừ tiền, vui lòng liên hệ cửa hàng.";
            return IsSignedIn ? RedirectToAction(nameof(Index)) : RedirectToAction(nameof(Lookup));
        }

        var resultCode = await _orderService.ProcessVnPayNotificationAsync(
            callback.OrderId, callback.Amount, callback.Succeeded, callback.TransactionNo, cancellationToken);

        // The return URL is anonymous (the sign-in / guest cookie may be missing after the gateway round trip).
        var paidOrder = callback.Succeeded && resultCode is "00" or "02"
            ? await GetCustomerOrderAsync(callback.OrderId, cancellationToken)
            : null;
        if (paidOrder?.PaymentStatus is PaymentStatus.RefundPending or PaymentStatus.Refunded)
        {
            TempData["OrderError"] = "Đơn hàng đã bị hủy trước khi thanh toán hoàn tất. Cửa hàng đã ghi nhận khoản thanh toán "
                + "và sẽ hoàn lại toàn bộ số tiền cho bạn.";
        }
        else if (callback.Succeeded && resultCode is "00" or "02")
        {
            TempData["OrderSuccess"] = "Thanh toán VNPAY thành công! Cửa hàng sẽ xác nhận và chuẩn bị đơn hàng cho bạn.";
        }
        else if (resultCode == "04")
        {
            TempData["OrderError"] = "Số tiền thanh toán không khớp với đơn hàng. Vui lòng liên hệ cửa hàng để được hỗ trợ.";
        }
        else
        {
            TempData["OrderError"] = $"Thanh toán chưa hoàn tất: {_vnPayPaymentService.DescribeResponseCode(callback.ResponseCode)} "
                + "Bạn có thể thanh toán lại hoặc chuyển sang thanh toán khi nhận hàng.";
        }

        return RedirectToAction(nameof(Details), new { id = callback.OrderId });
    }

    [AllowAnonymous]
    [HttpGet]
    public async Task<IActionResult> VnPayIpn(CancellationToken cancellationToken)
    {
        if (Request.Query.Count == 0)
        {
            return VnPayIpnResponse("99");
        }

        var callback = _vnPayPaymentService.ParseCallback(Request.Query);
        if (!callback.IsValid)
        {
            return VnPayIpnResponse(callback.ResponseCode);
        }

        var resultCode = await _orderService.ProcessVnPayNotificationAsync(
            callback.OrderId, callback.Amount, callback.Succeeded, callback.TransactionNo, cancellationToken);
        return VnPayIpnResponse(resultCode);
    }

    [AllowAnonymous]
    [HttpPost]
    [ValidateAntiForgeryToken]
    public async Task<IActionResult> SwitchToCod(int id, CancellationToken cancellationToken)
    {
        if (_access.For(id) is not { } requester)
        {
            return NoAccess();
        }

        try
        {
            await _orderService.SwitchToCashOnDeliveryAsync(id, requester, cancellationToken);
            TempData["OrderSuccess"] = requester.UserId is null
                ? "Đã chuyển sang thanh toán khi nhận hàng (COD). Vui lòng mở email và bấm \"Xác nhận đơn hàng\" để cửa hàng xử lý đơn."
                : "Đã chuyển sang thanh toán khi nhận hàng (COD). Cửa hàng sẽ liên hệ xác nhận đơn sớm nhất.";
        }
        catch (KeyNotFoundException)
        {
            return NoAccess();
        }
        catch (InvalidOperationException exception)
        {
            TempData["OrderError"] = exception.Message;
        }

        return RedirectToAction(nameof(Details), new { id });
    }

    [AllowAnonymous]
    [HttpGet]
    public async Task<IActionResult> Details(int id, CancellationToken cancellationToken)
    {
        var order = await GetCustomerOrderAsync(id, cancellationToken);
        if (order is null)
        {
            return NoAccess();
        }

        // Guests can file warranty claims too; the support chat belongs to an account.
        order.Claims = await _claimService.GetForCustomerAsync(_access.For(id)!, id, cancellationToken);
        if (!order.IsGuestOrder)
        {
            order.Chat = await BuildChatAsync(id, cancellationToken);
        }

        return View(order);
    }

    [AllowAnonymous]
    [HttpPost]
    [ValidateAntiForgeryToken]
    public async Task<IActionResult> Cancel(int id, string? reason, CancellationToken cancellationToken)
    {
        if (_access.For(id) is not { } requester)
        {
            return NoAccess();
        }

        try
        {
            var refundPending = await _orderService.CancelByCustomerAsync(id, requester, reason, cancellationToken);
            TempData["OrderSuccess"] = refundPending
                ? "Đã hủy đơn hàng. Vì bạn đã thanh toán qua VNPAY, cửa hàng sẽ hoàn lại toàn bộ số tiền và thông báo cho bạn khi hoàn xong."
                : "Đã hủy đơn hàng.";
        }
        catch (KeyNotFoundException)
        {
            return NoAccess();
        }
        catch (InvalidOperationException exception)
        {
            TempData["OrderError"] = exception.Message;
        }

        return RedirectToAction(nameof(Details), new { id });
    }

    /// <summary>Signed link from an order email or the order lookup: lets this browser open the guest order.</summary>
    [AllowAnonymous]
    [HttpGet]
    public IActionResult Access(int id, string? t)
    {
        if (!_links.TryReadView(t, out var orderId) || orderId != id)
        {
            TempData["LookupError"] = "Liên kết xem đơn hàng không hợp lệ hoặc đã hết hạn. Vui lòng tra cứu lại để nhận liên kết mới.";
            return RedirectToAction(nameof(Lookup));
        }

        _access.GrantGuest(id);
        return RedirectToAction(nameof(Details), new { id });
    }

    /// <summary>Page opened from the "confirm your order" email of a guest cash-on-delivery order.</summary>
    [AllowAnonymous]
    [HttpGet]
    public async Task<IActionResult> Confirm(int id, string? t, CancellationToken cancellationToken)
    {
        if (!_links.TryReadConfirm(t, out var orderId) || orderId != id)
        {
            TempData["LookupError"] = "Liên kết xác nhận không hợp lệ hoặc đã hết hạn. Nếu đơn chưa bị hủy, hãy tra cứu đơn để nhận lại email xác nhận.";
            return RedirectToAction(nameof(Lookup));
        }

        _access.GrantGuest(id);
        var order = await GetCustomerOrderAsync(id, cancellationToken);
        if (order is null)
        {
            return NotFound();
        }

        if (!order.AwaitingEmailConfirmation)
        {
            if (order.Status == OrderStatus.Cancelled)
            {
                TempData["OrderError"] = "Đơn hàng đã bị hủy nên không cần xác nhận nữa.";
            }
            else
            {
                TempData["OrderSuccess"] = "Đơn hàng đã được xác nhận trước đó.";
            }

            return RedirectToAction(nameof(Details), new { id });
        }

        ViewBag.ConfirmToken = t;
        return View(order);
    }

    /// <summary>
    /// The guest presses "Xác nhận đơn hàng" (a POST, so mail scanners that open links do not confirm orders).
    /// </summary>
    [AllowAnonymous]
    [HttpPost]
    [ValidateAntiForgeryToken]
    [ActionName(nameof(Confirm))]
    public async Task<IActionResult> ConfirmPost(int id, string? t, CancellationToken cancellationToken)
    {
        if (!_links.TryReadConfirm(t, out var orderId) || orderId != id)
        {
            TempData["LookupError"] = "Liên kết xác nhận không hợp lệ hoặc đã hết hạn.";
            return RedirectToAction(nameof(Lookup));
        }

        _access.GrantGuest(id);
        var result = await _orderService.ConfirmGuestOrderAsync(id, cancellationToken);
        switch (result)
        {
            case GuestConfirmResult.Confirmed:
                TempData["OrderSuccess"] = "Cảm ơn bạn! Đơn hàng đã được xác nhận, cửa hàng sẽ chuẩn bị và giao hàng sớm nhất.";
                break;
            case GuestConfirmResult.AlreadyConfirmed:
                TempData["OrderSuccess"] = "Đơn hàng đã được xác nhận trước đó.";
                break;
            case GuestConfirmResult.Cancelled:
                TempData["OrderError"] = "Đơn hàng đã bị hủy (quá hạn xác nhận hoặc bạn đã hủy). Bạn có thể đặt lại đơn mới.";
                break;
            default:
                return NotFound();
        }

        return RedirectToAction(nameof(Details), new { id });
    }

    /// <summary>Order lookup for guests: order code + email, answered by email only (never reveals whether it exists).</summary>
    [AllowAnonymous]
    [HttpGet("/tra-cuu-don")]
    public IActionResult Lookup() => View(new OrderLookupViewModel());

    [AllowAnonymous]
    [HttpPost("/tra-cuu-don")]
    [ValidateAntiForgeryToken]
    [EnableRateLimiting(RateLimits.Guest)]
    public async Task<IActionResult> Lookup(OrderLookupViewModel model, CancellationToken cancellationToken)
    {
        if (!ModelState.IsValid)
        {
            return View(model);
        }

        if (await _orderService.FindGuestOrderIdAsync(model.OrderCode, model.Email, cancellationToken) is { } orderId)
        {
            await _orderService.SendGuestOrderLinkAsync(orderId, cancellationToken);
        }

        model.Sent = true;
        return View(model);
    }

    /// <summary>Support thread only (live refresh after "OrderMessageReceived").</summary>
    [HttpGet]
    public async Task<IActionResult> Messages(int id, CancellationToken cancellationToken)
    {
        try
        {
            return PartialView("_OrderChatThread", await BuildChatAsync(id, cancellationToken));
        }
        catch (KeyNotFoundException)
        {
            return NotFound();
        }
    }

    [HttpPost]
    [ValidateAntiForgeryToken]
    public async Task<IActionResult> SendMessage(int id, string? body, CancellationToken cancellationToken)
    {
        var isFetch = Request.Headers["X-Requested-With"] == "fetch";
        try
        {
            await _messageService.SendFromCustomerAsync(id, GetUserId(), body, cancellationToken);
            if (isFetch)
            {
                return PartialView("_OrderChatThread", await BuildChatAsync(id, cancellationToken));
            }
        }
        catch (KeyNotFoundException)
        {
            return NotFound();
        }
        catch (InvalidOperationException exception)
        {
            if (isFetch)
            {
                return BadRequest(exception.Message);
            }

            TempData["OrderError"] = exception.Message;
        }

        return Redirect(Url.Action(nameof(Details), new { id }) + "#order-chat");
    }

    private async Task<OrderChatViewModel> BuildChatAsync(int id, CancellationToken cancellationToken)
    {
        var (orderCode, messages) = await _messageService.GetForCustomerAsync(id, GetUserId(), cancellationToken);
        return new OrderChatViewModel
        {
            OrderId = id,
            OrderCode = orderCode,
            ViewerIsStaff = false,
            ThreadUrl = Url.Action(nameof(Messages), new { id })!,
            SendUrl = Url.Action(nameof(SendMessage), new { id })!,
            Messages = messages,
            QuickReplies = OrderChatDefaults.CustomerQuickReplies
        };
    }

    private async Task<OrderDetailsViewModel?> GetCustomerOrderAsync(int id, CancellationToken cancellationToken) =>
        _access.For(id) is { } requester
            ? await _orderService.GetDetailsForCustomerAsync(id, requester, cancellationToken)
            : null;

    /// <summary>Signed-in: the order is not theirs (404). Guest: send them to the lookup to get a link by email.</summary>
    private IActionResult NoAccess()
    {
        if (IsSignedIn)
        {
            return NotFound();
        }

        TempData["LookupError"] = "Vui lòng tra cứu đơn hàng bằng mã đơn và email để nhận liên kết xem đơn.";
        return RedirectToAction(nameof(Lookup));
    }

    private async Task LoadCartSummaryAsync(CheckoutViewModel model, CancellationToken cancellationToken)
    {
        model.IsGuest = !IsSignedIn;
        var cart = await _cartService.GetCartAsync(CurrentCartOwner(), cancellationToken);
        model.Items = cart.Items;
        model.ShippingFee = _orderService.CalculateShippingFee(model.Subtotal);
        model.FreeShippingThreshold = _orderService.ShippingPolicy.FreeShippingThreshold;
        model.VnPayAvailable = _vnPayPaymentService.IsConfigured;
        model.SavedAddresses = model.IsGuest ? [] : await _addressService.GetForUserAsync(GetUserId(), cancellationToken);
        model.VnPayTimeoutMinutes = (int)_vnPayPaymentService.PaymentTimeout.TotalMinutes;
    }

    private bool IsSignedIn => User.Identity?.IsAuthenticated == true
        && !string.IsNullOrEmpty(User.FindFirstValue(ClaimTypes.NameIdentifier));

    private CartOwner CurrentCartOwner() => IsSignedIn
        ? CartOwner.ForUser(GetUserId())
        : CartOwner.ForGuest(GuestCartCookie.Read(HttpContext));

    /// <summary>IPv4 address for vnp_IpAddr (VNPAY rejects "::1" and IPv6-mapped forms).</summary>
    private string GetClientIpAddress()
    {
        var address = HttpContext.Connection.RemoteIpAddress;
        if (address is null || System.Net.IPAddress.IsLoopback(address))
        {
            return "127.0.0.1";
        }

        return address.IsIPv4MappedToIPv6 || address.AddressFamily == System.Net.Sockets.AddressFamily.InterNetwork
            ? address.MapToIPv4().ToString()
            : address.ToString();
    }

    private string GetUserId()
    {
        return User.FindFirstValue(ClaimTypes.NameIdentifier)
            ?? throw new InvalidOperationException("Không xác định được tài khoản hiện tại.");
    }

    private ContentResult VnPayIpnResponse(string responseCode)
    {
        var message = responseCode switch
        {
            "00" => "Confirm Success",
            "01" => "Order not found",
            "02" => "Order already confirmed",
            "04" => "Invalid amount",
            "97" => "Invalid signature",
            _ => "Invalid request"
        };
        var json = JsonSerializer.Serialize(new { RspCode = responseCode, Message = message });
        return Content(json, "application/json");
    }
}
