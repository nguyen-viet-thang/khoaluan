# Kịch bản kiểm thử hệ thống end-to-end theo tác nhân – Website PôpPôp

## 1. Giới thiệu

Tài liệu mô tả các kịch bản kiểm thử hệ thống (system testing) dạng **end-to-end** cho phiên bản code mới nhất (nhánh `thang`, sau khi gộp tư vấn sản phẩm, sổ địa chỉ + ghim bản đồ, trao đổi về đơn hàng, hoàn tiền VNPAY, tự cập nhật trang). Mỗi kịch bản (test case) đi trọn một nghiệp vụ trên giao diện web, qua toàn bộ các tầng (giao diện → controller → service → CSDL → thông báo thời gian thực), và kiểm tra kết quả ở mọi nơi dữ liệu thay đổi (màn hình của tác nhân khác, tồn kho, báo cáo).

Mỗi bước gồm: **các bước tái hiện** (thao tác cụ thể, địa chỉ trang, nút bấm), **dữ liệu kiểm thử**, **kết quả mong đợi**, và hai cột người kiểm thử điền khi chạy: **kết quả thực tế** và **trạng thái** (`Pass` / `Fail`).

Kịch bản được tổ chức theo **4 tác nhân** của hệ thống:

| Tác nhân | Viết tắt | Khu vực sử dụng | Số kịch bản |
|:---|:---|:---|:---|
| Khách vãng lai | VL | Trang chủ, `/Products`, `/Advisor`, trang đăng ký / đăng nhập | 4 |
| Khách hàng | KH | Giỏ hàng, thanh toán, `/Orders`, `/Claims`, `/Notifications`, trang tài khoản và sổ địa chỉ | 8 |
| Nhân viên | NV | `/admin/login`, `/Staff/*` | 6 |
| Quản trị viên | QTV | `/admin/login`, `/Admin/*` và toàn bộ `/Staff/*` | 7 |

Mã kịch bản: `E2E-<tác nhân>-<số>`. Cột "Chức năng đáp ứng" chỉ dùng mã FR/CN trong `Docs/Functional-Requirements.md` (CN70 – Thanh toán trực tuyến qua VNPAY theo báo cáo khóa luận). Các tính năng mới chưa có mã riêng (tư vấn sản phẩm, sổ địa chỉ, trao đổi về đơn hàng, hoàn tiền) được gắn với chức năng gần nhất đang có.

## 2. Môi trường và dữ liệu kiểm thử

