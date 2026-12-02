using PopPop.Data.Entities;

namespace PopPop.Repositories.Interfaces;

public interface IOrderMessageRepository : IRepository<OrderMessage, int>
{
    /// <summary>The order's thread, oldest first, with each sender.</summary>
    Task<IReadOnlyList<OrderMessage>> GetThreadAsync(int orderId, CancellationToken cancellationToken = default);

    /// <summary>Marks the other side's unread messages as read (staff reading → customer messages, and vice versa).</summary>
    Task MarkReadAsync(int orderId, bool readerIsStaff, CancellationToken cancellationToken = default);

    /// <summary>Unread messages per order, written by the shop (<paramref name="fromStaff"/>) or by the customer.</summary>
    Task<IReadOnlyDictionary<int, int>> CountUnreadAsync(IReadOnlyCollection<int> orderIds, bool fromStaff, CancellationToken cancellationToken = default);
}
