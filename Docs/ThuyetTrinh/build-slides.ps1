# Dựng file PowerPoint thuyết trình khóa luận PôpPôp + kịch bản Word.
# Chạy: powershell -ExecutionPolicy Bypass -File build-slides.ps1 -Media <thư mục ảnh trích từ khóa luận>
param(
  [string]$Media = "$PSScriptRoot\media",
  [string]$OutDir = $PSScriptRoot,
  [string]$PngDir = ""
)
$ErrorActionPreference = "Stop"

$HEAD = "Segoe UI Semibold"; $BODY = "Segoe UI"
$NAVY = "1B2433"; $ORANGE = "FF7300"; $INK = "1F2937"; $MUTED = "6B7280"
$CARD = "F3F4F6"; $WHITE = "FFFFFF"; $PEACH = "FFF1E6"; $NAVY2 = "2A3547"
$LOGO = "$PSScriptRoot\..\..\wwwroot\img\logo.png"

function C([string]$h) { [Convert]::ToInt32($h.Substring(0,2),16) + 256*[Convert]::ToInt32($h.Substring(2,2),16) + 65536*[Convert]::ToInt32($h.Substring(4,2),16) }

function T($s, $x, $y, $w, $h, [string]$text, $size, $col, [bool]$bold = $false, $align = 1, $font = $BODY, $anchor = 1) {
  $sh = $s.Shapes.AddTextbox(1, $x, $y, $w, $h)
  $tf = $sh.TextFrame; $tf.WordWrap = -1; $tf.AutoSize = 0
  $tf.MarginLeft = 0; $tf.MarginRight = 0; $tf.MarginTop = 0; $tf.MarginBottom = 0; $tf.VerticalAnchor = $anchor
  $sh.Height = $h
  $r = $tf.TextRange; $r.Text = $text
  $r.Font.Name = $font; $r.Font.Size = $size; $r.Font.Color.RGB = (C $col); $r.Font.Bold = $(if ($bold) { -1 } else { 0 })
  $r.ParagraphFormat.Alignment = $align
  return $sh
}

function B($s, $x, $y, $w, $h, [string[]]$items, $size = 16, $col = $INK, $gap = 8) {
  $sh = T $s $x $y $w $h ($items -join "`r") $size $col
  $tr = $sh.TextFrame.TextRange
  for ($i = 1; $i -le $tr.Paragraphs().Count; $i++) {
    $p = $tr.Paragraphs($i)
    $p.ParagraphFormat.Bullet.Visible = -1
    $p.ParagraphFormat.Bullet.Character = 9679
    $p.ParagraphFormat.Bullet.Font.Color.RGB = (C $ORANGE)
    $p.ParagraphFormat.Bullet.RelativeSize = 0.7
    $p.ParagraphFormat.SpaceAfter = $gap
  }
  $sh.TextFrame.Ruler.Levels(1).FirstMargin = 0
  $sh.TextFrame.Ruler.Levels(1).LeftMargin = 18
  return $sh
}

function Box($s, $x, $y, $w, $h, $col, [bool]$round = $true, $adj = 0.08) {
  $sh = $s.Shapes.AddShape($(if ($round) { 5 } else { 1 }), $x, $y, $w, $h)
  $sh.Fill.Solid(); $sh.Fill.ForeColor.RGB = (C $col); $sh.Line.Visible = 0; $sh.Shadow.Visible = 0
  if ($round) { $sh.Adjustments.Item(1) = $adj }
  return $sh
}

function Dot($s, $x, $y, $d, [string]$label, $fill = $ORANGE, $tcol = $WHITE, $size = 16) {
  $sh = $s.Shapes.AddShape(9, $x, $y, $d, $d)
  $sh.Fill.Solid(); $sh.Fill.ForeColor.RGB = (C $fill); $sh.Line.Visible = 0; $sh.Shadow.Visible = 0
  $tf = $sh.TextFrame; $tf.MarginLeft = 0; $tf.MarginRight = 0; $tf.MarginTop = 0; $tf.MarginBottom = 0; $tf.WordWrap = 0
  $r = $tf.TextRange; $r.Text = $label; $r.Font.Name = $HEAD; $r.Font.Size = $size; $r.Font.Color.RGB = (C $tcol); $r.Font.Bold = -1
  $r.ParagraphFormat.Alignment = 2
  return $sh
}

function Arrow($s, $x, $y, $w = 22, $h = 18, $col = $ORANGE) {
  $sh = $s.Shapes.AddShape(33, $x, $y, $w, $h)
  $sh.Fill.Solid(); $sh.Fill.ForeColor.RGB = (C $col); $sh.Line.Visible = 0; $sh.Shadow.Visible = 0
}

function P($s, [string]$path, $x, $y, $w, $h, $cropBottom = 0.0, [bool]$border = $true) {
  $pic = $s.Shapes.AddPicture($path, 0, -1, 0, 0, -1, -1)
  $pic.LockAspectRatio = -1
  if ($cropBottom -gt 0) { $pic.PictureFormat.CropBottom = $pic.Height * $cropBottom }
  $sc = [Math]::Min($w / $pic.Width, $h / $pic.Height)
  $pic.Width = $pic.Width * $sc
  $pic.Left = $x + ($w - $pic.Width) / 2; $pic.Top = $y + ($h - $pic.Height) / 2
  if ($border) { $pic.Line.Visible = -1; $pic.Line.ForeColor.RGB = (C "D1D5DB"); $pic.Line.Weight = 0.75 }
  return $pic
}

$script:n = 0
$TOTAL = 21
function NewSlide([bool]$dark = $false) {
  $script:n++
  $sl = $pres.Slides.Add($script:n, 12)
  $sl.FollowMasterBackground = 0
  $sl.Background.Fill.Solid()
  $sl.Background.Fill.ForeColor.RGB = (C $(if ($dark) { $NAVY } else { $WHITE }))
  if (-not $dark) {
    [void](T $sl 48 508 500 16 "PôpPôp · Khóa luận tốt nghiệp 2026" 10 $MUTED)
    [void](T $sl 812 508 100 16 ("{0} / {1}" -f $script:n, $TOTAL) 10 $MUTED $false 3)
  }
  return $sl
}
function Title($s, [string]$kicker, [string]$title) {
  $k = T $s 48 30 864 16 $kicker.ToUpper() 11 $ORANGE $true
  $k.TextFrame2.TextRange.Font.Spacing = 1.5
  [void](T $s 48 50 864 44 $title 30 $INK $true 1 $HEAD)
}
function Notes($s, [string]$text) { $s.NotesPage.Shapes.Placeholders(2).TextFrame.TextRange.Text = $text; $script:script += ,@($script:n, $script:curTitle, $script:curTime, $text) }
$script:script = @()

$app = New-Object -ComObject PowerPoint.Application
$pres = $app.Presentations.Add(0)
$pres.PageSetup.SlideWidth = 960; $pres.PageSetup.SlideHeight = 540

