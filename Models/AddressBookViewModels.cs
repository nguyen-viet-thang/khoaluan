using System.ComponentModel.DataAnnotations;

namespace PopPop.Models;

/// <summary>Add/edit form for an address-book entry (also the shape the checkout copies from).</summary>
public sealed class AddressInputModel
{
    public int? Id { get; set; }

    [Required(ErrorMessage = "Vui lòng đặt tên cho địa chỉ.")]
    [StringLength(50, ErrorMessage = "Tên địa chỉ tối đa {1} ký tự.")]
    [Display(Name = "Tên gợi nhớ")]
    public string Label { get; set; } = "Nhà riêng";

    [Required(ErrorMessage = "Vui lòng nhập tên người nhận.")]
    [StringLength(256, MinimumLength = 2, ErrorMessage = "Tên người nhận phải từ 2 đến 256 ký tự.")]
    [Display(Name = "Người nhận")]
    public string RecipientName { get; set; } = string.Empty;

    [Required(ErrorMessage = "Vui lòng nhập số điện thoại.")]
    [RegularExpression(@"^\s*(0|\+84[\s.]?)[35789](?:[\s.]?\d){8}\s*$",
        ErrorMessage = "Số điện thoại phải là số di động Việt Nam hợp lệ (VD: 0901234567).")]
    [Display(Name = "Số điện thoại")]
    public string PhoneNumber { get; set; } = string.Empty;

    [Required(ErrorMessage = "Vui lòng nhập địa chỉ.")]
    [StringLength(500, MinimumLength = 10,
        ErrorMessage = "Vui lòng ghi rõ địa chỉ: số nhà, đường, phường/xã, quận/huyện, tỉnh/thành phố.")]
    [Display(Name = "Địa chỉ")]
    public string AddressLine { get; set; } = string.Empty;

    /// <summary>Map pin, posted as invariant text ("10.776900") so the server culture never changes its meaning.</summary>
    [StringLength(20)]
    public string? Latitude { get; set; }

    [StringLength(20)]
    public string? Longitude { get; set; }

    [Display(Name = "Đặt làm địa chỉ mặc định")]
    public bool IsDefault { get; set; }
}

public sealed class AddressViewModel
{
    public int Id { get; init; }
    public required string Label { get; init; }
    public required string RecipientName { get; init; }
    public required string PhoneNumber { get; init; }
    public required string AddressLine { get; init; }
    public double? Latitude { get; init; }
    public double? Longitude { get; init; }
    public bool IsDefault { get; init; }
    public bool HasLocation => Latitude.HasValue && Longitude.HasValue;
}

public static class Coordinates
{
    /// <summary>Both values parsed (invariant culture) and in range, otherwise (null, null).</summary>
    public static (double? Latitude, double? Longitude) Parse(string? latitude, string? longitude)
    {
        const System.Globalization.NumberStyles style = System.Globalization.NumberStyles.Float;
        var culture = System.Globalization.CultureInfo.InvariantCulture;
        return double.TryParse(latitude, style, culture, out var lat) && double.TryParse(longitude, style, culture, out var lng)
            && lat is >= -90 and <= 90 && lng is >= -180 and <= 180
                ? (Math.Round(lat, 6), Math.Round(lng, 6))
                : (null, null);
    }

    public static string? Format(double? value) =>
        value?.ToString("0.######", System.Globalization.CultureInfo.InvariantCulture);
}

public static class MapLinks
{
    /// <summary>Opens the exact spot in Google Maps (what couriers in Vietnam use).</summary>
    public static string Google(double latitude, double longitude) =>
        string.Create(System.Globalization.CultureInfo.InvariantCulture, $"https://www.google.com/maps/search/?api=1&query={latitude:0.######},{longitude:0.######}");
}

/// <summary>Ids of the inputs the map picker fills (hidden latitude/longitude and the visible address field).</summary>
public sealed record MapPickerOptions(string LatitudeInputId, string LongitudeInputId, string AddressInputId);
