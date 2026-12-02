namespace PopPop.Services.Interfaces;

/// <summary>Which signed link a guest order email carries.</summary>
public enum GuestOrderLink
{
    /// <summary>Opens the order page.</summary>
    View,
    /// <summary>Opens the order page; short-lived link sent by the order lookup.</summary>
    Lookup,
    /// <summary>Opens the page where the guest confirms a cash-on-delivery order.</summary>
    Confirm
}

/// <summary>Emails customers about their orders and warranty claims (next to the in-site notification).</summary>
public interface ICustomerMailer
{
    /// <summary>
    /// Queues an update email to the customer when the account has a confirmed email address. Returns at once (the
    /// background <c>EmailQueueService</c> talks to the mail server) and never throws.
    /// </summary>
    Task QueueUpdateAsync(string customerUserId, string title, string message, string relativeUrl, CancellationToken cancellationToken = default);

    /// <summary>
    /// Queues an email to the contact address of a guest order (no account), with a signed link that opens the order
    /// (or confirms it). Never throws.
    /// </summary>
    Task QueueGuestOrderEmailAsync(int orderId, string title, string message, GuestOrderLink link = GuestOrderLink.View, CancellationToken cancellationToken = default);
}