# ---------------- 1. Trang bìa ----------------
$s = NewSlide $true; $script:curTitle = "Trang bìa"; $script:curTime = "0:30"
[void](P $s $LOGO 48 40 190 44 0 $false)
$k = T $s 48 118 600 18 "KHÓA LUẬN TỐT NGHIỆP · NGÀNH CÔNG NGHỆ THÔNG TIN" 12 $ORANGE $true; $k.TextFrame2.TextRange.Font.Spacing = 1.5
[void](T $s 48 146 620 150 "Xây dựng hệ thống website quản lý và bán hàng trực tuyến cửa hàng cầu lông PôpPôp" 34 $WHITE $true 1 $HEAD)
[void](T $s 48 318 300 18 "Giảng viên hướng dẫn" 12 "9CA3AF")
[void](T $s 48 338 300 22 "TS. Thái Thanh Tùng" 17 $WHITE $true)
[void](T $s 360 318 300 18 "Sinh viên thực hiện" 12 "9CA3AF")
[void](T $s 360 338 320 100 ("Nguyễn Việt Thắng – 2110A01`rNguyễn Tiến Thành – 2110A02`rPhạm Trung Thắng – 2110A05`rVũ Anh Tuấn – 2110A05") 15 $WHITE)
[void](T $s 48 478 600 18 "Trường Đại học Mở Hà Nội · Khoa Công nghệ Thông tin · Hà Nội, 2026" 12 "9CA3AF")
$c = $s.Shapes.AddShape(9, 700, 150, 240, 240); $c.Fill.Solid(); $c.Fill.ForeColor.RGB = (C $NAVY2); $c.Line.Visible = 0
$c2 = $s.Shapes.AddShape(9, 735, 185, 170, 170); $c2.Fill.Solid(); $c2.Fill.ForeColor.RGB = (C $ORANGE); $c2.Line.Visible = 0
$tf = $c2.TextFrame; $tf.WordWrap = -1; $r = $tf.TextRange; $r.Text = "Bán hàng`r+`rQuản lý"; $r.Font.Name = $HEAD; $r.Font.Size = 20; $r.Font.Bold = -1; $r.Font.Color.RGB = (C $WHITE); $r.ParagraphFormat.Alignment = 2
Notes $s "Kính thưa Hội đồng, thưa thầy hướng dẫn TS. Thái Thanh Tùng. Nhóm em gồm Nguyễn Việt Thắng, Nguyễn Tiến Thành, Phạm Trung Thắng và Vũ Anh Tuấn. Hôm nay nhóm em xin trình bày khóa luận tốt nghiệp với đề tài: Xây dựng hệ thống website quản lý và bán hàng trực tuyến cửa hàng cầu lông PôpPôp. Đây là một hệ thống vừa phục vụ khách hàng mua sắm trực tuyến, vừa giúp chủ cửa hàng và nhân viên quản lý sản phẩm, đơn hàng, tồn kho và bảo hành trên cùng một nền tảng."

# ---------------- 2. Nội dung ----------------
$s = NewSlide; $script:curTitle = "Nội dung trình bày"; $script:curTime = "0:30"
Title $s "Nội dung" "Nội dung trình bày"
$agenda = @(
  @("01","Tổng quan đề tài","Bối cảnh, mục tiêu, đề tài liên quan"),
  @("02","Khảo sát hệ thống","Phương pháp, kết quả, quy trình hiện tại"),
  @("03","Phân tích hệ thống","Yêu cầu, phân rã chức năng, DFD"),
  @("04","Thiết kế hệ thống","Kiến trúc, cơ sở dữ liệu, kiểm soát"),
  @("05","Triển khai và kiểm thử","Giao diện UI/UX, kiểm thử hộp đen"),
  @("06","Kết luận","Kết quả, hạn chế, hướng phát triển"))
for ($i = 0; $i -lt 6; $i++) {
  $col = $i % 3; $row = [Math]::Floor($i / 3)
  $x = 48 + $col * 296; $y = 128 + $row * 176
  [void](Box $s $x $y 272 152 $CARD)
  [void](Dot $s ($x + 20) ($y + 20) 44 $agenda[$i][0] $ORANGE $WHITE 16)
  [void](T $s ($x + 20) ($y + 78) 236 24 $agenda[$i][1] 18 $INK $true)
  [void](T $s ($x + 20) ($y + 106) 236 40 $agenda[$i][2] 13 $MUTED)
}
Notes $s "Bài trình bày gồm sáu phần, đi đúng theo cấu trúc của quyển khóa luận: tổng quan đề tài, khảo sát hệ thống, phân tích hệ thống, thiết kế hệ thống, triển khai và kiểm thử, và cuối cùng là kết luận cùng hướng phát triển."

# ---------------- 3. Bối cảnh ----------------
$s = NewSlide; $script:curTitle = "Bối cảnh và lý do chọn đề tài"; $script:curTime = "1:00"
Title $s "01 · Tổng quan đề tài" "Bối cảnh và lý do chọn đề tài"
[void](T $s 48 120 470 22 "Hiện trạng tại cửa hàng PôpPôp" 18 $INK $true)
[void](B $s 48 154 470 300 @(
  "Chưa có phần mềm quản lý chuyên dụng – hàng hóa, kho, bán hàng ghi bằng sổ sách và tệp Excel",
  "Sản phẩm cầu lông đa dạng thương hiệu, biến thể (3U/4U, độ cứng, màu, size) – khó tra cứu tồn kho",
  "Báo cáo doanh thu do nhân viên tổng hợp thủ công từ nhiều nguồn",
  "Bảo hành, đổi trả dựa trên hóa đơn giấy, khó tra cứu lịch sử mua hàng") 16 $INK 12)
[void](Box $s 560 120 352 340 $PEACH)
[void](T $s 584 140 304 20 "Khảo sát 45 khách hàng (Google Forms)" 13 $MUTED)
[void](T $s 584 170 304 64 "55,6%" 54 $ORANGE $true 1 $HEAD)
[void](T $s 584 238 304 40 "khách hàng đã mua dụng cụ cầu lông trên mạng" 15 $INK)
[void](T $s 584 300 304 64 "73,3%" 54 $NAVY $true 1 $HEAD)
[void](T $s 584 368 304 60 "vẫn mua trực tiếp tại cửa hàng → cần kết hợp bán online và quản lý tại quầy" 15 $INK)
Notes $s "Về bối cảnh: qua khảo sát, cửa hàng cầu lông PôpPôp hiện chưa dùng phần mềm quản lý chuyên dụng. Việc quản lý hàng hóa, kho, bán hàng đều làm thủ công bằng sổ sách và Excel. Đặc thù ngành cầu lông là sản phẩm có rất nhiều biến thể – ví dụ một mẫu vợt có thể có 3U, 4U, nhiều độ cứng, nhiều màu – nên tra cứu tồn kho rất mất thời gian. Báo cáo doanh thu cũng do nhân viên tổng hợp tay, còn bảo hành phải dựa vào hóa đơn giấy. Mặt khác, khảo sát 45 khách hàng cho thấy 55,6% đã mua dụng cụ cầu lông trên mạng, trong khi 73,3% vẫn mua tại cửa hàng. Vì vậy cửa hàng cần một hệ thống vừa bán hàng trực tuyến, vừa quản lý tập trung. Đó là lý do nhóm chọn đề tài này."

# ---------------- 4. Mục tiêu ----------------
$s = NewSlide; $script:curTitle = "Mục tiêu đề tài"; $script:curTime = "1:00"
Title $s "01 · Tổng quan đề tài" "Mục tiêu của đề tài"
$goals = @(
  @("MT1","Nhanh chóng và hiệu quả","Tự động hóa nghiệp vụ nhập hàng, tồn kho, bán hàng, xử lý đơn – rút ngắn thời gian thao tác"),
  @("MT2","Quản lý dễ dàng","Quản lý, tra cứu sản phẩm, biến thể, tồn kho, khách hàng, đơn hàng trên một hệ thống, có phân quyền"),
  @("MT3","Tập trung dữ liệu","Cơ sở dữ liệu tập trung cho sản phẩm, thông số kỹ thuật, đơn hàng, giao dịch kho và kinh doanh"))
