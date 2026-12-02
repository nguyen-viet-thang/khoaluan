# Tạo dữ liệu mẫu cho các LUỒNG ĐƠN HÀNG: mỗi trạng thái (Chờ xác nhận -> Hoàn thành / Đã hủy),
# COD và VNPAY (đã thanh toán, chờ hoàn tiền, đã hoàn tiền), khách vãng lai, tin nhắn trao đổi trong đơn
# và thông báo cho khách.
# Mọi đơn có Note bắt đầu bằng '[Dữ liệu mẫu luồng]'. Chạy lại script sẽ xóa đơn mẫu cũ (trừ đơn đã có yêu cầu
# bảo hành), trả lại tồn kho của chúng rồi tạo lại từ đầu.
# Tồn kho được trừ giống như khi đặt hàng thật (kèm lịch sử xuất kho); đơn hủy được hoàn kho.
# Cách chạy (trong thư mục dự án):  powershell -ExecutionPolicy Bypass -File Docs\Seed-OrderFlows.ps1
param([string]$Server = '(localdb)\MSSQLLocalDB', [string]$Database = 'PopPopShop')

$tag = '[Dữ liệu mẫu luồng]'
$staff = 'nhanvien01@poppop.test'
$alphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789'   # giống ShortCodeGenerator (không có 0/O/1/I/L)
$rng = New-Object System.Random

# Status: 1 Chờ xác nhận, 2 Đã xác nhận, 3 Đang xử lý, 4 Đang giao, 5 Hoàn thành, 6 Đã hủy
# Method: 1 COD, 2 VNPAY.  Pay: 1 Chưa thanh toán, 3 Đã thanh toán, 4 Chờ hoàn tiền, 5 Đã hoàn tiền
# Lines: (mã phiên bản, số lượng). HoursAgo: thời điểm đặt hàng.
$scenarios = @(
    @{ User = 'khach03@poppop.test'; Status = 1; Method = 1; Pay = 1; HoursAgo = 1;   Lines = @(@(11, 1), @(82, 2));
       Desc = 'COD chờ xác nhận (khách còn tự hủy được)'; Note = 'Giao giờ hành chính giúp em.' },
    @{ User = 'khach04@poppop.test'; Status = 2; Method = 1; Pay = 1; HoursAgo = 6;   Lines = @(@(76, 2), @(95, 2));
       Desc = 'COD đã xác nhận'; Chat = $true },
    @{ User = 'khach05@poppop.test'; Status = 3; Method = 1; Pay = 1; HoursAgo = 20;  Lines = @(@(12, 1), @(92, 1));
       Desc = 'COD đang xử lý (đóng gói)' },
    @{ User = 'khach06@poppop.test'; Status = 4; Method = 1; Pay = 1; HoursAgo = 30;  Lines = @(@(49, 1), @(64, 1), @(98, 2));
       Desc = 'COD đang giao' ; Chat = $true },
    @{ User = 'khach07@poppop.test'; Status = 5; Method = 1; Pay = 3; HoursAgo = 96;  Lines = @(@(73, 2), @(84, 1));
       Desc = 'COD hoàn thành (đã thu tiền)' },
    @{ User = 'khach08@poppop.test'; Status = 6; Method = 1; Pay = 1; HoursAgo = 50;  Lines = @(@(86, 1), @(100, 1));
       Desc = 'COD khách tự hủy'; Cancel = 'Khách hàng đã hủy đơn. Lý do: Đặt nhầm màu cước.' },
    @{ User = 'khach09@poppop.test'; Status = 6; Method = 1; Pay = 1; HoursAgo = 70;  Lines = @(,@(77, 1));
       Desc = 'COD cửa hàng hủy'; Cancel = 'Cửa hàng đã hủy đơn (Trần Văn Long). Lý do: Không liên lạc được với người nhận.' },
    @{ User = 'khach03@poppop.test'; Status = 2; Method = 2; Pay = 3; HoursAgo = 4;   Lines = @(@(75, 1), @(93, 2));
       Desc = 'VNPAY đã thanh toán, đã xác nhận' },
    @{ User = 'khach04@poppop.test'; Status = 4; Method = 2; Pay = 3; HoursAgo = 28;  Lines = @(@(11, 1), @(88, 1));
       Desc = 'VNPAY đã thanh toán, đang giao' },
    @{ User = 'khach05@poppop.test'; Status = 6; Method = 2; Pay = 4; HoursAgo = 26;  Lines = @(,@(74, 1));
       Desc = 'VNPAY đã hủy - CHỜ HOÀN TIỀN (test luồng hoàn tiền)'; Cancel = 'Cửa hàng đã hủy đơn (Trần Văn Long). Lý do: Hết hàng tốc độ cầu khách chọn.' },
    @{ User = 'khach06@poppop.test'; Status = 6; Method = 2; Pay = 5; HoursAgo = 120; Lines = @(@(91, 2), @(97, 1));
       Desc = 'VNPAY đã hủy - đã hoàn tiền'; Cancel = 'Khách hàng đã hủy đơn. Lý do: Muốn đổi sang sản phẩm khác.'; Refund = 'FT26113045821' },
    @{ Guest = 'Phan Quốc Tuấn'; GuestPhone = '0936112233'; GuestEmail = 'tuan.khachle@poppop.test';
       Status = 1; Method = 1; Pay = 1; HoursAgo = 2;   Lines = @(@(72, 1), @(96, 2));
       Desc = 'Khách vãng lai COD, đã xác nhận qua email, chờ cửa hàng xác nhận' },
    @{ Guest = 'Lý Thị Hồng'; GuestPhone = '0977445566'; GuestEmail = 'hong.khachle@poppop.test';
       Status = 5; Method = 1; Pay = 3; HoursAgo = 150; Lines = @(@(83, 2), @(101, 1));
       Desc = 'Khách vãng lai COD hoàn thành' }
)
$addresses = @(
    '25 Hoàng Quốc Việt, Phường Nghĩa Đô, Quận Cầu Giấy, Hà Nội',
    '102 Nguyễn Trãi, Phường Thượng Đình, Quận Thanh Xuân, Hà Nội',
    '8 Lê Lợi, Phường Bến Thành, Quận 1, TP. Hồ Chí Minh',
    '56 Bạch Đằng, Phường Hải Châu 1, Quận Hải Châu, Đà Nẵng',
    '17 Lạch Tray, Phường Lạch Tray, Quận Ngô Quyền, Hải Phòng'
)
$statusText = @{ 2 = 'đã được xác nhận'; 3 = 'đang được chuẩn bị'; 4 = 'đang được giao'; 5 = 'đã giao thành công'; 6 = 'đã bị hủy' }

