# Dựng slide thuyết trình PopPop theo đúng mẫu của khoa (mau-slide.pptx).
# Phong cách: nền + tiêu đề của mẫu, chữ Times New Roman như báo cáo, chỉ dùng xanh của mẫu + đen + xám.
# Nội dung, số liệu, tên hình lấy từ BaoCaoKhoaLuan_PopPop_.docx; ảnh trong media-v3 trích từ báo cáo.
# Chạy: powershell -ExecutionPolicy Bypass -File build-slides-v3.ps1
param(
  [string]$Template = "$PSScriptRoot\mau-slide.pptx",
  [string]$Media = "$PSScriptRoot\media-v3",
  [string]$Out = "$PSScriptRoot\PopPop_ThuyetTrinh_v3.pptx",
  [string]$PngDir = ""
)
$ErrorActionPreference = "Stop"

$FONT = "Times New Roman"
$BLUE = "2E75B5"   # màu xanh của tiêu đề trong mẫu
$INK = "000000"; $GRAY = "595959"; $LINE = "BFBFBF"; $TINT = "F2F6FB"; $WHITE = "FFFFFF"
$X0 = 44; $X1 = 916; $W = $X1 - $X0

function C([string]$h) { [Convert]::ToInt32($h.Substring(0,2),16) + 256*[Convert]::ToInt32($h.Substring(2,2),16) + 65536*[Convert]::ToInt32($h.Substring(4,2),16) }

function T($s, $x, $y, $w, $h, [string]$text, $size = 18, $col = $INK, [bool]$bold = $false, $align = 1, [bool]$italic = $false, $anchor = 1) {
  $sh = $s.Shapes.AddTextbox(1, $x, $y, $w, $h)
  $tf = $sh.TextFrame; $tf.WordWrap = -1; $tf.AutoSize = 0
  $tf.MarginLeft = 0; $tf.MarginRight = 0; $tf.MarginTop = 0; $tf.MarginBottom = 0; $tf.VerticalAnchor = $anchor
  $sh.Height = $h
  $tr = $tf.TextRange; $tr.Text = $text
  $tr.Font.Name = $FONT; $tr.Font.Size = $size; $tr.Font.Color.RGB = (C $col)
  $tr.Font.Bold = $(if ($bold) { -1 } else { 0 }); $tr.Font.Italic = $(if ($italic) { -1 } else { 0 })
  $tr.ParagraphFormat.Alignment = $align
  return $sh
}

# Đậm phần đầu dòng tới dấu ":" (nhãn kiểu "Tính tin cậy:")
function BoldLead($sh) {
  $tr = $sh.TextFrame.TextRange
  for ($i = 1; $i -le $tr.Paragraphs().Count; $i++) {
    $p = $tr.Paragraphs($i); $k = $p.Text.IndexOf(":")
    if ($k -gt 0) { $p.Characters(1, $k + 1).Font.Bold = -1 }
  }
}

function Bul($s, $x, $y, $w, $h, [string[]]$items, $size = 18, $gap = 6) {
  $sh = T $s $x $y $w $h ($items -join "`r") $size
  $tr = $sh.TextFrame.TextRange
  for ($i = 1; $i -le $tr.Paragraphs().Count; $i++) {
    $pf = $tr.Paragraphs($i).ParagraphFormat
    $pf.Bullet.Visible = -1; $pf.Bullet.Character = 8226; $pf.Bullet.Font.Name = "Arial"
    $pf.Bullet.Font.Color.RGB = (C $BLUE); $pf.SpaceAfter = $gap
  }
  $sh.TextFrame.Ruler.Levels(1).FirstMargin = 0
  $sh.TextFrame.Ruler.Levels(1).LeftMargin = 16
  return $sh
}

function Box($s, $x, $y, $w, $h, $fill = $WHITE, $line = $LINE) {
  $sh = $s.Shapes.AddShape(1, $x, $y, $w, $h)
  $sh.Fill.Solid(); $sh.Fill.ForeColor.RGB = (C $fill); $sh.Shadow.Visible = 0
  if ($line) { $sh.Line.Visible = -1; $sh.Line.ForeColor.RGB = (C $line); $sh.Line.Weight = 0.75 } else { $sh.Line.Visible = 0 }
  $sh.TextFrame.TextRange.Text = ""
  return $sh
}

# Ô có chữ căn giữa (dùng cho sơ đồ đơn giản)
function Cell($s, $x, $y, $w, $h, [string]$text, $size = 16, [bool]$bold = $false, $fill = $WHITE, $col = $INK, $line = $BLUE) {
  $sh = Box $s $x $y $w $h $fill $line
  $tf = $sh.TextFrame; $tf.WordWrap = -1; $tf.MarginLeft = 4; $tf.MarginRight = 4; $tf.MarginTop = 2; $tf.MarginBottom = 2; $tf.VerticalAnchor = 3
  $tr = $tf.TextRange; $tr.Text = $text; $tr.Font.Name = $FONT; $tr.Font.Size = $size; $tr.Font.Color.RGB = (C $col)
  $tr.Font.Bold = $(if ($bold) { -1 } else { 0 }); $tr.ParagraphFormat.Alignment = 2
  return $sh
}