for ($i = 0; $i -lt 3; $i++) {
  $x = 48 + $i * 296
  [void](Box $s $x 124 272 230 $CARD)
  [void](Dot $s ($x + 20) 144 52 $goals[$i][0] $ORANGE $WHITE 14)
  [void](T $s ($x + 20) 212 236 26 $goals[$i][1] 18 $INK $true)
  [void](T $s ($x + 20) 244 236 100 $goals[$i][2] 14 $MUTED)
}
[void](Box $s 48 378 864 104 $NAVY)
[void](T $s 72 394 816 22 "Mục đích" 13 $ORANGE $true)
[void](T $s 72 418 816 56 "Website quản lý và bán hàng trực tuyến cho PôpPôp: quản lý sản phẩm và tồn kho theo thuộc tính, thông số kỹ thuật; hỗ trợ khách tìm kiếm, mua hàng; cung cấp thống kê, báo cáo cho chủ cửa hàng." 15 $WHITE)
Notes $s "Mục đích của đề tài là xây dựng website quản lý và bán hàng trực tuyến cho PôpPôp: quản lý sản phẩm và tồn kho theo thuộc tính, thông số kỹ thuật; giúp khách hàng tìm kiếm và mua hàng; đồng thời cung cấp báo cáo thống kê cho chủ cửa hàng. Cụ thể hóa thành ba mục tiêu. MT1 – Nhanh chóng và hiệu quả: tự động hóa các nghiệp vụ nhập hàng, tồn kho, bán hàng và xử lý đơn. MT2 – Quản lý dễ dàng: mọi thông tin sản phẩm, biến thể, tồn kho, khách hàng, đơn hàng nằm trên một hệ thống thống nhất, có phân quyền. MT3 – Tập trung dữ liệu: một cơ sở dữ liệu tập trung, có cấu trúc, đảm bảo tính nhất quán."

# ---------------- 5. Đề tài liên quan ----------------
$s = NewSlide; $script:curTitle = "Đề tài liên quan và điểm khác biệt"; $script:curTime = "1:00"
Title $s "01 · Tổng quan đề tài" "Đề tài liên quan và điểm khác biệt"
[void](Box $s 48 124 260 340 $CARD)
[void](T $s 68 142 220 22 "Website cửa hàng váy Razido" 16 $INK $true)
[void](T $s 68 168 220 18 "Hạn chế" 12 $ORANGE $true)
[void](B $s 68 192 224 260 @("Thông tin sản phẩm cơ bản, chưa có thông số kỹ thuật chuyên sâu","Tồn kho chưa theo dõi theo từng biến thể") 14 $INK 10)
[void](Box $s 324 124 260 340 $CARD)
[void](T $s 344 142 220 22 "TMĐT mẹ và bé Kids Plaza" 16 $INK $true)
[void](T $s 344 168 220 18 "Hạn chế" 12 $ORANGE $true)
[void](B $s 344 192 224 260 @("Thuộc tính sản phẩm đơn giản","Phân quyền chỉ Admin và User","Đánh giá, voucher mới ở mức định hướng") 14 $INK 10)
Arrow $s 596 280 26 26
[void](Box $s 636 124 276 340 $NAVY)
[void](T $s 658 142 236 22 "PôpPôp khắc phục" 16 $ORANGE $true)
[void](B $s 658 176 236 280 @("Quản lý sản phẩm theo thông số kỹ thuật đặc thù: trọng lượng, độ cứng, điểm cân bằng, kích cỡ","Tồn kho chi tiết theo từng biến thể sản phẩm","Phân quyền 4 tác nhân: khách vãng lai, khách hàng, nhân viên, quản trị viên","Bảo hành, đổi hàng lỗi trực tuyến kèm video bằng chứng") 14 $WHITE 10)
Notes $s "Nhóm đã tham khảo hai đề tài: website bán váy Razido và website thương mại điện tử mẹ và bé Kids Plaza. Cả hai đều có luồng mua hàng hoàn chỉnh, nhưng còn hạn chế: thông tin sản phẩm cơ bản, chưa quản lý thông số kỹ thuật; tồn kho chưa theo từng biến thể; phân quyền còn đơn giản. Đề tài của nhóm khắc phục bằng cách: quản lý sản phẩm theo thông số đặc thù của cầu lông như trọng lượng, độ cứng, điểm cân bằng; quản lý tồn kho chi tiết đến từng biến thể; phân quyền bốn tác nhân; và đưa nghiệp vụ bảo hành, đổi hàng lỗi lên môi trường trực tuyến."

# ---------------- 6. Khảo sát ----------------
$s = NewSlide; $script:curTitle = "Phương pháp và đối tượng khảo sát"; $script:curTime = "0:45"
Title $s "02 · Khảo sát hệ thống" "Phương pháp và đối tượng khảo sát"
$m = @(
  @("1","Quan sát trực tiếp","Quan sát nhập hàng, kiểm tra tồn kho, bán hàng tại cửa hàng"),
  @("2","Bảng hỏi Google Forms","45 khách hàng trả lời về nhu cầu, hành vi mua và khó khăn"),
  @("3","Hệ thống tương tự","So sánh thegioicaulong.vn và fbshop.vn theo 9 tiêu chí"))
for ($i = 0; $i -lt 3; $i++) {
  $y = 124 + $i * 112
  [void](Dot $s 48 $y 48 $m[$i][0])
  [void](T $s 112 ($y + 2) 420 24 $m[$i][1] 18 $INK $true)
  [void](T $s 112 ($y + 30) 420 44 $m[$i][2] 15 $MUTED)
}
[void](Box $s 572 124 340 340 $CARD)
[void](T $s 596 142 300 22 "Đối tượng tham gia hệ thống" 16 $INK $true)
$act = @(@("Chủ cửa hàng","Giám sát kinh doanh, doanh thu, nhân sự"),@("Nhân viên","Nhập kho, bán hàng, xử lý đơn, bảo hành"),@("Khách hàng","Tìm hiểu, mua sản phẩm, theo dõi đơn"),@("Nhà cung cấp","Cung cấp hàng theo đơn đặt hàng"))
for ($i = 0; $i -lt 4; $i++) {
  $y = 184 + $i * 68
  [void](T $s 596 $y 300 22 $act[$i][0] 15 $ORANGE $true)
  [void](T $s 596 ($y + 22) 300 40 $act[$i][1] 14 $INK)
}
Notes $s "Để khảo sát, nhóm dùng ba phương pháp. Thứ nhất, quan sát trực tiếp tại cửa hàng các hoạt động nhập hàng, kiểm tra tồn kho và bán hàng. Thứ hai, khảo sát bằng bảng hỏi Google Forms với 45 khách hàng. Thứ ba, nghiên cứu hai website tương tự là thegioicaulong.vn và fbshop.vn. Các đối tượng tham gia hoạt động của cửa hàng gồm chủ cửa hàng, nhân viên, khách hàng và nhà cung cấp."

