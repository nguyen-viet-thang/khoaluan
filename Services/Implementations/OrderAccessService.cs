using System.Globalization;
using System.Security.Claims;
using Microsoft.AspNetCore.DataProtection;
using PopPop.Models;
using PopPop.Services.Interfaces;

namespace PopPop.Services.Implementations;

public sealed class OrderAccessService : IOrderAccessService
{
    private const string CookieName = "pp_orders";
    private const int MaxGrantedOrders = 20;

    private readonly IHttpContextAccessor _httpContextAccessor;
    private readonly ITimeLimitedDataProtector _protector;
    private List<int>? _granted;

    public OrderAccessService(IHttpContextAccessor httpContextAccessor, IDataProtectionProvider provider)
    {
        _httpContextAccessor = httpContextAccessor;
        _protector = provider.CreateProtector("PopPop.GuestOrder.Grants").ToTimeLimitedDataProtector();
    }

    private HttpContext Http => _httpContextAccessor.HttpContext
        ?? throw new InvalidOperationException("Order access needs an HTTP request.");

    public OrderRequester? For(int orderId)
    {
        var current = Current();
        return current is not null && (current.UserId is not null || current.GuestOrderIds.Contains(orderId)) ? current : null;
    }

    public OrderRequester? Current()
    {
        var user = Http.User;
        var userId = user.Identity?.IsAuthenticated == true ? user.FindFirstValue(ClaimTypes.NameIdentifier) : null;
        var granted = Granted();
        return string.IsNullOrEmpty(userId) && granted.Count == 0
            ? null
            : new OrderRequester(string.IsNullOrEmpty(userId) ? null : userId, granted.ToArray());
    }

    public void GrantGuest(int orderId)
    {
        var granted = Granted();
        granted.Remove(orderId);
        granted.Insert(0, orderId);
        if (granted.Count > MaxGrantedOrders)
        {
            granted.RemoveRange(MaxGrantedOrders, granted.Count - MaxGrantedOrders);
        }

        var payload = string.Join(',', granted.Select(id => id.ToString(CultureInfo.InvariantCulture)));
        Http.Response.Cookies.Append(CookieName, _protector.Protect(payload, IOrderAccessService.GuestGrantLifetime), new CookieOptions
        {
            HttpOnly = true,
            IsEssential = true,
            SameSite = SameSiteMode.Lax,
            Secure = Http.Request.IsHttps,
            Path = "/",
            Expires = DateTimeOffset.UtcNow.Add(IOrderAccessService.GuestGrantLifetime)
        });
    }

    private List<int> Granted()
    {
        if (_granted is not null)
        {
            return _granted;
        }

        _granted = [];
        var cookie = Http.Request.Cookies[CookieName];
        if (string.IsNullOrEmpty(cookie))
        {
            return _granted;
        }

        try
        {
            foreach (var part in _protector.Unprotect(cookie).Split(',', StringSplitOptions.RemoveEmptyEntries))
            {
                if (int.TryParse(part, NumberStyles.None, CultureInfo.InvariantCulture, out var id))
                {
                    _granted.Add(id);
                }
            }
        }
        catch (System.Security.Cryptography.CryptographicException)
        {
            // Expired or tampered: no grants.
        }

        return _granted;
    }
}