function Pic($s, [string]$name, $x, $y, $w, $h, [bool]$border = $true) {
  $path = Join-Path $Media $name
  $pic = $s.Shapes.AddPicture($path, 0, -1, 0, 0, -1, -1)
  $pic.LockAspectRatio = -1
  $sc = [Math]::Min($w / $pic.Width, $h / $pic.Height)
  $pic.Width = $pic.Width * $sc
  $pic.Left = $x + ($w - $pic.Width) / 2; $pic.Top = $y + ($h - $pic.Height) / 2
  if ($border) { $pic.Line.Visible = -1; $pic.Line.ForeColor.RGB = (C "D9D9D9"); $pic.Line.Weight = 0.75 }
  return $pic
}

# Ảnh + chú thích "Hình x.y. ..." giống báo cáo; chú thích nằm sát dưới ảnh
function Fig($s, [string]$name, $x, $y, $w, $h, [string]$cap, $capSize = 13) {
  $pic = Pic $s $name $x $y $w ($h - 20)
  $pic.Top = [single]$y
  T $s $x ($pic.Top + $pic.Height + 4) $w 16 $cap $capSize $GRAY $false 2 $true | Out-Null
  return $pic
}

function Tbl($s, $x, $y, [double[]]$colW, $rows, $rowH = 28, $size = 15, [int[]]$boldCols = @(), [int[]]$centerCols = @()) {
  $nr = $rows.Count; $nc = $colW.Count
  $tw = ($colW | Measure-Object -Sum).Sum
  $sh = $s.Shapes.AddTable($nr, $nc, $x, $y, $tw, $nr * $rowH)
  $t = $sh.Table
  $t.ApplyStyle("{5940675A-B579-460E-94D1-54222C63F5DA}", $false)
  for ($c = 1; $c -le $nc; $c++) { $t.Columns($c).Width = $colW[$c - 1] }
  for ($r = 1; $r -le $nr; $r++) {
    for ($c = 1; $c -le $nc; $c++) {
      $cl = $t.Cell($r, $c); $sp = $cl.Shape
      $sp.Fill.Solid(); $sp.Fill.ForeColor.RGB = (C $(if ($r -eq 1) { $BLUE } else { $WHITE }))
      $tf = $sp.TextFrame; $tf.MarginLeft = 6; $tf.MarginRight = 6; $tf.MarginTop = 3; $tf.MarginBottom = 3; $tf.VerticalAnchor = 3
      $tr = $tf.TextRange; $tr.Text = [string]$rows[$r - 1][$c - 1]
      $tr.Font.Name = $FONT; $tr.Font.Size = $size
      $tr.Font.Color.RGB = (C $(if ($r -eq 1) { $WHITE } else { $INK }))
      $tr.Font.Bold = $(if ($r -eq 1 -or ($boldCols -contains $c)) { -1 } else { 0 })
      $tr.ParagraphFormat.Alignment = $(if ($r -eq 1 -or ($centerCols -contains $c)) { 2 } else { 1 })
      foreach ($b in 1, 2, 3, 4) { $bd = $cl.Borders($b); $bd.Visible = -1; $bd.ForeColor.RGB = (C $LINE); $bd.Weight = 0.75 }
    }
    $t.Rows($r).Height = $rowH
  }
  return $sh
}

# ---------- Mở mẫu ----------
$pp = New-Object -ComObject PowerPoint.Application
if (Test-Path $Out) { Remove-Item $Out -Force }
$tmp = Join-Path $env:TEMP ("mau-" + [Guid]::NewGuid().ToString() + ".pptx")
Copy-Item $Template $tmp
$pres = $pp.Presentations.Open($tmp, $false, $false, $false)
$cover = $pres.Slides(1); $proto = $pres.Slides(2); $thanks = $pres.Slides(3)

function NewSlide([string]$title) {
  $sl = $proto.Duplicate().Item(1)
  $sl.MoveTo($pres.Slides.Count - 1)
  foreach ($sh in $sl.Shapes) {
    if ($sh.HasTextFrame -and $sh.TextFrame.TextRange.Text -eq "TIÊU ĐỀ") {
      $sh.Width = 800
      $tr = $sh.TextFrame.TextRange; $tr.Text = $title
      $tr.Font.Name = $FONT; $tr.Font.Bold = -1; $tr.Font.Color.RGB = (C $BLUE)
      $tr.Font.Size = $(if ($title.Length -gt 40) { 24 } else { 28 })
    }
  }
  return $sl
}