| Hạng mục | Giá trị |
|:---|:---|
| Ứng dụng | ASP.NET Core 10 MVC, `dotnet run` (http://localhost:5263), môi trường Development |
| CSDL | SQL Server LocalDB `PopPopShop`, đã chạy `dotnet ef database update` (đủ migration và dữ liệu mẫu) |
| Trình duyệt | Chrome và Edge bản mới; mở **2–3 cửa sổ ẩn danh** để đăng nhập đồng thời nhiều tác nhân (kiểm tra thông báo và tự cập nhật trang) |
| Email | `Smtp:Host` để trống → liên kết xác nhận / đặt lại mật khẩu hiện ngay trên trang (Development) |
| VNPAY | Tài khoản **sandbox** VNPAY trong user secrets `Payment:VnPay`; thẻ thử nghiệm theo tài liệu sandbox. Kịch bản hết hạn thanh toán đặt `PaymentTimeoutMinutes = 5` |
| Bản đồ | Có Internet để tải Leaflet, bản đồ OpenStreetMap và tìm địa chỉ Nominatim |
| Dữ liệu mẫu | 9 danh mục, 4 thương hiệu, 46 sản phẩm; đơn đã giao từ `Docs\Seed-DeliveredOrders.ps1`; yêu cầu bảo hành mẫu từ `Docs\Seed-WarrantyClaims.ps1`; video minh chứng `Docs\SampleData\claim-evidence-sample.mp4` |

**Tài khoản kiểm thử** (mọi tài khoản đăng nhập bằng **email**; mật khẩu theo file seed / README, không ghi trong tài liệu):

| Tác nhân | Tài khoản | Ghi chú |
|:---|:---|:---|
| Quản trị viên | `admin@poppop.test` | Đăng nhập tại `/admin/login` |
| Nhân viên | `nhanvien01@poppop.test`, `nhanvien02@poppop.test` | Đăng nhập tại `/admin/login`; SĐT seed `0911222301`, `0911222302` |
| Nhân viên mới | Gmail tạo trong E2E-QTV-03 | Dùng cho E2E-NV-01 |
| Khách hàng | `khach01@poppop.test`, `khach02@poppop.test` | Đăng nhập tại `/login`; đã có đơn đã giao |
| Khách hàng bị khóa | `khach10@poppop.test` | Kiểm tra chặn đăng nhập |
| Khách mới | Email tự tạo trong E2E-VL-04 | Dùng tiếp cho E2E-KH-01, E2E-KH-02 |

**Chuẩn bị trước mỗi vòng:** khôi phục CSDL về trạng thái seed; chọn sẵn 2 sản phẩm thử (**SP-A** giá < 500.000 ₫, **SP-B** giá ≥ 500.000 ₫) và ghi lại tồn kho của phiên bản sẽ mua.

**Quy tắc nghiệp vụ dùng để đối chiếu** (lấy từ code):

- Phí vận chuyển 30.000 ₫, miễn phí khi tạm tính từ 500.000 ₫.
- Trạng thái đơn: Chờ xác nhận → Đã xác nhận → Đang xử lý → Đang giao → Đã giao thành công. Nút chuyển bước ở trang nhân viên: "Xác nhận", "Chuẩn bị hàng", "Giao vận chuyển", "Đã giao xong". Khách chỉ tự hủy khi **Chờ xác nhận**; nhân viên / quản trị viên hủy được ở Chờ xác nhận, Đã xác nhận, Đang xử lý (không hủy khi Đang giao). Hủy đơn bắt buộc lý do và hoàn lại tồn kho.
- Đơn COD chuyển **Đã thanh toán** khi giao thành công. Đơn VNPAY: mỗi lần thanh toán là một giao dịch mới; chưa thanh toán thì hiện "Chờ thanh toán VNPAY", cửa hàng không xử lý tiếp được (chỉ hủy) và nhân viên chỉ nhận thông báo khi đơn đã thanh toán; quá hạn `PaymentTimeoutMinutes` thì tự hủy và hoàn kho; khách đổi được sang COD khi chưa trả. Đơn VNPAY đã thanh toán mà bị hủy → **Chờ hoàn tiền**; nhân viên hoàn tiền thủ công rồi nhập mã giao dịch → **Đã hoàn tiền**.
- Sổ địa chỉ: tối đa 10 địa chỉ, luôn có đúng 1 địa chỉ mặc định.
- Trao đổi về đơn hàng: mỗi đơn một luồng tin nhắn giữa khách và nhân viên; tin nhắn không được trống, tối đa 1.000 ký tự.
- Yêu cầu bảo hành: Đã gửi → (Cần bổ sung) → Đã duyệt → Đã nhận hàng → (Gửi hãng – chỉ loại Bảo hành) → Đang gửi trả → Hoàn tất; Từ chối / Cần bổ sung bắt buộc ghi chú; duyệt khi chưa cấu hình địa chỉ cửa hàng bắt buộc ghi chú; bắt buộc ≥ 1 video minh chứng.

## 3. Tiêu chí đạt

- Mỗi bước: **Kết quả thực tế** khớp hoàn toàn **Kết quả mong đợi** → ghi `Pass`; khác bất kỳ điểm nào → ghi `Fail`, mô tả cái thấy được ở cột Kết quả thực tế và lập phiếu lỗi. Để trống = chưa chạy.
- Kịch bản (test case) **Pass** khi tất cả các bước Pass và hậu điều kiện được kiểm tra đúng; có một bước Fail thì kịch bản **Fail**.
- Kết thúc vòng kiểm thử khi 100% kịch bản đã chạy, không còn lỗi mức Nghiêm trọng / Cao đang mở.
- Mức độ lỗi: **Nghiêm trọng** (sai tiền, tồn kho, trạng thái đơn; lộ dữ liệu hoặc vượt quyền) · **Cao** (luồng chính không thực hiện được) · **Trung bình** (sai thông báo, sai hiển thị có cách khắc phục) · **Thấp** (giao diện, chính tả).

---

## 4. Kịch bản của Khách vãng lai

### E2E-VL-01: Tra cứu và xem sản phẩm

- **Chức năng đáp ứng:** FR06, FR07, FR08, FR09, FR10 (CN10 – Xem trang chủ; CN11 – Xem danh sách sản phẩm; CN12 – Lọc và sắp xếp sản phẩm; CN13 – Lọc sản phẩm theo thông số kỹ thuật; CN14 – Tìm kiếm sản phẩm; CN15 – Xem chi tiết sản phẩm)
- **Tác nhân:** Khách vãng lai
- **Tiền điều kiện:** Chưa đăng nhập; catalog mẫu đang hoạt động.

| Bước | Các bước tái hiện | Dữ liệu | Kết quả mong đợi | Kết quả thực tế | Trạng thái |
|:---|:---|:---|:---|:---|:---|
| 1 | Mở trình duyệt ẩn danh, vào `http://localhost:5263/` | – | Hiện banner, danh mục, thương hiệu, sản phẩm mới / bán chạy lấy từ CSDL; không có sản phẩm đang ẩn | | |
| 2 | Rê chuột vào menu danh mục ở đầu trang, bấm một danh mục | "Vợt cầu lông" | Chuyển tới `/Products` đã lọc sẵn theo danh mục, chỉ có vợt | | |
| 3 | Ở cột bộ lọc, tick thương hiệu và nhập khoảng giá → Lọc | Yonex; 1.000.000 – 3.000.000 ₫ | Chỉ còn vợt Yonex trong khoảng giá; số lượng ở từng bộ lọc cập nhật đúng | | |
| 4 | Đổi ô sắp xếp sang "Giá tăng dần", sau đó "Tên A–Z" | – | Thứ tự danh sách thay đổi đúng tiêu chí | | |
| 5 | Tick 2 giá trị cùng một thông số và 1 giá trị của thông số khác | Trọng lượng 3U, 4U; Độ cứng "Cứng" | Kết quả = (3U **hoặc** 4U) **và** Cứng | | |
| 6 | Gõ từ khóa vào ô tìm kiếm ở đầu trang, chờ gợi ý, bấm Tìm | "astrox" | Gợi ý hiện ngay khi gõ; danh sách kết quả khớp từ khóa | | |
| 7 | Tìm từ khóa không tồn tại | "xyz123" | Thông báo không có kết quả, không lỗi hệ thống | | |
| 8 | Bấm vào một sản phẩm ở bước 6, chọn lần lượt các phiên bản | – | Hiện ảnh, mô tả, phiên bản, giá, tình trạng còn hàng, thông số kỹ thuật; đổi phiên bản thì giá và tồn kho đổi theo | | |
| 9 | Gõ trực tiếp địa chỉ chi tiết một sản phẩm không tồn tại | `/Products/Details/999999` | Trang không tìm thấy (404), không lỗi hệ thống | | |

- **Hậu điều kiện:** Không có dữ liệu nào thay đổi; người dùng xem được đầy đủ thông tin sản phẩm mà không cần đăng nhập.

### E2E-VL-02: Tư vấn chọn vợt và tư vấn sản phẩm

- **Chức năng đáp ứng:** FR07, FR10 (CN11 – Xem danh sách sản phẩm; CN12 – Lọc và sắp xếp sản phẩm; CN15 – Xem chi tiết sản phẩm)
- **Tác nhân:** Khách vãng lai
- **Tiền điều kiện:** Chưa đăng nhập; trình duyệt chưa có cookie `pp_player`; catalog có thông số "Điểm cân bằng", "Độ cứng thân", "Trọng lượng".

| Bước | Các bước tái hiện | Dữ liệu | Kết quả mong đợi | Kết quả thực tế | Trạng thái |
|:---|:---|:---|:---|:---|:---|
| 1 | Bấm "Tư vấn sản phẩm" ở đầu trang | `/Advisor` | Trang tư vấn hiện các thẻ: Tư vấn chọn vợt, giày, trang phục, quả cầu, cước, quấn cán, túi, phụ kiện, trọn bộ | | |
| 2 | Bấm "Tư vấn chọn vợt", bỏ qua một câu bắt buộc rồi bấm "Xem gợi ý" | Chỉ chọn trình độ | Báo cần trả lời câu còn thiếu; chưa hiện kết quả | | |
| 3 | Trả lời đủ 4 câu (trình độ, lối chơi, cổ tay, ngân sách), bấm "Xem gợi ý" | Mới chơi; Phòng thủ; Yếu; ≤ 1.500.000 ₫ | Danh sách vợt hiện ngay **không tải lại trang**; mỗi vợt có điểm phù hợp (%) và các lý do; giá đều trong ngân sách | | |
| 4 | Chọn thêm thương hiệu yêu thích | Yonex | Vợt Yonex được ưu tiên lên trên; địa chỉ trang chứa các câu trả lời | | |
| 5 | Tải lại trang (F5) | – | Câu trả lời và kết quả vẫn giữ nguyên | | |
| 6 | Bấm vào vợt đầu tiên trong kết quả | – | Trang chi tiết có khung "Vợt này có hợp với bạn không?" với điểm và lý do; phiên bản gợi ý được chọn sẵn | | |
| 7 | Quay lại tư vấn, bấm "Làm lại từ đầu" | – | Các câu trả lời bị xóa; trang chi tiết vợt không còn khung phù hợp | | |
| 8 | Ở trang `/Advisor`, mở "Giày", trả lời các câu hỏi | Size, mục đích | Kết quả chỉ gồm giày, có câu giải thích theo tiêu chí đã chọn | | |
| 9 | Mở chi tiết một đôi giày | – | Có liên kết sang trang tư vấn giày | | |
| 10 | Gõ chủ đề tư vấn không tồn tại | `/Advisor/Topic/khong-co` | Trang không tìm thấy (404) | | |

- **Hậu điều kiện:** Khách được gợi ý sản phẩm phù hợp với nhu cầu mà không cần đăng nhập; không có dữ liệu nào trong CSDL thay đổi.

### E2E-VL-03: Bị chặn ở chức năng cần đăng nhập

- **Chức năng đáp ứng:** FR02, FR11 (CN16 – Thêm sản phẩm vào giỏ hàng; CN04 – Đăng nhập)
- **Tác nhân:** Khách vãng lai
- **Tiền điều kiện:** Chưa đăng nhập; đang ở trang chi tiết SP-A.

| Bước | Các bước tái hiện | Dữ liệu | Kết quả mong đợi | Kết quả thực tế | Trạng thái |
|:---|:---|:---|:---|:---|:---|
| 1 | Chọn phiên bản, bấm "Thêm vào giỏ" | SP-A, số lượng 1 | Chuyển sang trang đăng nhập `/login` | | |
| 2 | Đăng nhập bằng số điện thoại thay vì email | `0901234501` | Báo "Vui lòng nhập email hợp lệ."; không đăng nhập | | |
| 3 | Đăng nhập bằng khách hàng mẫu | `khach01@poppop.test` | Đăng nhập thành công, quay lại đúng trang sản phẩm trước đó | | |
| 4 | Đăng xuất, gõ trực tiếp lần lượt các địa chỉ | `/Cart`, `/Orders`, `/Orders/Checkout`, `/Claims/Start`, `/Notifications`, `/Identity/Account/Manage/Addresses` | Mọi địa chỉ đều chuyển về trang đăng nhập | | |
| 5 | Gõ trực tiếp địa chỉ quản trị | `/Admin/Dashboard`, `/Staff/Orders` | Chuyển về `/admin/login`, không hiện dữ liệu quản trị | | |

- **Hậu điều kiện:** Khách vãng lai không truy cập được chức năng mua hàng, bảo hành và quản trị khi chưa đăng nhập.

### E2E-VL-04: Đăng ký và xác nhận email

- **Chức năng đáp ứng:** FR01, FR02 (CN01 – Đăng ký tài khoản; CN02 – Xác nhận email; CN03 – Gửi lại email xác nhận; CN04 – Đăng nhập)
- **Tác nhân:** Khách vãng lai
- **Tiền điều kiện:** Email thử nghiệm chưa từng đăng ký.

| Bước | Các bước tái hiện | Dữ liệu | Kết quả mong đợi | Kết quả thực tế | Trạng thái |
|:---|:---|:---|:---|:---|:---|
| 1 | Bấm "Đăng ký" ở đầu trang, để trống mọi ô, bấm Đăng ký | – | Báo lỗi ở từng trường bắt buộc | | |
| 2 | Nhập email sai định dạng, mật khẩu yếu, xác nhận mật khẩu không khớp → Đăng ký | `abc@`, `123`, `456` | Báo lỗi đúng từng trường (tiếng Việt), không tạo tài khoản | | |
| 3 | Nhập dữ liệu hợp lệ → Đăng ký | Họ tên, email mới, mật khẩu mạnh | Chuyển tới trang thông báo đã gửi liên kết xác nhận (Development: liên kết hiện trên trang) | | |
| 4 | Mở lại trang Đăng ký, đăng ký cùng email | Email ở bước 3 | Báo email đã được sử dụng | | |
| 5 | Vào `/login`, đăng nhập trước khi xác nhận | Email + mật khẩu đúng | Không đăng nhập được; trang báo email chưa xác nhận và gửi lại liên kết | | |
| 6 | Mở trang "Gửi lại email xác nhận", nhập email → Gửi | Email ở bước 3 | Thông báo đã gửi; có liên kết xác nhận mới | | |
| 7 | Mở liên kết xác nhận | – | Báo xác nhận thành công, **không** tự đăng nhập | | |
| 8 | Đăng nhập tại `/login` | Email + mật khẩu | Đăng nhập thành công, đầu trang hiện tên người dùng | | |

- **Hậu điều kiện:** Tài khoản khách hàng mới được tạo lập và xác nhận; người dùng có thể bắt đầu mua hàng.

---

## 5. Kịch bản của Khách hàng

### E2E-KH-01: Quản lý sổ địa chỉ và ghim vị trí trên bản đồ

- **Chức năng đáp ứng:** FR04 (CN07 – Cập nhật thông tin cá nhân)
- **Tác nhân:** Khách hàng
- **Tiền điều kiện:** Khách mới (E2E-VL-04) đã đăng nhập, sổ địa chỉ trống; máy có Internet.

| Bước | Các bước tái hiện | Dữ liệu | Kết quả mong đợi | Kết quả thực tế | Trạng thái |
|:---|:---|:---|:---|:---|:---|
| 1 | Bấm tên tài khoản → "Tài khoản của tôi" → menu "Sổ địa chỉ" | `/Identity/Account/Manage/Addresses` | Sổ địa chỉ trống, có nút "Thêm địa chỉ"; họ tên và SĐT điền sẵn từ hồ sơ | | |
| 2 | Bấm "Thêm địa chỉ", xóa trống tên địa chỉ và địa chỉ, nhập SĐT sai → "Lưu địa chỉ" | SĐT `12345` | Báo "Vui lòng đặt tên cho địa chỉ.", "Vui lòng nhập địa chỉ.", lỗi SĐT; không lưu | | |
| 3 | Nhập đủ thông tin, bấm "Ghim vị trí trên bản đồ", tìm địa chỉ trên bản đồ và đặt ghim → "Lưu địa chỉ" | "Nhà riêng", địa chỉ thật ở Hà Nội | Báo "Đã thêm địa chỉ mới."; địa chỉ là **Mặc định** (địa chỉ đầu tiên), có nhãn đã ghim bản đồ | | |
| 4 | Thêm địa chỉ thứ 2 không ghim, tick đặt làm mặc định | "Công ty" | Địa chỉ 2 thành Mặc định; địa chỉ 1 không còn Mặc định (luôn chỉ 1 mặc định) | | |
| 5 | Bấm "Sửa" địa chỉ 1, đổi người nhận → Lưu | Tên người nhận mới | Báo "Đã cập nhật địa chỉ."; dữ liệu mới hiện trong danh sách | | |
| 6 | Bấm "Đặt mặc định" ở địa chỉ 1 | – | Báo "Đã đặt làm địa chỉ mặc định."; địa chỉ 1 là Mặc định | | |
| 7 | Xóa địa chỉ mặc định (địa chỉ 1) | – | Báo "Đã xóa địa chỉ."; địa chỉ còn lại tự thành Mặc định | | |
| 8 | Thêm liên tiếp cho tới địa chỉ thứ 11 | 11 địa chỉ | Địa chỉ thứ 11 bị từ chối: "Sổ địa chỉ tối đa 10 địa chỉ. Hãy xóa bớt địa chỉ cũ." | | |
| 9 | Đăng nhập tài khoản nhân viên, mở "Tài khoản của tôi" | `nhanvien01@poppop.test` | Menu không có mục Sổ địa chỉ | | |

- **Hậu điều kiện:** Khách có sổ địa chỉ tối đa 10 mục, đúng 1 địa chỉ mặc định, sẵn sàng dùng khi thanh toán.

### E2E-KH-02: Mua hàng thanh toán khi nhận hàng (COD) đến khi giao thành công

- **Chức năng đáp ứng:** FR11, FR12, FR13, FR27 (CN16 – Thêm sản phẩm vào giỏ hàng; CN17 – Xem giỏ hàng; CN18 – Cập nhật số lượng trong giỏ; CN19 – Xóa sản phẩm khỏi giỏ; CN20 – Đặt hàng; CN21 – Xem lịch sử đơn hàng; CN22 – Xem chi tiết đơn hàng; CN64 – Nhận thông báo; CN65 – Xem danh sách thông báo; CN66 – Đánh dấu thông báo đã đọc)
- **Tác nhân:** Khách hàng (Nhân viên tham gia ở bước 12)
- **Tiền điều kiện:** Khách ở E2E-KH-01 đã đăng nhập, có địa chỉ mặc định đã ghim; giỏ hàng trống; đã ghi tồn kho SP-A, SP-B; nhân viên đang mở `/Staff/Orders` ở cửa sổ khác.

| Bước | Các bước tái hiện | Dữ liệu | Kết quả mong đợi | Kết quả thực tế | Trạng thái |
|:---|:---|:---|:---|:---|:---|
| 1 | Mở chi tiết SP-A, chọn phiên bản, bấm "Thêm vào giỏ" | Số lượng 1 | Thông báo đã thêm; số trên biểu tượng giỏ tăng (chữ trắng) | | |
| 2 | Thêm SP-A với số lượng lớn hơn tồn kho | Tồn kho + 1 | Báo vượt quá tồn kho; giỏ không đổi | | |
| 3 | Bấm biểu tượng giỏ (`/Cart`), đổi số lượng SP-A | 2 | Thành tiền và tạm tính được tính lại | | |
| 4 | Thêm SP-B rồi bấm Xóa SP-B trong giỏ | – | Giỏ còn SP-A; tổng tiền đúng | | |
| 5 | Bấm "Thanh toán" với tạm tính < 500.000 ₫ | – | Phí giao hàng 30.000 ₫; danh sách địa chỉ đã lưu hiện ra, địa chỉ mặc định được chọn và điền sẵn, có bản đồ vị trí | | |
| 6 | Quay lại giỏ, thêm SP-B để tạm tính ≥ 500.000 ₫, vào Thanh toán | – | Phí giao hàng 0 ₫ (miễn phí) | | |
| 7 | Chọn "Địa chỉ khác", xóa trống SĐT và địa chỉ → "Xác nhận đặt hàng" | – | Báo lỗi từng trường, không tạo đơn | | |
| 8 | Nhập địa chỉ mới, ghim bản đồ, tick "Lưu địa chỉ này vào sổ địa chỉ", chọn COD → "Xác nhận đặt hàng" | Người nhận, SĐT, địa chỉ mới | Chuyển tới chi tiết đơn: mã `PP-…`, **Chờ xác nhận**, **Chưa thanh toán**; giỏ trống; tồn kho SP-A, SP-B giảm đúng số đã mua; sổ địa chỉ có thêm địa chỉ mới | | |
| 9 | (Cửa sổ nhân viên, không tải lại) quan sát `/Staff/Orders` | – | Đơn mới tự xuất hiện trong danh sách; chuông nhân viên báo đơn mới | | |
| 10 | (Nhân viên) mở chi tiết đơn, bấm liên kết bản đồ | – | Mở Google Maps đúng tọa độ đã ghim | | |
| 11 | (Khách) mở "Đơn hàng của bạn" (`/Orders`) | – | Đơn mới ở đầu danh sách, tổng tiền khớp | | |
| 12 | (Nhân viên) chuyển đơn lần lượt: Xác nhận → Chuẩn bị hàng → Giao vận chuyển → Đã giao xong; khách vẫn mở trang chi tiết đơn | Theo E2E-NV-02 | Sau mỗi bước chuông khách tăng số chưa đọc và trạng thái trên trang chi tiết tự cập nhật **không cần tải lại** | | |
| 13 | Bấm vào một thông báo trong chuông | – | Mở đúng chi tiết đơn, trạng thái mới nhất | | |
| 14 | Mở trang Thông báo, bấm "Đánh dấu tất cả đã đọc" | – | Số chưa đọc về 0 | | |
| 15 | Xem lại chi tiết đơn | – | **Đã giao thành công**, **Đã thanh toán** | | |
| 16 | Đổi `id` trên địa chỉ chi tiết đơn sang đơn của khách khác | `/Orders/Details/{id khác}` | Không tìm thấy (404), không lộ dữ liệu | | |

- **Hậu điều kiện:** Đơn COD giao thành công và được ghi nhận đã thanh toán; tồn kho đã trừ; khách có thể gửi yêu cầu bảo hành cho sản phẩm trong đơn.

### E2E-KH-03: Đặt hàng thanh toán trực tuyến qua VNPAY

- **Chức năng đáp ứng:** FR12, FR13 (CN20 – Đặt hàng; CN70 – Thanh toán trực tuyến qua VNPAY; CN22 – Xem chi tiết đơn hàng)
- **Tác nhân:** Khách hàng (Nhân viên kiểm tra ở bước 6–8)
- **Tiền điều kiện:** Khách đã đăng nhập, giỏ có SP-A; VNPAY sandbox đã cấu hình; `PaymentTimeoutMinutes = 5`.

| Bước | Các bước tái hiện | Dữ liệu | Kết quả mong đợi | Kết quả thực tế | Trạng thái |
|:---|:---|:---|:---|:---|:---|
| 1 | Thanh toán, chọn "Thanh toán trực tuyến qua VNPAY" → "Xác nhận đặt hàng" | – | Đơn được tạo (Chờ xác nhận, **Chờ thanh toán VNPAY**); trình duyệt chuyển sang cổng VNPAY sandbox với đúng số tiền | | |
| 2 | Bấm Hủy giao dịch trên cổng VNPAY | – | Quay về chi tiết đơn, báo thanh toán chưa hoàn tất; đơn vẫn chờ thanh toán, có hạn thanh toán | | |
| 3 | Ở chi tiết đơn bấm "Thanh toán lại" | – | Chuyển sang cổng VNPAY bằng giao dịch mới | | |
| 4 | Thanh toán thành công bằng thẻ thử nghiệm | Thẻ sandbox | Quay về chi tiết đơn: **Đã thanh toán**, có thời điểm thanh toán (ghi nhận ngay cả khi IPN không về được localhost) | | |
| 5 | Mở lại địa chỉ thanh toán của đơn đã trả | `/Orders/Pay/{id}` | Quay về chi tiết đơn, không tạo giao dịch mới | | |
| 6 | (Nhân viên) quan sát chuông và danh sách đơn | – | Chỉ nhận thông báo đơn VNPAY **sau khi** đã thanh toán | | |
| 7 | (Khách) đặt đơn VNPAY thứ 2, không thanh toán; (Nhân viên) bấm "Xác nhận" đơn này | – | Bị từ chối: "Đơn hàng VNPAY cần được thanh toán trước khi cửa hàng xử lý." | | |
| 8 | (Nhân viên) bấm "Xác nhận" đơn đã thanh toán ở bước 4 | – | Chuyển Đã xác nhận thành công | | |
| 9 | (Khách) ở đơn VNPAY thứ 2, bấm "Đổi sang COD" → đồng ý | – | Đơn chuyển phương thức COD, không còn hạn thanh toán; nhân viên xử lý được như đơn COD | | |
| 10 | (Khách) đặt đơn VNPAY thứ 3, ghi tồn kho, không thanh toán, chờ quá 5 phút | – | Đơn tự chuyển **Đã hủy**; tồn kho hoàn lại như trước khi đặt | | |

- **Hậu điều kiện:** Đơn VNPAY được ghi nhận đã thanh toán theo kết quả VNPAY; đơn không thanh toán được đổi sang COD hoặc tự hủy và hoàn kho.

### E2E-KH-04: Khách tự hủy đơn hàng và hoàn tiền đơn VNPAY

- **Chức năng đáp ứng:** FR14, FR16, FR27 (CN23 – Hủy đơn hàng; CN28 – Hủy đơn hàng; CN64 – Nhận thông báo)
- **Tác nhân:** Khách hàng (Nhân viên nhận thông báo và hoàn tiền ở bước 3, 7, 8)
- **Tiền điều kiện:** Khách có 1 đơn COD **Chờ xác nhận**, 1 đơn **Đã xác nhận**, 1 đơn VNPAY **Đã thanh toán** còn Chờ xác nhận; đã ghi tồn kho sản phẩm trong các đơn.

| Bước | Các bước tái hiện | Dữ liệu | Kết quả mong đợi | Kết quả thực tế | Trạng thái |
|:---|:---|:---|:---|:---|:---|
| 1 | Mở chi tiết đơn COD Chờ xác nhận | – | Có nút "Hủy đơn" | | |
| 2 | Bấm "Hủy đơn", nhập lý do, xác nhận | "Đặt nhầm mẫu" | Đơn **Đã hủy**; ghi chú có lý do; tồn kho trở về giá trị trước khi đặt | | |
| 3 | (Nhân viên đang mở trang nhân viên) | – | Chuông nhân viên có thông báo khách hủy đơn; danh sách đơn tự cập nhật | | |
| 4 | Mở chi tiết đơn Đã xác nhận | – | Không có nút Hủy đơn | | |
| 5 | Gửi lại form hủy của đơn ở bước 2 từ tab cũ | – | Báo đơn đã được hủy trước đó; tồn kho không cộng thêm lần nữa | | |
| 6 | Hủy đơn VNPAY đã thanh toán kèm lý do | "Đổi ý" | Đơn **Đã hủy**, thanh toán **Chờ hoàn tiền**; tồn kho hoàn lại | | |
| 7 | (Nhân viên) mở đơn ở bước 6, để trống "Mã giao dịch hoàn tiền" → "Đã hoàn tiền" | – | Báo "Vui lòng nhập mã giao dịch hoàn tiền (mã hoàn VNPAY hoặc mã chuyển khoản)." | | |
| 8 | (Nhân viên) nhập mã giao dịch → "Đã hoàn tiền" | "HT123456" | Báo "Đã ghi nhận hoàn tiền và thông báo cho khách."; đơn **Đã hoàn tiền** có thời điểm và mã | | |
| 9 | (Khách) xem chuông và chi tiết đơn | – | Có thông báo hoàn tiền; chi tiết đơn hiện Đã hoàn tiền, mã giao dịch | | |

- **Hậu điều kiện:** Đơn bị hủy không còn được xử lý, sản phẩm đã hoàn về kho; tiền của đơn VNPAY bị hủy được ghi nhận hoàn lại cho khách.

### E2E-KH-05: Trao đổi với cửa hàng về đơn hàng

- **Chức năng đáp ứng:** FR13, FR15, FR27 (CN22 – Xem chi tiết đơn hàng; CN26 – Xem chi tiết đơn hàng; CN64 – Nhận thông báo)
- **Tác nhân:** Khách hàng (Nhân viên trả lời ở bước 4–5)
- **Tiền điều kiện:** Khách `khach01@poppop.test` có một đơn bất kỳ; nhân viên đang đăng nhập ở cửa sổ khác.

| Bước | Các bước tái hiện | Dữ liệu | Kết quả mong đợi | Kết quả thực tế | Trạng thái |
|:---|:---|:---|:---|:---|:---|
| 1 | Mở chi tiết đơn, kéo tới khung "Trao đổi về đơn hàng" | – | Khung tin nhắn trống, có ô nhập và nút "Gửi tin nhắn" | | |
| 2 | Bấm "Gửi tin nhắn" khi ô trống | – | Báo "Vui lòng nhập nội dung tin nhắn."; không gửi | | |
| 3 | Gửi tin nhắn dài hơn 1.000 ký tự | 1.001 ký tự | Bị từ chối: "Tin nhắn tối đa 1000 ký tự." | | |
| 4 | Gửi tin nhắn hợp lệ | "Shop giao giờ hành chính giúp mình" | Tin nhắn hiện ngay trong khung, không tải lại trang; nhân viên nhận thông báo | | |
| 5 | (Nhân viên) bấm thông báo → mở đơn, ở khung "Trao đổi với khách hàng" trả lời | "Dạ shop đã ghi chú" | Tin nhắn hiện ở phía nhân viên | | |
| 6 | (Khách, không tải lại trang) quan sát khung trao đổi | – | Trả lời của nhân viên tự hiện trong khung; chuông khách có thông báo | | |
| 7 | (Nhân viên khác `nhanvien02`) mở cùng đơn | – | Thấy toàn bộ luồng tin nhắn của đơn | | |
| 8 | Khách gọi luồng tin nhắn của đơn người khác | `/Orders/Messages/{id khác}` | Không tìm thấy (404) | | |

- **Hậu điều kiện:** Mỗi đơn có một luồng trao đổi riêng giữa khách và cửa hàng; hai bên được báo tin nhắn mới ngay.

### E2E-KH-06: Gửi và theo dõi yêu cầu đổi hàng lỗi đến khi nhận sản phẩm thay thế

- **Chức năng đáp ứng:** FR17, FR18 (CN29 – Tạo yêu cầu bảo hành / đổi hàng lỗi; CN30 – Xem danh sách và chi tiết yêu cầu bảo hành; CN31 – Bổ sung bằng chứng; CN32 – Khai báo thông tin gửi hàng; CN34 – Xác nhận đã nhận sản phẩm)
- **Tác nhân:** Khách hàng (Nhân viên xử lý ở các bước 6, 9, 11 – xem E2E-NV-04)
- **Tiền điều kiện:** Khách `khach01@poppop.test` có đơn đã giao còn trong hạn đổi lỗi; có file video mẫu.

| Bước | Các bước tái hiện | Dữ liệu | Kết quả mong đợi | Kết quả thực tế | Trạng thái |
|:---|:---|:---|:---|:---|:---|
| 1 | Bấm "Bảo hành" ở đầu trang | `/Claims/Start` | Liệt kê đơn đã giao của khách, mỗi sản phẩm có hạn đổi lỗi và hạn bảo hành | | |
| 2 | Tìm theo mã đơn, bấm "Chọn sản phẩm này" | Mã đơn | Trang tạo yêu cầu chỉ hiện đúng sản phẩm đã chọn | | |
| 3 | Chọn loại "Đổi hàng lỗi", loại lỗi, nhập mô tả, chỉ tải ảnh → Gửi | Ảnh `.jpg` | Báo bắt buộc tải ít nhất một video, không tạo yêu cầu | | |
| 4 | Tải file giả mạo đuôi video → Gửi | File `.exe` đổi tên `.mp4` | Bị từ chối do không phải video hợp lệ | | |
| 5 | Tải video hợp lệ → Gửi | `claim-evidence-sample.mp4` | Tạo yêu cầu mã `BH-…`, **Đã gửi**; nhân viên nhận thông báo | | |
| 6 | (Nhân viên) chọn Cần bổ sung kèm lời nhắn | – | Khách nhận thông báo; chi tiết yêu cầu hiện lời nhắn và ô bổ sung minh chứng | | |
| 7 | Bổ sung video/ảnh và ghi chú → Gửi | Video thứ 2 | Bổ sung thành công; nhân viên nhận thông báo | | |
| 8 | Kiểm tra nút hủy khi chưa gửi hàng | – | Có nút hủy (chỉ kiểm tra, **không** bấm) | | |
| 9 | (Nhân viên) duyệt yêu cầu | – | Khách nhận thông báo; **Đã duyệt**, hiện form khai báo gửi hàng | | |
| 10 | Khai báo gửi hàng: để trống mã vận đơn → Lưu; sau đó nhập đủ → Lưu | Hãng vận chuyển + mã vận đơn | Thiếu mã vận đơn bị báo lỗi; nhập đủ thì lưu thành công | | |
| 11 | (Nhân viên) nhận hàng rồi gửi sản phẩm thay thế | – | **Đang gửi trả**; xuất hiện nút "Đã nhận hàng" | | |
| 12 | Bấm "Đã nhận hàng" | – | **Hoàn tất**, kết quả "Cửa hàng đổi sản phẩm"; lịch sử trạng thái đầy đủ | | |
| 13 | Đổi `id` trên địa chỉ xem video sang yêu cầu của khách khác | `/Claims/Media/{id khác}` | Bị từ chối, không phát được video | | |

- **Hậu điều kiện:** Yêu cầu đổi hàng lỗi được đóng ở trạng thái Hoàn tất; khách đã nhận sản phẩm thay thế.

### E2E-KH-07: Hủy yêu cầu bảo hành và yêu cầu không hợp lệ

- **Chức năng đáp ứng:** FR17, FR18 (CN29 – Tạo yêu cầu bảo hành / đổi hàng lỗi; CN33 – Hủy yêu cầu bảo hành)
- **Tác nhân:** Khách hàng
- **Tiền điều kiện:** Khách `khach02@poppop.test` có một đơn đã giao trong hạn và một sản phẩm đã hết hạn (hoặc thuộc thương hiệu có thời hạn bảo hành 0 ngày).

| Bước | Các bước tái hiện | Dữ liệu | Kết quả mong đợi | Kết quả thực tế | Trạng thái |
|:---|:---|:---|:---|:---|:---|
| 1 | Mở `/Claims/Start`, xem sản phẩm đã hết hạn | – | Hạn hiển thị đã hết; không chọn được loại yêu cầu đã hết hạn | | |
| 2 | Tạo yêu cầu hợp lệ cho sản phẩm còn hạn | Video mẫu | Yêu cầu **Đã gửi** | | |
| 3 | Mở chi tiết yêu cầu, bấm Hủy yêu cầu, xác nhận | – | **Đã hủy**; nhân viên nhận thông báo khách hủy | | |
| 4 | Tạo yêu cầu khác; nhân viên duyệt; khách khai báo gửi hàng; nhân viên xác nhận đã nhận hàng | – | **Đã nhận hàng** | | |
| 5 | Tìm nút hủy ở yêu cầu bước 4 | – | Không còn nút hủy (cửa hàng đã nhận hàng) | | |

- **Hậu điều kiện:** Chỉ yêu cầu chưa gửi hàng mới hủy được; sản phẩm hết hạn không tạo được yêu cầu.

### E2E-KH-08: Quản lý tài khoản cá nhân

- **Chức năng đáp ứng:** FR02, FR04 (CN04 – Đăng nhập; CN06 – Đăng xuất; CN07 – Cập nhật thông tin cá nhân; CN08 – Đổi mật khẩu)
- **Tác nhân:** Khách hàng
- **Tiền điều kiện:** Tài khoản khách đã xác nhận email (E2E-VL-04).

| Bước | Các bước tái hiện | Dữ liệu | Kết quả mong đợi | Kết quả thực tế | Trạng thái |
|:---|:---|:---|:---|:---|:---|
| 1 | Vào `/login`, nhập đúng email, sai mật khẩu | – | Báo "Email hoặc mật khẩu không chính xác." (không nói rõ sai trường nào) | | |
| 2 | Đăng nhập tài khoản bị khóa | `khach10@poppop.test` | Bị chặn, hiện trang tài khoản bị khóa | | |
| 3 | Đăng nhập đúng → "Tài khoản của tôi" → Hồ sơ, đổi họ tên và SĐT → Lưu | SĐT `12345`, sau đó SĐT hợp lệ | SĐT sai bị từ chối; dữ liệu đúng được lưu, đầu trang hiện tên mới; email đăng nhập không đổi | | |
| 4 | Menu "Đổi mật khẩu": nhập sai mật khẩu cũ; sau đó nhập đúng | – | Sai mật khẩu cũ bị báo lỗi; đúng thì đổi thành công | | |
| 5 | Đăng xuất, đăng nhập bằng mật khẩu cũ rồi mật khẩu mới | – | Mật khẩu cũ thất bại, mật khẩu mới thành công | | |
| 6 | Đăng xuất → "Quên mật khẩu", nhập email | Email tài khoản; email không tồn tại | Hai trường hợp đều hiện cùng một thông báo đã gửi liên kết | | |
| 7 | Mở liên kết đặt lại, nhập mật khẩu mới | – | Đặt lại thành công, đăng nhập được bằng mật khẩu mới | | |
| 8 | Mở lại liên kết ở bước 7 | – | Liên kết không dùng lại được | | |
| 9 | (Quản trị viên) cấp mật khẩu tạm cho khách; khách đăng nhập bằng mật khẩu tạm, gõ `/Orders` | Theo E2E-QTV-04 | Mọi trang đều chuyển về trang Đổi mật khẩu cho tới khi đổi xong | | |

- **Hậu điều kiện:** Thông tin cá nhân và mật khẩu của khách được cập nhật; khách chỉ sử dụng tiếp hệ thống sau khi đổi mật khẩu tạm.

---

## 6. Kịch bản của Nhân viên

### E2E-NV-01: Đăng nhập lần đầu và phạm vi quyền

- **Chức năng đáp ứng:** FR03, FR04, FR05 (CN05 – Đăng nhập trang quản lý; CN08 – Đổi mật khẩu; CN09 – Xem quyền hạn nhân viên; CN06 – Đăng xuất)
- **Tác nhân:** Nhân viên
- **Tiền điều kiện:** Quản trị viên vừa tạo nhân viên mới bằng Gmail + SĐT (E2E-QTV-03); mật khẩu ban đầu là SĐT.

| Bước | Các bước tái hiện | Dữ liệu | Kết quả mong đợi | Kết quả thực tế | Trạng thái |
|:---|:---|:---|:---|:---|:---|
| 1 | Mở `/admin/login`, đăng nhập bằng tài khoản khách hàng | `khach01@poppop.test` | Báo tài khoản không có quyền truy cập khu vực quản trị | | |
| 2 | Đăng nhập bằng Gmail nhân viên mới, mật khẩu = SĐT | – | Đăng nhập thành công nhưng bị chuyển ngay tới trang Đổi mật khẩu | | |
| 3 | Gõ địa chỉ khác khi chưa đổi mật khẩu | `/Staff/Orders` | Vẫn bị chuyển về trang Đổi mật khẩu | | |
| 4 | Đổi mật khẩu | Mật khẩu mạnh mới | Vào được Trang tổng quan nhân viên (`/Staff/Dashboard`) | | |
| 5 | Mở trang Quyền hạn | `/Staff/Dashboard/Permissions` | Liệt kê quyền: đơn hàng, cập nhật trạng thái, hủy đơn, hoàn tiền thủ công, bảo hành, ghi chú / tin nhắn, thông báo, tài khoản cá nhân; và các chức năng chỉ quản trị viên có | | |
| 6 | Gõ lần lượt các địa chỉ quản trị | `/Admin/Products`, `/Admin/Reports`, `/Admin/StaffAccounts`, `/Admin/Orders` | Trang Từ chối truy cập cho mọi địa chỉ | | |
| 7 | Đăng xuất, đăng nhập lại bằng mật khẩu mới | – | Vào thẳng trang nhân viên, không bị bắt đổi mật khẩu | | |

- **Hậu điều kiện:** Nhân viên mới làm việc được trong khu nhân viên và không truy cập được chức năng của quản trị viên.

### E2E-NV-02: Xử lý đơn hàng từ khi tiếp nhận đến khi giao thành công

- **Chức năng đáp ứng:** FR15, FR27 (CN24 – Xem danh sách đơn hàng; CN25 – Tìm kiếm, lọc đơn hàng; CN26 – Xem chi tiết đơn hàng; CN27 – Cập nhật trạng thái đơn hàng; CN64 – Nhận thông báo)
- **Tác nhân:** Nhân viên (Khách hàng đặt đơn ở bước 1)
- **Tiền điều kiện:** Nhân viên `nhanvien01@poppop.test` đang đăng nhập và mở `/Staff/Orders`; có sẵn ít nhất 3 đơn COD Chờ xác nhận.

| Bước | Các bước tái hiện | Dữ liệu | Kết quả mong đợi | Kết quả thực tế | Trạng thái |
|:---|:---|:---|:---|:---|:---|
| 1 | (Khách hàng) đặt một đơn COD | E2E-KH-02 bước 8 | Chuông nhân viên báo đơn mới ngay; đơn tự xuất hiện trong danh sách; số đơn chờ xử lý trên menu tăng 1 | | |
| 2 | Bấm tab trạng thái "Chờ xác nhận" | – | Chỉ hiện đơn Chờ xác nhận, có đơn mới | | |
| 3 | Nhấn phím `/` rồi gõ mã đơn → Tìm; sau đó tìm theo SĐT người nhận | Mã `PP-…`, SĐT | Phím `/` đưa con trỏ vào ô tìm; đều tìm ra đúng đơn | | |
| 4 | Mở chi tiết đơn | – | Đủ thông tin người nhận, sản phẩm, phí giao hàng, tổng tiền, phương thức thanh toán, liên kết bản đồ (nếu đã ghim) | | |
| 5 | Bấm "Xác nhận" | – | Lưu thành công; quay về danh sách đúng tab/từ khóa đang lọc; khách nhận thông báo và không còn tự hủy được | | |
| 6 | Xem các lựa chọn ở đơn Đã xác nhận | – | Chỉ có bước kế tiếp "Chuẩn bị hàng" và "Hủy đơn"; không nhảy cóc được | | |
| 7 | Bấm lần lượt "Chuẩn bị hàng" → "Giao vận chuyển" | – | Mỗi bước lưu thành công, khách nhận thông báo | | |
| 8 | Ở trạng thái Đang giao, xem lựa chọn | – | Chỉ còn "Đã giao xong" (không còn Hủy) | | |
| 9 | Bấm "Đã giao xong" | – | **Đã giao thành công**, **Đã thanh toán**; số đơn chờ xử lý giảm | | |
| 10 | Ở tab Chờ xác nhận, tick chọn 2 đơn (hoặc "chọn tất cả"), bấm "Chuyển các đơn đã chọn sang bước tiếp theo" | 2 đơn COD | Thanh thao tác hiện số đơn đã chọn; báo "Đã chuyển 2 đơn sang bước tiếp theo: …"; cả 2 thành Đã xác nhận | | |
| 11 | Chọn chung 1 đơn VNPAY chưa thanh toán và 1 đơn COD → chuyển hàng loạt | – | Đơn COD chuyển được; báo "1 đơn chưa thể chuyển: …" kèm lý do VNPAY chưa thanh toán | | |
| 12 | Gửi lại form cập nhật trạng thái cũ từ tab khác | Chờ xác nhận → Đã xác nhận | Báo "Không thể chuyển đơn hàng sang trạng thái đã chọn."; trạng thái không đổi | | |

- **Hậu điều kiện:** Đơn hàng được giao thành công, được tính vào doanh thu; khách được thông báo ở mỗi bước.

### E2E-NV-03: Hủy đơn hàng chưa giao

- **Chức năng đáp ứng:** FR16 (CN28 – Hủy đơn hàng; CN53 – Xem lịch sử nhập xuất kho)
- **Tác nhân:** Nhân viên (Quản trị viên kiểm tra kho ở bước 5)
- **Tiền điều kiện:** Có 1 đơn **Đang xử lý** và 1 đơn **Đang giao**; đã ghi tồn kho sản phẩm trong đơn Đang xử lý.

| Bước | Các bước tái hiện | Dữ liệu | Kết quả mong đợi | Kết quả thực tế | Trạng thái |
|:---|:---|:---|:---|:---|:---|
| 1 | Mở đơn Đang xử lý, bấm "Hủy đơn", để trống lý do → "Xác nhận hủy & hoàn kho" | – | Trình duyệt báo bắt buộc nhập lý do; đơn không đổi | | |
| 2 | Chọn một lý do gợi ý hoặc nhập lý do → "Xác nhận hủy & hoàn kho" | "Khách đổi ý qua điện thoại" | **Đã hủy**; ghi chú đơn có tên người hủy và lý do | | |
| 3 | (Khách hàng) xem thông báo | – | Có thông báo đơn bị hủy kèm lý do | | |
| 4 | Kiểm tra tồn kho sản phẩm trong đơn | – | Tồn kho trở về giá trị trước khi đặt | | |
| 5 | (Quản trị viên) xem lịch sử kho của phiên bản | – | Có dòng "Hoàn kho do hủy đơn hàng PP-…" | | |
| 6 | Mở đơn Đang giao | – | Không có lựa chọn Hủy | | |

- **Hậu điều kiện:** Đơn chưa giao bị hủy kèm lý do, sản phẩm được hoàn về kho; đơn đang giao không bị hủy.

### E2E-NV-04: Xử lý yêu cầu đổi hàng lỗi

- **Chức năng đáp ứng:** FR19, FR20, FR24 (CN35 – Xem danh sách yêu cầu bảo hành; CN36 – Xem chi tiết yêu cầu và bằng chứng; CN37 – Xử lý yêu cầu bảo hành; CN38 – Ghi chú nội bộ; CN39 – Gửi lời nhắn cho khách hàng)
- **Tác nhân:** Nhân viên (song song với E2E-KH-06)
- **Tiền điều kiện:** Khách vừa gửi yêu cầu loại **Đổi hàng lỗi** (E2E-KH-06 bước 5); ghi tồn kho phiên bản sản phẩm.

| Bước | Các bước tái hiện | Dữ liệu | Kết quả mong đợi | Kết quả thực tế | Trạng thái |
|:---|:---|:---|:---|:---|:---|
| 1 | Menu "Bảo hành" (`/Staff/Claims`), lọc Đã gửi, tìm mã `BH-…` | – | Có yêu cầu; menu hiện số yêu cầu chờ xử lý | | |
| 2 | Mở chi tiết, phát và tua video | – | Video phát và tua được | | |
| 3 | Chọn Cần bổ sung, để trống ghi chú → Lưu | – | Báo bắt buộc nhập nội dung | | |
| 4 | Chọn Cần bổ sung kèm lời nhắn → Lưu | "Quay rõ vị trí nứt khung" | **Cần bổ sung**; khách nhận thông báo | | |
| 5 | Sau khi khách bổ sung, chọn Đã duyệt không ghi chú (chưa cấu hình địa chỉ cửa hàng) | – | Báo bắt buộc ghi chú hướng dẫn gửi hàng | | |
| 6 | Duyệt kèm ghi chú | Địa chỉ nhận hàng | **Đã duyệt**; khách nhận thông báo | | |
| 7 | Lưu ghi chú nội bộ | "Đã kiểm tra lô hàng" | Ghi chú hiện ở phía nhân viên; phía khách **không** thấy | | |
| 8 | Gửi lời nhắn không đổi trạng thái | "Đã nhận thông tin vận đơn" | Lời nhắn xuất hiện trong lịch sử phía khách | | |
| 9 | Sau khi khách khai báo gửi hàng, chuyển **Đã nhận hàng** | – | Trạng thái đổi; khách nhận thông báo | | |
| 10 | Đặt tồn kho phiên bản = 0, chuyển **Đang gửi trả** | – | Báo không đủ tồn kho để đổi; trạng thái không đổi | | |
| 11 | (QTV) nhập kho lại; chuyển **Đang gửi trả**, nhập thông tin vận chuyển | Hãng + mã vận đơn | Thành công; tồn kho giảm đúng 1; lịch sử kho có dòng xuất đổi bảo hành | | |
| 12 | (Khách) bấm "Đã nhận hàng" hoặc nhân viên chọn Hoàn tất | – | **Hoàn tất** | | |

- **Hậu điều kiện:** Yêu cầu đổi hàng lỗi được xử lý xong, sản phẩm thay thế xuất từ kho cửa hàng và được ghi nhận vào lịch sử kho.

### E2E-NV-05: Xử lý yêu cầu bảo hành gửi hãng và từ chối yêu cầu

- **Chức năng đáp ứng:** FR19 (CN36 – Xem chi tiết yêu cầu và bằng chứng; CN37 – Xử lý yêu cầu bảo hành)
- **Tác nhân:** Nhân viên
- **Tiền điều kiện:** Có 2 yêu cầu loại **Bảo hành** ở trạng thái Đã nhận hàng (YC1, YC2) và 1 yêu cầu Đã gửi (YC3) – chạy `Docs\Seed-WarrantyClaims.ps1`.

| Bước | Các bước tái hiện | Dữ liệu | Kết quả mong đợi | Kết quả thực tế | Trạng thái |
|:---|:---|:---|:---|:---|:---|
| 1 | Mở YC1, xem lựa chọn trạng thái | – | Có Gửi hãng, Đang gửi trả, Từ chối | | |
| 2 | Chuyển **Gửi hãng** | – | Trạng thái đổi; khách nhận thông báo | | |
| 3 | Chuyển **Đang gửi trả**, chọn kết quả hãng đổi mới, nhập vận chuyển | – | Kết quả "Hãng đổi mới"; tồn kho cửa hàng không đổi | | |
| 4 | Chuyển **Hoàn tất** | – | YC1 Hoàn tất; lịch sử trạng thái đủ các bước | | |
| 5 | Mở YC2, chọn Từ chối, để trống lý do → Lưu | – | Báo bắt buộc nhập lý do | | |
| 6 | Từ chối có lý do nhưng không nhập thông tin gửi trả sản phẩm | "Lỗi do va đập" | Báo phải nhập thông tin gửi trả sản phẩm cho khách | | |
| 7 | Từ chối có lý do và thông tin gửi trả | – | YC2 **Từ chối**; khách nhận thông báo kèm lý do | | |
| 8 | Mở YC3 (Đã gửi), Từ chối có lý do | – | Từ chối được, không cần thông tin gửi trả | | |

- **Hậu điều kiện:** Yêu cầu bảo hành được đóng ở trạng thái Hoàn tất hoặc Từ chối với đầy đủ lý do và lịch sử.

### E2E-NV-06: Nhận thông báo và tự cập nhật trang

- **Chức năng đáp ứng:** FR27 (CN64 – Nhận thông báo; CN65 – Xem danh sách thông báo; CN66 – Đánh dấu thông báo đã đọc)
- **Tác nhân:** Nhân viên (Khách hàng tạo sự kiện)
- **Tiền điều kiện:** 2 nhân viên cùng đăng nhập ở 2 cửa sổ (một mở `/Staff/Orders`, một mở `/Staff/Claims`).

| Bước | Các bước tái hiện | Dữ liệu | Kết quả mong đợi | Kết quả thực tế | Trạng thái |
|:---|:---|:---|:---|:---|:---|
| 1 | (Khách) đặt đơn COD mới | – | Cả 2 nhân viên nhận thông báo ngay; danh sách đơn tự cập nhật | | |
| 2 | (Khách) hủy đơn Chờ xác nhận | – | Có thông báo khách hủy đơn; dòng đơn đổi sang Đã hủy | | |
| 3 | (Khách) tạo yêu cầu bảo hành, bổ sung minh chứng, hủy yêu cầu | – | Mỗi sự kiện có một thông báo; danh sách bảo hành tự cập nhật | | |
| 4 | Nhân viên đang gõ dở ghi chú ở chi tiết đơn thì khách gửi tin nhắn cho đơn đó | – | Nội dung đang gõ **không** bị mất; trang hiện thanh "Tải lại" thay vì tự thay | | |
| 5 | Mở `/Staff/Notifications`, bấm một thông báo | – | Mở đúng đơn / yêu cầu liên quan; thông báo đó thành đã đọc | | |
| 6 | Đánh dấu tất cả đã đọc | – | Số trên chuông về 0 | | |

- **Hậu điều kiện:** Nhân viên nắm được mọi sự kiện mới cần xử lý mà không cần tải lại trang, và không mất dữ liệu đang nhập.

---

## 7. Kịch bản của Quản trị viên

> Quản trị viên có toàn bộ quyền của nhân viên: chạy lại E2E-NV-02 → E2E-NV-06 bằng tài khoản quản trị viên (trang `/Admin/Orders` và `/Staff/*`) để xác nhận kết quả như nhau.

### E2E-QTV-01: Đưa sản phẩm mới lên bán và ẩn sản phẩm

- **Chức năng đáp ứng:** FR22, FR23, FR24 (CN50 – Quản lý danh mục; CN51 – Quản lý thương hiệu; CN43 – Xem danh sách sản phẩm (quản trị); CN44 – Thêm sản phẩm; CN45 – Sửa sản phẩm, ẩn/hiện sản phẩm; CN47 – Quản lý phiên bản sản phẩm; CN48 – Quản lý hình ảnh sản phẩm; CN49 – Gán thông số kỹ thuật cho sản phẩm; CN52 – Nhập kho; CN46 – Xóa sản phẩm)
- **Tác nhân:** Quản trị viên (Khách vãng lai kiểm tra cửa hàng ở cửa sổ thứ 2)
- **Tiền điều kiện:** Quản trị viên `admin@poppop.test` đã đăng nhập `/admin/login`.

| Bước | Các bước tái hiện | Dữ liệu | Kết quả mong đợi | Kết quả thực tế | Trạng thái |
|:---|:---|:---|:---|:---|:---|
| 1 | Menu Thương hiệu → Thêm; sau đó thêm trùng tên | "Kawasaki" | Tạo được; trùng tên bị báo lỗi | | |
| 2 | Menu Sản phẩm → Thêm, để trống tên và danh mục → Lưu | – | Báo lỗi từng trường, không lưu | | |
| 3 | Thêm sản phẩm hợp lệ | Danh mục Vợt, thương hiệu Kawasaki | Tạo được, có trong danh sách quản trị | | |
| 4 | Thêm phiên bản giá âm; SKU trùng; rồi 2 phiên bản hợp lệ | 3U, 4U | Giá âm: "Giá bán phải từ 0 đến 1.000.000.000 ₫."; trùng SKU: "Mã SKU … đã tồn tại."; 2 phiên bản hợp lệ được lưu | | |
| 5 | Tải 2 ảnh, chọn ảnh chính; tải file không phải ảnh | `.png`, `.txt` | Ảnh hợp lệ lưu được, ảnh chính đổi; file `.txt` bị từ chối | | |
| 6 | Gán thông số kỹ thuật cho sản phẩm và phiên bản | Điểm cân bằng, Độ cứng thân, Trọng lượng | Lưu thành công | | |
| 7 | Nhập kho cho 2 phiên bản kèm ghi chú | 10, 5 | Tồn kho tăng; lịch sử kho có dòng nhập hàng | | |
| 8 | (VL) tìm sản phẩm trên cửa hàng, lọc theo thông số ở bước 6, chạy tư vấn chọn vợt phù hợp thông số | – | Sản phẩm hiện ở danh sách, tìm kiếm, bộ lọc với ảnh chính đúng; có thể xuất hiện trong kết quả tư vấn (sau tối đa 2 phút bộ nhớ đệm) | | |
| 9 | Sửa giá phiên bản | Giá mới | Cửa hàng hiện giá mới; đơn đã đặt trước đó vẫn giữ giá cũ | | |
| 10 | Ẩn **thương hiệu** Kawasaki | – | Quản trị hiện "Đang ẩn" kèm lý do; sản phẩm biến mất khỏi cửa hàng và menu thương hiệu; mở trực tiếp không mua được | | |
| 11 | Hiện lại thương hiệu, ẩn **danh mục**; rồi ẩn **sản phẩm** | – | Mỗi lần ẩn, sản phẩm đều không bán được; hiện lại thì bán được | | |
| 12 | Xóa danh mục đang có sản phẩm | – | Bị chặn kèm thông báo | | |
| 13 | Xóa phiên bản đã có trong đơn hàng | – | Bị chặn, hướng dẫn tắt "Đang bán" cho phiên bản | | |
| 14 | Xóa sản phẩm chưa có đơn; thử xóa sản phẩm đã có đơn | – | Chưa có đơn: xóa được; đã có đơn: không làm mất dữ liệu đơn cũ | | |

- **Hậu điều kiện:** Sản phẩm mới hiển thị và bán được trên cửa hàng khi sản phẩm, danh mục và thương hiệu cùng đang hoạt động.

### E2E-QTV-02: Theo dõi nhập xuất kho

- **Chức năng đáp ứng:** FR24 (CN52 – Nhập kho; CN53 – Xem lịch sử nhập xuất kho)
- **Tác nhân:** Quản trị viên
- **Tiền điều kiện:** Đã chạy E2E-KH-02, E2E-KH-04, E2E-NV-04 trên cùng phiên bản sản phẩm (hoặc tạo lại các sự kiện tương ứng).

| Bước | Các bước tái hiện | Dữ liệu | Kết quả mong đợi | Kết quả thực tế | Trạng thái |
|:---|:---|:---|:---|:---|:---|
| 1 | Mở chi tiết sản phẩm → Nhập kho với số lượng 0 hoặc âm | 0, -3 | Báo "Số lượng phải từ 1 đến 100.000.", tồn kho không đổi | | |
| 2 | Nhập kho hợp lệ kèm ghi chú | 20 | Tồn kho tăng 20 | | |
| 3 | Mở lịch sử kho của phiên bản | – | Đủ các dòng: nhập hàng, xuất bán, hoàn kho do hủy đơn (cả đơn VNPAY tự hủy), xuất đổi bảo hành; mỗi dòng có số lượng, thời gian, ghi chú | | |
| 4 | Cộng / trừ các dòng lịch sử | – | Khớp với tồn kho hiện tại | | |

- **Hậu điều kiện:** Mọi biến động tồn kho đều có dòng lịch sử tương ứng.

### E2E-QTV-03: Quản lý tài khoản nhân viên

- **Chức năng đáp ứng:** FR26 (CN59 – Xem danh sách nhân viên; CN60 – Thêm nhân viên; CN61 – Sửa thông tin nhân viên; CN62 – Khóa / mở khóa tài khoản nhân viên; CN63 – Đặt lại mật khẩu nhân viên)
- **Tác nhân:** Quản trị viên (Nhân viên đăng nhập ở cửa sổ thứ 2)
- **Tiền điều kiện:** Quản trị viên đã đăng nhập.

| Bước | Các bước tái hiện | Dữ liệu | Kết quả mong đợi | Kết quả thực tế | Trạng thái |
|:---|:---|:---|:---|:---|:---|
| 1 | Menu Nhân viên → Thêm với email không phải Gmail | `nv@yahoo.com` | Báo "Vui lòng nhập địa chỉ Gmail hợp lệ của nhân viên (ví dụ: ten.nhanvien@gmail.com)." | | |
| 2 | Thêm nhân viên với SĐT trùng nhân viên khác | `0911222301` | Báo "Số điện thoại 0911222301 đã thuộc một tài khoản khác (khách hàng hoặc nhân viên)." | | |
| 3 | Thêm nhân viên hợp lệ | Họ tên, Gmail mới, SĐT mới | Tạo được, trạng thái chờ đổi mật khẩu; mật khẩu ban đầu là SĐT (E2E-NV-01) | | |
| 4 | Thêm nhân viên khác với Gmail ở bước 3 | Gmail bước 3 | Báo Gmail đã thuộc một tài khoản khác | | |
| 5 | Tìm nhân viên theo tên / Gmail / SĐT, lọc trạng thái | – | Kết quả đúng | | |
| 6 | Sửa họ tên và SĐT | SĐT mới | Lưu thành công | | |
| 7 | Khóa nhân viên kèm lý do khi nhân viên đang đăng nhập | – | Trong khoảng 1 phút, phiên của nhân viên bị đăng xuất; đăng nhập lại bị chặn | | |
| 8 | Đặt lại mật khẩu khi đang khóa | – | Báo "Tài khoản đang bị khóa. Hãy mở khóa trước khi đặt lại mật khẩu." | | |
| 9 | Mở khóa | – | Nhân viên đăng nhập lại được | | |
| 10 | Đặt lại mật khẩu | – | Mật khẩu trở về SĐT; nhân viên đăng nhập lại bị bắt đổi mật khẩu | | |

- **Hậu điều kiện:** Tài khoản nhân viên được tạo, cập nhật, khóa / mở khóa và đặt lại mật khẩu đúng quy định.

### E2E-QTV-04: Quản lý khách hàng

- **Chức năng đáp ứng:** FR25 (CN54 – Xem danh sách khách hàng; CN55 – Xem chi tiết khách hàng; CN56 – Khóa / mở khóa tài khoản khách hàng; CN57 – Cấp mật khẩu tạm cho khách hàng; CN58 – Xóa tài khoản khách hàng)
- **Tác nhân:** Quản trị viên (Khách hàng đăng nhập ở cửa sổ thứ 2)
- **Tiền điều kiện:** Có khách A đã có đơn hàng (`khach01@poppop.test`) và khách B mới đăng ký, chưa có đơn, chưa có yêu cầu bảo hành.

| Bước | Các bước tái hiện | Dữ liệu | Kết quả mong đợi | Kết quả thực tế | Trạng thái |
|:---|:---|:---|:---|:---|:---|
| 1 | Menu Khách hàng, tìm theo tên / email / SĐT, lọc trạng thái | – | Kết quả đúng; không có tài khoản nhân viên, quản trị viên | | |
| 2 | Mở chi tiết khách A | – | Có thông tin và lịch sử đơn hàng của khách | | |
| 3 | Khóa khách A kèm lý do khi khách đang ở trang thanh toán | "Bom hàng nhiều lần" | Báo đã khóa; trong khoảng 1 phút khách bị đăng xuất, không đặt được đơn; đăng nhập lại bị chặn | | |
| 4 | Mở khóa khách A | – | Báo "Đã mở khóa tài khoản."; khách đăng nhập lại được | | |
| 5 | Cấp mật khẩu tạm cho khách A | – | Mật khẩu tạm hiện **một lần**; khách đăng nhập bằng mật khẩu này bị bắt đổi mật khẩu (E2E-KH-08 bước 9) | | |
| 6 | Xóa khách A, nhập đúng email xác nhận | Email khách A | Bị chặn: "Không thể xóa: tài khoản có … đơn hàng và … yêu cầu bảo hành … Hãy khóa tài khoản thay vì xóa." | | |
| 7 | Xóa khách B, nhập sai email xác nhận | Email khác | Báo "Email xác nhận không khớp. Vui lòng nhập đúng email của tài khoản cần xóa." | | |
| 8 | Xóa khách B, nhập đúng email xác nhận | Email khách B | Xóa thành công; khách B không còn trong danh sách, không đăng nhập được | | |

- **Hậu điều kiện:** Tài khoản khách hàng được quản lý đúng quy định; tài khoản đã phát sinh giao dịch không bị xóa.

### E2E-QTV-05: Cấu hình chính sách bảo hành

- **Chức năng đáp ứng:** FR21 (CN40 – Cập nhật thời hạn đổi hàng lỗi theo thương hiệu; CN41 – Cập nhật chính sách bảo hành theo thương hiệu và danh mục; CN42 – Cập nhật loại lỗi)
- **Tác nhân:** Quản trị viên (Khách hàng kiểm tra ở `/Claims/Start`)
- **Tiền điều kiện:** Khách `khach01@poppop.test` có đơn đã giao gồm vợt Yonex.

| Bước | Các bước tái hiện | Dữ liệu | Kết quả mong đợi | Kết quả thực tế | Trạng thái |
|:---|:---|:---|:---|:---|:---|
| 1 | Menu Chính sách bảo hành, đổi số ngày đổi hàng lỗi của Yonex → Lưu | 3 → 10 | Lưu thành công | | |
| 2 | (Khách) mở `/Claims/Start` | – | Hạn đổi lỗi của sản phẩm Yonex tính theo 10 ngày | | |
| 3 | Đổi số ngày bảo hành Yonex × Vợt; nhập số âm | 90 → 180; -1 | Số âm bị từ chối; 180 được lưu, hạn bảo hành phía khách cập nhật | | |
| 4 | Đặt số ngày bảo hành = 0 | 0 | Phía khách không chọn được loại yêu cầu Bảo hành cho sản phẩm đó | | |
| 5 | Đổi phạm vi một loại lỗi thành "Không áp dụng" | – | Loại lỗi đó không còn được chọn khi khách tạo yêu cầu | | |
| 6 | Khôi phục cấu hình ban đầu | – | Phía khách trở lại như trước | | |

- **Hậu điều kiện:** Thời hạn và loại lỗi phía khách hàng luôn theo đúng cấu hình mới nhất của quản trị viên.

### E2E-QTV-06: Xem tổng quan, báo cáo doanh thu và xuất Excel

- **Chức năng đáp ứng:** FR28 (CN67 – Xem tổng quan; CN68 – Xem báo cáo doanh thu; CN69 – Xuất báo cáo Excel)
- **Tác nhân:** Quản trị viên
- **Tiền điều kiện:** Trong kỳ kiểm thử đã có đơn giao thành công (E2E-KH-02), đơn VNPAY đã thanh toán (E2E-KH-03), đơn Đã hủy và đơn Đã hoàn tiền (E2E-KH-04, E2E-NV-03); ghi lại tổng tiền từng đơn.

| Bước | Các bước tái hiện | Dữ liệu | Kết quả mong đợi | Kết quả thực tế | Trạng thái |
|:---|:---|:---|:---|:---|:---|
| 1 | Mở `/Admin/Dashboard` | – | Doanh thu, số đơn, số đơn chờ xử lý khớp với dữ liệu đã tạo; các biểu đồ có dữ liệu thật | | |
| 2 | Menu Báo cáo, chọn "7 ngày qua" | – | Doanh thu = tổng các đơn **Đã giao thành công** theo ngày thanh toán (giờ Việt Nam), gồm phí vận chuyển; đơn hủy / đã hoàn tiền không được tính | | |
| 3 | Lần lượt chọn 30 ngày, tháng này, tháng trước, năm nay | – | Số liệu thay đổi đúng; khoảng > 62 ngày gộp theo tháng | | |
| 4 | Chọn khoảng tự chọn có "từ ngày" sau "đến ngày" | – | Báo lỗi hoặc tự điều chỉnh, không lỗi hệ thống | | |
| 5 | So sánh Tổng quan và Báo cáo cùng kỳ | – | Hai nơi cho cùng một số liệu | | |
| 6 | Bấm "Xuất Excel" | – | Tải về tệp `.xlsx` mở được bằng Excel; số liệu khớp màn hình | | |

- **Hậu điều kiện:** Quản trị viên có số liệu doanh thu chính xác và tệp báo cáo để lưu trữ.

### E2E-QTV-07: Phân quyền khu quản trị

- **Chức năng đáp ứng:** FR03, FR02 (CN05 – Đăng nhập trang quản lý; CN06 – Đăng xuất)
- **Tác nhân:** Quản trị viên
- **Tiền điều kiện:** Có tài khoản quản trị viên, nhân viên, khách hàng.

| Bước | Các bước tái hiện | Dữ liệu | Kết quả mong đợi | Kết quả thực tế | Trạng thái |
|:---|:---|:---|:---|:---|:---|
| 1 | Mở `/admin/login`, đăng nhập bằng số điện thoại | `0900000000` | Báo nhập email hợp lệ / đăng nhập không hợp lệ; không vào được | | |
| 2 | Đăng nhập bằng email quản trị viên | `admin@poppop.test` | Vào Trang tổng quan quản trị (`/Admin/Dashboard`); menu quản trị đầy đủ | | |
| 3 | Mở các trang nhân viên | `/Staff/Orders`, `/Staff/Claims` | Truy cập được; vẫn hiện menu quản trị, mục đang mở được tô sáng | | |
| 4 | Với tài khoản khách hàng và nhân viên, gọi lần lượt các địa chỉ `/Admin/*` | – | Khách hàng, nhân viên: Từ chối truy cập; chưa đăng nhập: chuyển `/admin/login` | | |
| 5 | Gửi yêu cầu POST (cập nhật trạng thái, khóa tài khoản) thiếu mã chống giả mạo | – | Bị từ chối (400) | | |
| 6 | Đăng xuất, bấm Quay lại trên trình duyệt rồi thao tác | – | Không thực hiện được, phải đăng nhập lại | | |

- **Hậu điều kiện:** Mỗi tác nhân chỉ truy cập được đúng khu vực theo vai trò.

---

## 8. Kịch bản liên tác nhân (chạy hồi quy)

Các kịch bản trên được ghép thành 5 chuỗi để chạy hồi quy nhanh sau mỗi lần sửa lỗi:

| Chuỗi | Thứ tự kịch bản | Kiểm tra cuối |
|:---|:---|:---|
| C1 – Vòng đời khách hàng mới | E2E-VL-01 → E2E-VL-02 → E2E-VL-04 → E2E-KH-01 → E2E-KH-02 (song song E2E-NV-02) → E2E-QTV-06 | Tồn kho giảm đúng; đơn Đã thanh toán; doanh thu tăng đúng tổng đơn |
| C2 – Thanh toán VNPAY và hoàn tiền | E2E-KH-03 → E2E-KH-04 → E2E-QTV-02 → E2E-QTV-06 | Đơn trả qua VNPAY được ghi nhận; đơn quá hạn tự hủy; tiền đơn hủy được ghi Đã hoàn tiền; kho hoàn đủ |
| C3 – Hủy đơn và trao đổi | E2E-KH-05 → E2E-NV-03 → E2E-NV-06 | Tin nhắn hai chiều hiện ngay; đơn hủy có lý do; tồn kho hoàn đủ |
| C4 – Bảo hành | E2E-QTV-05 → E2E-KH-06 (song song E2E-NV-04) → E2E-KH-07 → E2E-NV-05 | Mỗi bước có thông báo; tồn kho trừ 1 khi cửa hàng đổi; lịch sử trạng thái đầy đủ |
| C5 – Nhân sự và phân quyền | E2E-QTV-03 → E2E-NV-01 → E2E-NV-02 → E2E-QTV-04 → E2E-QTV-07 | Nhân viên mới làm việc được, không vào được khu quản trị; bị khóa thì mất phiên |

## 9. Ma trận bao phủ chức năng

| Kịch bản | Chức năng được kiểm tra |
|:---|:---|
| E2E-VL-01 | CN10, CN11, CN12, CN13, CN14, CN15 |
| E2E-VL-02 | CN11, CN12, CN15 |
| E2E-VL-03 | CN04, CN16 |
| E2E-VL-04 | CN01, CN02, CN03, CN04 |
| E2E-KH-01 | CN07 |
| E2E-KH-02 | CN16, CN17, CN18, CN19, CN20, CN21, CN22, CN64, CN65, CN66 |
| E2E-KH-03 | CN20, CN22, CN70 |
| E2E-KH-04 | CN23, CN28, CN64 |
| E2E-KH-05 | CN22, CN26, CN64 |
| E2E-KH-06 | CN29, CN30, CN31, CN32, CN34 |
| E2E-KH-07 | CN29, CN33 |
| E2E-KH-08 | CN04, CN06, CN07, CN08 |
| E2E-NV-01 | CN05, CN06, CN08, CN09 |
| E2E-NV-02 | CN24, CN25, CN26, CN27, CN64 |
| E2E-NV-03 | CN28, CN53 |
| E2E-NV-04 | CN35, CN36, CN37, CN38, CN39 |
| E2E-NV-05 | CN36, CN37 |
| E2E-NV-06 | CN64, CN65, CN66 |
| E2E-QTV-01 | CN43, CN44, CN45, CN46, CN47, CN48, CN49, CN50, CN51, CN52 |
| E2E-QTV-02 | CN52, CN53 |
| E2E-QTV-03 | CN59, CN60, CN61, CN62, CN63 |
| E2E-QTV-04 | CN54, CN55, CN56, CN57, CN58 |
| E2E-QTV-05 | CN40, CN41, CN42 |
| E2E-QTV-06 | CN67, CN68, CN69 |
| E2E-QTV-07 | CN05, CN06 |

Tất cả 70 chức năng (CN01 – CN70) đều được ít nhất một kịch bản kiểm tra.

## 10. Mẫu ghi nhận kết quả và báo lỗi

Kết quả được ghi ngay trong hai cột **Kết quả thực tế** và **Trạng thái** của từng bước (trong file này hoặc file Excel `Docs/Kich-ban-kiem-thu-E2E.xlsx`). Ví dụ:

| Mã kịch bản | Bước | Kết quả mong đợi | Kết quả thực tế | Trạng thái |
|:---|:---|:---|:---|:---|
| E2E-KH-02 | 8 | Đơn `PP-…` Chờ xác nhận, Chưa thanh toán; giỏ trống; tồn kho giảm | Tạo đơn PP-…, Chờ xác nhận, Chưa thanh toán; giỏ trống; tồn kho SP-A giảm 2 | Pass |

**Mẫu báo lỗi** (cho mỗi bước Fail): Mã lỗi · Mã kịch bản và bước · Mức độ · Các bước tái hiện · Kết quả thực tế · Kết quả mong đợi · Ảnh chụp / log · Trạng thái lỗi (Mới / Đang sửa / Đã sửa / Đóng).
