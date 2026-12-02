# Dựng slide thuyết trình PopPop theo mẫu của khoa (mau-slide.pptx), trình bày ĐẦY ĐỦ từng mục của báo cáo
# BaoCaoKhoaLuan_PopPop_.docx (1.1 -> Kết luận). Tiêu đề slide mang số mục trong báo cáo, hình mang đúng số "Hình x.y".
# Phong cách: nền + tiêu đề của mẫu, chữ Times New Roman như báo cáo, chỉ dùng xanh của mẫu + đen + xám.
# Ảnh trong media-v4 là ảnh gốc trích từ báo cáo, đặt tên theo số hình (hinh-2-11.png = Hình 2.11).
# Chạy: powershell -ExecutionPolicy Bypass -File build-slides-v4.ps1
param(
  [string]$Template = "$PSScriptRoot\mau-slide.pptx",
  [string]$Media = "$PSScriptRoot\media-v4",
  [string]$Out = "$PSScriptRoot\PopPop_ThuyetTrinh_v4.pptx",
  [string]$PngDir = ""
)
$ErrorActionPreference = "Stop"

$FONT = "Times New Roman"
$BLUE = "2E75B5"   # màu xanh của tiêu đề trong mẫu
$INK = "000000"; $GRAY = "595959"; $LINE = "BFBFBF"; $TINT = "F2F6FB"; $WHITE = "FFFFFF"
$X0 = 44; $X1 = 916; $W = $X1 - $X0
$YB = 492   # đáy vùng nội dung (dải xanh của mẫu bắt đầu ~510)

function C([string]$h) { [Convert]::ToInt32($h.Substring(0,2),16) + 256*[Convert]::ToInt32($h.Substring(2,2),16) + 65536*[Convert]::ToInt32($h.Substring(4,2),16) }

function T($s, $x, $y, $w, $h, [string]$text, $size = 18, $col = $INK, [bool]$bold = $false, $align = 1, [bool]$italic = $false, $anchor = 1) {
  $sh = $s.Shapes.AddTextbox(1, [single]$x, [single]$y, [single]$w, [single]$h)
  $tf = $sh.TextFrame; $tf.WordWrap = -1; $tf.AutoSize = 0
  $tf.MarginLeft = 0; $tf.MarginRight = 0; $tf.MarginTop = 0; $tf.MarginBottom = 0; $tf.VerticalAnchor = $anchor
  $sh.Height = [single]$h
  $tr = $tf.TextRange; $tr.Text = $text
  $tr.Font.Name = $FONT; $tr.Font.Size = [single]$size; $tr.Font.Color.RGB = (C $col)
  $tr.Font.Bold = $(if ($bold) { -1 } else { 0 }); $tr.Font.Italic = $(if ($italic) { -1 } else { 0 })
  $tr.ParagraphFormat.Alignment = $align
  return $sh
}

# Đậm phần đầu dòng tới dấu ":" (nhãn kiểu "Tác nhân:")
function BoldLead($sh) {
  $tr = $sh.TextFrame.TextRange
  for ($i = 1; $i -le $tr.Paragraphs().Count; $i++) {
    $p = $tr.Paragraphs($i); $k = $p.Text.IndexOf(":")
    if ($k -gt 0 -and $k -lt 40) { $p.Characters(1, $k + 1).Font.Bold = -1 }
  }
}

function Bul($s, $x, $y, $w, $h, [string[]]$items, $size = 16, $gap = 6, [bool]$lead = $false) {
  $sh = T $s $x $y $w $h ($items -join "`r") $size
  $tr = $sh.TextFrame.TextRange
  for ($i = 1; $i -le $tr.Paragraphs().Count; $i++) {
    $pf = $tr.Paragraphs($i).ParagraphFormat
    $pf.Bullet.Visible = -1; $pf.Bullet.Character = 8226; $pf.Bullet.Font.Name = "Arial"
    $pf.Bullet.Font.Color.RGB = (C $BLUE); $pf.SpaceAfter = [single]$gap
  }
  $sh.TextFrame.Ruler.Levels(1).FirstMargin = 0
  $sh.TextFrame.Ruler.Levels(1).LeftMargin = 16
  if ($lead) { BoldLead $sh }
  return $sh
}

function Box($s, $x, $y, $w, $h, $fill = $WHITE, $line = $LINE) {
  $sh = $s.Shapes.AddShape(1, [single]$x, [single]$y, [single]$w, [single]$h)
  $sh.Fill.Solid(); $sh.Fill.ForeColor.RGB = (C $fill); $sh.Shadow.Visible = 0
  if ($line) { $sh.Line.Visible = -1; $sh.Line.ForeColor.RGB = (C $line); $sh.Line.Weight = 0.75 } else { $sh.Line.Visible = 0 }
  $sh.TextFrame.TextRange.Text = ""
  return $sh
}

function Cell($s, $x, $y, $w, $h, [string]$text, $size = 16, [bool]$bold = $false, $fill = $WHITE, $col = $INK, $line = $BLUE) {
  $sh = Box $s $x $y $w $h $fill $line
  $tf = $sh.TextFrame; $tf.WordWrap = -1; $tf.MarginLeft = 4; $tf.MarginRight = 4; $tf.MarginTop = 2; $tf.MarginBottom = 2; $tf.VerticalAnchor = 3
  $tr = $tf.TextRange; $tr.Text = $text; $tr.Font.Name = $FONT; $tr.Font.Size = [single]$size; $tr.Font.Color.RGB = (C $col)
  $tr.Font.Bold = $(if ($bold) { -1 } else { 0 }); $tr.ParagraphFormat.Alignment = 2
  return $sh
}

function Pic($s, [string]$name, $x, $y, $w, $h, [bool]$border = $true) {
  $path = Get-ChildItem (Join-Path $Media "$name.*") | Select-Object -First 1
  $pic = $s.Shapes.AddPicture($path.FullName, 0, -1, 0, 0, -1, -1)
  $pic.LockAspectRatio = -1
  $sc = [Math]::Min($w / $pic.Width, $h / $pic.Height)
  $pic.Width = [single]($pic.Width * $sc)
  $pic.Left = [single]($x + ($w - $pic.Width) / 2); $pic.Top = [single]($y + ($h - $pic.Height) / 2)
  if ($border) { $pic.Line.Visible = -1; $pic.Line.ForeColor.RGB = (C "D9D9D9"); $pic.Line.Weight = 0.75 }
  return $pic
}

# Ảnh + chú thích "Hình x.y. ..." như báo cáo; ảnh sát mép trên ô, chú thích sát dưới ảnh
function Fig($s, [string]$name, $x, $y, $w, $h, [string]$cap, $capSize = 12) {
  $pic = Pic $s $name $x $y $w ($h - 18)
  $pic.Top = [single]$y
  T $s $x ($pic.Top + $pic.Height + 3) $w 15 $cap $capSize $GRAY $false 2 $true | Out-Null
  return $pic
}

# Lưới ảnh: $items = @(@(tên ảnh, chú thích), ...)
function Grid($s, $items, $cols, $x, $y, $w, $h, $gapX = 14, $gapY = 10) {
  $rowsN = [Math]::Ceiling($items.Count / $cols)
  $cw = ($w - ($cols - 1) * $gapX) / $cols; $ch = ($h - ($rowsN - 1) * $gapY) / $rowsN
  for ($i = 0; $i -lt $items.Count; $i++) {
    $cx = $x + ($i % $cols) * ($cw + $gapX); $cy = $y + [Math]::Floor($i / $cols) * ($ch + $gapY)
    Fig $s $items[$i][0] $cx $cy $cw $ch $items[$i][1] | Out-Null
  }
}

function Tbl($s, $x, $y, [double[]]$colW, $rows, $rowH = 28, $size = 15, [int[]]$boldCols = @(), [int[]]$centerCols = @()) {
  $nr = $rows.Count; $nc = $colW.Count
  $tw = ($colW | Measure-Object -Sum).Sum
  $sh = $s.Shapes.AddTable($nr, $nc, [single]$x, [single]$y, [single]$tw, [single]($nr * $rowH))
  $t = $sh.Table
  $t.ApplyStyle("{5940675A-B579-460E-94D1-54222C63F5DA}", $false)
  for ($c = 1; $c -le $nc; $c++) { $t.Columns($c).Width = [single]$colW[$c - 1] }
  for ($r = 1; $r -le $nr; $r++) {
    for ($c = 1; $c -le $nc; $c++) {
      $cl = $t.Cell($r, $c); $sp = $cl.Shape
      $sp.Fill.Solid(); $sp.Fill.ForeColor.RGB = (C $(if ($r -eq 1) { $BLUE } else { $WHITE }))
      $tf = $sp.TextFrame; $tf.MarginLeft = 5; $tf.MarginRight = 5; $tf.MarginTop = 2; $tf.MarginBottom = 2; $tf.VerticalAnchor = 3
      $tr = $tf.TextRange; $tr.Text = [string]$rows[$r - 1][$c - 1]
      $tr.Font.Name = $FONT; $tr.Font.Size = [single]$size
      $tr.Font.Color.RGB = (C $(if ($r -eq 1) { $WHITE } else { $INK }))
      $tr.Font.Bold = $(if ($r -eq 1 -or ($boldCols -contains $c)) { -1 } else { 0 })
      $tr.ParagraphFormat.Alignment = $(if ($r -eq 1 -or ($centerCols -contains $c)) { 2 } else { 1 })
      foreach ($b in 1, 2, 3, 4) { $bd = $cl.Borders($b); $bd.Visible = -1; $bd.ForeColor.RGB = (C $LINE); $bd.Weight = 0.75 }
    }
    $t.Rows($r).Height = [single]$rowH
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
      $sh.Width = 810
      $tr = $sh.TextFrame.TextRange; $tr.Text = $title
      $tr.Font.Name = $FONT; $tr.Font.Bold = -1; $tr.Font.Color.RGB = (C $BLUE); $tr.Font.Size = 26
    }
  }
  return $sl
}

# Slide mở đầu chương: dùng bố cục slide cảm ơn của mẫu (logo giữa + chữ giữa)
function Divider([string]$label, [string]$title) {
  $sl = $thanks.Duplicate().Item(1)
  $sl.MoveTo($pres.Slides.Count - 1)
  foreach ($sh in $sl.Shapes) {
    if ($sh.HasTextFrame -and $sh.TextFrame.TextRange.Text -like "CÁM ƠN*") {
      $sh.Left = 80; $sh.Width = 800; $sh.Top = 250
      $tr = $sh.TextFrame.TextRange; $tr.Text = $title; $tr.Font.Size = 30
    }
  }
  T $sl 80 212 800 28 $label 22 $GRAY $true 2 | Out-Null
  return $sl
}

function Head($s, $x, $y, $w, [string]$text, $size = 18) { return (T $s $x $y $w 24 $text $size $BLUE $true) }

# Đoạn văn có nhãn đậm: @("Nhãn: nội dung", ...)
function Para($s, $x, $y, $w, $h, [string[]]$items, $size = 15, $gap = 6) {
  $sh = T $s $x $y $w $h ($items -join "`r") $size
  $sh.TextFrame.TextRange.ParagraphFormat.SpaceAfter = [single]$gap
  BoldLead $sh
  return $sh
}

# =====================================================================
# BÌA
# =====================================================================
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