# ---------------- 7. Kết quả khảo sát ----------------
$s = NewSlide; $script:curTitle = "Kết quả khảo sát khách hàng"; $script:curTime = "1:00"
Title $s "02 · Khảo sát hệ thống" "Khách hàng cần thông tin rõ và biết còn hàng"
function Bars($s, $x, $y, [string]$head, $items, $max) {
  [void](T $s $x $y 420 22 $head 15 $INK $true)
  for ($i = 0; $i -lt $items.Count; $i++) {
    $yy = $y + 40 + $i * 50
    [void](T $s $x $yy 400 18 $items[$i][0] 13 $INK)
    $len = 300 * $items[$i][1] / $max
    $col = $(if ($i -eq 0) { $ORANGE } else { "FDBA8C" })
    [void](Box $s $x ($yy + 22) $len 16 $col $false)
    [void](T $s ($x + $len + 8) ($yy + 20) 80 20 ("{0:N1}%" -f $items[$i][1]).Replace(".", ",") 13 $INK $true)
  }
}
Bars $s 48 120 "Khó khăn khi mua trực tuyến (câu 6)" @(@("Thông tin sản phẩm chưa đầy đủ",31.1),@("Khó lựa chọn sản phẩm phù hợp",24.4),@("Không biết sản phẩm còn hàng",24.4),@("Quy trình đặt hàng phức tạp",22.2)) 56
Bars $s 500 120 "Chức năng mong muốn (câu 9)" @(@("So sánh sản phẩm",55.6),@("Phân loại sản phẩm",42.2),@("Nhận thông báo về đơn hàng",42.2),@("Đánh giá sản phẩm",40.0)) 56
[void](Box $s 48 386 864 92 $PEACH)
[void](T $s 72 400 816 20 "Định hướng thiết kế rút ra" 13 $ORANGE $true)
[void](T $s 72 424 816 46 "Trang sản phẩm hiển thị đủ thông số kỹ thuật và tồn kho theo biến thể · bộ lọc theo thông số · đặt hàng ít bước · thông báo trạng thái đơn hàng" 15 $INK)
Notes $s "Đây là hai câu hỏi quan trọng nhất trong khảo sát khách hàng. Khó khăn lớn nhất khi mua online là thông tin sản phẩm chưa đầy đủ, 31,1%; tiếp theo là khó chọn sản phẩm phù hợp và không biết sản phẩm còn hàng, cùng 24,4%; và quy trình đặt hàng phức tạp, 22,2%. Về chức năng mong muốn, khách hàng quan tâm nhất là so sánh sản phẩm, 55,6%, rồi phân loại sản phẩm và nhận thông báo đơn hàng, cùng 42,2%. Từ đó nhóm rút ra định hướng: hiển thị đầy đủ thông số và tồn kho theo biến thể, bộ lọc theo thông số kỹ thuật, quy trình đặt hàng ngắn gọn và thông báo trạng thái đơn hàng."

# ---------------- 8. Quy trình nghiệp vụ ----------------
$s = NewSlide; $script:curTitle = "Quy trình nghiệp vụ hiện tại"; $script:curTime = "1:00"
Title $s "02 · Khảo sát hệ thống" "Bảy quy trình nghiệp vụ hiện tại"
$pq = @(@("P01","Nhập hàng từ nhà cung cấp"),@("P02","Nhận và nhập kho"),@("P03","Bán hàng"),@("P04","Quản lý tồn kho"),@("P05","Tiếp nhận bảo hành"),@("P06","Xử lý đổi trả"),@("P07","Tổng hợp hoạt động kinh doanh"))
for ($i = 0; $i -lt 7; $i++) {
  $x = 48 + $i * 124
  [void](Box $s $x 130 112 140 $CARD)
  [void](Dot $s ($x + 32) 146 48 $pq[$i][0] $ORANGE $WHITE 13)
  [void](T $s ($x + 8) 204 96 60 $pq[$i][1] 14 $INK $true 2)
}
[void](T $s 48 296 864 22 "Vấn đề ghi nhận" 18 $INK $true)
[void](B $s 48 328 420 160 @("Lập, đối chiếu đơn đặt hàng và phiếu nhập thủ công (MB01)","Tồn kho cập nhật cuối ngày từ phiếu nhập, hóa đơn – dễ lệch số liệu") 15 $INK 10)
[void](B $s 492 328 420 160 @("Bảo hành phải có hóa đơn gốc để đối chiếu thời hạn","Báo cáo tổng hợp từ sổ sách, file Excel riêng lẻ") 15 $INK 10)
Notes $s "Qua khảo sát, nhóm mô hình hóa bảy quy trình nghiệp vụ hiện tại, từ P01 đến P07: nhập hàng từ nhà cung cấp, nhận và nhập kho, bán hàng, quản lý tồn kho, tiếp nhận bảo hành, xử lý đổi trả và tổng hợp hoạt động kinh doanh. Điểm chung của các quy trình này là đều làm thủ công trên giấy tờ và Excel: đơn đặt hàng, phiếu nhập phải đối chiếu tay; tồn kho chỉ cập nhật cuối ngày nên dễ lệch; bảo hành phụ thuộc hóa đơn gốc; báo cáo tổng hợp từ nhiều file rời rạc. Đây chính là những điểm hệ thống mới cần giải quyết."

# ---------------- 9. Yêu cầu chức năng ----------------
$s = NewSlide; $script:curTitle = "Yêu cầu chức năng"; $script:curTime = "1:00"
Title $s "03 · Phân tích hệ thống" "Yêu cầu chức năng"
$st = @(@("4","tác nhân"),@("28","yêu cầu chức năng (FR01–FR28)"),@("68","chức năng hệ thống (CN01–CN68)"))
for ($i = 0; $i -lt 3; $i++) {
  $x = 48 + $i * 296
  [void](T $s $x 116 272 60 $st[$i][0] 48 $ORANGE $true 1 $HEAD)
  [void](T $s $x 178 272 22 $st[$i][1] 14 $MUTED)
}
$fg = @(@("Tài khoản","FR01–FR05"),@("Xem và tìm kiếm sản phẩm","FR06–FR10"),@("Giỏ hàng và đặt hàng","FR11–FR14"),@("Bảo hành và đổi hàng","FR15–FR16"),@("Thông báo","FR17"),@("Nghiệp vụ nhân viên","FR18–FR21"),@("Quản trị","FR22–FR28"))
for ($i = 0; $i -lt 7; $i++) {
  $col = $i % 4; $row = [Math]::Floor($i / 4)
  $x = 48 + $col * 220; $y = 222 + $row * 128
  [void](Box $s $x $y 204 112 $CARD)
  [void](T $s ($x + 16) ($y + 16) 172 18 $fg[$i][1] 12 $ORANGE $true)
  [void](T $s ($x + 16) ($y + 40) 172 60 $fg[$i][0] 16 $INK $true)
}
[void](Box $s 708 350 204 112 $NAVY)
[void](T $s 724 366 172 84 "Tác nhân: Khách vãng lai, Khách hàng, Nhân viên, Quản trị viên" 13 $WHITE)
Notes $s "Từ kết quả khảo sát, nhóm xác định bốn tác nhân: khách vãng lai, khách hàng, nhân viên và quản trị viên. Hệ thống có 28 yêu cầu chức năng, từ FR01 đến FR28, chia thành bảy nhóm: tài khoản; xem và tìm kiếm sản phẩm; giỏ hàng và đặt hàng; bảo hành và đổi hàng; thông báo; nghiệp vụ nhân viên; và quản trị. Từ 28 yêu cầu này nhóm phân rã thành 68 chức năng cụ thể, từ CN01 đến CN68, và lập ma trận rà soát để đảm bảo mỗi yêu cầu đều được hiện thực bởi ít nhất một chức năng."

