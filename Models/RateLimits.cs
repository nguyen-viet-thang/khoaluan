namespace PopPop.Models;

/// <summary>Rate-limiter policy names (configured in Program.cs).</summary>
public static class RateLimits
{
    /// <summary>Actions open to visitors without an account (guest checkout, order lookup): 10 per IP per 10 minutes.</summary>
    public const string Guest = "guest";
}