# =====================================================================
# NỘI DUNG TRÌNH BÀY
# =====================================================================
$s = NewSlide "NỘI DUNG TRÌNH BÀY"
$agenda = @(
  @("01", "Chương 1. Tổng quan, khảo sát và xác định yêu cầu", "Giới thiệu, đề tài liên quan, mục tiêu, kế hoạch, khảo sát, quy trình nghiệp vụ P01 – P07, yêu cầu hệ thống"),
  @("02", "Chương 2. Phân tích hệ thống", "69 chức năng, ma trận rà soát, 15 nhóm, BFD, quy trình UC01 – UC07, DFD các mức, mô hình dữ liệu"),
  @("03", "Chương 3. Thiết kế hệ thống", "Thiết kế cơ sở dữ liệu, thiết kế kiến trúc hệ thống 3 tầng"),
  @("04", "Chương 4. Triển khai chương trình", "Công nghệ sử dụng, giao diện phía khách hàng, nhân viên, quản trị"),
  @("05", "Kết luận", "Kết quả đạt được, hạn chế, hướng phát triển"))
$y = 90
foreach ($a in $agenda) {
  T $s 100 $y 70 56 $a[0] 34 $BLUE $true 1 $false 3 | Out-Null
  T $s 180 ($y + 4) 720 26 $a[1] 21 $INK $true | Out-Null
  T $s 180 ($y + 32) 720 22 $a[2] 15 $GRAY | Out-Null
  if ($a[0] -ne "05") { $ln = $s.Shapes.AddLine(180, $y + 68, 890, $y + 68); $ln.Line.ForeColor.RGB = (C "D9D9D9"); $ln.Line.Weight = 0.75 }
  $y += 78
}

# =====================================================================
# CHƯƠNG 1
# =====================================================================
Divider "CHƯƠNG 1" "TỔNG QUAN, KHẢO SÁT VÀ XÁC ĐỊNH YÊU CẦU" | Out-Null

# 1.1
$s = NewSlide "1.1. GIỚI THIỆU ĐỀ TÀI"
Head $s $X0 88 $W "Lĩnh vực: thương mại điện tử" | Out-Null
Bul $s $X0 120 $W 220 @(
  "Ứng dụng công nghệ vào kinh doanh và quản lý giúp nâng cao hiệu quả hoạt động của cửa hàng; thương mại điện tử giúp tiếp cận khách hàng, giới thiệu sản phẩm và hỗ trợ mua sắm nhanh chóng.",
  "Cửa hàng cầu lông phải quản lý nhiều loại sản phẩm với đa dạng thương hiệu, chủng loại, mẫu mã, thông số và mức giá; khách hàng ngày càng có nhu cầu tìm kiếm, lựa chọn và đặt mua trực tuyến.",
  "Cần một hệ thống tích hợp giữa quản lý cửa hàng và bán hàng trực tuyến.") 18 12 | Out-Null
Box $s $X0 340 $W 140 $TINT $null | Out-Null
T $s ($X0 + 18) 352 ($W - 36) 24 "Đề tài: Xây dựng hệ thống website quản lý và bán hàng trực tuyến cửa hàng cầu lông PôpPôp" 18 $BLUE $true | Out-Null
Bul $s ($X0 + 18) 386 ($W - 36) 90 @(
  "Hỗ trợ cửa hàng quản lý sản phẩm, khách hàng, đơn hàng và các hoạt động kinh doanh",
  "Cung cấp chức năng bán hàng trực tuyến: tìm kiếm, xem thông tin sản phẩm, thêm vào giỏ hàng và đặt hàng") 17 6 | Out-Null

# 1.2
$s = NewSlide "1.2. CÁC ĐỀ TÀI LIÊN QUAN"
$cwid = 428
foreach ($k in 0, 1) {
  $bx = $X0 + $k * ($cwid + 16)
  if ($k -eq 0) {
    $ttl = "Website bán hàng cho cửa hàng váy Razido"
    $sub = "Trần Mạnh Hùng – 1710A05 · GVHD: TS. Nguyễn Đức Tuấn · 2020"
    $ok = @("Quản lý kho chặt chẽ qua phiếu nhập kho", "Quy trình thương mại điện tử hoàn chỉnh", "Đánh giá sản phẩm, tiếp nhận phản hồi", "Phân quyền: chủ cửa hàng, NV kho, NV bán hàng, khách hàng")
    $bad = @("Quản lý thông tin sản phẩm còn cơ bản, chưa có thông số kỹ thuật chuyên sâu", "Chưa theo dõi tồn kho theo từng biến thể sản phẩm")
  } else {
    $ttl = "Website thương mại điện tử mẹ và bé Kids Plaza"
    $sub = "Dự án website thương mại điện tử"
    $ok = @("Đầy đủ chức năng: xem, tìm, lọc, giỏ hàng, đặt hàng", "Admin quản lý sản phẩm, trạng thái đơn hàng", "Kiến trúc rõ ràng: Client, Server, Database", "Đề cập tích hợp thanh toán MoMo, VNPAY")
    $bad = @("Thông tin sản phẩm còn đơn giản", "Phân quyền đơn giản: chỉ Admin và User", "Đánh giá sản phẩm, voucher chưa hoàn thiện")
  }
  Box $s $bx 86 $cwid 404 $WHITE $LINE | Out-Null
  T $s ($bx + 14) 96 ($cwid - 28) 24 $ttl 17 $BLUE $true | Out-Null
  T $s ($bx + 14) 122 ($cwid - 28) 20 $sub 13 $GRAY $false 1 $true | Out-Null
  T $s ($bx + 14) 150 ($cwid - 28) 20 "Những vấn đề đạt được" 15 $INK $true | Out-Null
  Bul $s ($bx + 14) 174 ($cwid - 28) 160 $ok 15 3 | Out-Null
  T $s ($bx + 14) 338 ($cwid - 28) 20 "Hạn chế" 15 $INK $true | Out-Null
  Bul $s ($bx + 14) 362 ($cwid - 28) 120 $bad 15 3 | Out-Null
}

# 1.3
$s = NewSlide "1.3. MỤC ĐÍCH VÀ MỤC TIÊU CỦA ĐỀ TÀI"
Head $s $X0 86 410 "1.3.1. Mục đích" | Out-Null
T $s $X0 114 410 150 "Xây dựng website quản lý và bán hàng trực tuyến cho cửa hàng cầu lông PôpPôp: quản lý sản phẩm, tồn kho theo thuộc tính và thông số kỹ thuật; hỗ trợ khách hàng tìm kiếm, lựa chọn và mua sản phẩm trực tuyến; cung cấp thống kê, báo cáo và quản trị." 16 | Out-Null
Head $s $X0 268 410 "1.3.3. Điểm khác biệt so với đề tài liên quan" | Out-Null
Bul $s $X0 298 410 190 @(
  "Quản lý thông tin sản phẩm chuyên sâu: nhiều thuộc tính, thông số kỹ thuật đặc thù cho vợt, giày, cầu, phụ kiện",
  "Quản lý tồn kho chi tiết theo biến thể: màu sắc, kích thước, trọng lượng, phiên bản sản phẩm") 16 6 $true | Out-Null
Head $s 488 86 428 "1.3.2. Mục tiêu cụ thể" | Out-Null
$goals = @(
  @("MT1", "Nhanh chóng và hiệu quả", "Tự động hóa nhập hàng, tồn kho, bán hàng, xử lý đơn; khách tìm kiếm, đặt mua trực tuyến; hạn chế sai sót"),
  @("MT2", "Quản lý dễ dàng", "Sản phẩm, biến thể, tồn kho, khách hàng, đơn hàng trên một hệ thống; phân quyền; thống kê, báo cáo"),
  @("MT3", "Tập trung dữ liệu", "CSDL tập trung, nhất quán, toàn vẹn; thuận tiện tra cứu, xử lý nghiệp vụ và tổng hợp báo cáo"))
$y = 116
foreach ($g in $goals) {
  Box $s 488 $y 428 118 $TINT $null | Out-Null
  T $s 500 $y 56 118 $g[0] 20 $BLUE $true 1 $false 3 | Out-Null
  T $s 562 ($y + 14) 342 22 $g[1] 17 $INK $true | Out-Null
  T $s 562 ($y + 40) 342 70 $g[2] 15 $GRAY | Out-Null
  $y += 126
}

# 1.4
$s = NewSlide "1.4. KẾ HOẠCH THỰC HIỆN"
Tbl $s 160 92 @(170, 470) @(
  @("Thời gian dự kiến", "Nội dung công việc"),
  @("Tuần 1 – 2", "Khảo sát hệ thống"),
  @("Tuần 3 – 5", "Phân tích hệ thống"),
  @("Tuần 5 – 6", "Thiết kế hệ thống và giao diện UI/UX"),
  @("Tuần 7 – 8", "Xây dựng Module Sản phẩm & Bộ lọc thông số"),
  @("Tuần 9 – 10", "Xây dựng Module Mua hàng & Thanh toán"),
  @("Tuần 11 – 12", "Xây dựng Module Tài khoản & Phân quyền"),
  @("Tuần 12 – 13", "Xây dựng Module Quản lý đơn hàng"),
  @("Tuần 13 – 14", "Xây dựng Dashboard, Báo cáo & Thống kê tồn kho"),
  @("Tuần 14 – 15", "Kiểm thử hệ thống, Sửa lỗi & Đóng gói")) 36 16 @(1) @(1) | Out-Null
T $s 160 464 640 20 "Bảng 1.1. Kế hoạch thực hiện" 12 $GRAY $false 2 $true | Out-Null

# 1.5
$s = NewSlide "1.5. PHÂN CÔNG CÔNG VIỆC"
Tbl $s $X0 88 @(452, 105, 105, 105, 105) @(
  @("Nội dung công việc", "Nguyễn Việt Thắng", "Nguyễn Tiến Thành", "Phạm Trung Thắng", "Vũ Anh Tuấn"),
  @("1. Khảo sát hiện trạng & Phân tích yêu cầu nghiệp vụ", "P", "S", "S", "S"),
  @("2. Thiết kế hệ thống & Cơ sở dữ liệu", "P", "S", "S", "P"),
  @("3. Thiết kế giao diện UI/UX", "S", "S", "P", "S"),
  @("4. Module Tài khoản & Phân quyền", "S", "S", "S", "P"),
  @("5. Module Sản phẩm & Bộ lọc thông số chuyên sâu", "S", "S", "S", "P"),
  @("6. Module Quản lý Kho hàng & Tồn kho biến thể", "S", "P", "S", "S"),
  @("7. Module Giỏ hàng, Thanh toán & Hủy đơn (Hoàn kho)", "S", "P", "S", "S"),
  @("8. Module Quản lý đơn hàng & Trừ kho tự động", "S", "S", "S", "P"),
  @("9. Module Hậu mãi & Bảo hành / Đổi trả trực tuyến", "P", "S", "S", "S"),
  @("10. Dashboard, Báo cáo doanh thu & Thống kê tồn kho", "S", "S", "S", "P"),
  @("11. Kiểm thử, Đóng gói & Hoàn thiện báo cáo", "P", "S", "S", "S")) 31 14 @() @(2, 3, 4, 5) | Out-Null
T $s $X0 470 $W 20 "Bảng 1.2. Phân công công việc" 12 $GRAY $false 2 $true | Out-Null

# 1.6.1 – 1.6.2
$s = NewSlide "1.6. KHẢO SÁT VÀ THU THẬP THÔNG TIN"
Head $s $X0 84 420 "Mục tiêu khảo sát" | Out-Null
Para $s $X0 110 420 200 @(
  "KS1: Xác định nghiệp vụ cốt lõi: tư vấn, bán hàng, thanh toán, chứng từ, nhập hàng, tồn kho, bảo hành, đổi trả, báo cáo",
  "KS2: Nhu cầu, hành vi mua sắm của khách hàng, tiêu chí chọn sản phẩm theo thông số kỹ thuật",
  "KS3: Quy tắc nghiệp vụ và ngoại lệ: đổi trả, bảo hành, khuyến mãi, hết hàng, hủy đơn",
  "KS5: Cơ sở kiểm chứng được cho yêu cầu, quy trình và thiết kế dữ liệu") 14 4 | Out-Null
