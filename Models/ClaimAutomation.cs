using PopPop.Data.Entities.Enums;

namespace PopPop.Models;

/// <summary>Deadlines for claims that wait on the customer (used by ClaimAutomationService and shown on claim pages).</summary>
public static class ClaimAutomation
{
    /// <summary>A shipped replacement the customer never confirmed is completed after this long.</summary>
    public static readonly TimeSpan AutoCompleteAfter = TimeSpan.FromDays(7);

    /// <summary>One reminder: more evidence after 3 days, sending the item in after 7 days.</summary>
    public static TimeSpan RemindAfter(ClaimStatus status) =>
        status == ClaimStatus.NeedMoreInfo ? TimeSpan.FromDays(3) : TimeSpan.FromDays(7);

    /// <summary>Cancelled automatically: no evidence after 7 days, item not sent after 14 days.</summary>
    public static TimeSpan CloseAfter(ClaimStatus status) =>
        status == ClaimStatus.NeedMoreInfo ? TimeSpan.FromDays(7) : TimeSpan.FromDays(14);
}
