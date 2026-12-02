using Microsoft.Extensions.Options;
using PopPop.Data.Entities;
using PopPop.Data.Entities.Enums;
using PopPop.Models;
using PopPop.Repositories.Interfaces;
using PopPop.Services.Interfaces;

namespace PopPop.Services.Implementations;

public sealed class OrderService : IOrderService
{
    private readonly ICartRepository _cartRepository;
    private readonly IOrderRepository _orderRepository;
    private readonly IRepository<InventoryTransaction, int> _inventoryTransactionRepository;
    private readonly IUnitOfWork _unitOfWork;
    private readonly ShippingOptions _shipping;
    private readonly IReportRepository _reportRepository;
    private readonly INotificationService _notificationService;
    private readonly TimeSpan _onlinePaymentTimeout;
    private readonly ICustomerMailer _mailer;

    /// <summary>Unconfirmed guest COD orders allowed per email / phone number at the same time.</summary>
    private const int MaxUnconfirmedGuestOrders = 3;

    /// <summary>Extra time after the payment deadline before an unpaid order is cancelled, for late VNPAY IPN calls.</summary>
    private static readonly TimeSpan OnlinePaymentGracePeriod = TimeSpan.FromMinutes(5);

    public OrderService(
        ICartRepository cartRepository,
        IOrderRepository orderRepository,
        IRepository<InventoryTransaction, int> inventoryTransactionRepository,
        IUnitOfWork unitOfWork,
        IOptions<ShippingOptions> shippingOptions,
        IReportRepository reportRepository,
        INotificationService notificationService,
        IOptions<VnPayOptions> vnPayOptions,
        ICustomerMailer mailer)
    {
        _mailer = mailer;
        _onlinePaymentTimeout = vnPayOptions.Value.PaymentTimeout;
        _cartRepository = cartRepository;
        _orderRepository = orderRepository;
        _reportRepository = reportRepository;
        _notificationService = notificationService;
        _inventoryTransactionRepository = inventoryTransactionRepository;
        _unitOfWork = unitOfWork;
        _shipping = shippingOptions.Value;
    }

    #region Customer

    public ShippingOptions ShippingPolicy => _shipping;

    public decimal CalculateShippingFee(decimal subtotal) => _shipping.CalculateFee(subtotal);

    public async Task<(int OrderId, decimal TotalAmount)> PlaceOrderAsync(
        CartOwner owner,
        string? guestEmail,
        CheckoutViewModel checkout,
        PaymentMethod paymentMethod,
        CancellationToken cancellationToken = default)
    {
        if (owner.IsEmpty)
        {
            throw new InvalidOperationException("Giỏ hàng của bạn đang trống.");
        }

        var isGuest = string.IsNullOrEmpty(owner.UserId);
        var customerEmail = isGuest ? NormalizeEmail(guestEmail) : null;
        if (isGuest)
        {
            if (customerEmail is null)
            {
                throw new InvalidOperationException("Vui lòng nhập email để nhận xác nhận và theo dõi đơn hàng.");
            }

            // Anti fake orders: a guest may keep only a few unconfirmed COD orders (they hold stock until they expire).
            if (paymentMethod == PaymentMethod.CashOnDelivery
                && await _orderRepository.CountAwaitingEmailConfirmationAsync(
                    customerEmail, PhoneNumberFormatter.Normalize(checkout.RecipientPhone) ?? string.Empty, cancellationToken) >= MaxUnconfirmedGuestOrders)
            {
                throw new InvalidOperationException("Bạn đang có đơn hàng chưa xác nhận qua email. Vui lòng mở email và xác nhận đơn trước khi đặt thêm.");
            }
        }

        if (paymentMethod is not (PaymentMethod.CashOnDelivery or PaymentMethod.VnPay))
        {
            throw new InvalidOperationException("Phương thức thanh toán không hợp lệ.");
        }

        var order = await _unitOfWork.ExecuteInTransactionAsync(async token =>
        {
            var cart = await _cartRepository.GetByOwnerAsync(owner, token);
            if (cart is null || cart.CartItems.Count == 0)
            {
                throw new InvalidOperationException("Giỏ hàng của bạn đang trống.");
            }

            foreach (var cartItem in cart.CartItems)
            {
                var variant = cartItem.ProductVariant;
                if (variant is null || !variant.IsActive || variant.Product?.IsOnSale() != true)
                {
                    throw new InvalidOperationException("Một sản phẩm trong giỏ hiện không còn khả dụng.");
                }

                if (cartItem.Quantity <= 0 || cartItem.Quantity > variant.StockQuantity)
                {
                    throw new InvalidOperationException($"Sản phẩm {variant.Product.Name} không đủ số lượng tồn kho.");
                }
            }

            var now = DateTime.UtcNow;
            var orderCode = await ShortCodeGenerator.CreateUniqueAsync("PP", now, _orderRepository.OrderCodeExistsAsync, token);
            var newOrder = new Order
            {
                UserId = isGuest ? null : owner.UserId,
                CustomerEmail = customerEmail,
                OrderCode = orderCode,
                Status = OrderStatus.Pending,
                PaymentMethod = paymentMethod,
                PaymentStatus = PaymentStatus.Unpaid,
                RecipientName = checkout.RecipientName.Trim(),
                RecipientPhone = PhoneNumberFormatter.Normalize(checkout.RecipientPhone),
                ShippingAddress = checkout.ShippingAddress.Trim(),
                ShippingLatitude = Coordinates.Parse(checkout.Latitude, checkout.Longitude).Latitude,
                ShippingLongitude = Coordinates.Parse(checkout.Latitude, checkout.Longitude).Longitude,
                Note = string.IsNullOrWhiteSpace(checkout.Note) ? null : checkout.Note.Trim(),
                CreatedAt = now,
                UpdatedAt = now
            };

            foreach (var cartItem in cart.CartItems)
            {
                var variant = cartItem.ProductVariant!;
                var product = variant.Product!;

                newOrder.OrderItems.Add(new OrderItem
                {
                    ProductVariantId = variant.Id,
                    ProductName = product.Name,
                    SKU = variant.SKU,
                    UnitPrice = variant.Price,
                    Quantity = cartItem.Quantity,
                    TotalPrice = variant.Price * cartItem.Quantity
                });

                variant.StockQuantity -= cartItem.Quantity;
                await _inventoryTransactionRepository.AddAsync(new InventoryTransaction
                {
                    ProductVariantId = variant.Id,
                    Type = InventoryTransactionType.Sale,
                    Quantity = -cartItem.Quantity,
                    Note = $"Xuất kho cho đơn hàng {orderCode}",
                    CreatedAt = now
                }, token);
            }

            var subtotal = newOrder.OrderItems.Sum(item => item.TotalPrice);
            newOrder.ShippingFee = _shipping.CalculateFee(subtotal);
            newOrder.TotalAmount = subtotal + newOrder.ShippingFee;
            cart.CartItems.Clear();
            cart.UpdatedAt = now;
            await _orderRepository.AddAsync(newOrder, token);
            return newOrder;
        }, cancellationToken);

        // After commit: tell the back office there is a new order to confirm.
        // A VNPAY order is announced once it is paid, a guest COD order once the guest confirmed it by email
        // (staff cannot process either before that).
        if (order.AwaitingEmailConfirmation)
        {
            await SendGuestConfirmationEmailAsync(order, cancellationToken);
        }
        else if (order.PaymentMethod == PaymentMethod.CashOnDelivery)
        {
            await NotifyStaffOfNewOrderAsync(order, "COD", cancellationToken);
        }
        else if (isGuest)
        {
            await _notificationService.NotifyCustomerAboutOrderAsync(order.Id, null,
                $"Đã nhận đơn hàng {order.OrderCode}",
                $"Tổng tiền {order.TotalAmount:N0} ₫, thanh toán qua VNPAY. Đơn được giữ {(int)_onlinePaymentTimeout.TotalMinutes} phút "
                    + "để bạn thanh toán; quá hạn đơn sẽ tự hủy. Bấm nút bên dưới để xem đơn hoặc thanh toán lại.",
                cancellationToken);
        }

        return (order.Id, order.TotalAmount);
    }

