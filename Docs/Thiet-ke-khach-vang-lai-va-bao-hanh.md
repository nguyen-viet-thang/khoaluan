# Thiết kế: mua hàng không cần tài khoản (khách vãng lai) và tinh gọn quản lý bảo hành

Tài liệu phân tích dựa trên mã nguồn hiện tại (nhánh `thang`). Mỗi mục ghi rõ: **hiện trạng → thiếu gì → xây dựng thế nào**.

---

## 1. Hiện trạng

| Chức năng | Khách vãng lai | Khách có tài khoản | Ghi chú trong code |
|---|---|---|---|
| Xem / tìm sản phẩm, tư vấn | Có | Có | `ProductsController`, `AdvisorController` là `[AllowAnonymous]` |
| Giỏ hàng | **Không** | Có | `CartController` `[Authorize]`, `Cart.UserId` bắt buộc |
| Đặt hàng, thanh toán | **Không** | Có | `OrdersController` `[Authorize]`, `Order.UserId` bắt buộc |
| Theo dõi / hủy đơn | **Không** | Có | Kiểm tra `order.UserId == userId` |
| Chat theo đơn | **Không** | Có | `OrderMessage.SenderUserId` bắt buộc |
| Gửi yêu cầu bảo hành | **Không** | Có | `ClaimsController` `[Authorize]`, `WarrantyClaim.UserId` bắt buộc |
| Nhận thông báo | **Không** | Có (trong web + SignalR) | Đơn hàng/bảo hành **không gửi email** — email chỉ dùng cho Identity |

---

## 2. Chức năng hệ thống CHƯA có

| # | Chức năng thiếu | Mức cần thiết |
|---|---|---|
| T1 | Giỏ hàng cho khách chưa đăng nhập (lưu theo cookie) + gộp giỏ khi đăng nhập | Bắt buộc cho guest checkout |
| T2 | Đặt hàng không cần tài khoản (lưu thông tin liên hệ + email trên đơn) | Bắt buộc |
| T3 | Xác nhận đơn COD của khách vãng lai qua email (chống đơn ảo) + tự hủy nếu không xác nhận | Bắt buộc |
| T4 | Tra cứu đơn bằng **mã đơn + email → link/OTP gửi về email** | Bắt buộc |
| T5 | Gửi email theo trạng thái đơn và bảo hành (khách vãng lai không có thông báo trong web) | Bắt buộc |
| T6 | Bảo hành cho đơn của khách vãng lai (qua phiên tra cứu đã xác minh) | Bắt buộc |
| T7 | Gắn đơn cũ vào tài khoản khi khách vãng lai đăng ký bằng cùng email | Nên có |
| T8 | Nhân viên tạo yêu cầu bảo hành **tại quầy** thay khách (tra theo mã đơn) | **Bỏ** — đề tài là quản lý bán hàng trực tuyến; yêu cầu bảo hành chỉ gửi online |
| T9 | Lưu **ngày giao hàng thực tế** (`DeliveredAt`) trên đơn | **Lỗi hiện tại — sửa trước** (xem mục 5.1) |

---

## 3. Xây dựng mua hàng không cần tài khoản

### 3.1. Thay đổi dữ liệu (1 migration `AddGuestCheckout`)

| Bảng | Thay đổi | Lý do |
|---|---|---|
| `Carts` | `UserId` → nullable; thêm `GuestToken` (string 64, unique, nullable) | Giỏ của khách vãng lai gắn với cookie |
| `Orders` | `UserId` → nullable; thêm `CustomerEmail` (bắt buộc với đơn khách vãng lai) | Đơn không thuộc tài khoản nào |
| `Orders` | thêm `AccessTokenHash` (SHA-256 của mã truy cập ngẫu nhiên) | Link xem đơn gửi qua email, không lưu mã gốc |
| `Orders` | thêm `ConfirmedByEmailAt` (DateTime?) | Đơn COD của khách vãng lai đã được xác nhận qua email chưa |
| `Orders` | thêm `DeliveredAt` (DateTime?) | Sửa lỗi T9, dùng cho hạn bảo hành và báo cáo |
| `WarrantyClaims` | `UserId` → nullable | Yêu cầu bảo hành của đơn khách vãng lai |
| `OrderMessages`, `WarrantyClaimHistory`, `WarrantyClaimMedia` | `SenderUserId` / `ActorUserId` / `UploadedByUserId` → nullable (null = khách vãng lai) | Ghi nhận thao tác của người không có tài khoản |