Head $s $X0 318 420 "Phạm vi khảo sát" | Out-Null
T $s $X0 344 420 140 "Quản lý sản phẩm và hàng hóa; nhập hàng từ nhà cung cấp; quản lý tồn kho; bán hàng; xử lý đơn hàng; đổi và trả hàng; hoạt động mua hàng và nhu cầu của khách hàng." 14 | Out-Null
Head $s 488 84 428 "Đối tượng khảo sát" | Out-Null
Para $s 488 110 428 140 @(
  "Chủ cửa hàng: hoạt động quản lý, kinh doanh, nhu cầu quản lý",
  "Nhân viên cửa hàng: nghiệp vụ thực tế và khó khăn khi làm việc",
  "Khách hàng: nhu cầu, hành vi, trải nghiệm tìm kiếm và mua sản phẩm") 14 4 | Out-Null
Head $s 488 250 428 "1.6.2. Phương pháp khảo sát" | Out-Null
Para $s 488 276 428 210 @(
  "Quan sát trực tiếp: hoạt động thực tế tại cửa hàng – nhập hàng, quản lý sản phẩm, kiểm tra tồn kho, bán hàng",
  "Khảo sát bằng câu hỏi: bảng hỏi Google Forms về nhu cầu, hành vi, tiêu chí chọn sản phẩm (45 khách hàng)",
  "Nghiên cứu hệ thống tương tự: tham khảo cách tổ chức chức năng, quy trình mua hàng (thegioicaulong.vn, fbshop.vn)") 14 5 | Out-Null

# 1.6.3
$s = NewSlide "1.6.3. KHẢO SÁT CỬA HÀNG"
Fig $s "hinh-1-1" $X0 86 300 220 "Hình 1.1. Cơ cấu tổ chức cửa hàng PôpPôp" | Out-Null
Head $s $X0 318 300 "Hiện trạng" | Out-Null
T $s $X0 344 300 140 "Cửa hàng chưa dùng phần mềm quản lý chuyên dụng; quản lý hàng hóa, kho, bán hàng và đơn hàng chủ yếu thủ công qua sổ sách và tệp Excel." 15 | Out-Null
Head $s 370 86 546 "Các đối tượng tham gia và hoạt động vận hành" | Out-Null
Para $s 370 114 546 380 @(
  "Chủ cửa hàng: giám sát kinh doanh, doanh thu, nhân sự; theo dõi tình hình qua số liệu nhân viên tổng hợp; tổng hợp doanh thu theo ngày, tháng.",
  "Nhân viên: tiếp nhận, kiểm tra hàng nhập; nhập, xuất, kiểm kê kho; ghi nhận tồn kho và biến thể sản phẩm; tư vấn khách hàng; xử lý đơn tại cửa hàng; kiểm tra hàng trước khi xác nhận đơn; thanh toán, hoàn tất giao dịch.",
  "Khách hàng: tìm kiếm, tìm hiểu sản phẩm; mua trực tiếp hoặc đặt hàng; cung cấp thông tin nhận hàng.",
  "Nhà cung cấp: cung cấp hàng theo đơn đặt hàng; giao hàng và thông tin hàng hóa cho cửa hàng.") 15 8 | Out-Null

# 1.6.4 (1/2)
$s = NewSlide "1.6.4. KHẢO SÁT NHU CẦU VÀ VẤN ĐỀ"
Head $s $X0 84 360 "a) Nhân viên cửa hàng" | Out-Null
T $s $X0 110 360 40 "Phương pháp: đến trực tiếp cửa hàng mua hàng và quan sát. Hoạt động tại cửa hàng diễn ra:" 14 $GRAY $false 1 $true | Out-Null
Bul $s $X0 152 360 170 @(
  "Tiếp đón và khai thác nhu cầu cơ bản",
  "Đề xuất sản phẩm, báo giá và mời thử trực tiếp",
  "Đối chiếu hàng hóa và điều phối xuất kho thủ công",
  "Tư vấn và hướng dẫn khách trải nghiệm thử hàng",
  "Chốt đơn và bàn giao sản phẩm") 15 4 | Out-Null
Head $s $X0 326 360 "b) Khách hàng" | Out-Null
T $s $X0 352 360 130 "Khảo sát bằng câu hỏi qua Google Forms với 45 khách hàng: hình thức mua, khó khăn khi mua tại cửa hàng và khi mua trực tuyến, nhu cầu mua qua website, chức năng và giao diện mong muốn." 15 | Out-Null
Grid $s @(@("hinh-1-2", "Hình 1.2. Hình thức mua dụng cụ cầu lông"), @("hinh-1-3", "Hình 1.3. Khó khăn khi mua tại cửa hàng")) 1 424 84 492 408

# 1.6.4 (2/2)
$s = NewSlide "1.6.4. KẾT QUẢ KHẢO SÁT KHÁCH HÀNG"
Grid $s @(
  @("hinh-1-4", "Hình 1.4. Khó khăn khi mua trực tuyến"),
  @("hinh-1-5", "Hình 1.5. Nhu cầu mua hàng qua website của cửa hàng"),
  @("hinh-1-6", "Hình 1.6. Các chức năng mong muốn trên website"),
  @("hinh-1-7", "Hình 1.7. Mong muốn về giao diện website")) 2 $X0 84 $W 408

# 1.6.5
$s = NewSlide "1.6.5. KHẢO SÁT CÁC HỆ THỐNG TƯƠNG TỰ"
Tbl $s $X0 84 @(190, 341, 341) @(
  @("Tiêu chí", "thegioicaulong.vn", "fbshop.vn"),
  @("Giao diện & trải nghiệm", "Tập trung sản phẩm mới, bán chạy, Flash Sale", "Đơn giản, tập trung danh mục và tìm kiếm"),
  @("Danh mục, phân loại", "Vợt, giày, cầu, quần áo, phụ kiện", "Theo sản phẩm và thương hiệu (Yonex, Lining, Victor…)"),
  @("Tìm kiếm và lọc", "Tìm kiếm, sắp xếp theo giá, mới nhất", "Tìm kiếm, bộ lọc, sắp xếp trong danh mục"),
  @("Chi tiết sản phẩm", "Hình ảnh, giá, mô tả, đánh giá, biến thể", "Giá, tình trạng, thông số kỹ thuật, ưu đãi"),
  @("Giỏ hàng, đặt hàng", "Thêm vào giỏ hàng, Mua ngay", "Thêm vào giỏ, Mua ngay"),
  @("Thanh toán", "Mua trực tuyến, thanh toán trước", "Nhận hàng, kiểm tra rồi thanh toán"),
  @("Theo dõi đơn hàng", "Theo dõi đơn hàng trên website", "Thông tin trong hệ thống mua hàng"),
  @("Đổi trả, bảo hành", "Chính sách đổi trả, thời hạn cụ thể", "Chính sách bảo hành, đổi trả kèm sản phẩm"),
  @("Hỗ trợ khách hàng", "Hotline, Zalo, Messenger, cửa hàng", "Tư vấn bán hàng, hệ thống cửa hàng"),
  @("Sử dụng trên mobile", "Dùng được các chức năng chính", "Giao diện web đáp ứng trên di động")) 34 14 @(1) @() | Out-Null
T $s $X0 470 $W 20 "Bảng 1.3. So sánh các website bán dụng cụ cầu lông được khảo sát" 12 $GRAY $false 2 $true | Out-Null

# 1.6.6 (1/2)
$s = NewSlide "1.6.6. TỔNG HỢP KẾT QUẢ KHẢO SÁT"
Tbl $s $X0 84 @(180, 330, 362) @(
  @("Nội dung", "Hiện trạng ghi nhận", "Vấn đề / Nhu cầu"),
  @("Quản lý sản phẩm", "Lưu, tra cứu qua các tệp quản lý", "Quản lý tập trung sản phẩm, thuộc tính, thông số"),
  @("Nhập hàng", "Lập, kiểm tra, đối chiếu đơn đặt hàng thủ công", "Quản lý đơn đặt hàng, phiếu nhập, tiếp nhận hàng"),
  @("Quản lý tồn kho", "Cập nhật bằng Excel theo phiếu nhập, hóa đơn", "Theo dõi tồn kho tập trung theo giao dịch"),
  @("Bán hàng", "Tư vấn, kiểm tra hàng, lập hóa đơn, thanh toán", "Tra cứu nhanh sản phẩm, tồn kho theo biến thể"),
  @("Quản lý đơn hàng", "Kiểm tra lại qua hóa đơn, thông tin đã lưu", "Quản lý tập trung đơn hàng và trạng thái"),
  @("Mua hàng trực tuyến", "Khách mua tại cửa hàng, có nhu cầu mua online", "Kênh trực tuyến: tìm, lọc, giỏ hàng, đặt hàng"),
  @("Hoạt động kinh doanh", "Nhân viên tổng hợp thủ công cho chủ cửa hàng", "Thống kê, báo cáo doanh thu, tồn kho"),
  @("Bảo hành, đổi trả", "Đối chiếu hóa đơn, xử lý theo thực tế", "Tra cứu lịch sử mua, theo dõi yêu cầu bảo hành"),
  @("Hệ thống tương tự", "Có tìm kiếm, lọc, giỏ hàng, đặt hàng, theo dõi đơn", "Xây dựng phù hợp đặc thù sản phẩm cầu lông")) 37 14 @(1) @() | Out-Null
T $s $X0 470 $W 20 "Bảng 1.4. Tổng hợp hiện trạng và nhu cầu qua khảo sát" 12 $GRAY $false 2 $true | Out-Null

# 1.6.6 (2/2)
$s = NewSlide "1.6.6. KẾT LUẬN KHẢO SÁT THEO ĐỐI TƯỢNG"
Tbl $s $X0 90 @(170, 370, 332) @(
  @("Đối tượng", "Kết quả khảo sát", "Nhu cầu chính"),
  @("Chủ cửa hàng", "Thông tin tổng hợp từ nhiều nguồn, theo dõi và đối chiếu mất thời gian", "Quản lý tập trung sản phẩm, tồn kho, bán hàng, theo dõi kinh doanh"),
  @("Nhân viên kho", "Nhập hàng, kiểm tra, cập nhật tồn kho chủ yếu bằng Excel, đối chiếu thủ công", "Quản lý nhập hàng, tồn kho thuận tiện, chính xác"),
  @("Nhân viên bán hàng", "Tra cứu phụ thuộc file quản lý hoặc hỏi nhân viên kho", "Tra cứu nhanh thông tin, biến thể, tồn kho"),
  @("Khách hàng", "Có nhu cầu tìm kiếm, xem thông tin và mua trực tuyến", "Tìm kiếm, xem sản phẩm, giỏ hàng, đặt mua trực tuyến"),
  @("Hoạt động sau bán hàng", "Bảo hành, đổi trả dựa trên hóa đơn lưu thủ công", "Tra cứu lịch sử mua, quản lý yêu cầu bảo hành")) 62 15 @(1) @() | Out-Null
T $s $X0 470 $W 20 "Bảng 1.5. Kết luận khảo sát theo từng đối tượng" 12 $GRAY $false 2 $true | Out-Null

# 1.7 tổng quan
$s = NewSlide "1.7. CÁC QUY TRÌNH NGHIỆP VỤ HIỆN TẠI"
Tbl $s $X0 88 @(64, 250, 558) @(
  @("Mã", "Quy trình", "Mô tả tóm tắt"),
  @("P01", "Nhập hàng từ nhà cung cấp", "Kiểm tra tồn, lập đơn đặt hàng, chủ cửa hàng duyệt, gửi nhà cung cấp"),
  @("P02", "Nhận và nhập kho", "Kiểm đếm, phân loại theo thông số, lập phiếu nhập kho, biên bản nếu hư hỏng"),
  @("P03", "Bán hàng", "Tiếp nhận yêu cầu, tìm hàng trong kho, chốt đơn, thanh toán, lập hóa đơn"),
  @("P04", "Quản lý tồn kho", "Thu thập phiếu nhập, hóa đơn; cập nhật số lượng tồn; báo cáo chủ cửa hàng"),
  @("P05", "Tiếp nhận bảo hành", "Đối chiếu hóa đơn, kiểm tra thời hạn, kiểm tra lỗi, lập phiếu tiếp nhận"),
  @("P06", "Xử lý đổi trả", "Xuất sản phẩm mới giao khách, thu hồi sản phẩm lỗi vào kho hàng lỗi"),
  @("P07", "Tổng hợp hoạt động kinh doanh", "Tổng hợp giao dịch, tiền thu, hàng hóa từ sổ sách để báo cáo")) 48 15 @(1) @(1) | Out-Null