# Tiêu đề nhỏ của một khối nội dung
function Head($s, $x, $y, $w, [string]$text, $size = 20) { return (T $s $x $y $w 26 $text $size $BLUE $true) }

# ---------- 1. Bìa ----------
$s = $cover
$cx = 110; $cw = 810
T $s $cx 140 $cw 26 "KHÓA LUẬN TỐT NGHIỆP" 22 $INK $true 2 | Out-Null
T $s $cx 168 $cw 22 "NGÀNH CÔNG NGHỆ THÔNG TIN" 16 $INK $false 2 | Out-Null
T $s $cx 212 $cw 110 "XÂY DỰNG HỆ THỐNG WEBSITE QUẢN LÝ`rVÀ BÁN HÀNG TRỰC TUYẾN`rCỬA HÀNG CẦU LÔNG PÔPPÔP" 30 $BLUE $true 2 | Out-Null
$lab = T $s 250 345 190 120 "Giảng viên hướng dẫn:`rSinh viên thực hiện:" 18 $INK $true
$lab.TextFrame.TextRange.ParagraphFormat.SpaceAfter = 4
$val = T $s 450 345 330 120 "TS. Thái Thanh Tùng`rNguyễn Việt Thắng – 2110A01`rNguyễn Tiến Thành – 2110A02`rPhạm Trung Thắng – 2110A05`rVũ Anh Tuấn – 2110A05" 18 $INK
$val.TextFrame.TextRange.ParagraphFormat.SpaceAfter = 4
$val.TextFrame.TextRange.Paragraphs(1).Font.Bold = -1
T $s $cx 478 $cw 20 "Hà Nội, 2026" 16 $INK $false 2 $true | Out-Null

# ---------- 2. Nội dung trình bày ----------
$s = NewSlide "NỘI DUNG TRÌNH BÀY"
$agenda = @(
  @("01", "Chương 1. Tổng quan, khảo sát và xác định yêu cầu", "Giới thiệu đề tài, khảo sát, quy trình nghiệp vụ, yêu cầu hệ thống"),
  @("02", "Chương 2. Phân tích hệ thống", "Chức năng hệ thống, sơ đồ BFD, quy trình chức năng, DFD, mô hình dữ liệu"),
  @("03", "Chương 3. Thiết kế hệ thống", "Thiết kế cơ sở dữ liệu, thiết kế kiến trúc hệ thống"),
  @("04", "Chương 4. Triển khai chương trình", "Công nghệ sử dụng, kết quả triển khai"),
  @("05", "Kết luận", "Kết quả đạt được, hạn chế, hướng phát triển"))
$y = 92
foreach ($a in $agenda) {
  T $s 110 $y 70 56 $a[0] 34 $BLUE $true 1 $false 3 | Out-Null
  T $s 190 ($y + 4) 700 26 $a[1] 22 $INK $true | Out-Null
  T $s 190 ($y + 32) 700 22 $a[2] 16 $GRAY | Out-Null
  if ($a[0] -ne "05") { $ln = $s.Shapes.AddLine(190, $y + 68, 880, $y + 68); $ln.Line.ForeColor.RGB = (C "D9D9D9"); $ln.Line.Weight = 0.75 }
  $y += 78
}

# ---------- 3. Giới thiệu đề tài và mục tiêu ----------
$s = NewSlide "GIỚI THIỆU ĐỀ TÀI VÀ MỤC TIÊU"
Head $s $X0 88 420 "Bối cảnh" | Out-Null
Bul $s $X0 118 410 170 @(
  "Cửa hàng cầu lông kinh doanh nhiều sản phẩm với đa dạng thương hiệu, chủng loại, thông số và mức giá",
  "Quản lý sản phẩm, tồn kho, đơn hàng còn thủ công, dễ sai lệch",
  "Khách hàng có nhu cầu tìm kiếm, lựa chọn và đặt mua sản phẩm trực tuyến") 17 | Out-Null
Head $s $X0 300 420 "Mục đích" | Out-Null
T $s $X0 330 410 100 "Xây dựng website quản lý và bán hàng trực tuyến cho cửa hàng cầu lông PôpPôp: quản lý sản phẩm, tồn kho theo thuộc tính và thông số kỹ thuật; hỗ trợ khách hàng tìm kiếm, lựa chọn, mua hàng; thống kê, báo cáo." 17 | Out-Null
Head $s 490 88 426 "Mục tiêu cụ thể" | Out-Null
$goals = @(
  @("MT1", "Nhanh chóng và hiệu quả", "Tự động hóa nhập hàng, tồn kho, bán hàng, xử lý đơn; hạn chế sai sót"),
  @("MT2", "Quản lý dễ dàng", "Sản phẩm, biến thể, tồn kho, khách hàng, đơn hàng trên một hệ thống; phân quyền"),
  @("MT3", "Tập trung dữ liệu", "Cơ sở dữ liệu tập trung, nhất quán, phục vụ tra cứu và báo cáo"))
