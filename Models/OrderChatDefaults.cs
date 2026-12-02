namespace PopPop.Models;

/// <summary>Quick replies offered above the order chat box (they only fill the text box).</summary>
public static class OrderChatDefaults
{
    public static IReadOnlyList<string> CustomerQuickReplies { get; } =
    [
        "Khi nào đơn của tôi được giao?",
        "Tôi muốn đổi địa chỉ nhận hàng.",
        "Tôi muốn đổi sản phẩm hoặc số lượng.",
        "Vui lòng gọi lại cho tôi."
    ];

    public static IReadOnlyList<string> StaffQuickReplies { get; } =
    [
        "Cửa hàng đã nhận được yêu cầu, nhân viên sẽ xử lý ngay.",
        "Đơn của bạn đang được chuẩn bị và sẽ giao sớm nhất.",
        "Cửa hàng đã giao đơn cho đơn vị vận chuyển.",
        "Nhân viên sẽ gọi lại cho bạn trong ít phút."
    ];

    /// <summary>Same chat, opened from a warranty / exchange claim page.</summary>
    public static IReadOnlyList<string> ClaimCustomerQuickReplies { get; } =
    [
        "Khi nào yêu cầu của tôi được duyệt?",
        "Tôi đã gửi sản phẩm về cửa hàng.",
        "Tôi muốn mang sản phẩm đến cửa hàng.",
        "Vui lòng gọi lại cho tôi."
    ];

    public static IReadOnlyList<string> ClaimStaffQuickReplies { get; } =
    [
        "Cửa hàng đã nhận được yêu cầu và đang xem minh chứng.",
        "Bạn vui lòng gửi thêm video quay rõ chỗ lỗi.",
        "Cửa hàng đã nhận được sản phẩm và đang kiểm tra.",
        "Sản phẩm đang được hãng thẩm định, cửa hàng sẽ báo ngay khi có kết quả."
    ];
}