T $s $X0 476 $W 20 "Các quy trình đều thực hiện thủ công bằng sổ sách, chứng từ giấy và tệp Excel" 14 $GRAY $false 1 $true | Out-Null

# P01 – P07 chi tiết
$procs = @(
  @("1.7.1. P01 – NHẬP HÀNG TỪ NHÀ CUNG CẤP", "hinh-1-8", "Hình 1.8. P01 – Quy trình nhập hàng từ nhà cung cấp", @(
    "Nhân viên kiểm tra số lượng hàng hiện có, xác định sản phẩm cần bổ sung và lập đơn đặt hàng",
    "Chủ cửa hàng xem xét: nếu duyệt, đơn được gửi cho nhà cung cấp",
    "Nhà cung cấp xác nhận đơn, chuẩn bị và giao hàng cho cửa hàng",
    "Nếu không được duyệt: nhân viên kho xem lý do, chỉnh sửa và gửi lại; đơn không còn phù hợp thì kết thúc quy trình")),
  @("1.7.2. P02 – NHẬN VÀ NHẬP KHO", "hinh-1-9", "Hình 1.9. P02 – Quy trình nhận và nhập kho", @(
    "Nhận lô hàng mới, kiểm đếm và phân loại theo thông số đặc thù: loại vợt, 3U/4U/5U, độ cứng, màu sắc, kích cỡ",
    "Đối chiếu số lượng thực tế với đơn đặt hàng",
    "Lập phiếu nhập kho có chữ ký xác nhận của người giao và người nhận",
    "Hàng hư hỏng: lập biên bản sự việc và báo cáo chủ cửa hàng")),
  @("1.7.3. P03 – BÁN HÀNG", "hinh-1-12", "Hình 1.12. P03 – Quy trình bán hàng", @(
    "Nhân viên bán hàng tiếp nhận yêu cầu mua sản phẩm từ khách hàng",
    "Tìm kiếm sản phẩm trong kho; còn hàng thì chốt đơn với khách",
    "Hết hàng hoặc không có biến thể phù hợp: thông báo và tư vấn sản phẩm khác",
    "Thanh toán, lập hóa đơn và bàn giao hàng hóa cho khách")),
  @("1.7.4. P04 – QUẢN LÝ TỒN KHO", "hinh-1-13", "Hình 1.13. P04 – Quy trình quản lý tồn kho", @(
    "Định kỳ cuối ngày hoặc khi có phát sinh, nhân viên kho thu thập chứng từ",
    "Phiếu nhập kho đối với hàng mới về, hóa đơn bán lẻ đối với hàng đã bán",
    "Căn cứ chứng từ, cập nhật số lượng tồn kho mới nhất",
    "Báo cáo tình hình tồn kho cho chủ cửa hàng")),
  @("1.7.5. P05 – TIẾP NHẬN BẢO HÀNH", "hinh-1-14", "Hình 1.14. P05 – Quy trình tiếp nhận bảo hành", @(
    "Khách hàng mang sản phẩm gặp sự cố đến cửa hàng",
    "Nhân viên yêu cầu hóa đơn bán lẻ gốc để đối chiếu, xác định còn thời hạn bảo hành",
    "Đủ điều kiện: kiểm tra lỗi thực tế, lập phiếu tiếp nhận bảo hành ghi tình trạng lỗi, thông tin khách",
    "Khách hàng giữ một liên phiếu làm biên nhận")),
  @("1.7.6. P06 – XỬ LÝ ĐỔI TRẢ", "hinh-1-16", "Hình 1.16. P06 – Quy trình xử lý đổi trả", @(
    "Căn cứ phiếu tiếp nhận bảo hành đã được chủ cửa hàng phê duyệt",
    "Nhân viên kho xuất một sản phẩm mới tương ứng để giao cho khách hàng",
    "Thu hồi sản phẩm lỗi từ khách hàng",
    "Sản phẩm lỗi đưa vào khu vực lưu trữ riêng (kho hàng lỗi) chờ xử lý")),
  @("1.7.7. P07 – TỔNG HỢP HOẠT ĐỘNG KINH DOANH", "hinh-1-17", "Hình 1.17. P07 – Quy trình tổng hợp hoạt động kinh doanh", @(
    "Cuối ngày hoặc định kỳ, nhân viên tổng hợp các giao dịch bán hàng",
    "Tổng hợp số tiền thu được và tình hình hàng hóa",
    "Thông tin lấy từ sổ sách hoặc các file quản lý riêng lẻ",
    "Báo cáo kết quả cho chủ cửa hàng")))
foreach ($p in $procs) {
  $s = NewSlide $p[0]
  Head $s $X0 88 430 "Mô tả quy trình" | Out-Null
  Bul $s $X0 118 430 370 $p[3] 17 10 | Out-Null
  Fig $s $p[1] 490 86 426 406 $p[2] | Out-Null
}

# Biểu mẫu chứng từ
$s = NewSlide "1.7. CÁC BIỂU MẪU CHỨNG TỪ HIỆN TẠI"
Grid $s @(
  @("hinh-1-10", "Hình 1.10. Biên bản ghi nhận hư hỏng"),
  @("hinh-1-11", "Hình 1.11. Phiếu nhập kho"),
  @("hinh-1-15", "Hình 1.15. Phiếu tiếp nhận bảo hành")) 3 $X0 88 $W 404

# 1.8.1 FR
$fr = @(
  @("FR01", "Đăng ký tài khoản bằng email, xác nhận qua liên kết gửi về hộp thư, gửi lại liên kết khi cần"),
  @("FR02", "Khách hàng đăng nhập bằng email và mật khẩu, duy trì phiên làm việc, đăng xuất"),
  @("FR03", "Trang đăng nhập riêng cho nội bộ; nhân viên vào trang nhân viên, quản trị viên vào trang quản trị"),
  @("FR04", "Cập nhật thông tin cá nhân, đổi mật khẩu; mật khẩu tạm bắt buộc phải đổi trước khi dùng tiếp"),
  @("FR05", "Phân quyền theo vai trò (khách hàng, nhân viên, quản trị viên); chặn tài khoản bị khóa"),
  @("FR06", "Xem trang chủ: sản phẩm nổi bật, mới, bán chạy, danh mục và thương hiệu"),
  @("FR07", "Xem danh sách sản phẩm, lọc theo danh mục, thương hiệu, khoảng giá; sắp xếp theo mới, giá, tên"),
  @("FR08", "Lọc sản phẩm theo thông số kỹ thuật: trọng lượng, độ cứng, điểm cân bằng, kích cỡ"),
  @("FR09", "Tìm kiếm nhanh theo từ khóa, hiển thị gợi ý ngay khi nhập"),
  @("FR10", "Xem chi tiết sản phẩm: hình ảnh, mô tả, phiên bản, giá, tình trạng còn hàng, thông số kỹ thuật"),
  @("FR11", "Thêm sản phẩm vào giỏ hàng, thay đổi số lượng, xóa sản phẩm khỏi giỏ"),
  @("FR12", "Đặt hàng thanh toán khi nhận hàng (COD), nhập thông tin giao hàng, tự động tính phí vận chuyển"),
  @("FR13", "Xem lịch sử đơn hàng và theo dõi trạng thái từng đơn"),
  @("FR14", "Hủy đơn hàng khi đơn chưa được cửa hàng xác nhận"),
  @("FR15", "Gửi yêu cầu đổi hàng lỗi hoặc bảo hành còn thời hạn, kèm mô tả lỗi và video bằng chứng"),
  @("FR16", "Theo dõi tiến trình yêu cầu, bổ sung bằng chứng, khai báo gửi hàng, hủy, xác nhận đã nhận"),
  @("FR17", "Nhận thông báo tức thời về đơn hàng, bảo hành; xem danh sách và đánh dấu đã đọc"),
  @("FR18", "Nhân viên xem, tìm, lọc đơn; cập nhật trạng thái: xác nhận, xử lý, giao hàng, hoàn tất"),
  @("FR19", "Nhân viên hủy đơn chưa giao kèm lý do và hoàn lại sản phẩm vào kho"),
  @("FR20", "Nhân viên xử lý bảo hành: xem bằng chứng, yêu cầu bổ sung, duyệt/từ chối, gửi hãng, gửi thay thế"),
  @("FR21", "Nhân viên ghi chú nội bộ và gửi lời nhắn cho khách trên từng yêu cầu bảo hành"),
  @("FR22", "Quản trị sản phẩm, phiên bản, hình ảnh, thông số kỹ thuật; ẩn/hiện sản phẩm"),
  @("FR23", "Quản trị viên điều chỉnh tồn kho và xem lịch sử nhập xuất kho"),
  @("FR24", "Quản trị viên quản lý danh mục và thương hiệu sản phẩm"),
  @("FR25", "Quản lý khách hàng: xem thông tin, lịch sử mua, khóa/mở khóa, cấp mật khẩu tạm, xóa tài khoản"),
  @("FR26", "Quản lý tài khoản nhân viên: tạo mới, cập nhật, khóa/mở khóa, đặt lại mật khẩu"),
  @("FR27", "Cấu hình chính sách bảo hành: thời hạn đổi lỗi, thời hạn bảo hành, danh sách loại lỗi"),
  @("FR28", "Xem tổng quan, thống kê doanh thu theo khoảng thời gian, xuất báo cáo Excel"))
$frGroups = @{ "FR01" = "a) Tài khoản"; "FR06" = "b) Xem, tìm sản phẩm"; "FR11" = "c) Giỏ hàng và đặt hàng"; "FR15" = "d) Bảo hành và đổi hàng"; "FR17" = "e) Thông báo"; "FR18" = "f) Nghiệp vụ nhân viên"; "FR22" = "g) Quản trị" }
foreach ($part in 0, 1) {
  $s = NewSlide ("1.8.1. YÊU CẦU CHỨC NĂNG (" + $(if ($part -eq 0) { "FR01 – FR14" } else { "FR15 – FR28" }) + ")")
  $rows = @(, @("Mã", "Nhóm", "Hệ thống cho phép…"))
  for ($i = $part * 14; $i -lt $part * 14 + 14; $i++) {
    $g = $frGroups[$fr[$i][0]]; if (-not $g) { $g = "" }
    $rows += , @($fr[$i][0], $g, $fr[$i][1])
  }
  Tbl $s $X0 84 @(60, 170, 642) $rows 26 13.5 @(1) @(1) | Out-Null
}