$y = 120
foreach ($g in $goals) {
  Box $s 490 $y 426 76 $TINT $null | Out-Null
  T $s 502 $y 56 76 $g[0] 20 $BLUE $true 1 $false 3 | Out-Null
  T $s 566 ($y + 10) 340 22 $g[1] 18 $INK $true | Out-Null
  T $s 566 ($y + 34) 340 40 $g[2] 15 $GRAY | Out-Null
  $y += 86
}
T $s 490 382 426 22 "Điểm khác biệt so với đề tài liên quan (Razido, Kids Plaza)" 16 $INK $true | Out-Null
Bul $s 490 408 426 70 @(
  "Quản lý sản phẩm theo thông số kỹ thuật đặc thù từng loại dụng cụ",
  "Quản lý tồn kho chi tiết theo từng biến thể sản phẩm") 16 4 | Out-Null

# ---------- 4. Khảo sát ----------
$s = NewSlide "KHẢO SÁT VÀ THU THẬP THÔNG TIN"
Head $s $X0 88 420 "Phương pháp khảo sát" | Out-Null
$m = Bul $s $X0 118 420 120 @(
  "Quan sát trực tiếp: hoạt động tại cửa hàng",
  "Khảo sát bằng câu hỏi: Google Forms, 45 khách hàng",
  "Nghiên cứu hệ thống tương tự: thegioicaulong.vn, fbshop.vn") 17
BoldLead $m
Head $s $X0 250 420 "Kết quả nổi bật" | Out-Null
$stats = @(
  @("82,3%", "khách hàng có nhu cầu mua hàng qua website của cửa hàng"),
  @("73,3%", "vẫn mua trực tiếp tại cửa hàng"),
  @("31,1%", "gặp khó khi mua trực tuyến vì thông tin sản phẩm chưa đầy đủ"))
$y = 282
foreach ($st in $stats) {
  T $s $X0 $y 100 40 $st[0] 26 $BLUE $true 1 $false 3 | Out-Null
  T $s ($X0 + 108) $y 312 40 $st[1] 16 $INK $false 1 $false 3 | Out-Null
  $y += 56
}
Fig $s "hinh-1-5-nhu-cau-website.png" 500 86 416 190 "Hình 1.5. Nhu cầu mua hàng qua website của cửa hàng" 12 | Out-Null
Fig $s "hinh-1-4-kho-khan-truc-tuyen.png" 500 290 416 205 "Hình 1.4. Khó khăn khi mua trực tuyến" 12 | Out-Null

# ---------- 5. Quy trình nghiệp vụ và yêu cầu chức năng ----------
$s = NewSlide "QUY TRÌNH NGHIỆP VỤ VÀ YÊU CẦU CHỨC NĂNG"
Head $s $X0 86 400 "7 quy trình nghiệp vụ hiện tại" | Out-Null
Tbl $s $X0 116 @(60, 330) @(
  @("Mã", "Quy trình"),
  @("P01", "Nhập hàng từ nhà cung cấp"),
  @("P02", "Nhận và nhập kho"),
  @("P03", "Bán hàng"),
  @("P04", "Quản lý tồn kho"),
  @("P05", "Tiếp nhận bảo hành"),
  @("P06", "Xử lý đổi trả"),
  @("P07", "Tổng hợp hoạt động kinh doanh")) 40 16 @(1) @(1) | Out-Null
Head $s 470 86 446 "28 yêu cầu chức năng (FR01 – FR28)" | Out-Null
Tbl $s 470 116 @(300, 146) @(
  @("Nhóm yêu cầu", "Mã"),
  @("Tài khoản", "FR01 – FR05"),
  @("Xem và tìm kiếm sản phẩm", "FR06 – FR10"),
  @("Giỏ hàng và đặt hàng", "FR11 – FR14"),
  @("Bảo hành và đổi hàng", "FR15 – FR16"),
  @("Thông báo", "FR17"),
  @("Nghiệp vụ nhân viên", "FR18 – FR21"),
  @("Quản trị", "FR22 – FR28")) 40 16 @() @(2) | Out-Null
T $s $X0 446 $W 22 "Tác nhân: Khách vãng lai, Khách hàng, Nhân viên, Quản trị viên" 16 $INK $false 1 $true | Out-Null