Quy tắc: **đơn có `UserId` → quyền theo tài khoản; đơn `UserId = null` → quyền theo phiên tra cứu đã xác minh email.**

### 3.2. Giỏ hàng (T1)

- `CartController` bỏ `[Authorize]`. `CartService` nhận một **chủ giỏ** `CartOwner(UserId?, GuestToken?)` thay cho `userId`.
- Khách chưa đăng nhập: tạo cookie `pp_cart` (token ngẫu nhiên 32 byte, HttpOnly, SameSite=Lax, 30 ngày; `Models/GuestCartCookie`) khi thêm sản phẩm lần đầu. Bảng `Carts`: `UserId` thành nullable, thêm `GuestToken`, ràng buộc `CK_Carts_Owner` (đúng một trong hai), index unique có lọc cho từng cột.
- Khi đăng nhập: `CartService.MergeGuestCartAsync(guestToken, userId)` cộng dồn số lượng (giới hạn theo tồn kho), xóa giỏ khách, xóa cookie. Gọi trong `ConfigureApplicationCookie` → `Events.OnSignedIn` (mọi kiểu đăng nhập, bỏ qua Admin/Staff). Nếu tài khoản chưa có giỏ thì giỏ khách được chuyển thẳng sang tài khoản.
- Header badge (`HeaderBadgeService.GetGuestCartQuantityAsync`) đếm giỏ theo cookie khi chưa đăng nhập. Trang sản phẩm hiện nút “Thêm vào giỏ hàng” cho mọi người; trang giỏ của khách hiện “Đăng nhập để đặt hàng” (giỏ được giữ lại).
- Dọn rác: giỏ khách không đổi trong 30 ngày bị xóa (hosted service riêng `GuestCartCleanupService`, chạy mỗi ngày).

### 3.3. Đặt hàng (T2, T3)

Trang `Checkout` cho cả hai loại khách:

| Thành phần | Có tài khoản | Khách vãng lai |
|---|---|---|
| Họ tên, SĐT, địa chỉ, ghim bản đồ | Có (điền sẵn từ sổ địa chỉ) | Có (nhập tay) |
| Email | Lấy từ tài khoản | **Bắt buộc nhập** |
| Lưu vào sổ địa chỉ | Có | Ẩn |
| Gợi ý “Đăng nhập để dùng sổ địa chỉ / theo dõi đơn dễ hơn” | — | Hiển thị đầu trang |
| COD | Có | Có, **phải xác nhận qua email** |
| VNPay | Có | Có (thanh toán là bằng chứng, không cần xác nhận email) |

Luồng chống đơn ảo cho COD khách vãng lai:

1. Tạo đơn `Pending`, trừ tồn như hiện tại, gửi email “Xác nhận đơn hàng” chứa link `/don-hang/xac-nhan?code=…&t=…`.
2. Khách bấm link → `ConfirmedByEmailAt = now` → **lúc này mới thông báo nhân viên** (giống đơn VNPay chỉ báo khi đã thanh toán).
3. Nhân viên **không chuyển bước** được đơn chưa xác nhận (thêm điều kiện vào `UpdateOrderStatusAsync`, cạnh điều kiện VNPay chưa trả tiền).
4. Quá `PaymentTimeoutMinutes` (mặc định 30 phút) chưa xác nhận → tự hủy + hoàn kho. **Tái sử dụng** `CancelExpiredOnlinePaymentsAsync` (đổi tên thành `CancelUnconfirmedOrdersAsync`, điều kiện: VNPay chưa trả **hoặc** COD khách vãng lai chưa xác nhận).
5. Giới hạn: tối đa 3 đơn chưa xác nhận / email hoặc SĐT; mỗi IP tối đa 5 lần đặt / 10 phút (`AddRateLimiter` của ASP.NET Core).