# ---------------- 10. Yêu cầu phi chức năng ----------------
$s = NewSlide; $script:curTitle = "Yêu cầu phi chức năng"; $script:curTime = "0:45"
Title $s "03 · Phân tích hệ thống" "Yêu cầu phi chức năng"
$nf = @(
  @("Tin cậy","R14–R15","Tính chính xác tuyệt đối số lượng tồn kho theo biến thể, doanh thu"),
  @("Hiệu năng","R16–R18","Phản hồi tra cứu tồn kho, tìm kiếm tối đa 3–5 giây"),
  @("Hữu dụng","R19–R21","Chọn biến thể nhanh; xuất báo cáo .xlsx; lọc, sắp xếp mới → cũ"),
  @("Bảo mật","R22–R23","Bảo vệ dữ liệu khách hàng, doanh thu; phân quyền chặt chẽ"),
  @("Bảo trì","R24–R26","Mã nguồn theo mô hình rõ ràng, thành phần tách biệt, có tài liệu"),
  @("Tương thích","R27–R28","Chrome, Edge, Firefox; hiển thị tốt trên nhiều thiết bị"))
for ($i = 0; $i -lt 6; $i++) {
  $col = $i % 3; $row = [Math]::Floor($i / 3)
  $x = 48 + $col * 296; $y = 120 + $row * 166
  [void](Box $s $x $y 272 148 $CARD)
  [void](T $s ($x + 20) ($y + 18) 160 24 $nf[$i][0] 18 $INK $true)
  [void](T $s ($x + 172) ($y + 22) 80 18 $nf[$i][1] 12 $ORANGE $true 3)
  [void](T $s ($x + 20) ($y + 54) 232 80 $nf[$i][2] 14 $MUTED)
}
[void](T $s 48 458 864 20 "Đánh giá yêu cầu theo tiêu chuẩn IEEE 830-1998 và IEEE 29148-2018" 13 $MUTED)
Notes $s "Bên cạnh yêu cầu chức năng, nhóm xác định sáu nhóm yêu cầu phi chức năng: tin cậy – tính toán tồn kho và doanh thu phải chính xác tuyệt đối; hiệu năng – thời gian phản hồi tối đa 3 đến 5 giây; hữu dụng – thao tác chọn biến thể nhanh, xuất báo cáo Excel; bảo mật – bảo vệ dữ liệu khách hàng và phân quyền chặt chẽ; bảo trì – mã nguồn tổ chức rõ ràng; và tương thích với các trình duyệt phổ biến. Các yêu cầu được đánh giá theo tiêu chuẩn IEEE 830 và IEEE 29148."

# ---------------- 11. BFD + DFD ----------------
$s = NewSlide; $script:curTitle = "Sơ đồ phân rã chức năng và DFD"; $script:curTime = "1:00"
Title $s "03 · Phân tích hệ thống" "Sơ đồ phân rã chức năng và luồng dữ liệu"
[void](P $s "$Media\image18.png" 48 116 560 370)
[void](Box $s 636 116 276 370 $CARD)
[void](T $s 656 134 236 22 "Sơ đồ luồng dữ liệu" 16 $INK $true)
[void](B $s 656 168 236 310 @("DFD mức ngữ cảnh: hệ thống và các tác nhân ngoài","DFD mức đỉnh: các tiến trình chính và kho dữ liệu","DFD dưới đỉnh cho 5 tiến trình: người dùng, danh mục hàng, bán hàng và dịch vụ, kho, báo cáo") 14 $INK 10)
Notes $s "Từ danh sách chức năng, nhóm xây dựng sơ đồ phân rã chức năng. Hệ thống gồm bốn nhóm lớn: quản lý người dùng, quản lý bán hàng và dịch vụ – gồm đặt hàng trực tuyến, tra cứu sản phẩm, hậu mãi và bảo hành –, quản lý kho, và quản lý danh mục hàng. Tiếp đó nhóm xây dựng sơ đồ luồng dữ liệu ở ba mức: mức ngữ cảnh, mức đỉnh, và mức dưới đỉnh cho năm tiến trình là quản lý người dùng, danh mục hàng, bán hàng và dịch vụ, kho và báo cáo. Chi tiết các sơ đồ có trong chương 3 của quyển báo cáo."

# ---------------- 12. Kiến trúc ----------------
$s = NewSlide; $script:curTitle = "Kiến trúc hệ thống"; $script:curTime = "1:15"
Title $s "04 · Thiết kế hệ thống" "Kiến trúc MVC kết hợp Service – Repository"
[void](P $s "$Media\image26.png" 48 112 290 380)
$ly = @(@("Controller","Tiếp nhận yêu cầu, gọi Service, trả kết quả về View"),@("Service","Xử lý logic nghiệp vụ, kiểm tra điều kiện"),@("Repository","Truy xuất, thao tác dữ liệu – trung gian với CSDL"),@("Database","SQL Server, truy xuất qua Entity Framework Core"))
for ($i = 0; $i -lt 4; $i++) {
  $y = 116 + $i * 66
  [void](Box $s 372 $y 300 56 $CARD)
  [void](T $s 388 ($y + 8) 268 20 $ly[$i][0] 15 $ORANGE $true)
  [void](T $s 388 ($y + 28) 268 24 $ly[$i][1] 12 $INK)
}
[void](Box $s 696 116 216 370 $NAVY)
[void](T $s 714 134 180 22 "Công nghệ" 16 $ORANGE $true)
[void](B $s 714 164 184 150 @("ASP.NET Core MVC, Razor View","SQL Server","Entity Framework Core") 14 $WHITE 8)
[void](T $s 714 312 180 22 "Công cụ" 16 $ORANGE $true)
[void](B $s 714 342 184 130 @("Git / GitHub","Figma","Draw.io") 14 $WHITE 8)
[void](T $s 372 384 300 100 "Lợi ích: dễ bảo trì, mở rộng; phát triển song song; kiểm soát xác thực, phân quyền tại điểm xử lý yêu cầu." 14 $MUTED)
Notes $s "Về kiến trúc, nhóm chọn mô hình MVC của ASP.NET Core, và tách thêm hai tầng Service và Repository. Controller tiếp nhận yêu cầu từ người dùng và gọi Service; Service chứa logic nghiệp vụ như kiểm tra tồn kho, tính phí vận chuyển, chuyển trạng thái đơn hàng; Repository đảm nhận truy xuất dữ liệu; và cơ sở dữ liệu SQL Server được truy cập qua Entity Framework Core. Có hai nhóm giao diện: giao diện khách hàng và giao diện quản trị cho nhân viên, admin. Cách tổ chức này giúp giảm phụ thuộc giữa các thành phần, dễ bảo trì, mở rộng và kiểm thử. Công cụ hỗ trợ gồm Git/GitHub để quản lý mã nguồn, Figma để thiết kế giao diện và Draw.io để vẽ sơ đồ."

# ---------------- 13. CSDL ----------------
$s = NewSlide; $script:curTitle = "Thiết kế cơ sở dữ liệu"; $script:curTime = "1:00"
Title $s "04 · Thiết kế hệ thống" "Thiết kế cơ sở dữ liệu"
[void](T $s 48 116 200 60 "25" 48 $ORANGE $true 1 $HEAD)
[void](T $s 48 178 300 22 "thực thể chính được xác định" 14 $MUTED)
$steps = @("ERD mở rộng","ERD kinh điển","ERD hạn chế","Mô hình quan hệ")
for ($i = 0; $i -lt 4; $i++) {
  $y = 220 + $i * 52
  [void](Dot $s 48 $y 36 ([string]($i + 1)) $ORANGE $WHITE 14)
  [void](T $s 98 ($y + 7) 260 24 $steps[$i] 16 $INK $true)
}
[void](T $s 48 432 340 50 "Chuẩn hóa, tách thuộc tính đa trị; quan hệ n–n tách bằng thực thể trung gian (vd. UserRoles)" 13 $MUTED)
[void](P $s "$Media\image29.png" 400 112 512 380 0.62)
Notes $s "Về cơ sở dữ liệu, từ quy trình nghiệp vụ nhóm xác định 25 thực thể chính như người dùng, vai trò, sản phẩm, biến thể sản phẩm, tồn kho, lịch sử biến động kho, đơn hàng, chi tiết đơn hàng, phiếu nhập kho, bảo hành, đổi trả. Thiết kế đi qua bốn bước: ERD mở rộng, ERD kinh điển, ERD hạn chế và chuyển sang mô hình quan hệ. Trong quá trình này nhóm chuẩn hóa dữ liệu, tách thuộc tính đa trị, và xử lý các liên kết nhiều–nhiều bằng thực thể trung gian, ví dụ bảng UserRoles giữa người dùng và vai trò. Điểm quan trọng là tồn kho được gắn với từng biến thể sản phẩm chứ không phải với sản phẩm."

