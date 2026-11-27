using Microsoft.EntityFrameworkCore;
using PopPop.Data;
using PopPop.Data.Entities;
using PopPop.Repositories.Interfaces;

namespace PopPop.Repositories.Implementations;

public sealed class OrderMessageRepository(PopPopDbContext context)
    : Repository<OrderMessage, int>(context), IOrderMessageRepository
{
    public async Task<IReadOnlyList<OrderMessage>> GetThreadAsync(int orderId, CancellationToken cancellationToken = default) =>
        await DbSet.AsNoTracking()
            .Include(message => message.Sender)
            .Where(message => message.OrderId == orderId)
            .OrderBy(message => message.CreatedAt)
            .ThenBy(message => message.Id)
            .ToListAsync(cancellationToken);

    public Task MarkReadAsync(int orderId, bool readerIsStaff, CancellationToken cancellationToken = default) =>
        DbSet.Where(message => message.OrderId == orderId && message.FromStaff != readerIsStaff && message.ReadAt == null)
            .ExecuteUpdateAsync(setters => setters.SetProperty(message => message.ReadAt, DateTime.UtcNow), cancellationToken);

    public async Task<IReadOnlyDictionary<int, int>> CountUnreadAsync(
        IReadOnlyCollection<int> orderIds,
        bool fromStaff,
        CancellationToken cancellationToken = default)
    {
        if (orderIds.Count == 0)
        {
            return new Dictionary<int, int>();
        }

        return await DbSet.AsNoTracking()
            .Where(message => orderIds.Contains(message.OrderId) && message.FromStaff == fromStaff && message.ReadAt == null)
            .GroupBy(message => message.OrderId)
            .Select(group => new { group.Key, Count = group.Count() })
            .ToDictionaryAsync(group => group.Key, group => group.Count, cancellationToken);
    }
}