`OrderService.PlaceOrderAsync` nhận `CartOwner` + email; không đụng phần trừ kho / transaction hiện có.

### 3.4. Tra cứu và quản lý đơn của khách vãng lai (T4)

- Trang mới **“Tra cứu đơn hàng”** (`/tra-cuu-don`, liên kết ở header + footer): nhập **mã đơn + email**.
- Nếu khớp, gửi email chứa link đăng nhập một lần (hết hạn 30 phút). Trang **luôn** báo “Nếu thông tin đúng, chúng tôi đã gửi link vào email” → không lộ đơn nào tồn tại.
- Mở link → server ghi vào session/cookie ký số danh sách `OrderId` khách được xem (`GuestOrderAccess`, hết hạn 2 giờ).
- Email xác nhận đơn / email trạng thái cũng chứa link riêng của đơn (token dài, chỉ lưu hash) → bấm là xem được, không phải tra cứu lại.

Tạo một dịch vụ quyền dùng chung để khỏi lặp code:

```csharp
public interface IOrderAccessService
{
    // true nếu user đăng nhập là chủ đơn, hoặc phiên tra cứu khách vãng lai có đơn này
    Task<bool> CanAccessAsync(int orderId, ClaimsPrincipal user, CancellationToken ct);
}
```

`OrdersController.Details / Cancel / Pay / SwitchToCod` và toàn bộ `ClaimsController` đổi từ so sánh `UserId` sang `CanAccessAsync`.

Khách vãng lai qua phiên tra cứu **được**: xem đơn, hủy đơn (trước khi giao), thanh toán lại / đổi sang COD, gửi và theo dõi bảo hành.
**Không có**: sổ địa chỉ, lịch sử tất cả đơn, thông báo trong web, chat theo đơn (liên hệ bằng hotline / trả lời email). Lý do: các tính năng này cần danh tính lâu dài, là động lực để khách tạo tài khoản.

### 3.4b. Đã triển khai ở bước 5 (khác thiết kế ban đầu)

- Không lưu `AccessTokenHash`: mọi liên kết (xem đơn, xác nhận COD, tra cứu) là token **ký số, có hạn** của ASP.NET Core Data Protection (`IGuestOrderLinks`): link xem đơn trong email trạng thái 14 ngày, link tra cứu 30 phút, link xác nhận = `PaymentTimeoutMinutes`. Không cần thêm cột.
- Quyền: `IOrderAccessService` trả về `OrderRequester(UserId, GuestGranted)`; cookie ký số `pp_orders` (2 giờ) ghi các đơn khách mà trình duyệt được mở. Trình duyệt đặt đơn được cấp ngay; link trong email cấp cho trình duyệt khác. Quyền khách chỉ áp dụng cho đơn `UserId = null`.
- Link xác nhận mở trang `Orders/Confirm` có nút bấm (POST), để trình quét email không tự xác nhận đơn.
- Đơn khách: ẩn chat (nhân viên gọi điện/email; bảo hành mở ở bước 6); trang nhân viên hiện email, nhãn “khách vãng lai”, khóa chuyển bước khi chưa xác nhận.
- Ràng buộc `CK_Orders_Customer` (đơn phải có `UserId` hoặc `CustomerEmail`). Tối đa 3 đơn COD chưa xác nhận / email hoặc SĐT; rate limiter `guest`: 10 lần / 10 phút / IP cho đặt hàng và tra cứu (tài khoản không bị giới hạn).
- `OnlinePaymentExpiryService` gọi `CancelUnconfirmedOrdersAsync`: hủy cả đơn VNPay chưa trả lẫn đơn COD của khách chưa xác nhận.