    public async Task<GuestConfirmResult> ConfirmGuestOrderAsync(int orderId, CancellationToken cancellationToken = default)
    {
        var (result, confirmed) = await _unitOfWork.ExecuteInTransactionAsync<(GuestConfirmResult, Order?)>(async token =>
        {
            var order = await _orderRepository.GetDetailsForManagementAsync(orderId, token);
            if (order is null || order.UserId is not null || order.PaymentMethod != PaymentMethod.CashOnDelivery)
            {
                return (GuestConfirmResult.NotFound, null);
            }

            if (order.ConfirmedByEmailAt is not null)
            {
                return (GuestConfirmResult.AlreadyConfirmed, null);
            }

            if (order.Status != OrderStatus.Pending)
            {
                return (GuestConfirmResult.Cancelled, null);
            }

            var now = DateTime.UtcNow;
            order.ConfirmedByEmailAt = now;
            order.UpdatedAt = now;
            AppendNote(order, "Khách đã xác nhận đơn qua email.");
            return (GuestConfirmResult.Confirmed, order);
        }, cancellationToken);

        if (confirmed is not null)
        {
            await NotifyStaffOfNewOrderAsync(confirmed, "COD, khách vãng lai đã xác nhận email", cancellationToken);
        }

        return result;
    }

    public async Task<int?> FindGuestOrderIdAsync(string? orderCode, string? email, CancellationToken cancellationToken = default)
    {
        var code = orderCode?.Trim().ToUpperInvariant();
        var normalizedEmail = NormalizeEmail(email);
        if (string.IsNullOrEmpty(code) || normalizedEmail is null)
        {
            return null;
        }

        var order = await _orderRepository.FindGuestOrderAsync(code, normalizedEmail, cancellationToken);
        return order?.Id;
    }

    public async Task<int> AttachGuestOrdersAsync(string userId, string? email, CancellationToken cancellationToken = default)
    {
        var normalizedEmail = NormalizeEmail(email);
        return normalizedEmail is null ? 0 : await _orderRepository.AttachGuestOrdersAsync(userId, normalizedEmail, cancellationToken);
    }