# ---------------- 14. Kiểm soát ----------------
$s = NewSlide; $script:curTitle = "Thiết kế kiểm soát"; $script:curTime = "0:45"
Title $s "04 · Thiết kế hệ thống" "Thiết kế kiểm soát: điểm hở và giải pháp"
$ct = @(
  @("Con người","Thao tác sai, dùng tài khoản sai mục đích, lộ tài khoản quản trị","Phân quyền chặt theo vai trò, mật khẩu mạnh, khóa tài khoản"),
  @("Kỹ thuật","Máy chủ sự cố, mất kết nối, dữ liệu truyền tải bị lộ","HTTPS, cập nhật thư viện, kiểm tra dữ liệu đầu vào"),
  @("Dữ liệu","Sai lệch khi nhiều người cùng thao tác, chưa có sao lưu","Transaction đảm bảo toàn vẹn, sao lưu định kỳ"))
for ($i = 0; $i -lt 3; $i++) {
  $x = 48 + $i * 296
  [void](Box $s $x 120 272 300 $CARD)
  [void](Dot $s ($x + 20) 138 36 ([string]($i + 1)) $ORANGE $WHITE 14)
  [void](T $s ($x + 68) 144 184 24 $ct[$i][0] 18 $INK $true)
  [void](T $s ($x + 20) 192 232 18 "Điểm hở" 12 $ORANGE $true)
  [void](T $s ($x + 20) 214 232 70 $ct[$i][1] 14 $INK)
  [void](Box $s ($x + 16) 300 240 104 $WHITE)
  [void](T $s ($x + 32) 314 208 18 "Giải pháp" 12 $ORANGE $true)
  [void](T $s ($x + 32) 336 208 64 $ct[$i][2] 14 $INK)
}
[void](T $s 48 440 864 20 "Phân định quyền hạn dữ liệu theo ma trận CRUD cho từng vai trò" 13 $MUTED)
Notes $s "Phần thiết kế kiểm soát, nhóm nhận diện điểm hở theo ba yếu tố. Về con người: thao tác sai hoặc lộ tài khoản quản trị – giải pháp là phân quyền chặt chẽ theo vai trò, yêu cầu mật khẩu mạnh và cho phép khóa tài khoản. Về kỹ thuật: máy chủ gặp sự cố hoặc dữ liệu bị lộ khi truyền tải – dùng HTTPS, cập nhật thư viện, kiểm tra dữ liệu đầu vào. Về dữ liệu: sai lệch khi nhiều người cùng thao tác – dùng transaction để đảm bảo toàn vẹn và sao lưu định kỳ. Ngoài ra nhóm lập ma trận phân quyền CRUD cho từng vai trò."

# ---------------- 15. UI/UX ----------------
$s = NewSlide; $script:curTitle = "Thiết kế UI/UX"; $script:curTime = "1:00"
Title $s "05 · Triển khai hệ thống" "Thiết kế UI/UX theo Design Thinking"
$dt = @(@("Empathize","Thấu hiểu khách hàng, nhân viên, chủ cửa hàng"),@("Define","Tìm nhanh, thông tin rõ, mua hàng ít bước"),@("Ideate","Điều hướng rõ, luồng mua tuần tự, giao diện quản lý riêng"),@("Prototype","User Flow, Wireframe, giao diện Figma"))
for ($i = 0; $i -lt 4; $i++) {
  $y = 118 + $i * 74
  [void](Dot $s 48 $y 44 ([string]($i + 1)))
  [void](T $s 106 ($y + 2) 380 22 $dt[$i][0] 16 $INK $true)
  [void](T $s 106 ($y + 26) 380 40 $dt[$i][1] 14 $MUTED)
}
[void](Box $s 48 420 44 44 $ORANGE $true 0.2)
[void](T $s 106 420 380 22 "Màu nhận diện #FF7300 trên nền trắng" 15 $INK $true)
[void](T $s 106 444 380 22 "Logo quả cầu lông rực lửa và chữ PôpPôp" 13 $MUTED)
[void](P $s "$Media\image31.png" 520 112 392 380 0.55)
Notes $s "Chương 5 là triển khai hệ thống. Về giao diện, nhóm áp dụng quy trình Design Thinking. Empathize – thấu hiểu ba nhóm người dùng; Define – vấn đề trọng tâm là khách tìm được sản phẩm nhanh, thông tin rõ ràng và mua hàng ít bước; Ideate – thanh điều hướng rõ ràng, luồng mua hàng tuần tự và giao diện quản lý riêng cho nhân viên; Prototype – xây dựng user flow, wireframe và giao diện trên Figma. Nhận diện thương hiệu dùng màu cam FF7300 trên nền trắng, logo là quả cầu lông rực lửa. Bên phải là bản thiết kế trang chủ."

# ---------------- 16. Luồng người dùng ----------------
$s = NewSlide; $script:curTitle = "Luồng người dùng"; $script:curTime = "1:00"
Title $s "05 · Triển khai hệ thống" "Luồng mua hàng và xử lý đơn"
[void](T $s 48 116 864 22 "Khách hàng" 16 $ORANGE $true)
$f1 = @("Tìm kiếm, lọc theo thông số","Xem chi tiết, chọn biến thể","Thêm vào giỏ hàng","Đặt hàng COD, tự tính phí ship","Theo dõi đơn, nhận thông báo")
for ($i = 0; $i -lt 5; $i++) {
  $x = 48 + $i * 176
  [void](Box $s $x 146 150 96 $CARD)
  [void](T $s ($x + 12) 156 126 76 $f1[$i] 14 $INK $true 1 $BODY 3)
  if ($i -lt 4) { Arrow $s ($x + 154) 184 18 18 }
}
[void](T $s 48 268 864 22 "Nhân viên" 16 $ORANGE $true)
$f2 = @("Nhận đơn mới","Kiểm tra biến thể, tồn kho","Xác nhận → xử lý → giao","Hoàn tất hoặc hủy, hoàn kho","Thông báo cho khách")
for ($i = 0; $i -lt 5; $i++) {
  $x = 48 + $i * 176
  [void](Box $s $x 298 150 96 $NAVY)
  [void](T $s ($x + 12) 308 126 76 $f2[$i] 14 $WHITE $true 1 $BODY 3)
  if ($i -lt 4) { Arrow $s ($x + 154) 336 18 18 }
}
[void](T $s 48 420 864 60 "Ngoại lệ được xử lý: số lượng vượt tồn kho, thiếu thông tin bắt buộc, khách hủy đơn khi chưa xác nhận, nhân viên tư vấn biến thể thay thế còn hàng." 14 $MUTED)
Notes $s "Đây là hai luồng chính của hệ thống. Với khách hàng: tìm kiếm hoặc lọc sản phẩm theo thông số kỹ thuật, xem chi tiết và chọn biến thể, thêm vào giỏ hàng, đặt hàng với hình thức thanh toán khi nhận hàng – phí vận chuyển được tính tự động –, sau đó theo dõi đơn và nhận thông báo khi trạng thái thay đổi. Với nhân viên: nhận đơn mới, kiểm tra biến thể và tồn kho, chuyển trạng thái xác nhận, xử lý, giao hàng, rồi hoàn tất; nếu phải hủy thì nhập lý do và hệ thống hoàn hàng về kho. Các ngoại lệ như đặt vượt tồn kho hay thiếu thông tin đều được hệ thống kiểm tra và báo cho người dùng."

