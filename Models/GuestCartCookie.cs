using System.Security.Cryptography;
using Microsoft.AspNetCore.WebUtilities;

namespace PopPop.Models;

/// <summary>The <c>pp_cart</c> cookie that identifies a signed-out visitor's cart.</summary>
public static class GuestCartCookie
{
    public const string Name = "pp_cart";

    public static string? Read(HttpContext context)
    {
        var value = context.Request.Cookies[Name];
        return string.IsNullOrWhiteSpace(value) || value.Length > 64 ? null : value;
    }

    /// <summary>Returns the visitor's token, issuing a new random one (and the cookie) when there is none.</summary>
    public static string GetOrIssue(HttpContext context)
    {
        var token = Read(context);
        if (token is not null)
        {
            Refresh(context, token);
            return token;
        }

        token = WebEncoders.Base64UrlEncode(RandomNumberGenerator.GetBytes(32));
        Refresh(context, token);
        return token;
    }

    public static void Delete(HttpContext context)
    {
        context.Response.Cookies.Delete(Name, new CookieOptions { Path = "/" });
    }

    private static void Refresh(HttpContext context, string token)
    {
        context.Response.Cookies.Append(Name, token, new CookieOptions
        {
            HttpOnly = true,
            IsEssential = true,
            SameSite = SameSiteMode.Lax,
            Secure = context.Request.IsHttps,
            Path = "/",
            Expires = DateTimeOffset.UtcNow.Add(PopPop.Services.Interfaces.ICartService.GuestCartLifetime)
        });
    }
}