# ---------- 6. Yêu cầu phi chức năng ----------
$s = NewSlide "YÊU CẦU PHI CHỨC NĂNG"
Tbl $s $X0 92 @(170, 110, 592) @(
  @("Tiêu chí", "Mã", "Nội dung chính"),
  @("Tính tin cậy", "R14 – R15", "Tính chính xác tồn kho theo biến thể, doanh thu; phục hồi toàn vẹn dữ liệu"),
  @("Tính hiệu năng", "R16 – R18", "Phản hồi tra cứu tối đa 3 – 5 giây; hoạt động bình thường khi nhiều người truy cập"),
  @("Tính hữu dụng", "R19 – R21", "Giao diện trực quan, chọn biến thể nhanh; xuất báo cáo đơn giản, có bộ lọc"),
  @("Tính bảo mật", "R22 – R23", "Bảo vệ thông tin khách hàng, doanh thu; phân quyền chặt chẽ theo vai trò"),
  @("Tính bảo trì", "R24 – R26", "Mã nguồn tổ chức rõ ràng, các thành phần tách biệt, có tài liệu đầy đủ"),
  @("Tính tương thích", "R27 – R28", "Hoạt động ổn định trên Chrome, Edge, Firefox; hiển thị nhất quán trên nhiều thiết bị")) 50 16 @(1) @(2) | Out-Null
T $s $X0 450 $W 22 "Tiêu chí đánh giá yêu cầu: IEEE 830-1998 và IEEE 29148-2018" 16 $INK $false 1 $true | Out-Null

# ---------- 7. Chức năng hệ thống ----------
$s = NewSlide "XÁC ĐỊNH VÀ GOM NHÓM CHỨC NĂNG"
$lead = T $s $X0 86 $W 48 "69 chức năng (CN01 – CN69) được xác định từ 28 yêu cầu chức năng và gom thành 15 nhóm; ma trận rà soát bảo đảm mọi yêu cầu đều được đáp ứng." 17
$lead.TextFrame.TextRange.Characters(1, 13).Font.Bold = -1
$groups = @(
  @("1. Quản lý tài khoản", "CN01 – CN09"), @("6. Bảo hành và đổi hàng lỗi", "CN29 – CN34"), @("11. Quản lý kho", "CN52 – CN53"),
  @("2. Tra cứu sản phẩm", "CN10 – CN15"), @("7. Xử lý bảo hành", "CN35 – CN39"), @("12. Quản lý khách hàng", "CN54 – CN58"),
  @("3. Giỏ hàng", "CN16 – CN19"), @("8. Cấu hình chính sách bảo hành", "CN40 – CN42"), @("13. Quản lý nhân viên", "CN59 – CN63"),
  @("4. Quản lý đơn hàng", "CN20 – CN23"), @("9. Quản lý sản phẩm", "CN43 – CN49"), @("14. Thông báo", "CN64 – CN66"),
  @("5. Xử lý đơn hàng", "CN24 – CN28"), @("10. Quản lý danh mục và thương hiệu", "CN50 – CN51"), @("15. Báo cáo thống kê", "CN67 – CN69"))
# sắp theo cột: cột 1 = nhóm 1–5, cột 2 = 6–10, cột 3 = 11–15
$gw = 282; $gh = 58; $gap = 13
for ($i = 0; $i -lt 15; $i++) {
  $row = [Math]::Floor($i / 3); $col = $i % 3
  $gx = $X0 + $col * ($gw + $gap); $gy = 142 + $row * ($gh + 10)
  Box $s $gx $gy $gw $gh $WHITE $LINE | Out-Null
  T $s ($gx + 10) ($gy + 7) ($gw - 20) 24 $groups[$i][0] 16 $INK $true | Out-Null
  T $s ($gx + 10) ($gy + 32) ($gw - 20) 20 $groups[$i][1] 14 $GRAY | Out-Null
}

# ---------- 8. BFD ----------
$s = NewSlide "SƠ ĐỒ PHÂN RÃ CHỨC NĂNG (BFD)"
Fig $s "hinh-2-1-bfd.png" $X0 92 $W 400 "Hình 2.1. Sơ đồ phân rã chức năng (BFD)" | Out-Null

# ---------- 9. Quy trình chức năng ----------
$s = NewSlide "ĐẶC TẢ QUY TRÌNH CHỨC NĂNG"
Head $s $X0 86 560 "7 quy trình chức năng" | Out-Null
Tbl $s $X0 116 @(70, 500) @(
  @("Mã", "Quy trình"),
  @("UC01", "Quy trình đặt hàng"),
  @("UC02", "Quy trình xử lý đơn hàng"),
  @("UC03", "Quy trình bảo hành và đổi hàng"),
  @("UC04", "Quy trình nhập kho"),
  @("UC05", "Quy trình đăng ký và xác nhận email"),
  @("UC06", "Quy trình lấy lại mật khẩu qua email"),
  @("UC07", "Quy trình tạo tài khoản nhân viên")) 30 16 @(1) @(1) | Out-Null
