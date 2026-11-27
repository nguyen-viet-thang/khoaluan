using PopPop.Models;

namespace PopPop.Services.Interfaces;

/// <summary>
/// Support messages attached to an order (customer ↔ shop). Validation problems throw
/// <see cref="InvalidOperationException"/> with a user-facing message; an order the viewer may not see throws
/// <see cref="KeyNotFoundException"/>.
/// </summary>
public interface IOrderMessageService
{
    const int MaxLength = 1000;

    /// <summary>The thread for the order's customer (marks the shop's replies as read).</summary>
    Task<(string OrderCode, IReadOnlyList<OrderChatMessageViewModel> Messages)> GetForCustomerAsync(
        int orderId, string userId, CancellationToken cancellationToken = default);

    /// <summary>The thread for staff (marks the customer's messages as read).</summary>
    Task<(string OrderCode, IReadOnlyList<OrderChatMessageViewModel> Messages)> GetForStaffAsync(
        int orderId, string staffUserId, CancellationToken cancellationToken = default);

    Task SendFromCustomerAsync(int orderId, string userId, string? body, CancellationToken cancellationToken = default);

    Task SendFromStaffAsync(int orderId, string staffUserId, string? body, CancellationToken cancellationToken = default);

    /// <summary>Unread messages per order: from the shop (customer's list) or from customers (staff list).</summary>
    Task<IReadOnlyDictionary<int, int>> CountUnreadAsync(IReadOnlyCollection<int> orderIds, bool fromStaff, CancellationToken cancellationToken = default);
}