    public async Task SendGuestOrderLinkAsync(int orderId, CancellationToken cancellationToken = default)
    {
        var order = await _orderRepository.GetByIdAsync(orderId, cancellationToken);
        if (order is null || order.UserId is not null)
        {
            return;
        }

        if (order.AwaitingEmailConfirmation)
        {
            // The guest never confirmed: resend the confirmation (it also opens the order).
            await SendGuestConfirmationEmailAsync(order, cancellationToken);
            return;
        }

        await _mailer.QueueGuestOrderEmailAsync(order.Id,
            $"Liên kết xem đơn hàng {order.OrderCode}",
            $"Bạn vừa tra cứu đơn hàng {order.OrderCode}. Liên kết bên dưới có hiệu lực trong "
                + $"{(int)IGuestOrderLinks.LookupLinkLifetime.TotalMinutes} phút. Nếu không phải bạn, hãy bỏ qua email này.",
            GuestOrderLink.Lookup, cancellationToken);
    }

    public async Task<string> ProcessVnPayNotificationAsync(
        int orderId,
        long amount,
        bool paymentSucceeded,
        string? transactionNo,
        CancellationToken cancellationToken = default)
    {
        var (code, paidOrder) = await _unitOfWork.ExecuteInTransactionAsync<(string, Order?)>(async token =>
        {
            var order = await _orderRepository.GetDetailsForManagementAsync(orderId, token);
            if (order is null || order.PaymentMethod != PaymentMethod.VnPay)
            {
                return ("01", null);
            }

            if (amount != VnPayPaymentService.ToVnPayAmount(order.TotalAmount))
            {
                return ("04", null);
            }

            if (order.PaymentStatus is PaymentStatus.Paid or PaymentStatus.RefundPending or PaymentStatus.Refunded)
            {
                return ("02", null);
            }

            if (!paymentSucceeded)
            {
                return (order.Status == OrderStatus.Cancelled ? "02" : "00", null);
            }

            var now = DateTime.UtcNow;
            if (order.Status == OrderStatus.Cancelled)
            {
                // The money arrived after the order was cancelled (the customer cancelled in another tab, or the
                // payment window expired while they were paying): record it so the shop refunds it.
                order.PaymentStatus = PaymentStatus.RefundPending;
                order.PaidAt = now;
                order.UpdatedAt = now;
                AppendNote(order, "VNPAY báo thanh toán thành công sau khi đơn đã hủy"
                    + (string.IsNullOrWhiteSpace(transactionNo) ? "" : $" (mã giao dịch {transactionNo.Trim()})")
                    + ". Cần hoàn tiền cho khách.");
                return ("00", order);
            }

            order.PaymentStatus = PaymentStatus.Paid;
            order.PaidAt = now;
            order.UpdatedAt = now;
            if (!string.IsNullOrWhiteSpace(transactionNo))
            {
                AppendNote(order, $"Đã thanh toán VNPAY (mã giao dịch {transactionNo.Trim()}).");
            }

            return ("00", order);
        }, cancellationToken);

        if (paidOrder?.PaymentStatus == PaymentStatus.RefundPending)
        {
            await NotifyRefundPendingAsync(paidOrder, "Khách đã thanh toán VNPAY sau khi đơn bị hủy.", cancellationToken);
        }
        else if (paidOrder is not null)
        {
            await NotifyStaffOfNewOrderAsync(paidOrder, "đã thanh toán VNPAY", cancellationToken);
        }

        return code;
    }

    public async Task SwitchToCashOnDeliveryAsync(int orderId, OrderRequester requester, CancellationToken cancellationToken = default)
    {
        var switched = await _unitOfWork.ExecuteInTransactionAsync(async token =>
        {
            var order = await _orderRepository.GetDetailsForManagementAsync(orderId, token);
            if (order is null || !requester.Owns(order))
            {
                throw new KeyNotFoundException("Không tìm thấy đơn hàng.");
            }

            if (!IsAwaitingOnlinePayment(order))
            {
                throw new InvalidOperationException("Đơn hàng này không còn chờ thanh toán trực tuyến.");
            }

            order.PaymentMethod = PaymentMethod.CashOnDelivery;
            order.UpdatedAt = DateTime.UtcNow;
            AppendNote(order, "Khách chuyển từ VNPAY sang thanh toán khi nhận hàng (COD).");
            return order;
        }, cancellationToken);

        if (switched.AwaitingEmailConfirmation)
        {
            // A guest COD order still has to be confirmed from the order email before staff see it.
            await SendGuestConfirmationEmailAsync(switched, cancellationToken);
            return;
        }

        await NotifyStaffOfNewOrderAsync(switched, "COD, khách đổi từ VNPAY", cancellationToken);
    }

    public async Task<int> CancelUnconfirmedOrdersAsync(CancellationToken cancellationToken = default)
    {
        var cutoff = DateTime.UtcNow - _onlinePaymentTimeout - OnlinePaymentGracePeriod;
        var cancelled = await _unitOfWork.ExecuteInTransactionAsync(async token =>
        {
            var orders = await _orderRepository.GetUnconfirmedOrdersCreatedBeforeAsync(cutoff, token);
            var now = DateTime.UtcNow;
            foreach (var order in orders)
            {
                var reason = order.AwaitingEmailConfirmation ? "chưa xác nhận đơn qua email" : "quá hạn thanh toán VNPAY";
                await ReleaseReservedStockAsync(order, $"Hoàn kho do {reason} đơn {order.OrderCode}", now, token);
                AppendNote(order, $"Hệ thống tự hủy đơn do {reason}.");
                order.Status = OrderStatus.Cancelled;
                order.UpdatedAt = now;
            }

            return orders.Select(order => (Order: order, WasEmailConfirmation: order.PaymentMethod == PaymentMethod.CashOnDelivery)).ToList();
        }, cancellationToken);

        foreach (var (order, wasEmailConfirmation) in cancelled)
        {
            await _notificationService.NotifyOrderStatusChangedAsync(
                order.Id, order.OrderCode, order.UserId, OrderStatus.Cancelled, order.TotalAmount,
                wasEmailConfirmation
                    ? $"Bạn chưa xác nhận đơn qua email trong {(int)_onlinePaymentTimeout.TotalMinutes} phút nên đơn đã tự hủy. Bạn có thể đặt lại bất cứ lúc nào"
                    : "Quá hạn thanh toán VNPAY. Bạn có thể đặt lại và chọn thanh toán khi nhận hàng",
                cancellationToken);
        }

        return cancelled.Count;
    }

