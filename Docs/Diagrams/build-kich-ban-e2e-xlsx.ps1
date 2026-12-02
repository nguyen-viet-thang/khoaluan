# Xuất Docs/Kich-ban-kiem-thu-E2E.md sang Excel (Docs/Kich-ban-kiem-thu-E2E.xlsx) bằng Excel COM.
# Nguồn dữ liệu duy nhất là file .md: sửa .md rồi chạy lại script này.
param(
    [string]$Source = (Join-Path $PSScriptRoot '..\Kich-ban-kiem-thu-E2E.md'),
    [string]$FrSource = (Join-Path $PSScriptRoot '..\Functional-Requirements.md'),
    [string]$Output = (Join-Path $PSScriptRoot '..\Kich-ban-kiem-thu-E2E.xlsx')
)
$ErrorActionPreference = 'Stop'
$Source = (Resolve-Path $Source).Path
$FrSource = (Resolve-Path $FrSource).Path
$Output = [IO.Path]::GetFullPath($Output)

function Clean([string]$s) { ($s -replace '\*\*', '' -replace '`', '').Trim() }
function Split-Row([string]$line) {
    $t = $line.Trim()
    $t = $t.Substring(1, $t.Length - 2)
    # Split on every pipe so empty cells ("| |") still count as columns
    @($t -split '\|' | ForEach-Object { Clean $_ })
}
function Rgb([int]$r, [int]$g, [int]$b) { $r + $g * 256 + $b * 65536 }

# ---------- Đọc Markdown ----------
$lines = [IO.File]::ReadAllLines($Source, [Text.Encoding]::UTF8)
$actorOrder = @('Khách vãng lai', 'Khách hàng', 'Nhân viên', 'Quản trị viên')
$scenarios = New-Object System.Collections.ArrayList
$chains = New-Object System.Collections.ArrayList
$coverage = New-Object System.Collections.ArrayList
$envLines = New-Object System.Collections.ArrayList
$actor = $null; $cur = $null; $section = ''
$adminNote = ''
foreach ($line in $lines) {
    if ($line -match '^## (\d+)\.') {
        $section = $Matches[1]; $cur = $null; $actor = $null
        if ($line -match '^## \d+\. Kịch bản của (.+)$') { $actor = $Matches[1].Trim() }
        continue
    }
    if ($section -eq '2') { [void]$envLines.Add($line); continue }
    if ($actor) {
        if ($line -match '^> (.+)$') { $adminNote = Clean $Matches[1]; continue }
        if ($line -match '^### (E2E-[A-Z]+-\d+): (.+)$') {
            $cur = [ordered]@{ Code = $Matches[1]; Name = (Clean $Matches[2]); Actor = $actor
                Func = ''; Who = ''; Pre = ''; Post = ''; Steps = (New-Object System.Collections.ArrayList) }
            [void]$scenarios.Add($cur); continue
        }
        if ($cur -and $line -match '^- \*\*(.+?):\*\* (.+)$') {
            $v = Clean $Matches[2]
            switch ($Matches[1]) {
                'Chức năng đáp ứng' { $cur.Func = $v }
                'Tác nhân' { $cur.Who = $v }
                'Tiền điều kiện' { $cur.Pre = $v }
                'Hậu điều kiện' { $cur.Post = $v }
            }
            continue
        }
        if ($cur -and $line -match '^\| \d+ \|') { [void]$cur.Steps.Add((Split-Row $line)); continue }
    }
    if ($section -eq '8' -and $line -match '^\| C\d') { [void]$chains.Add((Split-Row $line)) }
    if ($section -eq '9' -and $line -match '^\| E2E-') { [void]$coverage.Add((Split-Row $line)) }
}
if ($scenarios.Count -eq 0) { throw 'Không đọc được kịch bản nào từ file .md' }
foreach ($s in $scenarios) {
    if ($s.Steps.Count -eq 0) { throw "Kịch bản $($s.Code) không có bước nào" }
    foreach ($st in $s.Steps) { if ($st.Count -ne 4 -and $st.Count -ne 6) { throw "Bước sai định dạng ở $($s.Code): $($st -join ' | ')" } }
}