T $s $X0 372 570 22 "Trạng thái đơn hàng (UC01, UC02)" 17 $BLUE $true | Out-Null
$st = @("Chờ xác nhận", "Đã xác nhận", "Đang xử lý", "Đang giao", "Đã giao thành công")
$bw = 98; $ax = $X0
for ($i = 0; $i -lt $st.Count; $i++) {
  Cell $s $ax 400 $bw 40 $st[$i] 14 $false $WHITE $INK $BLUE | Out-Null
  if ($i -lt $st.Count - 1) { T $s ($ax + $bw) 400 20 40 "→" 16 $BLUE $true 2 $false 3 | Out-Null }
  $ax += $bw + 20
}
T $s $X0 448 570 40 "Đơn có thể hủy trước khi giao cho đơn vị vận chuyển; hệ thống hoàn lại tồn kho." 15 $GRAY | Out-Null
Fig $s "hinh-2-2-uc01.png" 640 86 276 410 "Hình 2.2. Sơ đồ hoạt động UC01" 12 | Out-Null

# ---------- 10. DFD ----------
$s = NewSlide "MÔ HÌNH HÓA LUỒNG DỮ LIỆU (DFD)"
Fig $s "hinh-2-9-dfd-ngu-canh.jpeg" $X0 90 428 300 "Hình 2.9. Sơ đồ luồng dữ liệu mức ngữ cảnh" | Out-Null
Fig $s "hinh-2-10-dfd-muc-dinh.jpeg" 488 90 428 300 "Hình 2.10. Sơ đồ luồng dữ liệu mức đỉnh" | Out-Null
Bul $s $X0 410 $W 80 @(
  "Mức ngữ cảnh: hệ thống trao đổi dữ liệu với 4 tác nhân – Khách vãng lai, Khách hàng, Nhân viên, Quản trị viên",
  "Mức đỉnh: 15 tiến trình tương ứng 15 nhóm chức năng; mức dưới đỉnh phân rã chi tiết từng tiến trình 1.0 – 15.0") 16 4 | Out-Null

# ---------- 11. CSDL ----------
$s = NewSlide "THIẾT KẾ CƠ SỞ DỮ LIỆU"
Fig $s "hinh-3-1-csdl.png" $X0 92 540 300 "Hình 3.1. Sơ đồ mô hình cơ sở dữ liệu" | Out-Null
T $s 604 86 312 30 "22 thực thể" 22 $BLUE $true | Out-Null
$ent = Bul $s 604 120 312 300 @(
  "Tài khoản: Người dùng, Vai trò",
  "Sản phẩm: Danh mục, Thương hiệu, Sản phẩm, Phiên bản sản phẩm, Hình ảnh sản phẩm",
  "Thông số: Thuộc tính thông số, Giá trị thông số, Thông số sản phẩm, Thông số phiên bản",
  "Bán hàng và kho: Giỏ hàng, Chi tiết giỏ hàng, Đơn hàng, Chi tiết đơn hàng, Giao dịch kho",
  "Bảo hành: Loại lỗi, Chính sách bảo hành, Yêu cầu bảo hành, Minh chứng, Lịch sử xử lý",
  "Thông báo") 15 5
BoldLead $ent
Bul $s $X0 392 $W 70 @(
  "Tồn kho gắn với từng phiên bản sản phẩm (màu, size, trọng lượng) để theo dõi chính xác",
  "Thông số kỹ thuật lưu dạng thuộc tính – giá trị, cho phép lọc theo trọng lượng, độ cứng, điểm cân bằng") 16 4 | Out-Null

# ---------- 12. Kiến trúc ----------
$s = NewSlide "THIẾT KẾ KIẾN TRÚC HỆ THỐNG"
T $s $X0 84 $W 22 "Mô hình Client – Server, ứng dụng web kết xuất phía máy chủ trên nền ASP.NET Core 10 MVC, gồm 3 tầng:" 16 | Out-Null
$tiers = @(
  @("Tầng giao diện người dùng", "Client Layer", @("Cửa hàng trực tuyến`rKhách vãng lai, Khách hàng", "Khu vực nhân viên`r/Staff", "Khu vực quản trị`r/Admin")),
  @("Tầng ứng dụng và nghiệp vụ", "Application Layer", @("Controller`rphân quyền bằng Identity", "Service`rquy tắc nghiệp vụ", "Repository + UnitOfWork`rEF Core 10")),
  @("Tầng lưu trữ và dịch vụ ngoại vi", "Data & External Services", @("SQL Server`r22 thực thể", "Lưu trữ tệp`rảnh sản phẩm, minh chứng", "Máy chủ SMTP`rgửi email")))
$links = @("HTTPS (cookie, mã chống giả mạo)  ·  WebSocket qua SignalR (thông báo tức thì)", "Entity Framework Core 10  ·  EF Core Migrations")
$ty = 114
for ($i = 0; $i -lt 3; $i++) {
  Box $s $X0 $ty $W 92 $TINT $null | Out-Null
  T $s ($X0 + 12) ($ty + 8) 200 50 $tiers[$i][0] 17 $BLUE $true 1 $false 3 | Out-Null
  T $s ($X0 + 12) ($ty + 62) 200 20 $tiers[$i][1] 14 $GRAY $false 1 $true | Out-Null
  $bx = 270
  foreach ($comp in $tiers[$i][2]) {
    $c1 = Cell $s $bx ($ty + 14) 206 64 $comp 15 $false $WHITE $INK $BLUE
    $c1.TextFrame.TextRange.Paragraphs(1).Font.Bold = -1
    $c1.TextFrame.TextRange.Paragraphs(2).Font.Color.RGB = (C $GRAY)
    $bx += 216
  }
  if ($i -lt 2) { T $s $X0 ($ty + 96) $W 22 ("⇅  " + $links[$i]) 14 $GRAY $false 2 $true 3 | Out-Null }
  $ty += 122
}