# ---------------- 17. Giao diện quản trị ----------------
$s = NewSlide; $script:curTitle = "Giao diện quản trị"; $script:curTime = "1:00"
Title $s "05 · Triển khai hệ thống" "Trang quản trị dành cho chủ cửa hàng"
[void](P $s "$Media\image37.png" 48 112 600 380)
[void](B $s 672 120 240 370 @("Tổng quan: số đơn, đơn chờ xác nhận, doanh thu tháng","Quản lý đơn hàng, bảo hành và chính sách bảo hành","Sản phẩm, biến thể, hình ảnh, thông số; danh mục, thương hiệu","Khách hàng và tài khoản nhân viên","Báo cáo doanh thu, xuất Excel") 14 $INK 12)
Notes $s "Đây là giao diện trang quản trị đã xây dựng. Màn hình tổng quan cho chủ cửa hàng thấy ngay tổng số đơn, đơn chờ xác nhận, đơn đang xử lý và doanh thu tháng, kèm biểu đồ số đơn và doanh thu bảy ngày gần nhất. Menu bên trái gom các nghiệp vụ: quản lý đơn hàng, bảo hành và chính sách bảo hành, sản phẩm và biến thể, danh mục, thương hiệu, khách hàng, tài khoản nhân viên và báo cáo thống kê có xuất Excel. Nhân viên có khu vực riêng, chỉ thấy các chức năng thuộc quyền hạn của mình."

# ---------------- 18. Chức năng nổi bật ----------------
$s = NewSlide; $script:curTitle = "Chức năng nổi bật"; $script:curTime = "1:15"
Title $s "05 · Triển khai hệ thống" "Những chức năng nổi bật"
$hl = @(
  @("Lọc theo thông số kỹ thuật","Trọng lượng, độ cứng, điểm cân bằng, kích cỡ; gợi ý kết quả khi gõ","FR08–FR09"),
  @("Tồn kho theo biến thể","Mỗi biến thể có số lượng riêng, có lịch sử nhập xuất kho","FR23"),
  @("Bảo hành trực tuyến","Gửi yêu cầu kèm video bằng chứng, theo dõi tiến trình xử lý","FR15–FR16"),
  @("Thông báo tức thời","Cập nhật trạng thái đơn hàng, yêu cầu bảo hành ngay khi thay đổi","FR17"),
  @("Chính sách bảo hành","Thời hạn theo thương hiệu và danh mục, danh sách loại lỗi","FR27"),
  @("Báo cáo doanh thu","Thống kê theo khoảng thời gian, xuất tệp Excel","FR28"))
for ($i = 0; $i -lt 6; $i++) {
  $col = $i % 3; $row = [Math]::Floor($i / 3)
  $x = 48 + $col * 296; $y = 118 + $row * 180
  [void](Box $s $x $y 272 162 $CARD)
  [void](Dot $s ($x + 20) ($y + 20) 14 "" $ORANGE)
  [void](T $s ($x + 180) ($y + 18) 72 18 $hl[$i][2] 12 $ORANGE $true 3)
  [void](T $s ($x + 20) ($y + 46) 232 26 $hl[$i][0] 17 $INK $true)
  [void](T $s ($x + 20) ($y + 80) 232 72 $hl[$i][1] 14 $MUTED)
}
Notes $s "Trong các chức năng đã xây dựng, nhóm xin nhấn mạnh sáu điểm nổi bật, cũng là điểm khác biệt so với các đề tài liên quan. Một là lọc sản phẩm theo thông số kỹ thuật và tìm kiếm có gợi ý ngay khi gõ. Hai là tồn kho theo từng biến thể, có lịch sử nhập xuất. Ba là bảo hành và đổi hàng lỗi trực tuyến: khách gửi yêu cầu kèm video bằng chứng, nhân viên duyệt, nhận hàng, gửi hãng và gửi sản phẩm thay thế. Bốn là thông báo tức thời khi đơn hàng hay yêu cầu bảo hành đổi trạng thái. Năm là quản trị viên cấu hình được chính sách bảo hành theo thương hiệu và danh mục. Sáu là báo cáo doanh thu theo khoảng thời gian và xuất ra Excel."

# ---------------- 19. Kiểm thử ----------------
$s = NewSlide; $script:curTitle = "Kiểm thử hệ thống"; $script:curTime = "1:00"
Title $s "05 · Kiểm thử" "Kiểm thử hộp đen với 68 trường hợp"
[void](T $s 48 116 220 60 "68" 54 $ORANGE $true 1 $HEAD)
[void](T $s 48 184 240 22 "test case trong 9 nhóm" 14 $MUTED)
[void](B $s 48 226 250 250 @("Phương pháp hộp đen: so sánh kết quả thực tế với mong đợi","Dữ liệu hợp lệ và không hợp lệ: bỏ trống, số âm, vượt tồn kho","Dữ liệu mẫu mô phỏng hoạt động cửa hàng") 14 $INK 10)
$tg = @(@("Tài khoản, phân quyền",8),@("Sản phẩm, danh mục",8),@("Tìm kiếm, lọc",6),@("Giỏ hàng, đặt hàng",9),@("Kho, nhập xuất kho",12),@("Đơn hàng, đổi trả",8),@("Bảo hành",9),@("Báo cáo, thống kê",4),@("Phi chức năng",4))
for ($i = 0; $i -lt 9; $i++) {
  $y = 124 + $i * 40
  [void](T $s 340 ($y + 4) 200 20 $tg[$i][0] 13 $INK)
  $len = 300 * $tg[$i][1] / 12
  [void](Box $s 548 ($y + 6) $len 18 $(if ($tg[$i][1] -eq 12) { $ORANGE } else { "FDBA8C" }) $false)
  [void](T $s (556 + $len) ($y + 4) 40 20 ([string]$tg[$i][1]) 13 $INK $true)
}
Notes $s "Để đánh giá hệ thống, nhóm dùng phương pháp kiểm thử hộp đen: thao tác trực tiếp trên giao diện, nhập dữ liệu và so sánh kết quả thực tế với kết quả mong đợi. Nhóm dùng cả dữ liệu hợp lệ và không hợp lệ, ví dụ bỏ trống trường bắt buộc, nhập số lượng âm hay đặt vượt tồn kho. Tổng cộng có 68 trường hợp kiểm thử chia thành chín nhóm; nhiều nhất là nhóm kho và nhập xuất kho với 12 trường hợp, vì đây là nghiệp vụ đòi hỏi tính chính xác cao nhất, tiếp theo là giỏ hàng, đặt hàng và bảo hành với 9 trường hợp mỗi nhóm."