### 3.5. Email theo sự kiện (T5) — ĐÃ LÀM cho khách có tài khoản và đơn của khách vãng lai (bước 5)

Đã làm: `ICustomerMailer` (`CustomerMailer`) dùng `IEmailSender` sẵn có, gọi trong `NotificationService`; email vào hàng đợi `EmailQueue` và được gửi nền bởi `EmailQueueService` nên trang không phải chờ máy chủ mail. Khi `Smtp.Host` trống thì chỉ ghi log, giống Identity.

| Sự kiện | Gửi cho |
|---|---|
| Đặt đơn (kèm link xác nhận nếu COD khách vãng lai) | Khách vãng lai |
| Xác nhận / giao hàng / hoàn tất / hủy / hoàn tiền | Khách có tài khoản (đã làm); khách vãng lai (bước 5) |
| Bảo hành: mọi lần đổi trạng thái + lời nhắc / tự đóng | Khách có tài khoản (đã làm); khách vãng lai (đã làm ở bước 6, link xem đơn 14 ngày) |

### 3.6. Gắn đơn cũ vào tài khoản (T7) — ĐÃ LÀM (bước 6)

Khi khách **xác nhận email** tài khoản mới (`ConfirmEmail`), gán `UserId` cho mọi `Order` và `WarrantyClaim` có `UserId = null` và `CustomerEmail` trùng email (so sánh không phân biệt hoa thường). An toàn vì email đã được xác minh.

---

## 4. Bảo hành cho đơn của khách vãng lai (T6) — ĐÃ LÀM (bước 6, xem 4b)

- `Claims/Start`:
  - Đã đăng nhập: giữ nguyên danh sách đơn đã giao.
  - Chưa đăng nhập: hiển thị **form tra cứu đơn (mã đơn + email)** của mục 3.4 → sau khi mở link, vào thẳng `Claims/Create?orderId=…`.
- `WarrantyClaimService`: thay tham số `string userId` bằng một `ClaimActor` (UserId?, tên hiển thị, email). Kiểm tra chủ đơn qua `IOrderAccessService`. Mọi quy tắc nghiệp vụ (cửa sổ báo lỗi, hạn bảo hành, loại lỗi theo danh mục, bắt buộc video, 1 yêu cầu mở/1 dòng hàng) **giữ nguyên**.
- Tải video/ảnh (`Media`): cho phép khi `CanAccessAsync` đúng, vẫn không phục vụ công khai.
- ~~**Tại quầy (T8)**~~: đã làm thử rồi **bỏ** vì nằm ngoài phạm vi đề tài (quản lý bán hàng trực tuyến). Khách luôn gửi yêu cầu trên website và gửi hàng qua vận chuyển.

### 4b. Đã triển khai ở bước 6 (khác thiết kế ban đầu)

- Không thêm `ClaimActor`: dùng lại `OrderRequester` của bước 5 (tài khoản và/hoặc các đơn khách mà trình duyệt được cấp). `OrderRequester.Owns(claim)`: yêu cầu của tài khoản thuộc tài khoản đó; yêu cầu của khách (`UserId = null`) thuộc ai mở được đơn khách đó. Lịch sử / minh chứng của khách ghi `ActorUserId = "guest"`, tên "Khách vãng lai".
- `WarrantyClaims.UserId` cho phép null (migration `AddGuestClaims`); yêu cầu mới lấy `UserId` của đơn.
- `ClaimsController` phía khách là `[AllowAnonymous]`: khách chưa có quyền với đơn được chuyển tới trang tra cứu đơn (mã đơn + email) để nhận link mở đơn, rồi bấm "Yêu cầu bảo hành" ngay trên trang đơn. Yêu cầu của khách vãng lai không có chat; mọi thay đổi trạng thái được gửi email kèm link xem đơn.
- Gắn đơn khi xác nhận email: chỉ gắn đơn khách đã xác nhận (đơn COD còn chờ xác nhận email vẫn là đơn khách và được xác nhận bằng link riêng); tài khoản nhân viên/quản trị không được gắn. Trang xác nhận email báo số đơn đã chuyển vào tài khoản.

