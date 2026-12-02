using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Mvc;
using PopPop.Data.Entities;
using PopPop.Models;
using PopPop.Services.Interfaces;

namespace PopPop.Controllers;

/// <summary>
/// Customer side of warranty / receipt-defect claims. Works for accounts and for guests: a guest acts on the claims of
/// the guest orders this browser was granted (<see cref="IOrderAccessService"/>), like on the order page itself.
/// </summary>
[AllowAnonymous]
public sealed class ClaimsController : Controller
{
    /// <summary>3 videos × 100 MB + 5 photos × 5 MB + form overhead.</summary>
    private const long UploadRequestLimit = 340L * 1024 * 1024;

    private const string GuestActorName = "Khách vãng lai";

    private readonly IWarrantyClaimService _claimService;
    private readonly IOrderMessageService _messageService;
    private readonly UserManager<User> _userManager;
    private readonly IOrderAccessService _access;

    public ClaimsController(IWarrantyClaimService claimService, IOrderMessageService messageService, UserManager<User> userManager, IOrderAccessService access)
    {
        _claimService = claimService;
        _messageService = messageService;
        _userManager = userManager;
        _access = access;
    }

    [HttpGet]
    public async Task<IActionResult> Index(CancellationToken cancellationToken)
    {
        if (_access.Current() is not { } requester)
        {
            return NoAccess();
        }

        var claims = await _claimService.GetForCustomerAsync(requester, cancellationToken: cancellationToken);
        return View(claims);
    }

    /// <summary>Step 1: the customer's delivered orders with their products; picking a product opens the claim form.</summary>
    [HttpGet]
    public async Task<IActionResult> Start(string? search, CancellationToken cancellationToken)
    {
        if (_access.Current() is not { } requester)
        {
            return NoAccess();
        }

        var model = await _claimService.GetStartAsync(requester, search, cancellationToken);
        return View(model);
    }

    /// <summary>Step 2: defect, description and video evidence for the product picked on step 1.</summary>
    [HttpGet]
    public async Task<IActionResult> Create(int orderId, int? orderItemId, CancellationToken cancellationToken)
    {
        if (_access.For(orderId) is not { } requester)
        {
            return NoAccess();
        }

        try
        {
            var model = await _claimService.GetCreateFormAsync(orderId, orderItemId, requester, cancellationToken);
            return model is null ? NotFound() : View(model);
        }
        catch (InvalidOperationException exception)
        {
            TempData["OrderError"] = exception.Message;
            return RedirectToAction("Details", "Orders", new { id = orderId });
        }
    }

    [HttpPost]
    [ValidateAntiForgeryToken]
    [RequestSizeLimit(UploadRequestLimit)]
    [RequestFormLimits(MultipartBodyLengthLimit = UploadRequestLimit)]
    public async Task<IActionResult> Create(CreateClaimViewModel model, List<IFormFile>? files, CancellationToken cancellationToken)
    {
        if (_access.For(model.OrderId) is not { } requester)
        {
            return NoAccess();
        }

        if (ModelState.IsValid)
        {
            try
            {
                var claimId = await _claimService.CreateAsync(requester, await GetActorNameAsync(), model, files ?? [], cancellationToken);
                TempData["ClaimSuccess"] = requester.UserId is null
                    ? "Đã gửi yêu cầu. Cửa hàng sẽ xem minh chứng và báo kết quả qua email của đơn hàng."
                    : "Đã gửi yêu cầu. Cửa hàng sẽ xem minh chứng và phản hồi sớm nhất.";
                return RedirectToAction(nameof(Details), new { id = claimId });
            }
            catch (KeyNotFoundException)
            {
                return NotFound();
            }
            catch (InvalidOperationException exception)
            {
                ModelState.AddModelError(string.Empty, exception.Message);
            }
        }

        await _claimService.PopulateCreateFormAsync(model, requester, cancellationToken);
        return View(model);
    }