# ---------------- 20. Kết luận ----------------
$s = NewSlide; $script:curTitle = "Kết quả, hạn chế và hướng phát triển"; $script:curTime = "1:15"
Title $s "06 · Kết luận" "Kết quả, hạn chế và hướng phát triển"
[void](Box $s 48 116 420 370 $CARD)
[void](T $s 68 134 380 24 "Kết quả đạt được" 18 $INK $true)
[void](B $s 68 170 384 310 @("Khảo sát thực tế và phân tích đầy đủ 28 yêu cầu, 68 chức năng","Thiết kế kiến trúc MVC – Service – Repository và CSDL quan hệ","Website bán hàng: tìm kiếm theo thông số, giỏ hàng, đặt hàng COD","Quản trị sản phẩm, tồn kho theo biến thể, đơn hàng, bảo hành, báo cáo","Kiểm thử 68 trường hợp theo phương pháp hộp đen") 14 $INK 10)
[void](Box $s 492 116 420 176 $PEACH)
[void](T $s 512 134 380 24 "Hạn chế" 18 $INK $true)
[void](B $s 512 168 384 120 @("Chưa kiểm thử tải với nhiều người dùng đồng thời","Chưa có cơ chế sao lưu, khôi phục dữ liệu hoàn chỉnh") 14 $INK 8)
[void](Box $s 492 310 420 176 $NAVY)
[void](T $s 512 328 380 24 "Hướng phát triển" 18 $ORANGE $true)
[void](B $s 512 362 384 120 @("So sánh và đánh giá sản phẩm (khách mong muốn nhiều nhất)","Thanh toán trực tuyến; tối ưu hiệu năng, tăng cường bảo mật") 14 $WHITE 8)
Notes $s "Tổng kết lại, nhóm đã khảo sát thực tế cửa hàng, phân tích 28 yêu cầu và 68 chức năng; thiết kế kiến trúc MVC kết hợp Service – Repository cùng cơ sở dữ liệu quan hệ; xây dựng website bán hàng với tìm kiếm theo thông số kỹ thuật, giỏ hàng, đặt hàng; phần quản trị với sản phẩm, tồn kho theo biến thể, đơn hàng, bảo hành và báo cáo; và kiểm thử với 68 trường hợp. Hệ thống vẫn còn hạn chế: chưa kiểm thử tải khi nhiều người dùng đồng thời và chưa có cơ chế sao lưu, khôi phục hoàn chỉnh. Hướng phát triển: bổ sung so sánh và đánh giá sản phẩm – đây là hai chức năng khách hàng mong muốn nhiều trong khảo sát –, tích hợp thanh toán trực tuyến, tối ưu hiệu năng và tăng cường bảo mật."

# ---------------- 21. Cảm ơn ----------------
$s = NewSlide $true; $script:curTitle = "Cảm ơn và hỏi đáp"; $script:curTime = "0:15"
[void](P $s $LOGO 380 110 200 46 0 $false)
[void](T $s 48 190 864 70 "Cảm ơn Hội đồng đã lắng nghe" 40 $WHITE $true 2 $HEAD)
[void](T $s 48 270 864 30 "Nhóm em rất mong nhận được câu hỏi và góp ý của thầy cô" 18 "D1D5DB" $false 2)
[void](Dot $s 456 330 48 "?" $ORANGE $WHITE 22)
[void](T $s 48 470 864 20 "Website quản lý và bán hàng trực tuyến cửa hàng cầu lông PôpPôp · 2026" 12 "9CA3AF" $false 2)
Notes $s "Phần trình bày của nhóm em đến đây là kết thúc. Nhóm em xin chân thành cảm ơn thầy TS. Thái Thanh Tùng đã hướng dẫn, và cảm ơn Hội đồng đã lắng nghe. Nhóm em rất mong nhận được câu hỏi và góp ý của thầy cô ạ."

# ---------------- Lưu ----------------
$pptx = Join-Path $OutDir "ThuyetTrinh_PopPop.pptx"
$pres.SaveAs($pptx, 24)
if ($PngDir) { New-Item -ItemType Directory -Force $PngDir | Out-Null; for ($i = 1; $i -le $pres.Slides.Count; $i++) { $pres.Slides($i).Export((Join-Path $PngDir ("slide-{0:D2}.png" -f $i)), "PNG", 1280, 720) } }
$pres.Close(); $app.Quit()
[void][Runtime.InteropServices.Marshal]::ReleaseComObject($app)

# ---------------- Kịch bản (.docx ghi trực tiếp bằng OpenXML) ----------------
function X([string]$s) { [Security.SecurityElement]::Escape($s) }
function Para([string]$text, $size = 24, [bool]$bold = $false, $color = "1F2937", $after = 160, $before = 0) {
  $b = $(if ($bold) { "<w:b/>" } else { "" })
  "<w:p><w:pPr><w:spacing w:before=""$before"" w:after=""$after"" w:line=""300"" w:lineRule=""auto""/></w:pPr><w:r><w:rPr><w:rFonts w:ascii=""Segoe UI"" w:hAnsi=""Segoe UI"" w:cs=""Segoe UI""/>$b<w:color w:val=""$color""/><w:sz w:val=""$size""/></w:rPr><w:t xml:space=""preserve"">$(X $text)</w:t></w:r></w:p>"
}
$sum = 0; foreach ($e in $script:script) { $p = $e[2].Split(":"); $sum += [int]$p[0] * 60 + [int]$p[1] }
$body = New-Object Text.StringBuilder
[void]$body.Append((Para "Kịch bản thuyết trình khóa luận PôpPôp" 36 $true $NAVY 120))
[void]$body.Append((Para "Đề tài: Xây dựng hệ thống website quản lý và bán hàng trực tuyến cửa hàng cầu lông PôpPôp" 24 $false $MUTED 200))
[void]$body.Append((Para ("Tổng thời lượng dự kiến: khoảng {0} phút cho {1} slide, chưa tính phần hỏi đáp. Nội dung này cũng nằm trong phần ghi chú (Notes) của từng slide trong ThuyetTrinh_PopPop.pptx." -f [Math]::Round($sum / 60), $script:script.Count)))
[void]$body.Append((Para "Gợi ý: nói chậm, nhìn Hội đồng thay vì đọc slide; mỗi con số trên slide chỉ cần nhắc một lần; có thể chia người trình bày theo từng chương."))
foreach ($e in $script:script) {
  [void]$body.Append((Para ("Slide {0} – {1}  (≈ {2})" -f $e[0], $e[1], $e[2]) 28 $true $ORANGE 80 240))
  [void]$body.Append((Para $e[3]))
}
$docXml = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body>' + $body.ToString() + '<w:sectPr><w:pgSz w:w="11906" w:h="16838"/><w:pgMar w:top="1134" w:right="1134" w:bottom="1134" w:left="1418" w:header="708" w:footer="708" w:gutter="0"/></w:sectPr></w:body></w:document>'
$ct = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/></Types>'
$rels = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/></Relationships>'
$docx = Join-Path $OutDir "KichBan_ThuyetTrinh_PopPop.docx"
if (Test-Path $docx) { Remove-Item $docx }
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
$zip = [IO.Compression.ZipFile]::Open($docx, "Create")
$utf8 = New-Object Text.UTF8Encoding($false)
foreach ($pair in @(@("[Content_Types].xml", $ct), @("_rels/.rels", $rels), @("word/document.xml", $docXml))) {
  $en = $zip.CreateEntry($pair[0]); $sw = New-Object IO.StreamWriter($en.Open(), $utf8); $sw.Write($pair[1]); $sw.Dispose()
}
$zip.Dispose()
"OK: $pptx"; "OK: $docx"; "Tổng: $sum giây"