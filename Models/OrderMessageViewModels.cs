namespace PopPop.Models;

public sealed class OrderChatMessageViewModel
{
    public required string Body { get; init; }
    public bool FromStaff { get; init; }
    /// <summary>True when the viewer wrote it (rendered on the right).</summary>
    public bool IsMine { get; init; }
    public required string SenderName { get; init; }
    public DateTime CreatedAt { get; init; }
    public bool IsRead { get; init; }
}

/// <summary>An order's support thread, as seen by the customer or by staff.</summary>
public sealed class OrderChatViewModel
{
    public int OrderId { get; init; }
    public required string OrderCode { get; init; }
    public bool ViewerIsStaff { get; init; }
    /// <summary>Endpoints (already area-qualified) used by the chat form and the live refresh.</summary>
    public required string ThreadUrl { get; init; }
    public required string SendUrl { get; init; }
    public IReadOnlyList<OrderChatMessageViewModel> Messages { get; init; } = [];
    public IReadOnlyList<string> QuickReplies { get; init; } = [];
    /// <summary>Optional heading and hint, e.g. when the thread is shown on a warranty claim page.</summary>
    public string? Heading { get; init; }
    public string? Hint { get; init; }
}

/// <summary>Real-time event payload ("OrderMessageReceived"): which order thread changed.</summary>
public sealed record OrderMessagePush(int OrderId);