# 1.8.2 – 1.8.3
$s = NewSlide "1.8.2. YÊU CẦU PHI CHỨC NĂNG"
Tbl $s $X0 86 @(160, 100, 612) @(
  @("Tiêu chí", "Mã", "Nội dung"),
  @("Tính tin cậy", "R14 – R15", "Chính xác tuyệt đối khi cộng/trừ tồn kho theo biến thể, doanh thu, báo cáo; phục hồi toàn vẹn dữ liệu khi có sự cố"),
  @("Tính hiệu năng", "R16 – R18", "Phản hồi tối đa 3 – 5 giây; chịu tải khi nhiều người cùng truy cập (dịp khuyến mãi); không giật khựng"),
  @("Tính hữu dụng", "R19 – R21", "Giao diện trực quan, chọn biến thể (size, màu, 3U/4U) nhanh; xuất .xlsx/.pdf đơn giản; sắp xếp mới → cũ, lọc theo tiêu chí"),
  @("Tính bảo mật", "R22 – R23", "Bảo vệ thông tin khách hàng, lịch sử mua, doanh thu; phân quyền chặt chẽ theo bộ phận"),
  @("Tính bảo trì", "R24 – R26", "Mã nguồn tổ chức theo mô hình rõ ràng; thành phần tách biệt; có tài liệu kỹ thuật, hướng dẫn sử dụng"),
  @("Tính tương thích", "R27 – R28", "Ổn định trên Chrome, Edge, Firefox; hiển thị nhất quán trên nhiều thiết bị, độ phân giải")) 52 14.5 @(1) @(2) | Out-Null
T $s $X0 460 $W 20 "1.8.3. Tiêu chí đánh giá yêu cầu: theo chuẩn IEEE 830-1998 và IEEE 29148-2018" 15 $INK $true | Out-Null

# =====================================================================
# CHƯƠNG 2
# =====================================================================
Divider "CHƯƠNG 2" "PHÂN TÍCH HỆ THỐNG" | Out-Null

$cn = @(
  @("CN01", "Đăng ký tài khoản", "VL"), @("CN02", "Xác nhận email", "VL"), @("CN03", "Gửi lại email xác nhận", "VL"),
  @("CN04", "Đăng nhập", "KH"), @("CN05", "Đăng nhập trang quản lý", "NV, QTV"), @("CN06", "Đăng xuất", "KH, NV, QTV"),
  @("CN07", "Cập nhật thông tin cá nhân", "KH, NV, QTV"), @("CN08", "Đổi mật khẩu", "KH, NV, QTV"), @("CN09", "Xem quyền hạn nhân viên", "NV"),
  @("CN10", "Xem trang chủ", "VL, KH"), @("CN11", "Xem danh sách sản phẩm", "VL, KH"), @("CN12", "Lọc và sắp xếp sản phẩm", "VL, KH"),
  @("CN13", "Lọc sản phẩm theo thông số kỹ thuật", "VL, KH"), @("CN14", "Tìm kiếm sản phẩm", "VL, KH"), @("CN15", "Xem chi tiết sản phẩm", "VL, KH"),
  @("CN16", "Thêm sản phẩm vào giỏ hàng", "KH"), @("CN17", "Xem giỏ hàng", "KH"), @("CN18", "Cập nhật số lượng trong giỏ", "KH"),
  @("CN19", "Xóa sản phẩm khỏi giỏ", "KH"), @("CN20", "Đặt hàng", "KH"), @("CN21", "Xem lịch sử đơn hàng", "KH"),
  @("CN22", "Xem chi tiết đơn hàng (khách)", "KH"), @("CN23", "Hủy đơn hàng (khách)", "KH"), @("CN24", "Xem danh sách đơn hàng", "NV, QTV"),
  @("CN25", "Tìm kiếm, lọc đơn hàng", "NV, QTV"), @("CN26", "Xem chi tiết đơn hàng (cửa hàng)", "NV, QTV"), @("CN27", "Cập nhật trạng thái đơn hàng", "NV, QTV"),
  @("CN28", "Hủy đơn hàng (cửa hàng)", "NV, QTV"), @("CN29", "Tạo yêu cầu bảo hành / đổi hàng lỗi", "KH"), @("CN30", "Xem danh sách, chi tiết yêu cầu bảo hành", "KH"),
  @("CN31", "Bổ sung bằng chứng", "KH"), @("CN32", "Khai báo thông tin gửi hàng", "KH"), @("CN33", "Hủy yêu cầu bảo hành", "KH"),
  @("CN34", "Xác nhận đã nhận sản phẩm", "KH"), @("CN35", "Xem danh sách yêu cầu bảo hành", "NV, QTV"), @("CN36", "Xem chi tiết yêu cầu và bằng chứng", "NV, QTV"),
  @("CN37", "Xử lý yêu cầu bảo hành", "NV, QTV"), @("CN38", "Ghi chú nội bộ", "NV, QTV"), @("CN39", "Gửi lời nhắn cho khách hàng", "NV, QTV"),
  @("CN40", "Cập nhật thời hạn đổi hàng lỗi theo thương hiệu", "QTV"), @("CN41", "Cập nhật chính sách bảo hành", "QTV"), @("CN42", "Cập nhật loại lỗi", "QTV"),
  @("CN43", "Xem danh sách sản phẩm (quản trị)", "QTV"), @("CN44", "Thêm sản phẩm", "QTV"), @("CN45", "Sửa sản phẩm, ẩn/hiện sản phẩm", "QTV"),
  @("CN46", "Xóa sản phẩm", "QTV"), @("CN47", "Quản lý phiên bản sản phẩm", "QTV"), @("CN48", "Quản lý hình ảnh sản phẩm", "QTV"),
  @("CN49", "Gán thông số kỹ thuật cho sản phẩm", "QTV"), @("CN50", "Quản lý danh mục", "QTV"), @("CN51", "Quản lý thương hiệu", "QTV"),
  @("CN52", "Nhập kho", "QTV"), @("CN53", "Xem lịch sử nhập xuất kho", "QTV"), @("CN54", "Xem danh sách khách hàng", "QTV"),
  @("CN55", "Xem chi tiết khách hàng", "QTV"), @("CN56", "Khóa / mở khóa tài khoản khách hàng", "QTV"), @("CN57", "Cấp mật khẩu tạm cho khách hàng", "QTV"),
  @("CN58", "Xóa tài khoản khách hàng", "QTV"), @("CN59", "Xem danh sách nhân viên", "QTV"), @("CN60", "Thêm nhân viên", "QTV"),
  @("CN61", "Sửa thông tin nhân viên", "QTV"), @("CN62", "Khóa / mở khóa tài khoản nhân viên", "QTV"), @("CN63", "Đặt lại mật khẩu nhân viên", "QTV"),
  @("CN64", "Nhận thông báo", "KH, NV, QTV"), @("CN65", "Xem danh sách thông báo", "KH, NV, QTV"), @("CN66", "Đánh dấu thông báo đã đọc", "KH, NV, QTV"),
  @("CN67", "Xem tổng quan", "QTV"), @("CN68", "Xem báo cáo doanh thu", "QTV"), @("CN69", "Xuất báo cáo Excel", "QTV"))
foreach ($part in 0, 1) {
  $from = $part * 35; $to = [Math]::Min($from + 35, 69)
  $s = NewSlide ("2.1.1. DANH SÁCH CHỨC NĂNG (" + $cn[$from][0] + " – " + $cn[$to - 1][0] + ")")
  $half = [Math]::Ceiling(($to - $from) / 2)
  foreach ($col in 0, 1) {
    $rows = @(, @("Mã", "Chức năng", "Tác nhân"))
    for ($i = $from + $col * $half; $i -lt [Math]::Min($from + ($col + 1) * $half, $to); $i++) { $rows += , $cn[$i] }
    Tbl $s ($X0 + $col * 442) 82 @(52, 278, 100) $rows 20.5 12 @(1) @(1, 3) | Out-Null
  }
  T $s $X0 479 $W 14 "VL – Khách vãng lai · KH – Khách hàng · NV – Nhân viên · QTV – Quản trị viên" 12 $GRAY $false 1 $true | Out-Null
}

# 2.1.2 Ma trận rà soát
$s = NewSlide "2.1.2. MA TRẬN RÀ SOÁT CÁC YÊU CẦU"
T $s $X0 86 $W 50 "Ma trận đối chiếu 69 chức năng (CN01 – CN69) với 28 yêu cầu chức năng (FR01 – FR28), trình bày trong Bảng 2.2 – 2.5. Hàng Tổng cho biết số chức năng đáp ứng mỗi yêu cầu:" 16 | Out-Null
$tot = @(3, 2, 1, 2, 5, 1, 2, 1, 1, 1, 4, 1, 2, 1, 4, 1, 1, 5, 3, 2, 3, 7, 2, 2, 5, 5, 3, 3)
foreach ($part in 0, 1) {
  $hdr = @("Yêu cầu"); $val = @("Số CN")
  for ($i = $part * 14; $i -lt $part * 14 + 14; $i++) { $hdr += ("FR{0:D2}" -f ($i + 1)); $val += [string]$tot[$i] }
  $cw = @(88) + (@(56) * 14)
  Tbl $s $X0 (150 + $part * 90) $cw @($hdr, $val) 32 14 @(1) @(2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15) | Out-Null
}
Bul $s $X0 336 $W 150 @(
  "Mỗi yêu cầu chức năng đều được ít nhất một chức năng đáp ứng – không bỏ sót yêu cầu",
  "Yêu cầu nhiều chức năng nhất: FR22 – quản lý sản phẩm, phiên bản, hình ảnh, thông số (7 chức năng)",
  "Ma trận là cơ sở để gom nhóm chức năng và kiểm tra lại khi triển khai") 16 6 | Out-Null

# 2.1.3 Gom nhóm
$s = NewSlide "2.1.3. GOM NHÓM CÁC CHỨC NĂNG"
$lead = T $s $X0 84 $W 46 "69 chức năng được gom thành 15 nhóm (Bảng 2.6); mỗi nhóm tương ứng một tiến trình trong sơ đồ luồng dữ liệu mức đỉnh." 16
$groups = @(
  @("1. Quản lý tài khoản", "CN01 – CN09"), @("6. Bảo hành và đổi hàng lỗi", "CN29 – CN34"), @("11. Quản lý kho", "CN52 – CN53"),
  @("2. Tra cứu sản phẩm", "CN10 – CN15"), @("7. Xử lý bảo hành", "CN35 – CN39"), @("12. Quản lý khách hàng", "CN54 – CN58"),
  @("3. Giỏ hàng", "CN16 – CN19"), @("8. Cấu hình chính sách bảo hành", "CN40 – CN42"), @("13. Quản lý nhân viên", "CN59 – CN63"),
  @("4. Quản lý đơn hàng", "CN20 – CN23"), @("9. Quản lý sản phẩm", "CN43 – CN49"), @("14. Thông báo", "CN64 – CN66"),
  @("5. Xử lý đơn hàng", "CN24 – CN28"), @("10. Quản lý danh mục và thương hiệu", "CN50 – CN51"), @("15. Báo cáo thống kê", "CN67 – CN69"))
$gw = 282; $gh = 60
for ($i = 0; $i -lt 15; $i++) {
  $row = [Math]::Floor($i / 3); $col = $i % 3
  $gx = $X0 + $col * ($gw + 13); $gy = 140 + $row * ($gh + 10)
  Box $s $gx $gy $gw $gh $WHITE $LINE | Out-Null
  T $s ($gx + 10) ($gy + 8) ($gw - 20) 24 $groups[$i][0] 16 $INK $true | Out-Null
  T $s ($gx + 10) ($gy + 33) ($gw - 20) 20 $groups[$i][1] 14 $GRAY | Out-Null
}

# 2.1.4 BFD
$s = NewSlide "2.1.4. SƠ ĐỒ PHÂN RÃ CHỨC NĂNG (BFD)"
Fig $s "hinh-2-1" $X0 90 $W 402 "Hình 2.1. Sơ đồ phân rã chức năng (BFD)" | Out-Null