    public async Task<OrderDetailsViewModel?> GetDetailsForCustomerAsync(
        int orderId,
        OrderRequester requester,
        CancellationToken cancellationToken = default)
    {
        var order = await _orderRepository.GetDetailsForManagementAsync(orderId, cancellationToken);
        if (order is null || !requester.Owns(order))
        {
            return null;
        }

        return new OrderDetailsViewModel
        {
            Id = order.Id,
            OrderCode = order.OrderCode,
            CanCancel = CanCustomerCancel(order),
            Status = order.Status,
            PaymentMethod = order.PaymentMethod,
            PaymentStatus = order.PaymentStatus,
            PaidAt = order.PaidAt,
            DeliveredAt = order.DeliveredAt,
            RefundedAt = order.RefundedAt,
            RefundReference = order.RefundReference,
            CreatedAt = order.CreatedAt,
            UpdatedAt = order.UpdatedAt,
            RecipientName = order.RecipientName ?? string.Empty,
            RecipientPhone = order.RecipientPhone ?? string.Empty,
            ShippingAddress = order.ShippingAddress ?? string.Empty,
            ShippingLatitude = order.ShippingLatitude,
            ShippingLongitude = order.ShippingLongitude,
            Note = order.Note,
            Items = order.OrderItems.Select(ToLine).ToList(),
            ShippingFee = order.ShippingFee,
            TotalAmount = order.TotalAmount,
            PaymentDeadline = PaymentDeadlineFor(order),
            IsGuestOrder = order.UserId is null,
            CustomerEmail = order.CustomerEmail,
            EmailConfirmationDeadline = order.AwaitingEmailConfirmation ? order.CreatedAt + _onlinePaymentTimeout : null
        };
    }

    public async Task<bool> PrefillCheckoutFromLastOrderAsync(
        string userId,
        CheckoutViewModel checkout,
        CancellationToken cancellationToken = default)
    {
        var lastOrder = await _orderRepository.GetLatestForUserAsync(userId, cancellationToken);
        if (lastOrder is null)
        {
            return false;
        }

        checkout.RecipientName = lastOrder.RecipientName ?? string.Empty;
        checkout.RecipientPhone = lastOrder.RecipientPhone ?? string.Empty;
        checkout.ShippingAddress = lastOrder.ShippingAddress ?? string.Empty;
        checkout.Latitude = Coordinates.Format(lastOrder.ShippingLatitude);
        checkout.Longitude = Coordinates.Format(lastOrder.ShippingLongitude);
        return true;
    }

    public async Task<bool> CancelByCustomerAsync(
        int orderId,
        OrderRequester requester,
        string? reason,
        CancellationToken cancellationToken = default)
    {
        var result = await _unitOfWork.ExecuteInTransactionAsync(async token =>
        {
            var order = await _orderRepository.GetDetailsForManagementAsync(orderId, token);
            if (order is null || !requester.Owns(order))
            {
                throw new KeyNotFoundException("Không tìm thấy đơn hàng.");
            }

            if (!CanCustomerCancel(order))
            {
                throw new InvalidOperationException(order.Status == OrderStatus.Cancelled
                    ? "Đơn hàng đã được hủy trước đó."
                    : "Đơn hàng đã được cửa hàng xác nhận nên không thể tự hủy. Vui lòng liên hệ cửa hàng để được hỗ trợ.");
            }

            var now = DateTime.UtcNow;
            await ReleaseReservedStockAsync(order, $"Hoàn kho do khách hủy đơn hàng {order.OrderCode}", now, token);
            AppendNote(order, string.IsNullOrWhiteSpace(reason)
                ? "Khách hàng đã hủy đơn."
                : $"Khách hàng đã hủy đơn. Lý do: {reason.Trim()}");
            order.Status = OrderStatus.Cancelled;
            order.UpdatedAt = now;
            var staffSawIt = order.ConfirmedByEmailAt is not null || order.UserId is not null || order.PaymentMethod == PaymentMethod.VnPay;
            MarkRefundPendingIfPaid(order);
            return (Order: order, StaffSawIt: staffSawIt);
        }, cancellationToken);
        var cancelled = result.Order;

        var reasonText = string.IsNullOrWhiteSpace(reason) ? "Khách không ghi lý do." : $"Lý do: {reason.Trim()}.";
        if (cancelled.PaymentStatus == PaymentStatus.RefundPending)
        {
            await NotifyRefundPendingAsync(cancelled, $"Khách đã hủy đơn đã thanh toán VNPAY. {reasonText}", cancellationToken);
            return true;
        }

        if (!result.StaffSawIt)
        {
            return false; // a guest COD order nobody was told about yet
        }

        await _notificationService.NotifyStaffAsync(
            $"Khách đã hủy đơn {cancelled.OrderCode}",
            reasonText + " Tồn kho đã được hoàn lại; không cần chuẩn bị hàng cho đơn này.",
            $"/Staff/Orders/Details/{cancelled.Id}",
            cancellationToken);
        return false;
    }

