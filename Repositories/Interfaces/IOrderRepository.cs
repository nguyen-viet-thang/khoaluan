using PopPop.Data.Entities;
using PopPop.Data.Entities.Enums;
using PopPop.Models;

namespace PopPop.Repositories.Interfaces;

public interface IOrderRepository : IRepository<Order, int>
{
    Task<Order?> GetDetailsForUserAsync(int orderId, string userId, CancellationToken cancellationToken = default);
    Task<IReadOnlyList<Order>> GetForUserAsync(string userId, CancellationToken cancellationToken = default);
    Task<Order?> GetLatestForUserAsync(string userId, CancellationToken cancellationToken = default);
    Task<bool> OrderCodeExistsAsync(string orderCode, CancellationToken cancellationToken = default);
    Task<IReadOnlyList<Order>> GetForManagementAsync(OrderStatus? status, string? search, CancellationToken cancellationToken = default);
    Task<IReadOnlyList<Order>> GetRecentForManagementAsync(int count, CancellationToken cancellationToken = default);
    Task<Order?> GetDetailsForManagementAsync(int orderId, CancellationToken cancellationToken = default);
    Task<int> CountAllAsync(CancellationToken cancellationToken = default);
    Task<int> CountByStatusAsync(OrderStatus status, CancellationToken cancellationToken = default);
    /// <summary>Number of orders per status among those matching the search (all orders when it is empty).</summary>
    Task<IReadOnlyDictionary<OrderStatus, int>> CountByStatusAsync(string? search, CancellationToken cancellationToken = default);
    /// <summary>
    /// Tracked pending orders placed before the given instant that the customer never settled: VNPAY orders still unpaid
    /// and guest COD orders never confirmed by email (with items + variants).
    /// </summary>
    Task<IReadOnlyList<Order>> GetUnconfirmedOrdersCreatedBeforeAsync(DateTime createdBeforeUtc, CancellationToken cancellationToken = default);
    /// <summary>Guest COD orders still waiting for their email confirmation with this email or phone number.</summary>
    Task<int> CountAwaitingEmailConfirmationAsync(string email, string phone, CancellationToken cancellationToken = default);
    /// <summary>
    /// Moves the guest orders placed with <paramref name="email"/> (lower-case) and their warranty claims to the account
    /// <paramref name="userId"/>; runs immediately (ExecuteUpdate). Returns the number of orders attached.
    /// </summary>
    Task<int> AttachGuestOrdersAsync(string userId, string email, CancellationToken cancellationToken = default);
    /// <summary>The guest order (no account) with this code and contact email, or null.</summary>
    Task<Order?> FindGuestOrderAsync(string orderCode, string email, CancellationToken cancellationToken = default);
}