# 2.2 tổng quan UC
$s = NewSlide "2.2. ĐẶC TẢ QUY TRÌNH CHỨC NĂNG"
Tbl $s $X0 88 @(70, 340, 250, 212) @(
  @("Mã", "Quy trình chức năng", "Tác nhân", "Yêu cầu đáp ứng"),
  @("UC01", "Quy trình đặt hàng", "Khách hàng", "FR11, FR12"),
  @("UC02", "Quy trình xử lý đơn hàng", "Nhân viên", "FR18, FR19"),
  @("UC03", "Quy trình bảo hành và đổi hàng", "Khách hàng, Nhân viên", "FR15, FR16, FR20"),
  @("UC04", "Quy trình nhập kho", "Quản trị viên", "FR23"),
  @("UC05", "Quy trình đăng ký và xác nhận email", "Khách vãng lai", "FR01"),
  @("UC06", "Quy trình lấy lại mật khẩu qua email", "Khách hàng, Nhân viên", "FR02, FR04"),
  @("UC07", "Quy trình tạo tài khoản nhân viên", "Quản trị viên, Nhân viên", "FR26, FR03, FR04")) 44 16 @(1) @(1, 4) | Out-Null
T $s $X0 450 $W 40 "Mỗi quy trình được đặc tả theo: chức năng đáp ứng, tác nhân, mô tả, tiền điều kiện, hậu điều kiện và sơ đồ hoạt động." 15 $GRAY $false 1 $true | Out-Null

$ucs = @(
  @("2.2.1. UC01 – QUY TRÌNH ĐẶT HÀNG", "hinh-2-2", "Hình 2.2. Sơ đồ hoạt động UC01",
    "FR11, FR12 (CN16 – CN20)", "Khách hàng",
    "Khách hàng chọn sản phẩm vào giỏ hàng, nhập thông tin giao hàng và đặt đơn với hình thức thanh toán khi nhận hàng (COD). Hệ thống kiểm tra tồn kho, tạo đơn hàng ở trạng thái Chờ xác nhận và thông báo cho nhân viên cửa hàng.",
    "Khách hàng đã đăng nhập; sản phẩm đang được bán (sản phẩm, danh mục, thương hiệu đều hoạt động) và còn hàng.",
    "Đơn hàng mới ở trạng thái Chờ xác nhận, tồn kho được trừ, giỏ hàng được làm trống; nhân viên nhận thông báo để xử lý."),
  @("2.2.2. UC02 – QUY TRÌNH XỬ LÝ ĐƠN HÀNG", "hinh-2-3", "Hình 2.3. Sơ đồ hoạt động UC02",
    "FR18, FR19 (CN24 – CN28)", "Nhân viên",
    "Nhân viên tìm đơn hàng cần xử lý, chuyển đơn lần lượt qua Đã xác nhận, Đang xử lý, Đang giao, Đã giao thành công, hoặc hủy đơn khi hàng chưa giao cho đơn vị vận chuyển. Hệ thống kiểm tra thao tác hợp lệ, hoàn tồn kho khi hủy, ghi nhận đã thanh toán COD khi giao thành công và thông báo cho khách hàng.",
    "Nhân viên đã đăng nhập trang quản lý; có đơn hàng chưa kết thúc (Chờ xác nhận, Đã xác nhận, Đang xử lý hoặc Đang giao).",
    "Đơn hàng chuyển sang trạng thái mới (hủy thì hoàn tồn kho, giao thành công thì ghi nhận đã thanh toán); khách hàng nhận thông báo."),
  @("2.2.3. UC03 – QUY TRÌNH BẢO HÀNH VÀ ĐỔI HÀNG", "hinh-2-4", "Hình 2.4. Sơ đồ hoạt động UC03",
    "FR15, FR16, FR20 (CN29 – CN37)", "Khách hàng, Nhân viên",
    "Khách hàng gửi yêu cầu đổi hàng lỗi hoặc bảo hành kèm video minh chứng; nhân viên xem xét, yêu cầu bổ sung, duyệt hoặc từ chối, nhận sản phẩm khách gửi về, gửi hãng thẩm định khi cần và gửi sản phẩm thay thế. Cửa hàng không hoàn tiền: yêu cầu kết thúc bằng sản phẩm thay thế hoặc bị từ chối.",
    "Khách hàng đã đăng nhập; đơn hàng Đã giao thành công; sản phẩm còn thời hạn đổi lỗi hoặc bảo hành, chưa có yêu cầu khác đang xử lý.",
    "Khách nhận sản phẩm thay thế, yêu cầu ở trạng thái Hoàn tất (hoặc bị từ chối kèm lý do); lịch sử xử lý và tồn kho được cập nhật."),
  @("2.2.4. UC04 – QUY TRÌNH NHẬP KHO", "hinh-2-5", "Hình 2.5. Sơ đồ hoạt động UC04",
    "FR23 (CN52, CN53)", "Quản trị viên",
    "Quản trị viên nhập thêm hàng cho từng phiên bản sản phẩm: chọn phiên bản, nhập số lượng và ghi chú. Hệ thống cộng tồn kho và ghi lịch sử nhập xuất kho; xuất kho do bán hàng, đổi bảo hành và hoàn kho do hủy đơn được hệ thống tự ghi.",
    "Quản trị viên đã đăng nhập trang quản trị; sản phẩm cần nhập đã có ít nhất một phiên bản.",
    "Tồn kho của phiên bản tăng thêm số lượng nhập; lịch sử nhập xuất kho ghi nhận giao dịch nhập hàng."),
  @("2.2.5. UC05 – ĐĂNG KÝ VÀ XÁC NHẬN EMAIL", "hinh-2-6", "Hình 2.6. Sơ đồ hoạt động UC05",
    "FR01 (CN01 – CN03)", "Khách vãng lai",
    "Khách vãng lai đăng ký bằng họ tên, email, mật khẩu. Hệ thống tạo tài khoản chưa xác thực và gửi liên kết xác thực về email; khách mở liên kết để kích hoạt, có thể yêu cầu gửi lại khi liên kết hết hạn hoặc không nhận được email.",
    "Khách chưa đăng nhập; email đăng ký chưa có tài khoản trong hệ thống.",
    "Tài khoản khách hàng mới được tạo lập và xác thực email; người dùng có thể đăng nhập và bắt đầu sử dụng hệ thống."),
  @("2.2.6. UC06 – LẤY LẠI MẬT KHẨU QUA EMAIL", "hinh-2-7", "Hình 2.7. Sơ đồ hoạt động UC06",
    "FR02, FR04 (CN04, CN08)", "Khách hàng, Nhân viên",
    "Người dùng quên mật khẩu tự đặt lại qua email của tài khoản. Hệ thống gửi liên kết đặt lại mật khẩu (dùng một lần, hiệu lực 24 giờ); người dùng mở liên kết, đặt mật khẩu mới và đăng nhập lại.",
    "Người dùng đã có tài khoản đăng nhập bằng email (khách hàng) hoặc Gmail (nhân viên) và truy cập được hộp thư đó.",
    "Mật khẩu được đặt lại theo mật khẩu mới; người dùng có thể đăng nhập lại và tiếp tục sử dụng hệ thống."),
  @("2.2.7. UC07 – TẠO TÀI KHOẢN NHÂN VIÊN", "hinh-2-8", "Hình 2.8. Sơ đồ hoạt động UC07",
    "FR26, FR03, FR04 (CN60, CN05, CN08)", "Quản trị viên, Nhân viên",
    "Quản trị viên tạo tài khoản nhân viên bằng họ tên, Gmail và số điện thoại; mật khẩu ban đầu là số điện thoại. Nhân viên đăng nhập trang quản lý bằng Gmail và bắt buộc đổi mật khẩu riêng ở lần đăng nhập đầu tiên trước khi dùng các chức năng khác.",
    "Quản trị viên đã đăng nhập trang quản trị; Gmail và số điện thoại của nhân viên chưa thuộc tài khoản nào khác.",
    "Tài khoản nhân viên được tạo và nhân viên đã đặt mật khẩu riêng; nhân viên có thể bắt đầu sử dụng trang nhân viên."))
foreach ($u in $ucs) {
  $s = NewSlide $u[0]
  $items = @(("Chức năng đáp ứng: " + $u[3]), ("Tác nhân: " + $u[4]), ("Mô tả: " + $u[5]), ("Tiền điều kiện: " + $u[6]), ("Hậu điều kiện: " + $u[7]))
  $len = ($items -join "").Length
  $sz = $(if ($len -gt 720) { 15 } else { 16 })
  Para $s $X0 90 556 404 $items $sz 10 | Out-Null
  Fig $s $u[1] 620 84 296 410 $u[2] | Out-Null
}

# 2.3.1 DFD ngữ cảnh
$s = NewSlide "2.3.1. SƠ ĐỒ LUỒNG DỮ LIỆU MỨC NGỮ CẢNH"
Fig $s "hinh-2-9" $X0 86 520 300 "Hình 2.9. Sơ đồ luồng dữ liệu mức ngữ cảnh" | Out-Null
Tbl $s 580 86 @(130, 103, 103) @(
  @("Tác nhân", "Luồng vào", "Luồng ra"),
  @("Khách hàng", "8", "6"),
  @("Khách vãng lai", "3", "3"),
  @("Nhân viên", "5", "3"),
  @("Quản trị viên", "8", "5")) 34 15 @(1) @(2, 3) | Out-Null
T $s 580 262 336 16 "Bảng 2.7. Các luồng dữ liệu giữa tác nhân và hệ thống" 12 $GRAY $false 2 $true | Out-Null
Para $s $X0 392 $W 100 @(
  "Khách hàng: vào – đăng nhập, giỏ hàng, đặt hàng COD, hủy đơn, yêu cầu bảo hành kèm video…; ra – sản phẩm, phí vận chuyển, trạng thái đơn, tiến trình bảo hành, thông báo",
  "Quản trị viên: vào – sản phẩm, danh mục/thương hiệu, nhập kho, tài khoản nhân viên, chính sách bảo hành, khoảng thời gian thống kê; ra – tồn kho, báo cáo doanh thu Excel") 13.5 4 | Out-Null

# 2.3.2 DFD mức đỉnh
$s = NewSlide "2.3.2. SƠ ĐỒ LUỒNG DỮ LIỆU MỨC ĐỈNH"
Fig $s "hinh-2-10" 200 86 560 406 "Hình 2.10. Sơ đồ luồng dữ liệu mức đỉnh" | Out-Null
Bul $s 40 120 150 300 @("15 tiến trình 1.0 – 15.0", "Tương ứng 15 nhóm chức năng", "4 tác nhân", "Các kho dữ liệu dùng chung") 14 10 | Out-Null

# 2.3.3 DFD dưới đỉnh
$dfd = @(
  @("hinh-2-11", "Hình 2.11. Tiến trình 1.0: Quản lý tài khoản"), @("hinh-2-12", "Hình 2.12. Tiến trình 2.0: Tra cứu sản phẩm"),
  @("hinh-2-13", "Hình 2.13. Tiến trình 3.0: Giỏ hàng"), @("hinh-2-14", "Hình 2.14. Tiến trình 4.0: Quản lý đơn hàng"),
  @("hinh-2-15", "Hình 2.15. Tiến trình 5.0: Xử lý đơn hàng"), @("hinh-2-16", "Hình 2.16. Tiến trình 6.0: Bảo hành và đổi hàng lỗi"),
  @("hinh-2-17", "Hình 2.17. Tiến trình 7.0: Xử lý bảo hành"), @("hinh-2-18", "Hình 2.18. Tiến trình 8.0: Cấu hình chính sách bảo hành"),
  @("hinh-2-19", "Hình 2.19. Tiến trình 9.0: Quản lý sản phẩm"), @("hinh-2-20", "Hình 2.20. Tiến trình 10.0: Quản lý danh mục và thương hiệu"),
  @("hinh-2-21", "Hình 2.21. Tiến trình 11.0: Quản lý kho"), @("hinh-2-22", "Hình 2.22. Tiến trình 12.0: Quản lý khách hàng"),
  @("hinh-2-23", "Hình 2.23. Tiến trình 13.0: Quản lý nhân viên"), @("hinh-2-24", "Hình 2.24. Tiến trình 14.0: Thông báo"),
  @("hinh-2-25", "Hình 2.25. Tiến trình 15.0: Báo cáo thống kê"))
