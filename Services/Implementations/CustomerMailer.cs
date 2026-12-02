using System.Net;
using Microsoft.AspNetCore.Identity;
using Microsoft.Extensions.Options;
using PopPop.Data.Entities;
using PopPop.Models;
using PopPop.Services.Interfaces;
using StoreOptions = PopPop.Models.StoreOptions;

namespace PopPop.Services.Implementations;

public sealed class CustomerMailer : ICustomerMailer
{
    private readonly UserManager<User> _userManager;
    private readonly EmailQueue _queue;
    private readonly IHttpContextAccessor _httpContextAccessor;
    private readonly StoreOptions _store;
    private readonly ILogger<CustomerMailer> _logger;
    private readonly PopPop.Repositories.Interfaces.IOrderRepository _orderRepository;
    private readonly IGuestOrderLinks _links;
    private readonly TimeSpan _confirmLinkLifetime;

    public CustomerMailer(
        UserManager<User> userManager,
        EmailQueue queue,
        IHttpContextAccessor httpContextAccessor,
        IOptions<StoreOptions> storeOptions,
        ILogger<CustomerMailer> logger,
        PopPop.Repositories.Interfaces.IOrderRepository orderRepository,
        IGuestOrderLinks links,
        IOptions<VnPayOptions> vnPayOptions)
    {
        _orderRepository = orderRepository;
        _links = links;
        // The confirmation is only useful until the unconfirmed order is auto-cancelled.
        _confirmLinkLifetime = vnPayOptions.Value.PaymentTimeout;
        _userManager = userManager;
        _queue = queue;
        _httpContextAccessor = httpContextAccessor;
        _store = storeOptions.Value;
        _logger = logger;
    }

    public async Task QueueUpdateAsync(string customerUserId, string title, string message, string relativeUrl, CancellationToken cancellationToken = default)
    {
        try
        {
            var user = await _userManager.FindByIdAsync(customerUserId);
            if (user is null || !user.EmailConfirmed || string.IsNullOrWhiteSpace(user.Email))
            {
                return;
            }

            var link = AbsoluteUrl(relativeUrl);
            if (!_queue.TryEnqueue(new QueuedEmail(user.Email, user.FullName, $"{_store.Name}: {title}", BuildBody(user.FullName, title, message, link))))
            {
                _logger.LogWarning("Email queue is full; update \"{Title}\" for user {UserId} was not queued.", title, customerUserId);
            }
        }
        catch (Exception exception) when (exception is not OperationCanceledException)
        {
            // The order/claim change is already saved; an email problem must not undo or break it.
            _logger.LogError(exception, "Could not queue email \"{Title}\" for user {UserId}.", title, customerUserId);
        }
    }

    public async Task QueueGuestOrderEmailAsync(
        int orderId,
        string title,
        string message,
        GuestOrderLink link = GuestOrderLink.View,
        CancellationToken cancellationToken = default)
    {
        try
        {
            var order = await _orderRepository.GetByIdAsync(orderId, cancellationToken);
            if (order is null || order.UserId is not null || string.IsNullOrWhiteSpace(order.CustomerEmail))
            {
                return;
            }

            var (relativeUrl, buttonText) = link switch
            {
                GuestOrderLink.Confirm => (_links.ConfirmUrl(orderId, _confirmLinkLifetime), "Xác nhận đơn hàng"),
                GuestOrderLink.Lookup => (_links.ViewUrl(orderId, IGuestOrderLinks.LookupLinkLifetime), "Xem đơn hàng"),
                _ => (_links.ViewUrl(orderId, IGuestOrderLinks.EmailLinkLifetime), "Xem đơn hàng")
            };
            var body = BuildBody(order.RecipientName, title, message, AbsoluteUrl(relativeUrl), guest: true, buttonText);
            if (!_queue.TryEnqueue(new QueuedEmail(order.CustomerEmail, order.RecipientName, $"{_store.Name}: {title}", body)))
            {
                _logger.LogWarning("Email queue is full; update \"{Title}\" for guest order {OrderId} was not queued.", title, orderId);
            }
        }
        catch (Exception exception) when (exception is not OperationCanceledException)
        {
            _logger.LogError(exception, "Could not queue email \"{Title}\" for guest order {OrderId}.", title, orderId);
        }
    }

    /// <summary>Store:PublicUrl when set, else the current request's origin; null in background jobs without either.</summary>
    private string? AbsoluteUrl(string relativeUrl)
    {
        var baseUrl = !string.IsNullOrWhiteSpace(_store.PublicUrl)
            ? _store.PublicUrl.TrimEnd('/')
            : _httpContextAccessor.HttpContext?.Request is { } request ? $"{request.Scheme}://{request.Host}{request.PathBase}" : null;
        return baseUrl is null ? null : baseUrl + relativeUrl;
    }

    private string BuildBody(string? fullName, string title, string message, string? link, bool guest = false, string buttonText = "Xem chi tiết")
    {
        var name = WebUtility.HtmlEncode(string.IsNullOrWhiteSpace(fullName) ? "bạn" : fullName);
        var button = link is null
            ? (guest
                ? "<p>Vào mục <em>Tra cứu đơn hàng</em> trên website (mã đơn + email này) để xem chi tiết.</p>"
                : "<p>Đăng nhập tài khoản trên website để xem chi tiết.</p>")
            : $"""
              <p style="margin:24px 0">
                <a href="{WebUtility.HtmlEncode(link)}" style="background:#ff6c00;color:#fff;text-decoration:none;padding:12px 24px;border-radius:4px;font-weight:bold">{WebUtility.HtmlEncode(buttonText)}</a>
              </p>
              """;
        var hotline = string.IsNullOrWhiteSpace(_store.Hotline) ? string.Empty : $" hoặc gọi {WebUtility.HtmlEncode(_store.Hotline.Trim())}";
        var help = guest
            ? (string.IsNullOrWhiteSpace(_store.Hotline)
                ? "Cần hỗ trợ, hãy liên hệ cửa hàng."
                : $"Cần hỗ trợ, hãy gọi cửa hàng theo số {WebUtility.HtmlEncode(_store.Hotline.Trim())}.")
            : $"Cần hỗ trợ, hãy nhắn cho cửa hàng trong trang đơn hàng{hotline}.";
        return $"""
            <div style="font-family:Arial,Helvetica,sans-serif;font-size:15px;color:#222;max-width:560px">
              <h2 style="color:#ff6c00;margin-bottom:8px">{WebUtility.HtmlEncode(_store.Name)}</h2>
              <p>Xin chào {name},</p>
              <p><strong>{WebUtility.HtmlEncode(title)}</strong></p>
              {(string.IsNullOrWhiteSpace(message) ? string.Empty : $"<p>{WebUtility.HtmlEncode(message)}</p>")}
              {button}
              <p style="color:#666;font-size:13px">Email gửi tự động, vui lòng không trả lời. {help}</p>
            </div>
            """;
    }
}