    public async Task MarkRefundedAsync(
        int orderId,
        string? refundReference,
        string actorName,
        CancellationToken cancellationToken = default)
    {
        var reference = refundReference?.Trim();
        if (string.IsNullOrEmpty(reference))
        {
            throw new InvalidOperationException("Vui lòng nhập mã giao dịch hoàn tiền (mã hoàn VNPAY hoặc mã chuyển khoản).");
        }

        if (reference.Length > 100)
        {
            throw new InvalidOperationException("Mã giao dịch hoàn tiền tối đa 100 ký tự.");
        }

        var refunded = await _unitOfWork.ExecuteInTransactionAsync(async token =>
        {
            var order = await _orderRepository.GetDetailsForManagementAsync(orderId, token)
                ?? throw new KeyNotFoundException("Không tìm thấy đơn hàng.");

            if (order.PaymentStatus != PaymentStatus.RefundPending)
            {
                throw new InvalidOperationException(order.PaymentStatus == PaymentStatus.Refunded
                    ? "Đơn hàng này đã được ghi nhận hoàn tiền trước đó."
                    : "Đơn hàng này không có khoản tiền cần hoàn.");
            }

            var now = DateTime.UtcNow;
            order.PaymentStatus = PaymentStatus.Refunded;
            order.RefundedAt = now;
            order.RefundReference = reference;
            order.UpdatedAt = now;
            AppendNote(order, $"Đã hoàn {order.TotalAmount:N0} ₫ cho khách ({actorName}, mã giao dịch {reference}).");
            return order;
        }, cancellationToken);

        await _notificationService.NotifyCustomerAboutOrderAsync(
            refunded.Id,
            refunded.UserId,
            $"Đơn hàng {refunded.OrderCode} đã được hoàn tiền",
            $"Cửa hàng đã hoàn {refunded.TotalAmount:N0} ₫ cho đơn hàng đã hủy (mã giao dịch {reference}). "
                + "Tùy ngân hàng, tiền có thể mất vài ngày làm việc để về tài khoản của bạn.",
            cancellationToken);
    }

    public async Task<CustomerOrdersViewModel> GetOrdersForUserAsync(
        string userId,
        CancellationToken cancellationToken = default)
    {
        var orders = await _orderRepository.GetForUserAsync(userId, cancellationToken);
        return new CustomerOrdersViewModel
        {
            Orders = orders.Select(order => new CustomerOrderRowViewModel
            {
                Id = order.Id,
                OrderCode = order.OrderCode,
                Status = order.Status,
                PaymentMethod = order.PaymentMethod,
                PaymentStatus = order.PaymentStatus,
                StatusText = GetStatusText(order.Status),
                CreatedAt = order.CreatedAt,
                UpdatedAt = order.UpdatedAt,
                TotalAmount = order.TotalAmount
            }).ToList()
        };
    }

    #endregion

    #region Management (Admin & Staff)

    public async Task<AdminDashboardViewModel> GetAdminDashboardAsync(CancellationToken cancellationToken = default)
    {
        var recentOrders = await _orderRepository.GetRecentForManagementAsync(8, cancellationToken);

        // Days and months are Vietnam local time (same rules as the Reports page):
        // orders count on the day they were placed, revenue on the day they were delivered (DeliveredAt).
        var today = ShopClock.Today;
        var monthStart = new DateOnly(today.Year, today.Month, 1);
        var chartStart = today.AddDays(-6);
        var chartFromUtc = ShopClock.StartOfDayUtc(chartStart);
        var chartToUtc = ShopClock.StartOfDayUtc(today.AddDays(1));
        var chartOrders = await _reportRepository.GetOrdersAsync(chartFromUtc, chartToUtc, cancellationToken);
        var placedByDay = chartOrders
            .Where(order => order.CreatedAt >= chartFromUtc && order.CreatedAt < chartToUtc)
            .GroupBy(order => DateOnly.FromDateTime(ShopClock.ToLocal(order.CreatedAt)))
            .ToDictionary(group => group.Key, group => group.Count());
        var revenueByDay = chartOrders
            .Where(order => order.CompletedAt >= chartFromUtc && order.CompletedAt < chartToUtc)
            .GroupBy(order => DateOnly.FromDateTime(ShopClock.ToLocal(order.CompletedAt!.Value)))
            .ToDictionary(group => group.Key, group => group.Sum(order => order.TotalAmount));
        var chartDates = Enumerable.Range(0, 7).Select(day => chartStart.AddDays(day)).ToList();
        var pendingOrders = await _orderRepository.CountByStatusAsync(OrderStatus.Pending, cancellationToken);
        var confirmedOrders = await _orderRepository.CountByStatusAsync(OrderStatus.Confirmed, cancellationToken);
        var processingOrders = await _orderRepository.CountByStatusAsync(OrderStatus.Processing, cancellationToken);
        var shippingOrders = await _orderRepository.CountByStatusAsync(OrderStatus.Shipping, cancellationToken);
        var completedOrders = await _orderRepository.CountByStatusAsync(OrderStatus.Completed, cancellationToken);
        var cancelledOrders = await _orderRepository.CountByStatusAsync(OrderStatus.Cancelled, cancellationToken);

        return new AdminDashboardViewModel
        {
            TotalOrders = await _orderRepository.CountAllAsync(cancellationToken),
            PendingOrders = pendingOrders,
            ConfirmedOrders = confirmedOrders,
            ProcessingOrders = processingOrders,
            ShippingOrders = shippingOrders,
            CompletedOrders = completedOrders,
            CancelledOrders = cancelledOrders,
            MonthlyRevenue = await _reportRepository.GetCompletedRevenueAsync(
                ShopClock.StartOfDayUtc(monthStart),
                ShopClock.StartOfDayUtc(monthStart.AddMonths(1)),
                cancellationToken),
            DailyChartLabels = chartDates.Select(date => date.ToString("dd/MM", System.Globalization.CultureInfo.InvariantCulture)).ToList(),
            DailyOrderCounts = chartDates.Select(date => placedByDay.GetValueOrDefault(date)).ToList(),
            DailyCompletedRevenue = chartDates.Select(date => revenueByDay.GetValueOrDefault(date)).ToList(),
            StatusChartValues = [pendingOrders, confirmedOrders, processingOrders, shippingOrders, completedOrders, cancelledOrders],
            RecentOrders = recentOrders.Select(ToManagementRow).ToList()
        };
    }