$ranges = @(@(0, 4, "1.0 – 4.0"), @(4, 8, "5.0 – 8.0"), @(8, 12, "9.0 – 12.0"), @(12, 15, "13.0 – 15.0"))
foreach ($rg in $ranges) {
  $s = NewSlide ("2.3.3. DFD MỨC DƯỚI ĐỈNH (TIẾN TRÌNH " + $rg[2] + ")")
  $items = @(); for ($i = $rg[0]; $i -lt $rg[1]; $i++) { $items += , $dfd[$i] }
  Grid $s $items 2 $X0 84 $W 410
}

# 2.4.1 Thực thể
$s = NewSlide "2.4.1. XÁC ĐỊNH CÁC THỰC THỂ (22 THỰC THỂ)"
$ent = @(
  @("1", "Người dùng", "AspNetUsers"), @("2", "Vai trò", "AspNetRoles"), @("3", "Danh mục", "Categories"), @("4", "Thương hiệu", "Brands"),
  @("5", "Sản phẩm", "Products"), @("6", "Phiên bản sản phẩm", "ProductVariants"), @("7", "Hình ảnh sản phẩm", "ProductImages"),
  @("8", "Thuộc tính thông số", "SpecAttributes"), @("9", "Giá trị thông số", "SpecOptions"), @("10", "Thông số sản phẩm", "ProductSpecValues"),
  @("11", "Thông số phiên bản", "VariantSpecValues"), @("12", "Giỏ hàng", "Carts"), @("13", "Chi tiết giỏ hàng", "CartItems"),
  @("14", "Đơn hàng", "Orders"), @("15", "Chi tiết đơn hàng", "OrderItems"), @("16", "Giao dịch kho", "InventoryTransactions"),
  @("17", "Loại lỗi", "DefectTypes"), @("18", "Chính sách bảo hành", "WarrantyPolicies"), @("19", "Yêu cầu bảo hành", "WarrantyClaims"),
  @("20", "Minh chứng yêu cầu bảo hành", "WarrantyClaimMedia"), @("21", "Lịch sử xử lý yêu cầu bảo hành", "WarrantyClaimHistory"), @("22", "Thông báo", "Notifications"))
foreach ($col in 0, 1) {
  $rows = @(, @("STT", "Thực thể", "Bảng"))
  for ($i = $col * 11; $i -lt $col * 11 + 11; $i++) { $rows += , $ent[$i] }
  Tbl $s ($X0 + $col * 442) 86 @(44, 222, 164) $rows 27 13.5 @() @(1) | Out-Null
}
T $s $X0 418 $W 70 "Thuộc tính chính tiêu biểu: Phiên bản sản phẩm có Mã SKU (duy nhất), nhãn phiên bản (màu, size, trọng lượng), giá và tồn kho riêng; Đơn hàng có mã tra cứu PP-…, trạng thái đơn, phương thức thanh toán (COD); Yêu cầu bảo hành có mã tra cứu BH-… (Bảng 2.8)." 14 $GRAY | Out-Null

# 2.4.2 Liên kết
$rel = @(
  @("1", "Người dùng", "Đảm nhận", "Vai trò", "N – N"), @("2", "Danh mục", "Phân loại", "Sản phẩm", "1 – N"),
  @("3", "Thương hiệu", "Sản xuất", "Sản phẩm", "1 – N"), @("4", "Sản phẩm", "Có", "Phiên bản sản phẩm", "1 – N"),
  @("5", "Sản phẩm", "Có", "Hình ảnh sản phẩm", "1 – N"), @("6", "Danh mục", "Định nghĩa", "Thuộc tính thông số", "1 – N"),
  @("7", "Thuộc tính thông số", "Gồm", "Giá trị thông số", "1 – N"), @("8", "Sản phẩm", "Được gán", "Giá trị thông số", "N – N"),
  @("9", "Phiên bản sản phẩm", "Được gán", "Giá trị thông số", "N – N"), @("10", "Người dùng", "Sở hữu", "Giỏ hàng", "1 – 1 (0,1)"),
  @("11", "Giỏ hàng", "Chứa", "Chi tiết giỏ hàng", "1 – N"), @("12", "Phiên bản sản phẩm", "Được thêm vào", "Chi tiết giỏ hàng", "1 – N"),
  @("13", "Người dùng", "Đặt", "Đơn hàng", "1 – N"), @("14", "Đơn hàng", "Gồm", "Chi tiết đơn hàng", "1 – N"),
  @("15", "Phiên bản sản phẩm", "Được bán trong", "Chi tiết đơn hàng", "1 – N"), @("16", "Phiên bản sản phẩm", "Ghi nhận", "Giao dịch kho", "1 – N"),
  @("17", "Danh mục", "Áp dụng", "Loại lỗi", "1 – N"), @("18", "Thương hiệu", "Áp dụng", "Chính sách bảo hành", "1 – N"),
  @("19", "Danh mục", "Áp dụng", "Chính sách bảo hành", "1 – N"), @("20", "Người dùng", "Gửi", "Yêu cầu bảo hành", "1 – N"),
  @("21", "Đơn hàng", "Phát sinh", "Yêu cầu bảo hành", "1 – N"), @("22", "Chi tiết đơn hàng", "Được yêu cầu xử lý", "Yêu cầu bảo hành", "1 – N"),
  @("23", "Loại lỗi", "Được khai báo trong", "Yêu cầu bảo hành", "1 – N"), @("24", "Yêu cầu bảo hành", "Có", "Minh chứng yêu cầu bảo hành", "1 – N"),
  @("25", "Người dùng", "Tải lên", "Minh chứng yêu cầu bảo hành", "1 – N"), @("26", "Yêu cầu bảo hành", "Ghi nhận", "Lịch sử xử lý yêu cầu bảo hành", "1 – N"),
  @("27", "Người dùng", "Thực hiện", "Lịch sử xử lý yêu cầu bảo hành", "1 – N"), @("28", "Người dùng", "Nhận", "Thông báo", "1 – N"))
foreach ($part in 0, 1) {
  $s = NewSlide ("2.4.2. MỐI LIÊN KẾT GIỮA CÁC THỰC THỂ (" + ($part + 1) + "/2)")
  $rows = @(, @("STT", "Thực thể 1", "Tên liên kết", "Thực thể 2", "Bản số"))
  for ($i = $part * 14; $i -lt $part * 14 + 14; $i++) { $rows += , $rel[$i] }
  Tbl $s $X0 86 @(50, 220, 190, 282, 130) $rows 26 14 @() @(1, 3, 5) | Out-Null
  T $s $X0 478 $W 14 "Bảng 2.9. Các mối liên kết giữa các thực thể" 12 $GRAY $false 2 $true | Out-Null
}

# =====================================================================
# CHƯƠNG 3
# =====================================================================
Divider "CHƯƠNG 3" "THIẾT KẾ HỆ THỐNG" | Out-Null

$s = NewSlide "3.1. THIẾT KẾ CƠ SỞ DỮ LIỆU"
Fig $s "hinh-3-1" $X0 84 $W 340 "Hình 3.1. Sơ đồ mô hình cơ sở dữ liệu" | Out-Null
Bul $s $X0 430 $W 62 @(
  "CSDL PopPopShop trên SQL Server: 22 bảng, 28 mối liên kết; tồn kho gắn với từng phiên bản sản phẩm (SKU)",
  "Thông số kỹ thuật lưu dạng thuộc tính – giá trị theo danh mục, cho phép lọc theo trọng lượng, độ cứng, điểm cân bằng") 15 4 | Out-Null

$s = NewSlide "3.2. THIẾT KẾ KIẾN TRÚC HỆ THỐNG"
T $s $X0 84 $W 22 "Mô hình Client – Server, ứng dụng web kết xuất phía máy chủ trên nền ASP.NET Core 10 MVC, gồm 3 tầng:" 16 | Out-Null
$tiers = @(
  @("3.2.1. Tầng giao diện người dùng", "Client Layer", @("Cửa hàng trực tuyến`rKhách vãng lai, Khách hàng", "Khu vực nhân viên`r/Staff", "Khu vực quản trị`r/Admin")),
  @("3.2.2. Tầng ứng dụng và nghiệp vụ", "Application Layer", @("Controller`rphân quyền bằng Identity", "Service`rquy tắc nghiệp vụ", "Repository + UnitOfWork`rEF Core 10")),
  @("3.2.3. Tầng lưu trữ và dịch vụ ngoại vi", "Data & External Services", @("SQL Server`r22 thực thể", "Lưu trữ tệp`rảnh sản phẩm, minh chứng", "Máy chủ SMTP`rgửi email")))