# ---------- 13. Công nghệ ----------
$s = NewSlide "CÔNG NGHỆ SỬ DỤNG"
Tbl $s $X0 88 @(190, 300, 382) @(
  @("Thành phần", "Công nghệ", "Vai trò trong hệ thống"),
  @("Nền tảng ứng dụng", ".NET 10, ASP.NET Core MVC (Razor View)", "Xây dựng ứng dụng web theo mô hình MVC"),
  @("Truy cập dữ liệu", "Entity Framework Core 10, EF Core Migrations", "Ánh xạ đối tượng – quan hệ, quản lý lược đồ"),
  @("Cơ sở dữ liệu", "Microsoft SQL Server", "Lưu trữ tập trung toàn bộ dữ liệu"),
  @("Xác thực, phân quyền", "ASP.NET Core Identity", "Tài khoản, mật khẩu, vai trò, khóa tài khoản"),
  @("Thông báo thời gian thực", "ASP.NET Core SignalR", "Đẩy thông báo đơn hàng, bảo hành tới trình duyệt"),
  @("Gửi email", "SMTP (System.Net.Mail)", "Email xác nhận tài khoản, đặt lại mật khẩu"),
  @("Giao diện", "HTML, CSS, Bootstrap, jQuery, Chart.js", "Bố cục đáp ứng, biểu đồ doanh thu"),
  @("Báo cáo", "Xuất tệp Excel (.xlsx)", "Báo cáo doanh thu theo khoảng thời gian")) 38 15 @(1) @() | Out-Null
$tool = T $s $X0 446 $W 22 "Công cụ hỗ trợ: Git/GitHub (quản lý mã nguồn), Figma (thiết kế giao diện), Draw.io (vẽ sơ đồ)" 16
BoldLead $tool

# ---------- 14. Giao diện khách hàng ----------
$s = NewSlide "GIAO DIỆN PHÍA KHÁCH HÀNG"
$fw = 272; $fh = 192
Fig $s "hinh-4-2-loc-san-pham.png" $X0 86 $fw $fh "Hình 4.2. Danh sách và bộ lọc thông số" 12 | Out-Null
Fig $s "hinh-4-3-chi-tiet-san-pham.png" ($X0 + $fw + 14) 86 $fw $fh "Hình 4.3. Chi tiết sản phẩm" 12 | Out-Null
Fig $s "hinh-4-5-dat-hang.png" $X0 290 $fw $fh "Hình 4.5. Đặt hàng" 12 | Out-Null
Fig $s "hinh-4-7-bao-hanh.png" ($X0 + $fw + 14) 290 $fw $fh "Hình 4.7. Yêu cầu bảo hành, đổi hàng lỗi" 12 | Out-Null
Head $s 626 86 290 "Chức năng chính" 18 | Out-Null
Bul $s 626 116 290 380 @(
  "Đăng ký bằng email có xác nhận, đăng nhập, lấy lại mật khẩu",
  "Tìm kiếm, lọc theo danh mục, thương hiệu, thông số kỹ thuật",
  "Giỏ hàng, đặt hàng thanh toán khi nhận hàng (COD)",
  "Theo dõi và hủy đơn hàng",
  "Yêu cầu bảo hành, đổi hàng lỗi kèm video minh chứng",
  "Nhận thông báo tức thời") 16 8 | Out-Null

# ---------- 15. Giao diện nhân viên ----------
$s = NewSlide "GIAO DIỆN PHÍA NHÂN VIÊN"
Fig $s "hinh-4-9-xu-ly-don.png" $X0 88 428 290 "Hình 4.9. Màn hình xử lý đơn hàng" | Out-Null
Fig $s "hinh-4-10-xu-ly-bao-hanh.png" 488 88 428 290 "Hình 4.10. Màn hình xử lý yêu cầu bảo hành" | Out-Null
Bul $s $X0 392 428 100 @(
  "Tìm, lọc đơn hàng theo trạng thái",
  "Cập nhật trạng thái đơn theo vòng đời",
  "Hủy đơn kèm lý do, tự hoàn lại tồn kho") 16 4 | Out-Null
Bul $s 488 392 428 100 @(
  "Xem video, ảnh minh chứng của khách hàng",
  "Yêu cầu bổ sung, duyệt, từ chối, gửi hãng",
  "Ghi chú nội bộ, gửi lời nhắn cho khách hàng") 16 4 | Out-Null

