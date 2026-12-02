using System.Globalization;
using Microsoft.AspNetCore.DataProtection;
using PopPop.Services.Interfaces;

namespace PopPop.Services.Implementations;

public sealed class GuestOrderLinks : IGuestOrderLinks
{
    private readonly ITimeLimitedDataProtector _view;
    private readonly ITimeLimitedDataProtector _confirm;

    public GuestOrderLinks(IDataProtectionProvider provider)
    {
        _view = provider.CreateProtector("PopPop.GuestOrder.View").ToTimeLimitedDataProtector();
        _confirm = provider.CreateProtector("PopPop.GuestOrder.Confirm").ToTimeLimitedDataProtector();
    }

    public string ViewUrl(int orderId, TimeSpan lifetime) =>
        $"/Orders/Access/{orderId}?t={Uri.EscapeDataString(Protect(_view, orderId, lifetime))}";

    public string ConfirmUrl(int orderId, TimeSpan lifetime) =>
        $"/Orders/Confirm/{orderId}?t={Uri.EscapeDataString(Protect(_confirm, orderId, lifetime))}";

    public bool TryReadView(string? token, out int orderId) => TryUnprotect(_view, token, out orderId);

    public bool TryReadConfirm(string? token, out int orderId) => TryUnprotect(_confirm, token, out orderId);

    private static string Protect(ITimeLimitedDataProtector protector, int orderId, TimeSpan lifetime) =>
        protector.Protect(orderId.ToString(CultureInfo.InvariantCulture), lifetime);

    private static bool TryUnprotect(ITimeLimitedDataProtector protector, string? token, out int orderId)
    {
        orderId = 0;
        if (string.IsNullOrWhiteSpace(token))
        {
            return false;
        }

        try
        {
            return int.TryParse(protector.Unprotect(token), NumberStyles.None, CultureInfo.InvariantCulture, out orderId);
        }
        catch (System.Security.Cryptography.CryptographicException)
        {
            return false; // tampered, expired or signed with another key ring
        }
    }
}
