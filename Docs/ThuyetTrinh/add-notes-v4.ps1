param(
  [string]$Script = "$PSScriptRoot\kich-ban-v4.txt",
  [string]$Pptx   = "$PSScriptRoot\PopPop_ThuyetTrinh_v4.pptx",
  [string]$Docx   = "$PSScriptRoot\KichBan_ThuyetTrinh_PopPop_v4.docx"
)
$ErrorActionPreference = 'Stop'

# --- Đọc kịch bản ---
$blocks = @()
$cur = $null
foreach ($line in (Get-Content -LiteralPath $Script -Encoding UTF8)) {
  if ($line -match '^##\s*(\d+)\s*\|\s*(.+?)\s*\|\s*(.+?)\s*$') {
    if ($cur) { $blocks += $cur }
    $cur = [pscustomobject]@{ N = [int]$Matches[1]; Title = $Matches[2]; Time = $Matches[3]; Lines = New-Object System.Collections.ArrayList }
  } elseif ($line -match '^#') { continue }
  elseif ($cur -and $line.Trim()) { [void]$cur.Lines.Add($line.Trim()) }
}
if ($cur) { $blocks += $cur }
"Số khối kịch bản: $($blocks.Count)"

# --- Ghi chú vào slide ---
$ppt = New-Object -ComObject PowerPoint.Application
$pres = $null; foreach($x in $ppt.Presentations){ if($x.FullName -eq $Pptx){ $pres=$x } }; $wasOpen = [bool]$pres; if(-not $pres){ $pres = $ppt.Presentations.Open($Pptx, 0, 0, 0) }
if ($pres.Slides.Count -ne $blocks.Count) { Write-Warning "Số slide ($($pres.Slides.Count)) khác số khối ($($blocks.Count))" }
foreach ($b in $blocks) {
  $s = $pres.Slides.Item($b.N)
  $txt = "[" + $b.Time + "]`r" + ($b.Lines -join "`r")
  $body = $null; foreach($sh in $s.NotesPage.Shapes.Placeholders){ if($sh.PlaceholderFormat.Type -eq 2){ $body=$sh } }; $body.TextFrame.TextRange.Text = $txt
}
$pres.Save()
if(-not $wasOpen){ $pres.Close() }
"Đã gắn ghi chú: $Pptx"

# --- Xuất Word ---
$word = New-Object -ComObject Word.Application
$word.Visible = $false
$doc = $word.Documents.Add()
$doc.PageSetup.TopMargin = [single]56; $doc.PageSetup.BottomMargin = [single]56
$doc.PageSetup.LeftMargin = [single]70; $doc.PageSetup.RightMargin = [single]56
$sel = $word.Selection
function Para($text, $size, $bold, $italic, $color, $align, $after) {
  $sel.Font.Name = 'Times New Roman'; $sel.Font.Size = [single]$size
  $sel.Font.Bold = [int]$bold; $sel.Font.Italic = [int]$italic; $sel.Font.Color = $color
  $sel.ParagraphFormat.Alignment = $align
  $sel.ParagraphFormat.SpaceAfter = [single]$after; $sel.ParagraphFormat.SpaceBefore = [single]0
  $sel.ParagraphFormat.LineSpacingRule = 0
  $sel.TypeText($text); $sel.TypeParagraph()
}
$BLUE = 0xB5752E  # BGR của 2E75B5
$GRAY = 0x595959
$dash = [char]0x2013
Para 'KỊCH BẢN THUYẾT TRÌNH KHÓA LUẬN' 16 1 0 $BLUE 1 4
Para 'Xây dựng hệ thống website quản lý và bán hàng trực tuyến cửa hàng cầu lông PopPop' 13 0 1 0 1 4
Para ('Dùng kèm PopPop_ThuyetTrinh_v4.pptx (66 slide) ' + $dash + ' tổng thời lượng khoảng 20 phút. Slide ghi "lướt" chỉ nói 1' + $dash + '2 câu.') 12 0 1 $GRAY 1 14
foreach ($b in $blocks) {
  Para ("Slide " + $b.N + " " + $dash + " " + $b.Title + " (" + $b.Time + ")") 13 1 0 $BLUE 0 3
  foreach ($l in $b.Lines) {
    if ($l.StartsWith('(')) { Para $l 13 0 1 $GRAY 3 3 } else { Para $l 13 0 0 0 3 3 }
  }
  $sel.ParagraphFormat.SpaceAfter = [single]6
}
if (Test-Path $Docx) { Remove-Item $Docx }
$doc.SaveAs([ref]$Docx, [ref]16)
$doc.Close()
$word.Quit()
"Đã tạo: $Docx"
