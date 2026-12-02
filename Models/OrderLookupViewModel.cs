using System.ComponentModel.DataAnnotations;

namespace PopPop.Models;

/// <summary>Order lookup for guests (<c>/tra-cuu-don</c>): the link to the order is sent to the order email.</summary>
public sealed class OrderLookupViewModel
{
    [Required(ErrorMessage = "Vui lòng nhập mã đơn hàng.")]
    [StringLength(50)]
    [Display(Name = "Mã đơn hàng")]
    public string OrderCode { get; set; } = string.Empty;

    [Required(ErrorMessage = "Vui lòng nhập email đã dùng khi đặt hàng.")]
    [EmailAddress(ErrorMessage = "Email không hợp lệ.")]
    [StringLength(256)]
    [Display(Name = "Email đặt hàng")]
    public string Email { get; set; } = string.Empty;

    /// <summary>The request was handled: show the neutral "check your email" message.</summary>
    public bool Sent { get; set; }
}