---

## 5. Cải tiến quản lý bảo hành

### 5.1. Sửa lỗi ngày giao hàng (ưu tiên cao nhất) — ĐÃ LÀM (migration `AddOrderDeliveredAt`)

Hiện hạn bảo hành tính từ `DeliveredAt(order) = order.PaidAt ?? order.UpdatedAt` (`WarrantyClaimService.cs:630`, `WarrantyClaimRepository.cs:36`). Báo cáo doanh thu cũng dùng cùng công thức (`ReportRepository.cs:31`).

- Đơn **COD**: `PaidAt` được ghi lúc hoàn tất → đúng.
- Đơn **VNPay**: `PaidAt` là **lúc thanh toán**, thường sớm hơn ngày giao vài ngày → hạn báo lỗi khi nhận (vài ngày) và hạn bảo hành **bị tính sớm**, khách có thể mất quyền báo lỗi. Doanh thu theo ngày giao cũng sai ngày.

Cách sửa: thêm `Order.DeliveredAt`, ghi trong `UpdateOrderStatusAsync` khi chuyển sang `Completed`; migration gán dữ liệu cũ `DeliveredAt = PaidAt ?? UpdatedAt` cho đơn COD đã hoàn tất, `UpdatedAt` cho đơn VNPay đã hoàn tất. Đổi 3 chỗ trên sang `DeliveredAt`.

### 5.2. Loại bỏ chức năng thừa — ĐÃ LÀM

| Chức năng | Vì sao thừa | Xử lý |
|---|---|---|
| **Lời nhắn một chiều trong yêu cầu bảo hành** (`Staff/Claims/SendMessage`) | Nhân viên nhắn được nhưng **khách không trả lời được** (khách chỉ trả lời khi bị yêu cầu bổ sung minh chứng). Trong khi đơn hàng đã có **chat hai chiều theo đơn**, cập nhật trực tiếp, mà mỗi yêu cầu bảo hành đều thuộc một đơn | **Đã làm:** bỏ `SendMessage` của bảo hành; trang chi tiết bảo hành (khách + nhân viên) nhúng `_OrderChat` của đơn đó, có câu gợi ý riêng cho bảo hành. Lịch sử bảo hành chỉ còn đổi trạng thái và thông tin gửi hàng |
| ~~Điền sẵn từ đơn gần nhất~~ (`PrefillCheckoutFromLastOrderAsync`) | Xem lại khi làm: **không thừa**. Nó chạy khi khách chưa có địa chỉ lưu (bỏ tích “Lưu địa chỉ”, hoặc tài khoản có đơn từ trước khi có sổ địa chỉ) | **Giữ lại** |
| **Nhân viên tự bấm “Hoàn tất”** khi đang gửi hàng thay thế | Không rõ khi nào bấm: nhân viên không biết khách đã nhận hay chưa, và trùng nút “Đã nhận” của khách | **Đã làm:** nhân viên chỉ bấm “Hoàn tất” khi giao **trực tiếp tại cửa hàng**; gửi qua vận chuyển thì khách bấm “Đã nhận” hoặc **tự hoàn tất sau 7 ngày** (mục 5.3) |

Giữ lại (có trường hợp sử dụng rõ ràng): ghi chú nội bộ (`StaffNote`), nhập lại kho hàng trả còn nguyên (`RestockReturnedItem`, cho trường hợp giao nhầm hàng), trạng thái `SentToBrand`, số serial.

### 5.3. Tự động hóa (hosted service `ClaimAutomationService`, chạy mỗi giờ) — ĐÃ LÀM (mốc thời gian ở `Models/ClaimAutomation.cs`)