    [HttpGet]
    public async Task<IActionResult> Details(int id, CancellationToken cancellationToken)
    {
        if (_access.Current() is not { } requester)
        {
            return NoAccess();
        }

        var model = await _claimService.GetDetailsForCustomerAsync(id, requester, cancellationToken);
        if (model is null)
        {
            return requester.UserId is null ? NoAccess() : NotFound();
        }

        // The claim conversation is the order's two-way chat (accounts only; a guest is answered by email / phone).
        if (!model.IsGuestClaim && requester.UserId is { } userId)
        {
            var (orderCode, messages) = await _messageService.GetForCustomerAsync(model.OrderId, userId, cancellationToken);
            model.Chat = new OrderChatViewModel
            {
                OrderId = model.OrderId,
                OrderCode = orderCode,
                ViewerIsStaff = false,
                ThreadUrl = Url.Action("Messages", "Orders", new { id = model.OrderId })!,
                SendUrl = Url.Action("SendMessage", "Orders", new { id = model.OrderId })!,
                Messages = messages,
                QuickReplies = OrderChatDefaults.ClaimCustomerQuickReplies,
                Heading = "Trao đổi với cửa hàng",
                Hint = $"Hỏi cửa hàng về yêu cầu {model.Code}; tin nhắn nằm chung với đơn {orderCode}."
            };
        }

        return View(model);
    }

    [HttpPost]
    [ValidateAntiForgeryToken]
    [RequestSizeLimit(UploadRequestLimit)]
    [RequestFormLimits(MultipartBodyLengthLimit = UploadRequestLimit)]
    public Task<IActionResult> AddEvidence(int id, string? note, List<IFormFile>? files, CancellationToken cancellationToken) =>
        RunAsync(id, async requester => await _claimService.AddEvidenceAsync(id, requester, await GetActorNameAsync(), note, files ?? [], cancellationToken),
            "Đã gửi minh chứng bổ sung.");

    [HttpPost]
    [ValidateAntiForgeryToken]
    public Task<IActionResult> Cancel(int id, CancellationToken cancellationToken) =>
        RunAsync(id, async requester => await _claimService.CancelAsync(id, requester, await GetActorNameAsync(), cancellationToken),
            "Đã hủy yêu cầu.");

    [HttpPost]
    [ValidateAntiForgeryToken]
    public Task<IActionResult> ReportShipment(int id, ClaimShipmentInput input, CancellationToken cancellationToken) =>
        RunAsync(id, async requester => await _claimService.ReportShipmentAsync(id, requester, await GetActorNameAsync(), input, cancellationToken),
            "Đã lưu thông tin gửi hàng. Cửa hàng sẽ báo khi nhận được sản phẩm.");

    [HttpPost]
    [ValidateAntiForgeryToken]
    public Task<IActionResult> ConfirmReceived(int id, CancellationToken cancellationToken) =>
        RunAsync(id, async requester => await _claimService.ConfirmReceivedAsync(id, requester, await GetActorNameAsync(), cancellationToken),
            "Cảm ơn bạn! Yêu cầu đã hoàn tất.");

    /// <summary>Runs a customer action and returns to the claim page with its outcome.</summary>
    private async Task<IActionResult> RunAsync(int id, Func<OrderRequester, Task> action, string successMessage)
    {
        if (_access.Current() is not { } requester)
        {
            return NoAccess();
        }

        if (!ModelState.IsValid)
        {
            TempData["ClaimError"] = ModelState.Values.SelectMany(entry => entry.Errors).First().ErrorMessage;
            return RedirectToAction(nameof(Details), new { id });
        }

        try
        {
            await action(requester);
            TempData["ClaimSuccess"] = successMessage;
        }
        catch (KeyNotFoundException)
        {
            return NotFound();
        }
        catch (InvalidOperationException exception)
        {
            TempData["ClaimError"] = exception.Message;
        }

        return RedirectToAction(nameof(Details), new { id });
    }

    /// <summary>Streams an evidence file of the customer's own claim (supports seeking in the video player).</summary>
    [HttpGet]
    public async Task<IActionResult> Media(int id, CancellationToken cancellationToken)
    {
        if (_access.Current() is not { } requester)
        {
            return NotFound();
        }

        var file = await _claimService.GetMediaFileAsync(id, requester, cancellationToken);
        if (file is null)
        {
            return NotFound();
        }

        Response.Headers.XContentTypeOptions = "nosniff";
        return PhysicalFile(file.Value.Path, file.Value.ContentType, enableRangeProcessing: true);
    }

    /// <summary>A guest without access to the order: open it through the order lookup (a link is mailed to the order email).</summary>
    private IActionResult NoAccess()
    {
        TempData["LookupError"] = "Để gửi hoặc xem yêu cầu bảo hành, vui lòng đăng nhập, hoặc tra cứu đơn hàng bằng mã đơn và email để nhận liên kết mở đơn.";
        return RedirectToAction("Lookup", "Orders");
    }

    private async Task<string> GetActorNameAsync()
    {
        if (User.Identity?.IsAuthenticated != true)
        {
            return GuestActorName;
        }

        var user = await _userManager.GetUserAsync(User);
        return user?.FullName ?? user?.UserName ?? "Khách hàng";
    }
}