    public async Task<OrderManagementListViewModel> GetManagementOrdersAsync(
        OrderStatus? status,
        string? search,
        CancellationToken cancellationToken = default)
    {
        var orders = await _orderRepository.GetForManagementAsync(status, search, cancellationToken);
        return new OrderManagementListViewModel
        {
            Status = status,
            Search = search,
            Orders = orders.Select(ToManagementRow).ToList(),
            StatusCounts = await _orderRepository.CountByStatusAsync(search, cancellationToken)
        };
    }

    public async Task<OrderManagementDetailsViewModel?> GetManagementOrderDetailsAsync(
        int orderId,
        CancellationToken cancellationToken = default)
    {
        var order = await _orderRepository.GetDetailsForManagementAsync(orderId, cancellationToken);
        if (order is null)
        {
            return null;
        }

        return new OrderManagementDetailsViewModel
        {
            Id = order.Id,
            OrderCode = order.OrderCode,
            Status = order.Status,
            StatusText = GetStatusText(order.Status),
            PaymentMethod = order.PaymentMethod,
            PaymentStatus = order.PaymentStatus,
            PaidAt = order.PaidAt,
            DeliveredAt = order.DeliveredAt,
            RefundedAt = order.RefundedAt,
            RefundReference = order.RefundReference,
            CreatedAt = order.CreatedAt,
            CustomerName = order.UserId is null ? "Khách vãng lai (không có tài khoản)" : order.User?.FullName ?? order.User?.UserName ?? "Khách hàng",
            CustomerAccountPhone = order.UserId is null ? string.Empty : order.User?.PhoneNumber ?? order.User?.UserName ?? string.Empty,
            CustomerEmail = order.UserId is null ? order.CustomerEmail : order.User?.Email,
            IsGuestOrder = order.UserId is null,
            AwaitingEmailConfirmation = order.AwaitingEmailConfirmation,
            RecipientName = order.RecipientName ?? string.Empty,
            RecipientPhone = order.RecipientPhone ?? string.Empty,
            ShippingAddress = order.ShippingAddress ?? string.Empty,
            ShippingLatitude = order.ShippingLatitude,
            ShippingLongitude = order.ShippingLongitude,
            Note = order.Note,
            ShippingFee = order.ShippingFee,
            TotalAmount = order.TotalAmount,
            Items = order.OrderItems.Select(ToLine).ToList(),
            AvailableStatuses = GetAvailableStatuses(order.Status),
            PaymentDeadline = PaymentDeadlineFor(order)
        };
    }

