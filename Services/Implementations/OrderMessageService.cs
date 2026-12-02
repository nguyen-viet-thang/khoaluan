using PopPop.Data.Entities;
using PopPop.Models;
using PopPop.Repositories.Interfaces;
using PopPop.Services.Interfaces;

namespace PopPop.Services.Implementations;

public sealed class OrderMessageService(
    IOrderMessageRepository messageRepository,
    IOrderRepository orderRepository,
    IUnitOfWork unitOfWork,
    INotificationService notificationService) : IOrderMessageService
{
    public async Task<(string OrderCode, IReadOnlyList<OrderChatMessageViewModel> Messages)> GetForCustomerAsync(
        int orderId, string userId, CancellationToken cancellationToken = default)
    {
        var order = await orderRepository.GetByIdAsync(orderId, cancellationToken);
        if (order is null || order.UserId != userId)
        {
            throw new KeyNotFoundException("Không tìm thấy đơn hàng.");
        }

        await messageRepository.MarkReadAsync(orderId, readerIsStaff: false, cancellationToken);
        var thread = await messageRepository.GetThreadAsync(orderId, cancellationToken);
        return (order.OrderCode, thread.Select(message => ToViewModel(message, viewerIsStaff: false)).ToList());
    }

    public async Task<(string OrderCode, IReadOnlyList<OrderChatMessageViewModel> Messages)> GetForStaffAsync(
        int orderId, string staffUserId, CancellationToken cancellationToken = default)
    {
        var order = await orderRepository.GetByIdAsync(orderId, cancellationToken)
            ?? throw new KeyNotFoundException("Không tìm thấy đơn hàng.");

        await messageRepository.MarkReadAsync(orderId, readerIsStaff: true, cancellationToken);
        var thread = await messageRepository.GetThreadAsync(orderId, cancellationToken);
        return (order.OrderCode, thread.Select(message => ToViewModel(message, viewerIsStaff: true)).ToList());
    }

    public async Task SendFromCustomerAsync(int orderId, string userId, string? body, CancellationToken cancellationToken = default)
    {
        var order = await orderRepository.GetByIdAsync(orderId, cancellationToken);
        if (order is null || order.UserId != userId)
        {
            throw new KeyNotFoundException("Không tìm thấy đơn hàng.");
        }

        await SaveAsync(order, userId, fromStaff: false, body, cancellationToken);
    }

    public async Task SendFromStaffAsync(int orderId, string staffUserId, string? body, CancellationToken cancellationToken = default)
    {
        var order = await orderRepository.GetByIdAsync(orderId, cancellationToken)
            ?? throw new KeyNotFoundException("Không tìm thấy đơn hàng.");
        if (order.UserId is null)
        {
            throw new InvalidOperationException("Đơn của khách không có tài khoản nên không nhắn tin được. Vui lòng gọi điện cho khách.");
        }

        await SaveAsync(order, staffUserId, fromStaff: true, body, cancellationToken);
    }

    public Task<IReadOnlyDictionary<int, int>> CountUnreadAsync(
        IReadOnlyCollection<int> orderIds, bool fromStaff, CancellationToken cancellationToken = default) =>
        messageRepository.CountUnreadAsync(orderIds, fromStaff, cancellationToken);

    private async Task SaveAsync(Order order, string senderUserId, bool fromStaff, string? body, CancellationToken cancellationToken)
    {
        var text = body?.Trim() ?? string.Empty;
        if (text.Length == 0)
        {
            throw new InvalidOperationException("Vui lòng nhập nội dung tin nhắn.");
        }

        if (text.Length > IOrderMessageService.MaxLength)
        {
            throw new InvalidOperationException($"Tin nhắn tối đa {IOrderMessageService.MaxLength} ký tự.");
        }

        await messageRepository.AddAsync(new OrderMessage
        {
            OrderId = order.Id,
            SenderUserId = senderUserId,
            FromStaff = fromStaff,
            Body = text,
            CreatedAt = DateTime.UtcNow
        }, cancellationToken);
        await unitOfWork.SaveChangesAsync(cancellationToken);

        // After commit; never fails the send (NotificationService logs its own problems).
        await notificationService.NotifyOrderMessageAsync(order.Id, order.OrderCode, order.UserId!, fromStaff, text, cancellationToken);
    }

    private static OrderChatMessageViewModel ToViewModel(OrderMessage message, bool viewerIsStaff) => new()
    {
        Body = message.Body,
        FromStaff = message.FromStaff,
        IsMine = message.FromStaff == viewerIsStaff,
        // Customers see "Cửa hàng" for every staff member; staff see who answered.
        SenderName = message.FromStaff
            ? (viewerIsStaff ? message.Sender?.FullName ?? message.Sender?.UserName ?? "Nhân viên" : "Cửa hàng PôpPôp")
            : message.Sender?.FullName ?? message.Sender?.UserName ?? "Khách hàng",
        CreatedAt = message.CreatedAt,
        IsRead = message.ReadAt.HasValue
    };
}