# ---------- 16. Giao diện quản trị ----------
$s = NewSlide "GIAO DIỆN PHÍA QUẢN TRỊ"
$fw = 284
Fig $s "hinh-4-11-dashboard.png" $X0 88 $fw 204 "Hình 4.11. Bảng điều khiển quản trị" 12 | Out-Null
Fig $s "hinh-4-13-phien-ban-ton-kho.png" ($X0 + $fw + 10) 88 $fw 204 "Hình 4.13. Phiên bản và tồn kho" 12 | Out-Null
Fig $s "hinh-4-17-bao-cao-doanh-thu.png" ($X0 + 2 * ($fw + 10)) 88 $fw 204 "Hình 4.17. Báo cáo doanh thu" 12 | Out-Null
Head $s $X0 312 $W "Quản trị viên quản lý toàn bộ hoạt động của cửa hàng" 18 | Out-Null
Bul $s $X0 344 428 140 @(
  "Sản phẩm, phiên bản, hình ảnh, thông số kỹ thuật",
  "Tồn kho, lịch sử nhập xuất kho",
  "Danh mục, thương hiệu") 16 6 | Out-Null
Bul $s 488 344 428 140 @(
  "Khách hàng, nhân viên",
  "Chính sách bảo hành theo thương hiệu, danh mục",
  "Báo cáo doanh thu, xuất tệp Excel") 16 6 | Out-Null

# ---------- 17. Kết luận ----------
$s = NewSlide "KẾT LUẬN"
$nums = @(@("45", "khách hàng khảo sát"), @("7", "quy trình nghiệp vụ"), @("28", "yêu cầu chức năng"), @("69", "chức năng, 15 nhóm"), @("7", "quy trình chức năng"), @("22", "thực thể dữ liệu"))
$nw = $W / $nums.Count
for ($i = 0; $i -lt $nums.Count; $i++) {
  T $s ($X0 + $i * $nw) 84 $nw 36 $nums[$i][0] 30 $BLUE $true 2 | Out-Null
  T $s ($X0 + $i * $nw) 120 $nw 20 $nums[$i][1] 14 $GRAY $false 2 | Out-Null
}
$ln = $s.Shapes.AddLine($X0, 152, $X1, 152); $ln.Line.ForeColor.RGB = (C "D9D9D9"); $ln.Line.Weight = 0.75
Head $s $X0 162 520 "Kết quả đạt được" | Out-Null
Bul $s $X0 192 520 300 @(
  "Website quản lý và bán hàng trực tuyến trên ASP.NET Core MVC và SQL Server, kiến trúc nhiều tầng (Controller – Service – Repository)",
  "Phân quyền cho 4 nhóm người dùng: Khách vãng lai, Khách hàng, Nhân viên, Quản trị viên",
  "Lọc sản phẩm theo thông số kỹ thuật, tồn kho theo biến thể, bảo hành kèm video minh chứng, thông báo tức thời",
  "Báo cáo doanh thu và xuất tệp Excel") 16 8 | Out-Null
Head $s 600 162 316 "Hạn chế" | Out-Null
T $s 600 192 316 90 "Hệ thống mới hỗ trợ hình thức thanh toán khi nhận hàng (COD), chưa tích hợp cổng thanh toán trực tuyến." 16 | Out-Null
Head $s 600 300 316 "Hướng phát triển" | Out-Null
T $s 600 330 316 60 "Tích hợp các cổng thanh toán trực tuyến như VNPAY, MoMo." 16 | Out-Null

# ---------- 18. Cảm ơn ----------
foreach ($sh in $thanks.Shapes) {
  if ($sh.HasTextFrame -and $sh.TextFrame.TextRange.Text -like "CÁM ƠN*") { $sh.TextFrame.TextRange.Text = "CÁM ƠN CÁC THẦY CÔ ĐÃ LẮNG NGHE" }
}
T $thanks 180 290 600 24 "Kính mong nhận được câu hỏi và góp ý của quý thầy cô" 18 $GRAY $false 2 $true | Out-Null

# ---------- Hoàn tất ----------
$proto.Delete()
foreach ($sl in $pres.Slides) {
  foreach ($sh in $sl.Shapes) {
    if ($sh.HasTextFrame -and $sh.Left -gt 880 -and $sh.Top -gt 480 -and $sh.TextFrame.TextRange.Text -match '^\d+$') { $sh.TextFrame.TextRange.Text = [string]$sl.SlideIndex }
  }
}
$pres.SaveAs($Out)
if ($PngDir) {
  New-Item -ItemType Directory -Force $PngDir | Out-Null
  foreach ($sl in $pres.Slides) { $sl.Export((Join-Path $PngDir ("s{0:D2}.png" -f $sl.SlideIndex)), "PNG", 1280, 720) }
}
$pres.Close()
Remove-Item $tmp -Force
"Đã tạo: $Out"