$links = @("HTTPS (cookie, mã chống giả mạo)  ·  WebSocket qua SignalR (thông báo tức thì)", "Entity Framework Core 10  ·  EF Core Migrations")
$ty = 114
for ($i = 0; $i -lt 3; $i++) {
  Box $s $X0 $ty $W 92 $TINT $null | Out-Null
  T $s ($X0 + 12) ($ty + 6) 210 54 $tiers[$i][0] 16 $BLUE $true 1 $false 3 | Out-Null
  T $s ($X0 + 12) ($ty + 64) 210 20 $tiers[$i][1] 13 $GRAY $false 1 $true | Out-Null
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

$s = NewSlide "3.2. CHI TIẾT CÁC TẦNG CỦA HỆ THỐNG"
Head $s $X0 84 $W "Tầng giao diện" 17 | Out-Null
T $s $X0 108 $W 40 "Razor View (HTML), Bootstrap, jQuery, Chart.js, thư viện SignalR phía trình duyệt; một website dùng chung, tách phân hệ theo vai trò." 15 | Out-Null
Head $s $X0 154 428 "Tầng ứng dụng (Controller → Service → Repository)" 17 | Out-Null
Para $s $X0 182 428 310 @(
  "Controller: tiếp nhận yêu cầu, phân quyền theo vai trò Admin, Staff, Customer bằng ASP.NET Core Identity; middleware buộc đổi mật khẩu lần đầu với tài khoản do quản trị cấp",
  "Service: quy tắc nghiệp vụ – tồn kho, phí vận chuyển, vòng đời đơn hàng, hạn bảo hành",
  "Repository + UnitOfWork: truy cập dữ liệu qua EF Core 10; nghiệp vụ ghi nhiều bảng chạy trong giao dịch Serializable, lỗi giữa chừng thì hủy toàn bộ",
  "Thông báo: NotificationService lưu vào CSDL rồi đẩy tới đúng người nhận qua NotificationHub (SignalR)") 14 6 | Out-Null
Head $s 488 154 428 "Tầng lưu trữ và dịch vụ ngoại vi" 17 | Out-Null
Para $s 488 182 428 310 @(
  "SQL Server: CSDL PopPopShop 22 thực thể; lược đồ quản lý bằng EF Core Migrations, có dữ liệu mẫu",
  "Ảnh sản phẩm: công khai trong wwwroot/uploads/products",
  "Video, ảnh minh chứng bảo hành: lưu trong App_Data/claims, không công khai, chỉ tải qua chức năng có kiểm tra quyền",
  "Máy chủ SMTP: gửi email xác nhận tài khoản và đặt lại mật khẩu",
  "Kết nối với trình duyệt: HTTPS (GET/POST, cookie, mã chống giả mạo) và WebSocket qua SignalR") 14 6 | Out-Null

# =====================================================================
# CHƯƠNG 4
# =====================================================================
Divider "CHƯƠNG 4" "TRIỂN KHAI CHƯƠNG TRÌNH" | Out-Null

$s = NewSlide "4.1. CÔNG NGHỆ SỬ DỤNG"
Head $s $X0 84 428 "4.1.1. Công nghệ phát triển hệ thống" 17 | Out-Null
Para $s $X0 112 428 380 @(
  "ASP.NET Core MVC: phù hợp phạm vi đề tài – ứng dụng web nhiều nghiệp vụ, cần tổ chức mã nguồn rõ ràng; MVC tách giao diện, nghiệp vụ, dữ liệu nên thuận tiện phát triển, kiểm thử, bảo trì; tích hợp tốt với hệ quản trị CSDL.",
  "SQL Server: lưu trữ nhiều nhóm dữ liệu có quan hệ (tài khoản, sản phẩm, biến thể, tồn kho, giỏ hàng, đơn hàng); bảo đảm toàn vẹn dữ liệu; hỗ trợ truy vấn tìm kiếm, lọc, tồn kho, thống kê doanh thu.") 17 14 | Out-Null
Head $s 488 84 428 "4.1.2. Công cụ hỗ trợ phát triển" 17 | Out-Null
Para $s 488 112 428 380 @(
  "Git/GitHub: quản lý mã nguồn, theo dõi lịch sử thay đổi, hỗ trợ làm việc nhóm, hạn chế xung đột.",
  "Figma: thiết kế giao diện, xây dựng bản mẫu, thống nhất bố cục và luồng tương tác trước khi lập trình.",
  "Draw.io: xây dựng các sơ đồ phân tích, thiết kế hệ thống (BFD, sơ đồ hoạt động, DFD, mô hình dữ liệu).") 17 14 | Out-Null

$s = NewSlide "4.1.3. TỔNG HỢP CÔNG NGHỆ VÀ THƯ VIỆN"
Tbl $s $X0 86 @(190, 300, 382) @(
  @("Thành phần", "Công nghệ", "Vai trò trong hệ thống"),
  @("Nền tảng ứng dụng", ".NET 10, ASP.NET Core MVC (Razor View)", "Ứng dụng web MVC, kết xuất giao diện phía máy chủ"),
  @("Truy cập dữ liệu", "Entity Framework Core 10, EF Core Migrations", "Ánh xạ đối tượng – quan hệ, quản lý lược đồ"),
  @("Cơ sở dữ liệu", "Microsoft SQL Server", "Lưu trữ tập trung sản phẩm, tồn kho, đơn hàng, bảo hành, tài khoản"),
  @("Xác thực, phân quyền", "ASP.NET Core Identity", "Tài khoản, mật khẩu, vai trò, khóa tài khoản"),
  @("Thông báo thời gian thực", "ASP.NET Core SignalR", "Đẩy thông báo đơn hàng, bảo hành tới trình duyệt"),
  @("Gửi email", "SMTP (System.Net.Mail)", "Email xác nhận tài khoản, đặt lại mật khẩu"),
  @("Giao diện", "HTML, CSS, Bootstrap, jQuery, Chart.js", "Bố cục đáp ứng, tương tác, biểu đồ doanh thu"),
  @("Báo cáo", "Xuất tệp Excel (.xlsx)", "Báo cáo doanh thu theo khoảng thời gian")) 42 15 @(1) @() | Out-Null
T $s $X0 470 $W 20 "Bảng 4.1. Công nghệ và thư viện sử dụng trong hệ thống" 12 $GRAY $false 2 $true | Out-Null

# 4.2.1 khách hàng
$s = NewSlide "4.2.1. GIAO DIỆN PHÍA KHÁCH HÀNG (1/2)"
Grid $s @(
  @("hinh-4-1", "Hình 4.1. Màn hình trang chủ"),
  @("hinh-4-2", "Hình 4.2. Danh sách sản phẩm và bộ lọc thông số"),
  @("hinh-4-3", "Hình 4.3. Màn hình chi tiết sản phẩm"),
  @("hinh-4-4", "Hình 4.4. Màn hình giỏ hàng")) 2 $X0 84 560 408
Bul $s 626 90 290 400 @(
  "Trang chủ: sản phẩm nổi bật, mới, bán chạy; danh mục, thương hiệu",
  "Danh sách sản phẩm: lọc theo danh mục, thương hiệu, giá và thông số kỹ thuật; tìm kiếm có gợi ý",
  "Chi tiết: hình ảnh, phiên bản, giá, tồn kho từng biến thể, thông số kỹ thuật",
  "Giỏ hàng: thêm, cập nhật số lượng, xóa sản phẩm") 15 10 | Out-Null

$s = NewSlide "4.2.1. GIAO DIỆN PHÍA KHÁCH HÀNG (2/2)"
Grid $s @(
  @("hinh-4-5", "Hình 4.5. Màn hình đặt hàng"),
  @("hinh-4-6", "Hình 4.6. Lịch sử và chi tiết đơn hàng"),
  @("hinh-4-7", "Hình 4.7. Tạo yêu cầu bảo hành, đổi hàng lỗi")) 3 $X0 86 $W 200
Bul $s $X0 310 $W 180 @(
  "Đặt hàng: nhập thông tin giao hàng, phí vận chuyển tự tính, thanh toán khi nhận hàng (COD)",
  "Lịch sử đơn hàng: theo dõi trạng thái từng đơn, hủy đơn khi đơn chưa được xác nhận",
  "Bảo hành, đổi hàng lỗi: chọn sản phẩm đã mua còn thời hạn, chọn loại lỗi, mô tả và tải video minh chứng",
  "Nhận thông báo tức thời khi đơn hàng hoặc yêu cầu bảo hành thay đổi trạng thái") 16 8 | Out-Null

# 4.2.2 nhân viên
$s = NewSlide "4.2.2. GIAO DIỆN PHÍA NHÂN VIÊN"
Grid $s @(
  @("hinh-4-8", "Hình 4.8. Danh sách đơn hàng (nhân viên)"),
  @("hinh-4-9", "Hình 4.9. Xử lý đơn hàng (nhân viên)"),
  @("hinh-4-10", "Hình 4.10. Xử lý yêu cầu bảo hành (nhân viên)")) 3 $X0 86 $W 200
Bul $s $X0 310 $W 180 @(
  "Danh sách đơn hàng: tìm kiếm, lọc theo trạng thái",
  "Xử lý đơn: chuyển trạng thái Đã xác nhận → Đang xử lý → Đang giao → Đã giao thành công; hủy kèm lý do, tự hoàn kho",
  "Xử lý bảo hành: xem video, ảnh minh chứng; yêu cầu bổ sung, duyệt, từ chối, nhận hàng, gửi hãng, gửi thay thế, hoàn tất",
  "Ghi chú nội bộ, gửi lời nhắn cho khách hàng; nhận thông báo khi có đơn hoặc yêu cầu mới") 16 8 | Out-Null

# 4.2.3 quản trị
$s = NewSlide "4.2.3. GIAO DIỆN PHÍA QUẢN TRỊ (1/2)"
Grid $s @(
  @("hinh-4-11", "Hình 4.11. Bảng điều khiển quản trị"),
  @("hinh-4-12", "Hình 4.12. Quản lý sản phẩm"),
  @("hinh-4-13", "Hình 4.13. Phiên bản và tồn kho sản phẩm")) 3 $X0 86 $W 200
Bul $s $X0 310 $W 180 @(
  "Bảng điều khiển: tổng quan đơn hàng, doanh thu, biểu đồ",
  "Quản lý sản phẩm: thêm, sửa, ẩn/hiện, xóa; hình ảnh, chọn ảnh chính; gán thông số kỹ thuật",
  "Phiên bản và tồn kho: thêm, sửa, xóa phiên bản (SKU); nhập kho, xem lịch sử nhập xuất kho") 16 8 | Out-Null

$s = NewSlide "4.2.3. GIAO DIỆN PHÍA QUẢN TRỊ (2/2)"
Grid $s @(
  @("hinh-4-14", "Hình 4.14. Quản lý khách hàng"),
  @("hinh-4-15", "Hình 4.15. Quản lý nhân viên"),
  @("hinh-4-16", "Hình 4.16. Cấu hình chính sách bảo hành"),
  @("hinh-4-17", "Hình 4.17. Báo cáo doanh thu")) 2 $X0 84 560 408
Bul $s 626 90 290 400 @(
  "Khách hàng: xem thông tin, lịch sử mua; khóa/mở khóa, cấp mật khẩu tạm, xóa",
  "Nhân viên: tạo tài khoản, sửa, khóa/mở khóa, đặt lại mật khẩu",
  "Chính sách bảo hành: thời hạn đổi lỗi theo thương hiệu, bảo hành theo thương hiệu – danh mục, loại lỗi",
  "Báo cáo doanh thu theo khoảng thời gian, xuất tệp Excel") 15 10 | Out-Null

# =====================================================================
# KẾT LUẬN
# =====================================================================
Divider "PHẦN CUỐI" "KẾT LUẬN" | Out-Null

$s = NewSlide "1. KẾT QUẢ ĐẠT ĐƯỢC"
$nums = @(@("45", "khách hàng khảo sát"), @("7", "quy trình nghiệp vụ"), @("28", "yêu cầu chức năng"), @("69", "chức năng, 15 nhóm"), @("7", "quy trình chức năng"), @("22", "thực thể dữ liệu"))
$nw = $W / $nums.Count
for ($i = 0; $i -lt $nums.Count; $i++) {
  T $s ($X0 + $i * $nw) 82 $nw 34 $nums[$i][0] 28 $BLUE $true 2 | Out-Null
  T $s ($X0 + $i * $nw) 116 $nw 18 $nums[$i][1] 13 $GRAY $false 2 | Out-Null
}
$ln = $s.Shapes.AddLine($X0, 142, $X1, 142); $ln.Line.ForeColor.RGB = (C "D9D9D9"); $ln.Line.Weight = 0.75
Para $s $X0 152 $W 340 @(
  "Khảo sát và phân tích: khảo sát cửa hàng và 45 khách hàng; 7 quy trình nghiệp vụ (P01 – P07); 28 yêu cầu chức năng; 69 chức năng, 15 nhóm, BFD; 7 quy trình chức năng (UC01 – UC07); DFD các mức; mô hình dữ liệu 22 thực thể.",
  "Xây dựng: website trên ASP.NET Core MVC và SQL Server, kiến trúc nhiều tầng (Controller – Service – Repository), phân quyền 4 nhóm người dùng.",
  "Phía khách hàng: đăng ký email có xác nhận, lấy lại mật khẩu; tìm kiếm, lọc theo thông số kỹ thuật; giỏ hàng, đặt hàng COD, theo dõi, hủy đơn; bảo hành kèm video; thông báo tức thời.",
  "Phía nhân viên: xử lý đơn theo vòng đời trạng thái, hủy đơn kèm hoàn kho, xử lý yêu cầu bảo hành, nhận thông báo.",
  "Phía quản trị: sản phẩm, phiên bản, hình ảnh, thông số, tồn kho; danh mục, thương hiệu, khách hàng, nhân viên, chính sách bảo hành; báo cáo doanh thu, xuất Excel.") 16 10 | Out-Null

$s = NewSlide "2. HẠN CHẾ VÀ 3. HƯỚNG PHÁT TRIỂN"
Box $s $X0 100 428 220 $TINT $null | Out-Null
T $s ($X0 + 20) 116 388 28 "Hạn chế" 22 $BLUE $true | Out-Null
T $s ($X0 + 20) 156 388 150 "Hệ thống mới hỗ trợ hình thức thanh toán khi nhận hàng (COD), chưa tích hợp cổng thanh toán trực tuyến." 18 | Out-Null
Box $s 488 100 428 220 $TINT $null | Out-Null
T $s 508 116 388 28 "Hướng phát triển" 22 $BLUE $true | Out-Null
T $s 508 156 388 150 "Tích hợp các cổng thanh toán trực tuyến như VNPAY, MoMo." 18 | Out-Null

# ---------- Cảm ơn ----------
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
$nSlides = $pres.Slides.Count
$pres.Close()
Remove-Item $tmp -Force
"Đã tạo: $Out ($nSlides slide)"