# Tên chức năng CN01..CN69 từ Functional-Requirements.md (+ CN70 theo báo cáo khóa luận)
$cnNames = [ordered]@{}
foreach ($line in [IO.File]::ReadAllLines($FrSource, [Text.Encoding]::UTF8)) {
    if ($line -match '^\| (CN\d{2}) \| ([^|]+?) \| ([^|]+?) \| FR') { if (-not $cnNames.Contains($Matches[1])) { $cnNames[$Matches[1]] = $Matches[2].Trim() } }
}
if (-not $cnNames.Contains('CN70')) { $cnNames['CN70'] = 'Thanh toán trực tuyến qua VNPAY' }

# ---------- Excel ----------
$fontName = 'Arial'
$cHeader = Rgb 31 78 121; $cTitle = Rgb 31 78 121; $cInput = Rgb 255 242 204
$cBand = Rgb 242 242 242; $cBorder = Rgb 166 166 166
$cPass = Rgb 198 239 206; $cFail = Rgb 255 199 206

$xl = New-Object -ComObject Excel.Application
$xl.Visible = $false; $xl.DisplayAlerts = $false; $xl.ScreenUpdating = $false
try {
    $wb = $xl.Workbooks.Add()
    while ($wb.Worksheets.Count -gt 1) { $wb.Worksheets.Item($wb.Worksheets.Count).Delete() }
    $wb.Worksheets.Item(1).Name = 'Hướng dẫn'

    function New-Sheet([string]$name) {
        $ws = $wb.Worksheets.Add([Type]::Missing, $wb.Worksheets.Item($wb.Worksheets.Count))
        $ws.Name = $name; $ws
    }
    function Set-Title($ws, [string]$text, [int]$lastCol) {
        $r = $ws.Range($ws.Cells(1, 1), $ws.Cells(1, $lastCol))
        [void]$r.Merge(); $r.Value2 = $text
        $r.Font.Bold = $true; $r.Font.Size = 14; $r.Font.Color = $cTitle
        $ws.Rows(1).RowHeight = 24
    }
    function Set-Header($ws, [int]$row, [string[]]$headers) {
        for ($i = 0; $i -lt $headers.Count; $i++) { $ws.Cells($row, $i + 1).Value2 = $headers[$i] }
        $r = $ws.Range($ws.Cells($row, 1), $ws.Cells($row, $headers.Count))
        $r.Font.Bold = $true; $r.Font.Color = Rgb 255 255 255; $r.Interior.Color = $cHeader
        $r.WrapText = $true; $r.VerticalAlignment = -4108; $r.HorizontalAlignment = -4108
        $ws.Rows($row).RowHeight = 32
    }
    function Set-Borders($range) {
        foreach ($b in 7, 8, 9, 10, 11, 12) { $range.Borders.Item($b).LineStyle = 1; $range.Borders.Item($b).Color = $cBorder }
    }
    function Set-Widths($ws, [double[]]$widths) { for ($i = 0; $i -lt $widths.Count; $i++) { $ws.Columns($i + 1).ColumnWidth = $widths[$i] } }
    function Write-Block($ws, [int]$row, [int]$col, $rows, [int]$width) {
        $arr = New-Object 'object[,]' $rows.Count, $width
        for ($i = 0; $i -lt $rows.Count; $i++) {
            for ($j = 0; $j -lt $width; $j++) {
                # Bóc PSObject: COM không nhận chuỗi bị PowerShell bọc lại
                $v = $rows[$i][$j]
                if ($null -eq $v) { $arr[$i, $j] = $null }
                elseif ($v -is [int]) { $arr[$i, $j] = [int]$v }
                else { $arr[$i, $j] = [string]$v }
            }
        }
        $r = $ws.Range($ws.Cells($row, $col), $ws.Cells($row + $rows.Count - 1, $col + $width - 1))
        # Gán qua reflection: bộ gán thuộc tính COM của PowerShell ghi nhớ kiểu String của Value2
        # từ các lần gán chuỗi trước đó và từ chối mảng 2 chiều.
        try { [void][System.__ComObject].InvokeMember('Value2', [Reflection.BindingFlags]::SetProperty, $null, $r, [object[]]@(, $arr)) }
        catch {
            for ($i = 0; $i -lt $rows.Count; $i++) {
                for ($j = 0; $j -lt $width; $j++) {
                    $cell = $ws.Cells($row + $i, $col + $j)
                    try { [void][System.__ComObject].InvokeMember('Value2', [Reflection.BindingFlags]::SetProperty, $null, $cell, [object[]]@($arr[$i, $j])) }
                    catch { throw "Không ghi được ô ($($row + $i),$($col + $j)): [$($arr[$i, $j])]" }
                }
            }
        }
        return , $r
    }

    # Danh mục cho danh sách chọn (ẩn)
    $lists = New-Sheet 'DanhMuc'
    $statusList = @('Pass', 'Fail')
    $sevList = @('Nghiêm trọng', 'Cao', 'Trung bình', 'Thấp')
    $bugList = @('Mới', 'Đang sửa', 'Đã sửa', 'Đóng')
    for ($i = 0; $i -lt 2; $i++) { $lists.Cells($i + 1, 1).Value2 = $statusList[$i] }
    for ($i = 0; $i -lt 4; $i++) { $lists.Cells($i + 1, 2).Value2 = $sevList[$i]; $lists.Cells($i + 1, 3).Value2 = $bugList[$i] }

    function Add-ListValidation($range, [string]$listRef) {
        $range.Validation.Delete()
        [void]$range.Validation.Add(3, 1, 1, $listRef)
        $range.Validation.IgnoreBlank = $true; $range.Validation.InCellDropdown = $true
    }
    function Add-StatusColors($range) {
        foreach ($p in @(@('Pass', $cPass), @('Fail', $cFail))) {
            $fc = $range.FormatConditions.Add(1, 3, "=""$($p[0])""")
            $fc.Interior.Color = $p[1]
        }
    }

    # ---------- Trang theo tác nhân ----------
    $headers = @('Mã kịch bản', 'Tên kịch bản', 'Chức năng đáp ứng', 'Tác nhân', 'Tiền điều kiện', 'Bước',
        'Các bước tái hiện', 'Dữ liệu kiểm thử', 'Kết quả mong đợi', 'Hậu điều kiện',
        'Kết quả thực tế', 'Trạng thái (Pass/Fail)', 'Mã lỗi', 'Ngày chạy', 'Người chạy')
    $nCol = $headers.Count
    $stepRows = @{}   # actor -> last data row
    foreach ($a in $actorOrder) {
        $list = @($scenarios | Where-Object { $_.Actor -eq $a })
        if ($list.Count -eq 0) { continue }
        $ws = New-Sheet $a
        $ws.Cells.Font.Name = $fontName; $ws.Cells.Font.Size = 10
        Set-Title $ws ("KỊCH BẢN KIỂM THỬ HỆ THỐNG END-TO-END – " + $a.ToUpper()) $nCol
        if ($a -eq 'Quản trị viên' -and $adminNote) {
            $n = $ws.Range($ws.Cells(2, 1), $ws.Cells(2, $nCol)); [void]$n.Merge(); $n.Value2 = $adminNote; $n.Font.Italic = $true
        }
        Set-Header $ws 3 $headers
        $rows = New-Object System.Collections.ArrayList
        $blocks = New-Object System.Collections.ArrayList
        $r = 4
        foreach ($s in $list) {
            $start = $r
            foreach ($st in $s.Steps) {
                $actual = $(if ($st.Count -ge 6) { $st[4] } else { '' })
                $status = $(if ($st.Count -ge 6 -and ($st[5] -eq 'Pass' -or $st[5] -eq 'Fail')) { $st[5] } else { '' })
                [void]$rows.Add(@($s.Code, $s.Name, $s.Func, $s.Who, $s.Pre, [int]$st[0], $st[1], $st[2], $st[3], $s.Post, $actual, $status, '', '', ''))
                $r++
            }
            [void]$blocks.Add(@($start, ($r - 1)))
        }
        $last = $r - 1
        $all = $ws.Range($ws.Cells(4, 1), $ws.Cells($last, $nCol))
        $all.NumberFormat = '@'
        $ws.Range($ws.Cells(4, 6), $ws.Cells($last, 6)).NumberFormat = '0'
        $ws.Range($ws.Cells(4, 14), $ws.Cells($last, 14)).NumberFormat = 'dd/mm/yyyy'
        [void](Write-Block $ws 4 1 $rows $nCol)
        $all.WrapText = $true; $all.VerticalAlignment = -4160
        $ws.Range($ws.Cells(4, 6), $ws.Cells($last, 6)).HorizontalAlignment = -4108
        $ws.Range($ws.Cells(4, 12), $ws.Cells($last, 12)).HorizontalAlignment = -4108
        $ws.Range($ws.Cells(4, 11), $ws.Cells($last, 15)).Interior.Color = $cInput
        Set-Borders $ws.Range($ws.Cells(3, 1), $ws.Cells($last, $nCol))
        # Gộp ô thông tin kịch bản (cột Mã kịch bản giữ giá trị ở mọi dòng để lọc và đếm)
        $band = $false
        foreach ($bk in $blocks) {
            foreach ($c in 2, 3, 4, 5, 10) {
                if ($bk[1] -gt $bk[0]) {
                    $m = $ws.Range($ws.Cells($bk[0], $c), $ws.Cells($bk[1], $c))
                    $v = $ws.Cells($bk[0], $c).Value2
                    [void]$m.Merge(); $m.Value2 = $v
                }
            }
            $ws.Range($ws.Cells($bk[0], 1), $ws.Cells($bk[1], $nCol)).Borders.Item(8).Weight = -4138
            $ws.Range($ws.Cells($bk[0], 1), $ws.Cells($bk[1], 1)).Font.Bold = $true
            $ws.Cells($bk[0], 2).Font.Bold = $true
            if ($band) { $ws.Range($ws.Cells($bk[0], 1), $ws.Cells($bk[1], 10)).Interior.Color = $cBand }
            $band = -not $band
        }
        $st = $ws.Range($ws.Cells(4, 12), $ws.Cells($last, 12))
        Add-ListValidation $st '=DanhMuc!$A$1:$A$2'
        Add-StatusColors $st
        Set-Widths $ws @(13, 26, 32, 16, 30, 6, 40, 24, 46, 30, 30, 12, 10, 12, 14)
        $ws.Activate(); $xl.ActiveWindow.FreezePanes = $false
        $ws.Cells(4, 3).Select() | Out-Null; $xl.ActiveWindow.FreezePanes = $true
        [void]$ws.Range($ws.Cells(3, 1), $ws.Cells($last, $nCol)).AutoFilter()
        $ws.PageSetup.Orientation = 2; $ws.PageSetup.Zoom = $false
        $ws.PageSetup.FitToPagesWide = 1; $ws.PageSetup.FitToPagesTall = $false
        $ws.PageSetup.PrintTitleRows = '$3:$3'
        $stepRows[$a] = $last
    }

    # ---------- Tổng hợp ----------
    $sum = New-Sheet 'Tổng hợp'
    $sum.Move($wb.Worksheets.Item(2))
    $sum.Cells.Font.Name = $fontName; $sum.Cells.Font.Size = 10
    Set-Title $sum 'TỔNG HỢP KẾT QUẢ KIỂM THỬ END-TO-END' 9
    $sum.Cells(2, 1).Value2 = 'Trang này tự tính từ cột "Trạng thái (Pass/Fail)" của các trang tác nhân – không nhập tay.'
    $sum.Cells(2, 1).Font.Italic = $true
    Set-Header $sum 3 @('STT', 'Mã kịch bản', 'Tên kịch bản', 'Tác nhân', 'Số bước', 'Pass', 'Fail', 'Chưa chạy', 'Trạng thái test case')
    $r = 4; $i = 1
    foreach ($s in @(foreach ($a0 in $actorOrder) { $scenarios | Where-Object { $_.Actor -eq $a0 } })) {
        $sh = "'$($s.Actor)'"
        $sum.Cells($r, 1).Formula = "$i"; $sum.Cells($r, 2).Value2 = $s.Code
        $sum.Cells($r, 3).Value2 = $s.Name; $sum.Cells($r, 4).Value2 = $s.Actor
        $sum.Cells($r, 5).Formula = "=COUNTIF($sh!`$A:`$A,`$B$r)"
        $sum.Cells($r, 6).Formula = "=COUNTIFS($sh!`$A:`$A,`$B$r,$sh!`$L:`$L,""Pass"")"
        $sum.Cells($r, 7).Formula = "=COUNTIFS($sh!`$A:`$A,`$B$r,$sh!`$L:`$L,""Fail"")"
        $sum.Cells($r, 8).Formula = "=E$r-F$r-G$r"
        $sum.Cells($r, 9).Formula = "=IF(G$r>0,""Fail"",IF(F$r=E$r,""Pass"",""Chưa chạy xong""))"
        $r++; $i++
    }
    $lastS = $r - 1
    $sum.Cells($r, 3).Value2 = 'Tổng cộng'; $sum.Cells($r, 3).Font.Bold = $true
    foreach ($c in 5..8) {
        $col = [char](64 + $c)
        $sum.Cells($r, $c).Formula = "=SUM(${col}4:$col$lastS)"
    }
    $sum.Range($sum.Cells($r, 1), $sum.Cells($r, 9)).Font.Bold = $true
    $sum.Range($sum.Cells($r, 1), $sum.Cells($r, 9)).Interior.Color = $cBand
    $totalRow = $r
    Set-Borders $sum.Range($sum.Cells(3, 1), $sum.Cells($totalRow, 9))
    $sum.Range($sum.Cells(4, 1), $sum.Cells($totalRow, 9)).VerticalAlignment = -4160
    $sum.Range($sum.Cells(4, 3), $sum.Cells($totalRow, 3)).WrapText = $true
    $sum.Range($sum.Cells(4, 5), $sum.Cells($totalRow, 9)).HorizontalAlignment = -4108
    $sum.Range($sum.Cells(4, 1), $sum.Cells($totalRow, 1)).HorizontalAlignment = -4108
    Add-StatusColors $sum.Range($sum.Cells(4, 9), $sum.Cells($lastS, 9))

    # Theo tác nhân
    $r = $totalRow + 3
    $sum.Cells($r - 1, 1).Value2 = 'Tổng hợp theo tác nhân'; $sum.Cells($r - 1, 1).Font.Bold = $true; $sum.Cells($r - 1, 1).Font.Size = 12
    Set-Header $sum $r @('STT', 'Tác nhân', 'Số kịch bản', 'Số bước', 'Bước Pass', 'Bước Fail', 'Bước chưa chạy', 'Test case Pass', 'Test case Fail', 'Tỉ lệ test case Pass')
    $hdr = $r; $r++
    $k = 1
    foreach ($a in $actorOrder) {
        $sum.Cells($r, 1).Formula = "$k"; $sum.Cells($r, 2).Value2 = $a
        $sum.Cells($r, 3).Formula = "=COUNTIF(`$D`$4:`$D`$$lastS,`$B$r)"
        $map = @{ 4 = 'E'; 5 = 'F'; 6 = 'G'; 7 = 'H' }
        foreach ($c in 4..7) { $sum.Cells($r, $c).Formula = "=SUMIF(`$D`$4:`$D`$$lastS,`$B$r,$($map[$c])`$4:$($map[$c])`$$lastS)" }
        $sum.Cells($r, 8).Formula = "=COUNTIFS(`$D`$4:`$D`$$lastS,`$B$r,`$I`$4:`$I`$$lastS,""Pass"")"
        $sum.Cells($r, 9).Formula = "=COUNTIFS(`$D`$4:`$D`$$lastS,`$B$r,`$I`$4:`$I`$$lastS,""Fail"")"
        $sum.Cells($r, 10).Formula = "=IF(C$r=0,0,H$r/C$r)"
        $r++; $k++
    }
    $sum.Cells($r, 2).Value2 = 'Tổng cộng'
    foreach ($c in 3..9) { $col = [char](64 + $c); $sum.Cells($r, $c).Formula = "=SUM($col$($hdr + 1):$col$($r - 1))" }
    $sum.Cells($r, 10).Formula = "=IF(C$r=0,0,H$r/C$r)"
    $sum.Range($sum.Cells($r, 1), $sum.Cells($r, 10)).Font.Bold = $true
    $sum.Range($sum.Cells($r, 1), $sum.Cells($r, 10)).Interior.Color = $cBand
    $sum.Range($sum.Cells($hdr + 1, 10), $sum.Cells($r, 10)).NumberFormat = '0%'
    $sum.Range($sum.Cells($hdr + 1, 1), $sum.Cells($r, 10)).HorizontalAlignment = -4108
    $sum.Range($sum.Cells($hdr + 1, 2), $sum.Cells($r, 2)).HorizontalAlignment = -4131
    Set-Borders $sum.Range($sum.Cells($hdr, 1), $sum.Cells($r, 10))
    $sum.Cells($r + 2, 1).Value2 = 'Tiêu chí kết thúc: 100% kịch bản đã chạy, không còn lỗi mức Nghiêm trọng / Cao đang mở. Test case "Pass" khi mọi bước đều Pass; có một bước Fail thì test case Fail.'
    $sum.Cells($r + 2, 1).Font.Italic = $true
    Set-Widths $sum @(6, 22, 48, 16, 11, 11, 11, 14, 16, 18)
    $sum.Activate(); $xl.ActiveWindow.FreezePanes = $false; $sum.Cells(4, 1).Select() | Out-Null; $xl.ActiveWindow.FreezePanes = $true

    # ---------- Chuỗi liên tác nhân ----------
    $ch = New-Sheet 'Chuỗi liên tác nhân'
    $ch.Cells.Font.Name = $fontName; $ch.Cells.Font.Size = 10
    Set-Title $ch 'KỊCH BẢN LIÊN TÁC NHÂN (CHẠY HỒI QUY)' 6
    Set-Header $ch 3 @('Chuỗi', 'Thứ tự kịch bản', 'Kiểm tra cuối', 'Trạng thái', 'Ngày chạy', 'Ghi chú')
    $rows = @($chains | ForEach-Object { , @($_[0], $_[1], $_[2], '', '', '') })
    $rg = Write-Block $ch 4 1 $rows 6
    $last = 3 + $rows.Count
    $rg.WrapText = $true; $rg.VerticalAlignment = -4160
    $ch.Range($ch.Cells(4, 4), $ch.Cells($last, 6)).Interior.Color = $cInput
    $ch.Range($ch.Cells(4, 5), $ch.Cells($last, 5)).NumberFormat = 'dd/mm/yyyy'
    Add-ListValidation $ch.Range($ch.Cells(4, 4), $ch.Cells($last, 4)) '=DanhMuc!$A$1:$A$2'
    Add-StatusColors $ch.Range($ch.Cells(4, 4), $ch.Cells($last, 4))
    Set-Borders $ch.Range($ch.Cells(3, 1), $ch.Cells($last, 6))
    Set-Widths $ch @(28, 50, 50, 12, 12, 30)

    # ---------- Ma trận bao phủ ----------
    $mx = New-Sheet 'Ma trận bao phủ'
    $mx.Cells.Font.Name = $fontName; $mx.Cells.Font.Size = 10
    $codes = @($coverage | ForEach-Object { $_[0] })
    $nC = 3 + $codes.Count
    Set-Title $mx 'MA TRẬN BAO PHỦ CHỨC NĂNG × KỊCH BẢN' $nC
    $mx.Cells(2, 1).Value2 = 'X = kịch bản có kiểm tra chức năng; cột "Số kịch bản" phải ≥ 1 ở mọi dòng.'
    $mx.Cells(2, 1).Font.Italic = $true
    Set-Header $mx 3 (@('Mã', 'Chức năng', 'Số kịch bản') + $codes)
    $mx.Range($mx.Cells(3, 4), $mx.Cells(3, $nC)).Orientation = 90
    $mx.Rows(3).RowHeight = 80
    $covered = @{}
    for ($j = 0; $j -lt $coverage.Count; $j++) { foreach ($cn in ($coverage[$j][1] -split ',\s*')) { $covered["$cn|$j"] = $true } }
    $rows = New-Object System.Collections.ArrayList
    foreach ($cn in $cnNames.Keys) {
        $row = New-Object object[] $nC
        $row[0] = $cn; $row[1] = $cnNames[$cn]; $row[2] = $null
        for ($j = 0; $j -lt $codes.Count; $j++) { $row[3 + $j] = $(if ($covered["$cn|$j"]) { 'X' } else { '' }) }
        [void]$rows.Add($row)
    }
    $rg = Write-Block $mx 4 1 $rows $nC
    $last = 3 + $rows.Count
    $lastColL = $mx.Cells(1, $nC).Address($false, $false) -replace '\d', ''
    for ($rr = 4; $rr -le $last; $rr++) { $mx.Cells($rr, 3).Formula = "=COUNTIF(D${rr}:$lastColL$rr,""X"")" }
    $mx.Cells($last + 1, 2).Value2 = 'Số chức năng chưa có kịch bản'
    $mx.Cells($last + 1, 3).Formula = "=COUNTIF(C4:C$last,0)"
    $mx.Range($mx.Cells($last + 1, 1), $mx.Cells($last + 1, 3)).Font.Bold = $true
    $mx.Range($mx.Cells(4, 3), $mx.Cells($last + 1, $nC)).HorizontalAlignment = -4108
    $fc = $mx.Range($mx.Cells(4, 3), $mx.Cells($last, 3)).FormatConditions.Add(1, 3, '=0'); $fc.Interior.Color = $cFail
    $fc = $mx.Range($mx.Cells(4, 4), $mx.Cells($last, $nC)).FormatConditions.Add(1, 3, '="X"'); $fc.Interior.Color = $cPass
    Set-Borders $mx.Range($mx.Cells(3, 1), $mx.Cells($last, $nC))
    $mx.Columns(1).ColumnWidth = 7; $mx.Columns(2).ColumnWidth = 44; $mx.Columns(3).ColumnWidth = 9
    for ($c = 4; $c -le $nC; $c++) { $mx.Columns($c).ColumnWidth = 4.5 }
    $mx.Activate(); $xl.ActiveWindow.FreezePanes = $false; $mx.Cells(4, 4).Select() | Out-Null; $xl.ActiveWindow.FreezePanes = $true

    # ---------- Báo lỗi ----------
    $bug = New-Sheet 'Báo lỗi'
    $bug.Cells.Font.Name = $fontName; $bug.Cells.Font.Size = 10
    Set-Title $bug 'DANH SÁCH LỖI PHÁT HIỆN KHI KIỂM THỬ' 11
    Set-Header $bug 3 @('Mã lỗi', 'Mã kịch bản', 'Bước', 'Mức độ', 'Các bước tái hiện', 'Kết quả thực tế', 'Kết quả mong đợi', 'Ảnh chụp / log', 'Trạng thái', 'Ngày phát hiện', 'Ghi chú')
    $br = $bug.Range($bug.Cells(4, 1), $bug.Cells(103, 11))
    $br.Interior.Color = $cInput; $br.WrapText = $true; $br.VerticalAlignment = -4160
    $bug.Range($bug.Cells(4, 10), $bug.Cells(103, 10)).NumberFormat = 'dd/mm/yyyy'
    Add-ListValidation $bug.Range($bug.Cells(4, 4), $bug.Cells(103, 4)) '=DanhMuc!$B$1:$B$4'
    Add-ListValidation $bug.Range($bug.Cells(4, 9), $bug.Cells(103, 9)) '=DanhMuc!$C$1:$C$4'
    Set-Borders $bug.Range($bug.Cells(3, 1), $bug.Cells(103, 11))
    Set-Widths $bug @(10, 13, 7, 13, 40, 34, 34, 20, 12, 13, 24)
    $bug.Activate(); $xl.ActiveWindow.FreezePanes = $false; $bug.Cells(4, 1).Select() | Out-Null; $xl.ActiveWindow.FreezePanes = $true

    # ---------- Hướng dẫn ----------
    $hd = $wb.Worksheets.Item('Hướng dẫn')
    $hd.Cells.Font.Name = $fontName; $hd.Cells.Font.Size = 10
    Set-Title $hd 'KỊCH BẢN KIỂM THỬ HỆ THỐNG END-TO-END – WEBSITE PÔPPÔP' 5
    $r = 3
    $guide = @(
        'Cách sử dụng',
        '1. Mỗi trang "Khách vãng lai", "Khách hàng", "Nhân viên", "Quản trị viên" chứa các kịch bản của tác nhân đó, mỗi dòng là một bước.',
        '2. Làm lần lượt theo cột "Các bước tái hiện" với "Dữ liệu kiểm thử" rồi so sánh màn hình với "Kết quả mong đợi". Chỉ nhập vào các ô nền vàng nhạt (Kết quả thực tế, Trạng thái, Mã lỗi, Ngày chạy, Người chạy); các cột còn lại lấy từ Docs/Kich-ban-kiem-thu-E2E.md.',
        '3. "Kết quả thực tế" ghi đúng những gì quan sát được. "Trạng thái (Pass/Fail)" chọn trong danh sách: Pass khi khớp hoàn toàn kết quả mong đợi, Fail khi khác. Để trống nghĩa là chưa chạy.',
        '4. Bước Fail ghi mã lỗi (ví dụ L01) và mô tả lỗi ở trang "Báo lỗi". Test case Pass khi mọi bước Pass.',
        '5. Trang "Tổng hợp" tự đếm số bước và kết luận từng kịch bản; trang "Ma trận bao phủ" cho thấy chức năng CN01–CN70 nào được kịch bản nào kiểm tra.',
        'Ví dụ một dòng đã điền: E2E-KH-02, bước 8 – Kết quả thực tế: "Tạo đơn PP-…, Chờ xác nhận, Chưa thanh toán; tồn kho SP-A giảm 2" – Trạng thái: Pass – Ngày chạy: 02/12/2026.'
    )
    foreach ($g in $guide) {
        $m = $hd.Range($hd.Cells($r, 1), $hd.Cells($r, 5)); [void]$m.Merge(); $m.Value2 = $g; $m.WrapText = $true
        if ($g -eq 'Cách sử dụng') { $m.Font.Bold = $true; $m.Font.Size = 12 } else { $hd.Rows($r).RowHeight = 27 }
        $r++
    }
    $r++
    $m = $hd.Range($hd.Cells($r, 1), $hd.Cells($r, 5)); [void]$m.Merge(); $m.Value2 = 'Môi trường và dữ liệu kiểm thử'
    $m.Font.Bold = $true; $m.Font.Size = 12; $r++
    $inTable = $false; $tableStart = 0; $tableCols = 0
    foreach ($line in $envLines) {
        $t = $line.Trim()
        if ($t -match '^\|') {
            if ($t -match '^\|[\s:|-]+\|$') { continue }
            $cells = Split-Row $t
            if (-not $inTable) { $inTable = $true; $tableStart = $r; $tableCols = $cells.Count }
            for ($c = 0; $c -lt $cells.Count; $c++) {
                $hd.Cells($r, $c + 1).NumberFormat = '@'; $hd.Cells($r, $c + 1).Value2 = $cells[$c]
            }
            if ($r -eq $tableStart) {
                $h = $hd.Range($hd.Cells($r, 1), $hd.Cells($r, $tableCols)); $h.Font.Bold = $true
                $h.Font.Color = Rgb 255 255 255; $h.Interior.Color = $cHeader
            }
            $hd.Range($hd.Cells($r, 1), $hd.Cells($r, $tableCols)).WrapText = $true
            $hd.Range($hd.Cells($r, 1), $hd.Cells($r, $tableCols)).VerticalAlignment = -4160
            $r++; continue
        }
        if ($inTable) { Set-Borders $hd.Range($hd.Cells($tableStart, 1), $hd.Cells($r - 1, $tableCols)); $inTable = $false; $r++ }
        if ($t -eq '') { continue }
        $text = Clean ($t -replace '^- ', '• ')
        $m = $hd.Range($hd.Cells($r, 1), $hd.Cells($r, 5)); [void]$m.Merge(); $m.Value2 = $text; $m.WrapText = $true
        if ($t -match '^\*\*.+\*\*') { $m.Font.Bold = $true }
        $hd.Rows($r).RowHeight = [Math]::Max(15, 14 * [Math]::Ceiling($text.Length / 150))
        $r++
    }
    if ($inTable) { Set-Borders $hd.Range($hd.Cells($tableStart, 1), $hd.Cells($r - 1, $tableCols)) }
    Set-Widths $hd @(24, 52, 40, 20, 20)

    $lists.Visible = 0
    $hd.Activate(); $hd.Cells(1, 1).Select()
    $xl.ScreenUpdating = $true
    $xl.CalculateFull()

    # Kiểm tra: không có ô lỗi công thức
    $errs = 0
    foreach ($ws in $wb.Worksheets) {
        $used = $ws.UsedRange
        foreach ($cell in $used.Cells) { if ($cell.HasFormula -and ($cell.Text -like '#*')) { $errs++; Write-Warning "$($ws.Name)!$($cell.Address($false,$false)) = $($cell.Text)" } }
    }
    if ($errs -gt 0) { throw "Có $errs ô công thức bị lỗi" }

    if (Test-Path $Output) { Remove-Item $Output }
    $wb.SaveAs($Output, 51)
    $wb.Close($false)
    $stepTotal = ($scenarios | ForEach-Object { $_.Steps.Count } | Measure-Object -Sum).Sum
    Write-Output "Đã lưu $Output — $($scenarios.Count) kịch bản, $stepTotal bước, $($cnNames.Count) chức năng."
}
finally {
    $xl.Quit()
    [void][Runtime.InteropServices.Marshal]::ReleaseComObject($xl)
    [GC]::Collect(); [GC]::WaitForPendingFinalizers()
}