    /// <summary>
    /// Moves an order one step forward in the fulfilment flow, or cancels it.
    /// Admin and staff have the same rights: an order can be cancelled until it is handed to the courier.
    /// </summary>
    public async Task UpdateOrderStatusAsync(
        int orderId,
        OrderStatus nextStatus,
        string? cancelReason,
        string actorName,
        CancellationToken cancellationToken = default)
    {
        var updated = await _unitOfWork.ExecuteInTransactionAsync(async token =>
        {
            var order = await _orderRepository.GetDetailsForManagementAsync(orderId, token)
                ?? throw new KeyNotFoundException("Không tìm thấy đơn hàng.");

            if (!GetAvailableStatuses(order.Status).Contains(nextStatus))
            {
                throw new InvalidOperationException("Không thể chuyển đơn hàng sang trạng thái đã chọn.");
            }

            if (order.PaymentMethod == PaymentMethod.VnPay
                && order.PaymentStatus != PaymentStatus.Paid
                && nextStatus != OrderStatus.Cancelled)
            {
                throw new InvalidOperationException("Đơn hàng VNPAY cần được thanh toán trước khi cửa hàng xử lý.");
            }

            if (order.AwaitingEmailConfirmation && nextStatus != OrderStatus.Cancelled)
            {
                throw new InvalidOperationException("Khách vãng lai chưa xác nhận đơn qua email nên cửa hàng chưa xử lý được.");
            }

            var now = DateTime.UtcNow;
            if (nextStatus == OrderStatus.Cancelled)
            {
                await ReleaseReservedStockAsync(order, $"Hoàn kho do hủy đơn hàng {order.OrderCode}", now, token);
                AppendNote(order, string.IsNullOrWhiteSpace(cancelReason)
                    ? $"Cửa hàng đã hủy đơn ({actorName})."
                    : $"Cửa hàng đã hủy đơn ({actorName}). Lý do: {cancelReason.Trim()}");
                MarkRefundPendingIfPaid(order);
            }

            // COD: the courier collects the money on delivery, so a delivered order is a paid order.
            if (nextStatus == OrderStatus.Completed && order.PaymentStatus != PaymentStatus.Paid)
            {
                order.PaymentStatus = PaymentStatus.Paid;
                order.PaidAt = now;
            }

            if (nextStatus == OrderStatus.Completed)
            {
                order.DeliveredAt = now;
            }

            order.Status = nextStatus;
            order.UpdatedAt = now;
            return order;
        }, cancellationToken);

        // After commit: tell the customer (in-site, real time).
        await _notificationService.NotifyOrderStatusChangedAsync(
            updated.Id, updated.OrderCode, updated.UserId, updated.Status,
            updated.PaymentStatus == PaymentStatus.Paid ? 0m : updated.TotalAmount,
            nextStatus == OrderStatus.Cancelled ? cancelReason : null,
            cancellationToken);

        if (updated.PaymentStatus == PaymentStatus.RefundPending)
        {
            await NotifyRefundPendingAsync(updated, $"Cửa hàng ({actorName}) đã hủy đơn đã thanh toán VNPAY.", cancellationToken);
        }
    }

    public async Task<BulkOrderUpdateResult> AdvanceOrdersAsync(
        IReadOnlyCollection<int> orderIds,
        string actorName,
        CancellationToken cancellationToken = default)
    {
        var result = new BulkOrderUpdateResult();
        foreach (var orderId in orderIds.Distinct())
        {
            var order = await _orderRepository.GetByIdAsync(orderId, cancellationToken);
            if (order is null)
            {
                continue;
            }

            if (NextForwardStatus(order.Status) is not { } next)
            {
                result.Failed.Add($"{order.OrderCode}: đơn đã kết thúc");
                continue;
            }

            try
            {
                await UpdateOrderStatusAsync(orderId, next, null, actorName, cancellationToken);
                result.Updated.Add(order.OrderCode);
            }
            catch (InvalidOperationException exception)
            {
                result.Failed.Add($"{order.OrderCode}: {exception.Message}");
            }
        }

        return result;
    }

    #endregion

    #region Helpers

    private Task SendGuestConfirmationEmailAsync(Order order, CancellationToken cancellationToken) =>
        _mailer.QueueGuestOrderEmailAsync(order.Id,
            $"Xác nhận đơn hàng {order.OrderCode}",
            $"Cảm ơn bạn đã đặt hàng: {order.OrderItems.Sum(item => item.Quantity)} sản phẩm, tổng {order.TotalAmount:N0} ₫, thanh toán khi nhận hàng, "
                + $"giao tới {order.ShippingAddress}. Vui lòng bấm nút bên dưới trong {(int)_onlinePaymentTimeout.TotalMinutes} phút để xác nhận; "
                + "quá hạn đơn sẽ tự hủy. Nếu bạn không đặt đơn này, hãy bỏ qua email.",
            GuestOrderLink.Confirm,
            cancellationToken);

    /// <summary>Trimmed, lower-cased email, or null when it is empty or not an email address.</summary>
    private static string? NormalizeEmail(string? email)
    {
        var value = email?.Trim().ToLowerInvariant();
        return string.IsNullOrEmpty(value) || value.Length > 256 || !new System.ComponentModel.DataAnnotations.EmailAddressAttribute().IsValid(value)
            ? null
            : value;
    }

    private async Task NotifyStaffOfNewOrderAsync(Order order, string paymentText, CancellationToken cancellationToken)
    {
        await _notificationService.NotifyStaffAsync(
            $"Đơn hàng mới {order.OrderCode}",
            $"{order.RecipientName} · {order.OrderItems.Sum(item => item.Quantity)} sản phẩm · {order.TotalAmount:N0} ₫ ({paymentText}). Đang chờ xác nhận.",
            $"/Staff/Orders/Details/{order.Id}",
            cancellationToken);
    }

    /// <summary>
    /// Cancelling an order whose money the shop already holds (paid online) creates a refund the shop owes.
    /// A COD order is only marked paid on delivery, so it can never be paid and cancelled.
    /// </summary>
    private static void MarkRefundPendingIfPaid(Order order)
    {
        if (order.PaymentStatus == PaymentStatus.Paid)
        {
            order.PaymentStatus = PaymentStatus.RefundPending;
            AppendNote(order, $"Đơn đã thanh toán {order.TotalAmount:N0} ₫ nên cần hoàn tiền cho khách.");
        }
    }