| Quy tắc | Hành động |
|---|---|
| `ReturningToCustomer` quá 7 ngày, khách chưa bấm “Đã nhận” | Tự chuyển `Completed`, ghi lịch sử “Hệ thống tự hoàn tất” |
| `NeedMoreInfo` quá 3 ngày | Nhắc khách một lần (thông báo trong web + email) |
| `NeedMoreInfo` quá 7 ngày | Tự hủy, báo khách lý do |
| `Approved` quá 7 ngày khách chưa gửi hàng | Nhắc khách; quá 14 ngày → tự hủy |

### 5.4. Giúp nhân viên xử lý nhanh hơn

- **Hạn xử lý (SLA)**: danh sách yêu cầu hiển thị “chờ bao lâu”, tô đỏ khi `Submitted` quá 48 giờ; sắp xếp mặc định cũ nhất lên trước.
- **Gợi ý cách giải quyết** khi duyệt: lỗi nhận hàng → chỉ “Cửa hàng đổi mới” (đã có); bảo hành → hiển thị sẵn tồn kho, nếu hết hàng thì gợi ý “Gửi hãng”.
- **Trang chi tiết đơn của khách**: mỗi sản phẩm hiện “Còn bảo hành đến dd/MM/yyyy” và nút gửi yêu cầu ngay tại dòng đó → khách không cần qua trang chọn đơn.
- **Báo cáo bảo hành** (Admin → Báo cáo): số yêu cầu theo hãng / loại lỗi, tỉ lệ duyệt, thời gian xử lý trung bình, xuất Excel bằng `XlsxWriter` sẵn có.

---

## 6. Lộ trình triển khai

| Bước | Nội dung | Migration |
|---|---|---|
| 1 | Sửa `DeliveredAt` (5.1) — **đã làm** | `AddOrderDeliveredAt` |
| 2 | Tinh gọn bảo hành: bỏ lời nhắn một chiều → dùng chat theo đơn, tự động hóa (5.2, 5.3) — **đã làm** (giữ lại prefill) | Không |
| 3 | Email theo sự kiện (3.5) — **đã làm**: `CustomerMailer` + hàng đợi `EmailQueueService`, không gửi cho tin nhắn chat | Không |
| 4 | Giỏ hàng khách vãng lai + gộp giỏ (3.2) — **đã làm** (đặt hàng vẫn cần đăng nhập cho tới bước 5) | `AddGuestCart` |
| 5 | Đặt hàng + xác nhận email + tra cứu đơn + `IOrderAccessService` (3.3, 3.4) — **đã làm** (xem 3.4b) | `AddGuestCheckout` |
| 6 | Bảo hành cho khách vãng lai, gắn đơn khi đăng ký (4, 3.6); không làm bảo hành tại quầy — **đã làm** (xem 4b) | `AddGuestClaims` (`WarrantyClaims.UserId` cho phép null) |
| 7 | SLA, báo cáo bảo hành (5.4) | Không |

Sau khi làm xong cần cập nhật: `Views/Shared/_StaffPermissions.cshtml`, `CLAUDE.md`, và tài liệu khóa luận: tác nhân **Khách vãng lai** có thêm *Đặt hàng, Tra cứu đơn, Gửi yêu cầu bảo hành*; BFD, DFD, đặc tả quy trình đặt hàng và bảo hành.

### Rủi ro cần lưu ý

- Đổi `UserId` thành nullable ảnh hưởng mọi truy vấn `order.UserId == userId` và `NotificationService` (không gửi SignalR khi `UserId` null) → rà bằng tìm kiếm `\.UserId`.
- Link trong email phải dùng token ngẫu nhiên đủ dài, chỉ lưu hash, có hạn dùng; không bao giờ cho xem đơn chỉ bằng mã đơn + SĐT.
- Môi trường dev không có SMTP: link xác nhận / tra cứu hiển thị ngay trên trang (giống luồng xác nhận email hiện tại) để kiểm thử được.