function Q([string]$s) { if ($null -eq $s) { 'NULL' } else { "N'" + $s.Replace("'", "''") + "'" } }
function T([datetime]$d) { "'" + $d.ToString('yyyy-MM-ddTHH:mm:ss') + "'" }

$sql = New-Object System.Text.StringBuilder
[void]$sql.AppendLine("SET NOCOUNT ON; SET XACT_ABORT ON; BEGIN TRAN;")

# ---- Xóa dữ liệu mẫu cũ (trả lại kho cho các đơn chưa hoàn kho) ----
[void]$sql.AppendLine(@"
DECLARE @old TABLE (Id int, Code nvarchar(32), Released bit);
INSERT @old SELECT o.Id, o.OrderCode, CASE WHEN o.StockReleasedAt IS NULL THEN 0 ELSE 1 END FROM Orders o
WHERE o.Note LIKE N'[[]Dữ liệu mẫu luồng]%' AND NOT EXISTS (SELECT 1 FROM WarrantyClaims c WHERE c.OrderId = o.Id);
UPDATE v SET StockQuantity = v.StockQuantity + x.q FROM ProductVariants v
JOIN (SELECT oi.ProductVariantId, SUM(oi.Quantity) q FROM OrderItems oi JOIN @old i ON i.Id = oi.OrderId WHERE i.Released = 0 GROUP BY oi.ProductVariantId) x
  ON x.ProductVariantId = v.Id;
DELETE t FROM InventoryTransactions t JOIN @old i ON t.Note LIKE N'%' + i.Code + N'%';
DELETE n FROM Notifications n JOIN @old i ON n.Url LIKE N'/Orders/Details/' + CAST(i.Id AS nvarchar(20)) + N'%'
                                         OR n.Url LIKE N'/Staff/Orders/Details/' + CAST(i.Id AS nvarchar(20)) + N'%';
DELETE o FROM Orders o JOIN @old i ON i.Id = o.Id;   -- OrderItems, OrderMessages xóa theo (cascade)
DECLARE @n int = (SELECT COUNT(*) FROM @old); PRINT N'Đã xóa ' + CAST(@n AS nvarchar(10)) + N' đơn mẫu cũ.';

DECLARE @u nvarchar(450), @name nvarchar(256), @phone nvarchar(32), @email nvarchar(256), @o int, @sub decimal(18,2), @staffId nvarchar(450), @staffName nvarchar(256);
SELECT @staffId = Id, @staffName = FullName FROM AspNetUsers WHERE UserName = N'$staff';
"@)

$i = 0
foreach ($s in $scenarios) {
    $now = (Get-Date).ToUniversalTime()
    $created = $now.AddHours(-$s.HoursAgo)
    $updated = $created.AddHours([Math]::Min(2 + $s.HoursAgo / 4, $s.HoursAgo - 0.1))
    $code = 'PP-' + $created.AddHours(7).ToString('yyMMdd') + '-' + (-join (1..6 | ForEach-Object { $alphabet[$rng.Next($alphabet.Length)] }))
    $address = $addresses[$i % $addresses.Count]; $i++

    $paidAt = 'NULL'
    if ($s.Method -eq 2) { $paidAt = T $created.AddMinutes(3) }          # VNPAY trả ngay khi đặt
    elseif ($s.Pay -eq 3) { $paidAt = T $updated }                         # COD thu tiền lúc giao
    $delivered = if ($s.Status -eq 5) { T $updated } else { 'NULL' }
    $released = if ($s.Status -eq 6) { T $updated } else { 'NULL' }
    $refundedAt = if ($s.Pay -eq 5) { T $updated.AddHours(3) } else { 'NULL' }
    $confirmedByEmail = if ($s.Guest) { T $created.AddMinutes(10) } else { 'NULL' }

    $notes = @($tag + ' ' + $s.Desc)
    if ($s.Note) { $notes += $s.Note }
    if ($s.Guest) { $notes += 'Khách đã xác nhận đơn qua email.' }
    if ($s.Method -eq 2) { $notes += "Đã thanh toán VNPAY (mã giao dịch 1456" + $rng.Next(1000, 9999) + ")." }
    if ($s.Cancel) { $notes += $s.Cancel }
    if ($s.Method -eq 2 -and $s.Status -eq 6) { $notes += 'Đơn đã thanh toán nên cần hoàn tiền cho khách.' }
    if ($s.Refund) { $notes += "Đã hoàn tiền cho khách (Trần Văn Long, mã giao dịch $($s.Refund))." }
    $noteSql = Q ($notes -join "`n")

    if ($s.Guest) {
        [void]$sql.AppendLine("SELECT @u = NULL, @name = $(Q $s.Guest), @phone = '$($s.GuestPhone)', @email = $(Q $s.GuestEmail);")
    } else {
        [void]$sql.AppendLine("SELECT @u = NULL; SELECT @u = Id, @name = ISNULL(FullName, UserName), @phone = ISNULL(PhoneNumber, '0901234567'), @email = Email FROM AspNetUsers WHERE UserName = N'$($s.User)';")
    }
    $who = if ($s.Guest) { "khách vãng lai $($s.Guest)" } else { $s.User }
    $skip = if ($s.Guest) { '1 = 0' } else { '@u IS NULL' }
    [void]$sql.AppendLine(@"
IF $skip PRINT N'Bỏ qua: không có tài khoản $($s.User)'
ELSE BEGIN
  INSERT INTO Orders (UserId, OrderCode, Status, TotalAmount, ShippingFee, Note, RecipientName, RecipientPhone, ShippingAddress,
                      CreatedAt, UpdatedAt, PaidAt, DeliveredAt, PaymentMethod, PaymentStatus, StockReleasedAt,
                      RefundReference, RefundedAt, ConfirmedByEmailAt, CustomerEmail)
  VALUES (@u, '$code', $($s.Status), 0, 0, $noteSql, @name, @phone, N'$address',
          $(T $created), $(T $updated), $paidAt, $delivered, $($s.Method), $($s.Pay), $released,
          $(Q $s.Refund), $refundedAt, $confirmedByEmail, @email);
  SET @o = SCOPE_IDENTITY();
"@)
    foreach ($line in $s.Lines) {
        $vid = $line[0]; $qty = $line[1]
        [void]$sql.AppendLine(@"
  INSERT INTO OrderItems (OrderId, ProductVariantId, ProductName, SKU, UnitPrice, Quantity, TotalPrice)
    SELECT @o, v.Id, p.Name, v.SKU, v.Price, $qty, v.Price * $qty FROM ProductVariants v JOIN Products p ON p.Id = v.ProductId WHERE v.Id = $vid;
  UPDATE ProductVariants SET StockQuantity = StockQuantity - $qty WHERE Id = $vid;
  INSERT INTO InventoryTransactions (ProductVariantId, Type, Quantity, Note, CreatedAt) VALUES ($vid, 2, -$qty, N'Xuất kho cho đơn hàng $code', $(T $created));
"@)
        if ($s.Status -eq 6) {
            $why = if ($s.Cancel -like 'Khách*') { "Hoàn kho do khách hủy đơn hàng $code" } else { "Hoàn kho do hủy đơn hàng $code" }
            [void]$sql.AppendLine(@"
  UPDATE ProductVariants SET StockQuantity = StockQuantity + $qty WHERE Id = $vid;
  INSERT INTO InventoryTransactions (ProductVariantId, Type, Quantity, Note, CreatedAt) VALUES ($vid, 7, $qty, N'$why', $released);
"@)
        }
    }
    [void]$sql.AppendLine(@"
  SELECT @sub = SUM(TotalPrice) FROM OrderItems WHERE OrderId = @o;
  UPDATE Orders SET ShippingFee = CASE WHEN @sub >= 500000 THEN 0 ELSE 30000 END,
                    TotalAmount = @sub + CASE WHEN @sub >= 500000 THEN 0 ELSE 30000 END WHERE Id = @o;
"@)
    # Thông báo cho khách có tài khoản về trạng thái hiện tại của đơn.
    if (-not $s.Guest -and $s.Status -ne 1) {
        $title = "Đơn hàng $code $($statusText[$s.Status])"
        $msg = if ($s.Pay -eq 4) { 'Đơn đã hủy. Cửa hàng sẽ hoàn lại số tiền bạn đã thanh toán qua VNPAY.' }
               elseif ($s.Pay -eq 5) { "Cửa hàng đã hoàn tiền cho đơn này (mã giao dịch $($s.Refund))." }
               else { 'Bấm để xem chi tiết đơn hàng.' }
        [void]$sql.AppendLine("  INSERT INTO Notifications (UserId, Title, Message, Url, IsRead, CreatedAt) VALUES (@u, $(Q $title), $(Q $msg), N'/Orders/Details/' + CAST(@o AS nvarchar(20)), 0, $(T $updated));")
    }
    # Tin nhắn trao đổi giữa khách và nhân viên trong đơn.
    if ($s.Chat) {
        [void]$sql.AppendLine(@"
  INSERT INTO OrderMessages (OrderId, SenderUserId, FromStaff, Body, CreatedAt, ReadAt) VALUES
    (@o, @u, 0, N'Shop ơi cho em hỏi khi nào đơn được giao ạ?', $(T $created.AddHours(1)), $(T $created.AddHours(1.5))),
    (@o, @staffId, 1, N'Chào anh/chị, đơn dự kiến giao trong 2-3 ngày tới. Shipper sẽ gọi trước khi giao ạ.', $(T $created.AddHours(1.6)), NULL);
  INSERT INTO Notifications (UserId, Title, Message, Url, IsRead, CreatedAt) VALUES
    (@u, N'Tin nhắn mới về đơn $code', N'Chào anh/chị, đơn dự kiến giao trong 2-3 ngày tới.', N'/Orders/Details/' + CAST(@o AS nvarchar(20)) + N'#order-chat', 0, $(T $created.AddHours(1.6)));
"@)
    }
    [void]$sql.AppendLine("  PRINT N'$code  $($s.Desc)  ($who)';")
    [void]$sql.AppendLine("END")
}
[void]$sql.AppendLine("IF EXISTS (SELECT 1 FROM ProductVariants WHERE StockQuantity < 0) BEGIN RAISERROR(N'Tồn kho bị âm - hủy toàn bộ.', 16, 1); ROLLBACK; RETURN; END")
[void]$sql.AppendLine("COMMIT;")

$file = Join-Path ([IO.Path]::GetTempPath()) 'poppop-seed-order-flows.sql'
[IO.File]::WriteAllText($file, $sql.ToString(), (New-Object Text.UTF8Encoding $true))
sqlcmd -S $Server -d $Database -I -b -f 65001 -i $file
$exit = $LASTEXITCODE
Remove-Item $file
exit $exit