    /// <summary>Tells staff a refund is due and the customer that their money will be returned.</summary>
    private async Task NotifyRefundPendingAsync(Order order, string reason, CancellationToken cancellationToken)
    {
        await _notificationService.NotifyStaffAsync(
            $"Cần hoàn tiền đơn {order.OrderCode}",
            $"{reason} Hoàn {order.TotalAmount:N0} ₫ cho khách qua VNPAY rồi bấm \"Đã hoàn tiền\" trong chi tiết đơn.",
            $"/Staff/Orders/Details/{order.Id}",
            cancellationToken);

        await _notificationService.NotifyCustomerAboutOrderAsync(
            order.Id,
            order.UserId,
            $"Đơn hàng {order.OrderCode} sẽ được hoàn tiền",
            $"Đơn hàng đã hủy nhưng bạn đã thanh toán {order.TotalAmount:N0} ₫ qua VNPAY. "
                + "Cửa hàng sẽ hoàn lại toàn bộ số tiền và báo cho bạn khi đã hoàn xong.",
            cancellationToken);
    }

    private static bool IsAwaitingOnlinePayment(Order order) =>
        order.PaymentMethod == PaymentMethod.VnPay
        && order.PaymentStatus != PaymentStatus.Paid
        && order.Status == OrderStatus.Pending;

    private DateTime? PaymentDeadlineFor(Order order) =>
        IsAwaitingOnlinePayment(order) ? order.CreatedAt + _onlinePaymentTimeout : null;

    /// <summary>The next step of the fulfilment flow (never Cancelled), or null for a finished order.</summary>
    private static OrderStatus? NextForwardStatus(OrderStatus current) =>
        GetAvailableStatuses(current)
            .Where(status => status != OrderStatus.Cancelled)
            .Select(status => (OrderStatus?)status)
            .FirstOrDefault();

    private static OrderLineViewModel ToLine(OrderItem item) => new()
    {
        ProductName = item.ProductName,
        SKU = item.SKU,
        UnitPrice = item.UnitPrice,
        Quantity = item.Quantity,
        LineTotal = item.TotalPrice
    };

    private static OrderManagementRowViewModel ToManagementRow(Order order)
    {
        return new OrderManagementRowViewModel
        {
            Id = order.Id,
            OrderCode = order.OrderCode,
            CustomerName = order.RecipientName ?? order.User?.FullName ?? order.User?.UserName ?? "Khách hàng",
            CustomerPhone = order.RecipientPhone ?? string.Empty,
            CreatedAt = order.CreatedAt,
            Status = order.Status,
            StatusText = GetStatusText(order.Status),
            PaymentMethod = order.PaymentMethod,
            PaymentStatus = order.PaymentStatus,
            TotalAmount = order.TotalAmount,
            NextStatus = NextForwardStatus(order.Status),
            AwaitingOnlinePayment = IsAwaitingOnlinePayment(order),
            AwaitingEmailConfirmation = order.AwaitingEmailConfirmation,
            IsGuestOrder = order.UserId is null
        };
    }

    private static string GetStatusText(OrderStatus status)
    {
        return status switch
        {
            OrderStatus.Pending => "Chờ xác nhận",
            OrderStatus.Confirmed => "Đã xác nhận",
            OrderStatus.Processing => "Đang xử lý",
            OrderStatus.Shipping => "Đang giao",
            OrderStatus.Completed => "Đã giao thành công",
            OrderStatus.Cancelled => "Đã hủy",
            _ => "Không xác định"
        };
    }

    /// <summary>
    /// Next step of the fulfilment flow, plus cancellation while the order has not left the shop.
    /// </summary>
    private static IReadOnlyList<OrderStatus> GetAvailableStatuses(OrderStatus current) => current switch
    {
        OrderStatus.Pending => [OrderStatus.Confirmed, OrderStatus.Cancelled],
        OrderStatus.Confirmed => [OrderStatus.Processing, OrderStatus.Cancelled],
        OrderStatus.Processing => [OrderStatus.Shipping, OrderStatus.Cancelled],
        OrderStatus.Shipping => [OrderStatus.Completed],
        _ => []
    };

    /// <summary>A customer may cancel only an order the shop has not confirmed yet.</summary>
    private static bool CanCustomerCancel(Order order) => order.Status == OrderStatus.Pending;

    private static void AppendNote(Order order, string line)
    {
        var note = string.IsNullOrWhiteSpace(order.Note) ? line : $"{order.Note}\n{line}";
        order.Note = note.Length > 1000 ? note[..1000] : note;
    }

    private async Task ReleaseReservedStockAsync(
        Order order,
        string note,
        DateTime now,
        CancellationToken cancellationToken)
    {
        // StockReleasedAt makes the restock idempotent: an order never returns its items to stock twice.
        if (order.StockReleasedAt.HasValue)
        {
            return;
        }

        foreach (var item in order.OrderItems)
        {
            var variant = item.ProductVariant
                ?? throw new InvalidOperationException("Không tìm thấy phiên bản sản phẩm để hoàn tồn kho.");
            variant.StockQuantity += item.Quantity;
            await _inventoryTransactionRepository.AddAsync(new InventoryTransaction
            {
                ProductVariantId = variant.Id,
                Type = InventoryTransactionType.OrderCancelRestock,
                Quantity = item.Quantity,
                Note = note,
                CreatedAt = now
            }, cancellationToken);
        }

        order.StockReleasedAt = now;
    }

    #endregion
}
