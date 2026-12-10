# YouTube 轉音檔 (yt-audio-gui)
#   貼上／拖進 YouTube 連結 → 轉成 mp3 或 m4a，存到「音樂\YT音檔」。全部在自己電腦上做。
#   用 yt-dlp 下載、ffmpeg 轉檔。兩個都沒有的話，第一次開會問你要不要自動下載到 bin\ 資料夾。
#   這個檔有中文，一定要存成 UTF-8 帶 BOM（Windows PowerShell 5.1 才讀得懂）。
#   測試用：-SelfTest <連結> 會自動開始、轉完把結果寫到 selftest_result.txt 後關閉；-OutDir 改輸出資料夾。
# MIT License
param([string]$SelfTest = "", [string]$OutDir = "")
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

$Here = Split-Path -Parent $MyInvocation.MyCommand.Path
$BinDir = Join-Path $Here 'bin'
$Curl = Join-Path $env:SystemRoot 'System32\curl.exe'
$UrlYt = 'https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp.exe'
$UrlSums = 'https://github.com/yt-dlp/yt-dlp/releases/latest/download/SHA2-256SUMS'
$UrlFf = 'https://github.com/yt-dlp/FFmpeg-Builds/releases/download/latest/ffmpeg-master-latest-win64-gpl.zip'
if (-not $OutDir) { $OutDir = Join-Path ([Environment]::GetFolderPath('MyMusic')) 'YT音檔' }
if (-not (Test-Path $OutDir)) { New-Item -ItemType Directory -Force $OutDir | Out-Null }

function Q([string]$s) { return '"' + $s + '"' }

# 先找工具自己的 bin\，沒有再找電腦上已經裝好的（PATH）
function Find-Tool([string]$name) {
  $p = Join-Path $BinDir ($name + '.exe'); if (Test-Path $p) { return $p }
  $c = Get-Command ($name + '.exe') -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
  if ($c) { return $c.Path }
  return ''
}
function Get-Missing {
  $m = @()
  if (-not (Find-Tool 'yt-dlp')) { $m += 'ytdlp' }
  if (-not (Find-Tool 'ffmpeg')) { $m += 'ffmpeg' }
  return , $m
}

function Get-YtArgs([string[]]$urls, [string]$fmt, [bool]$list) {
  $a = @('-x', '--audio-format', $fmt)
  if ($fmt -eq 'mp3') { $a += @('--audio-quality', '0') }
  if ($list) { $a += '--yes-playlist' } else { $a += '--no-playlist' }
  $a += @('--windows-filenames', '--embed-metadata', '--no-mtime', '--newline', '--color', 'never', '--encoding', 'utf-8')
  $ff = Find-Tool 'ffmpeg'; if ($ff) { $a += @('--ffmpeg-location', (Q (Split-Path -Parent $ff))) }
  $a += @('-o', (Q ($OutDir + '\%(title)s.%(ext)s')))
  # YouTube 現在要一個 JavaScript 執行環境才拿得到完整格式：有 deno 的話 yt-dlp 會自己用，沒有就試 node
  if (-not (Find-Tool 'deno')) { $node = Find-Tool 'node'; if ($node) { $a += @('--js-runtimes', (Q ('node:' + $node))) } }
  $a += '--'
  foreach ($u in $urls) { $a += (Q $u) }
  return ($a -join ' ')
}

function Get-Urls([string]$text) {
  $out = @()
  foreach ($t in ($text -split '\s+')) {
    if ($t -match '^https?://[^"''<>]+$' -and $out -notcontains $t) { $out += $t }
  }
  return , $out
}

# ---------------------------------------------------------------- 視窗
$font = New-Object System.Drawing.Font('Microsoft JhengHei UI', 10)
$form = New-Object System.Windows.Forms.Form
$form.Text = 'YouTube 轉音檔'; $form.ClientSize = New-Object System.Drawing.Size(564, 412)
$form.StartPosition = 'CenterScreen'; $form.FormBorderStyle = 'FixedSingle'; $form.MaximizeBox = $false; $form.Font = $font; $form.AllowDrop = $true

function New-Ctl($type, $text, $x, $y, $w, $h) {
  $c = New-Object ("System.Windows.Forms." + $type)
  if ($null -ne $text) { $c.Text = $text }
  $c.Location = New-Object System.Drawing.Point($x, $y); $c.Size = New-Object System.Drawing.Size($w, $h)
  $form.Controls.Add($c); return $c
}
$null = New-Ctl 'Label' '把 YouTube 連結貼在這裡（也可以直接拖進來，一行一個）' 14 12 536 22
$txtUrl = New-Ctl 'TextBox' '' 14 36 536 70; $txtUrl.Multiline = $true; $txtUrl.ScrollBars = 'Vertical'; $txtUrl.AllowDrop = $true
$null = New-Ctl 'Label' '格式' 14 120 44 22
$cmbFmt = New-Ctl 'ComboBox' $null 60 116 190 26; $cmbFmt.DropDownStyle = 'DropDownList'
[void]$cmbFmt.Items.Add('mp3（最通用）'); [void]$cmbFmt.Items.Add('m4a（檔案較小）'); $cmbFmt.SelectedIndex = 0
$chkList = New-Ctl 'CheckBox' '連結是播放清單時整份都轉' 270 118 280 24
$btnGo = New-Ctl 'Button' '開始轉換' 14 152 170 38; $btnGo.Font = New-Object System.Drawing.Font('Microsoft JhengHei UI', 11, [System.Drawing.FontStyle]::Bold)
$btnOpen = New-Ctl 'Button' '開啟音檔資料夾' 194 152 170 38
$btnUpd = New-Ctl 'Button' '更新工具' 374 152 176 38
$bar = New-Ctl 'ProgressBar' $null 14 200 536 16
$lblStat = New-Ctl 'Label' '準備好了' 14 222 536 22
$txtLog = New-Ctl 'TextBox' '' 14 248 536 150; $txtLog.Multiline = $true; $txtLog.ReadOnly = $true; $txtLog.ScrollBars = 'Vertical'; $txtLog.BackColor = [System.Drawing.Color]::White
$timer = New-Object System.Windows.Forms.Timer; $timer.Interval = 120

$script:proc = $null; $script:tasks = @{}; $script:mode = ''; $script:done = 0; $script:errs = @(); $script:all = New-Object System.Text.StringBuilder
$script:setup = @(); $script:setupName = ''

function Add-Log([string]$s) { $txtLog.AppendText($s + "`r`n") }
function Set-Busy([bool]$b) { $btnGo.Enabled = -not $b; $btnUpd.Enabled = -not $b; $txtUrl.ReadOnly = $b; $cmbFmt.Enabled = -not $b; $chkList.Enabled = -not $b }
function Write-SelfTest([int]$code) {
  if (-not $SelfTest -or $SelfTest -like 'shot:*') { return }
  $r = "exit=$code done=$($script:done) status=$($lblStat.Text)`r`n" + $txtLog.Text + "`r`n----`r`n" + $script:all.ToString()
  [IO.File]::WriteAllText((Join-Path $Here 'selftest_result.txt'), $r, (New-Object System.Text.UTF8Encoding $false))
  $form.Close()
}

function Start-Run([string]$exe, [string]$argLine, [string]$mode) {
  $psi = New-Object System.Diagnostics.ProcessStartInfo
  $psi.FileName = $exe; $psi.Arguments = $argLine; $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
  $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true
  $psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8; $psi.StandardErrorEncoding = [System.Text.Encoding]::UTF8
  $script:mode = $mode; $script:done = 0; $script:errs = @(); [void]$script:all.Clear()
  $txtLog.Clear(); $bar.Value = 0; Set-Busy $true
  try { $script:proc = [System.Diagnostics.Process]::Start($psi) }
  catch { Set-Busy $false; $lblStat.Text = '啟動失敗'; Add-Log ('無法執行 ' + $exe + '：' + $_.Exception.Message); $script:setup = @(); Write-SelfTest 99; return }
  $script:tasks = @{ out = $script:proc.StandardOutput.ReadLineAsync(); err = $script:proc.StandardError.ReadLineAsync() }
  $timer.Start()
}

# ---------------------------------------------------------------- 第一次使用：下載 yt-dlp／ffmpeg 到 bin\
function Step-Setup {
  if (-not $script:setup.Count) {
    $lblStat.Text = '工具下載好了，可以開始轉換'; Set-Busy $false
    if ($SelfTest -and $SelfTest -notlike 'shot:*') { $btnGo.PerformClick() }
    return
  }
  if (-not (Test-Path $Curl)) { $lblStat.Text = '這台電腦沒有 curl，沒辦法自動下載'; Add-Log '請照 README 的說明，自己把 yt-dlp.exe 和 ffmpeg.exe 放進 bin 資料夾。'; $script:setup = @(); Write-SelfTest 98; return }
  if ($script:setup[0] -eq 'ytdlp') {
    $script:setupName = 'yt-dlp'; $lblStat.Text = '下載 yt-dlp 中…'
    Start-Run $Curl ('-L --fail -o ' + (Q (Join-Path $BinDir 'yt-dlp.exe.part')) + ' ' + $UrlYt) 'setup'
  } else {
    $script:setupName = 'ffmpeg'; $lblStat.Text = '下載 ffmpeg 中…（約 200 MB，要等一下）'
    Start-Run $Curl ('-L --fail -o ' + (Q (Join-Path $BinDir 'ffmpeg.zip.part')) + ' ' + $UrlFf) 'setup'
  }
}
function Start-Setup([bool]$ask) {
  $m = Get-Missing; if (-not $m.Count) { return $false }
  if ($ask) {
    $what = @(); if ($m -contains 'ytdlp') { $what += 'yt-dlp（約 25 MB）' }; if ($m -contains 'ffmpeg') { $what += 'ffmpeg（約 200 MB）' }
    $msg = "第一次使用要先下載：" + ($what -join '、') + "`n都是從它們官方的 GitHub 下載，放在這個工具的 bin 資料夾。`n`n現在下載嗎？"
    $r = [System.Windows.Forms.MessageBox]::Show($msg, 'YouTube 轉音檔', 'YesNo', 'Question')
    if ($r -ne 'Yes') { $lblStat.Text = '還沒下載必要的工具。按「開始轉換」會再問一次'; return $true }
  }
  if (-not (Test-Path $BinDir)) { New-Item -ItemType Directory -Force $BinDir | Out-Null }
  $script:setup = $m; Step-Setup; return $true
}
function Complete-SetupStep {
  # 下載完成後的處理：yt-dlp 對官方檢查碼、ffmpeg 從壓縮檔拿出兩個執行檔
  if ($script:setup[0] -eq 'ytdlp') {
    $part = Join-Path $BinDir 'yt-dlp.exe.part'; $lblStat.Text = '檢查 yt-dlp 檔案…'; [System.Windows.Forms.Application]::DoEvents()
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $sums = (New-Object Net.WebClient).DownloadString($UrlSums); $want = ''
    foreach ($ln in ($sums -split "`n")) { if ($ln.Trim() -match '^([0-9a-fA-F]{64})\s+yt-dlp\.exe$') { $want = $Matches[1].ToLower() } }
    $got = (Get-FileHash $part -Algorithm SHA256).Hash.ToLower()
    if (-not $want -or $want -ne $got) { Remove-Item $part -Force; throw '下載到的 yt-dlp 跟官方檢查碼對不上，已經刪掉，請再試一次。' }
    Move-Item $part (Join-Path $BinDir 'yt-dlp.exe') -Force
  } else {
    $part = Join-Path $BinDir 'ffmpeg.zip.part'; $lblStat.Text = '解開 ffmpeg…'; [System.Windows.Forms.Application]::DoEvents()
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zip = [System.IO.Compression.ZipFile]::OpenRead($part)
    try {
      foreach ($e in $zip.Entries) {
        if ($e.Name -eq 'ffmpeg.exe' -or $e.Name -eq 'ffprobe.exe') { [System.IO.Compression.ZipFileExtensions]::ExtractToFile($e, (Join-Path $BinDir $e.Name), $true) }
      }
    } finally { $zip.Dispose() }
    Remove-Item $part -Force
    if (-not (Test-Path (Join-Path $BinDir 'ffmpeg.exe'))) { throw '壓縮檔裡找不到 ffmpeg.exe。' }
  }
}

function Read-Line([string]$line) {
  [void]$script:all.AppendLine($line)
  if ($script:mode -eq 'setup') {
    if ($line -match '^\s*(\d{1,3})\s+\S+\s+\d') { $v = [Math]::Min(100, [int]$Matches[1]); $bar.Value = $v; $lblStat.Text = "下載 $($script:setupName) 中 $v%" }
    elseif ($line -match '^curl:') { $script:errs += $line; Add-Log $line }
    return
  }
  if ($line -match '^\[download\]\s+([\d.]+)%') {
    $v = [int][Math]::Min(100, [Math]::Floor([double]$Matches[1])); $bar.Value = $v; $lblStat.Text = "下載中 $v%"; return
  }
  if ($line -match '^\[download\] Destination: (.+)$') { $lblStat.Text = '下載中…'; Add-Log ('下載：' + [IO.Path]::GetFileNameWithoutExtension($Matches[1])); return }
  if ($line -match '^\[ExtractAudio\] Destination: (.+)$') { $script:done++; $lblStat.Text = '轉檔中…'; Add-Log ('完成：' + [IO.Path]::GetFileName($Matches[1])); return }
  if ($line -match '^\[ExtractAudio\] Not converting audio (.+?); ') { $script:done++; Add-Log ('完成：' + [IO.Path]::GetFileName($Matches[1])); return }
  if ($line -match '^\[youtube[^\]]*\] .*Downloading webpage') { $lblStat.Text = '讀取影片資料…'; $bar.Value = 0; return }
  if ($line -match '^ERROR') { $script:errs += $line; Add-Log $line; return }
  if ($script:mode -eq 'update') { Add-Log $line }
}

function Stop-Run {
  $timer.Stop(); $code = $script:proc.ExitCode; Set-Busy $false; $bar.Value = 0
  if ($script:mode -eq 'setup') {
    $err = ''
    if ($code -ne 0) { $err = '下載失敗，檢查一下網路再試。' }
    else { try { Complete-SetupStep } catch { $err = $_.Exception.Message } }
    if ($err) { $script:setup = @(); $lblStat.Text = '工具沒下載成功'; Add-Log $err; Write-SelfTest 97; return }
    $script:setup = @($script:setup | Select-Object -Skip 1); Step-Setup; return
  }
  if ($script:mode -eq 'update') {
    if ($code -eq 0) { $lblStat.Text = '更新檢查完成' } else { $lblStat.Text = '更新失敗（看下面的訊息）' }
    return
  }
  if ($code -eq 0 -and $script:done -gt 0) {
    $bar.Value = 100; $lblStat.Text = "完成，共 $($script:done) 個音檔。按「開啟音檔資料夾」就看得到"
    [System.Media.SystemSounds]::Asterisk.Play()
  } else {
    $e = ($script:errs -join ' ')
    $hint = '先按「更新工具」再試一次。還是不行的話，下面是詳細訊息。'
    if ($e -match 'Sign in to confirm|age-restricted|confirm your age') { $hint = 'YouTube 要求登入驗證（年齡限制，或暫時被當成機器人），這支轉不了，晚點再試。' }
    elseif ($e -match 'Private video|unavailable|not available|removed') { $hint = '影片不存在、不公開，或這個地區不能看。' }
    elseif ($e -match 'Unable to download|getaddrinfo|timed out|Connection') { $hint = '網路連不上 YouTube，檢查網路後再試。' }
    elseif ($e -match 'Unsupported URL|not a valid URL') { $hint = '這個連結看不懂，請貼影片頁面的網址。' }
    if ($script:done -gt 0) { $lblStat.Text = "有 $($script:done) 個轉好，其他失敗" } else { $lblStat.Text = '沒有轉成功' }
    Add-Log $hint
    if (-not $script:errs.Count) { Add-Log $script:all.ToString() }
  }
  Write-SelfTest $code
}

$timer.Add_Tick({
  $p = $script:proc; if (-not $p) { $timer.Stop(); return }
  foreach ($k in @('out', 'err')) {
    $n = 0
    while ($script:tasks[$k] -and $script:tasks[$k].IsCompleted -and $n -lt 300) {
      $line = $null; try { $line = $script:tasks[$k].Result } catch { }
      if ($null -eq $line) { $script:tasks[$k] = $null; break }
      Read-Line $line
      if ($k -eq 'out') { $script:tasks[$k] = $p.StandardOutput.ReadLineAsync() } else { $script:tasks[$k] = $p.StandardError.ReadLineAsync() }
      $n++
    }
  }
  if ($p.HasExited -and -not $script:tasks['out'] -and -not $script:tasks['err']) { Stop-Run }
})

$btnGo.Add_Click({
  if (Start-Setup (-not $SelfTest)) { return }
  $urls = Get-Urls $txtUrl.Text
  if (-not $urls.Count) { $lblStat.Text = '先貼上 YouTube 連結（要是 http 開頭的網址）'; return }
  $fmt = 'mp3'; if ($cmbFmt.SelectedIndex -eq 1) { $fmt = 'm4a' }
  $lblStat.Text = '讀取影片資料…'
  Start-Run (Find-Tool 'yt-dlp') (Get-YtArgs $urls $fmt $chkList.Checked) 'convert'
})
$btnOpen.Add_Click({ Start-Process explorer.exe (Q $OutDir) })
$btnUpd.Add_Click({
  if (Start-Setup $true) { return }
  $lblStat.Text = '檢查更新中…'; Start-Run (Find-Tool 'yt-dlp') '-U' 'update'
})

$onEnter = { param($s, $e) if ($e.Data.GetDataPresent([System.Windows.Forms.DataFormats]::UnicodeText) -or $e.Data.GetDataPresent([System.Windows.Forms.DataFormats]::Text)) { $e.Effect = 'Copy' } }
$onDrop = {
  param($s, $e)
  $t = $e.Data.GetData([System.Windows.Forms.DataFormats]::UnicodeText); if (-not $t) { $t = $e.Data.GetData([System.Windows.Forms.DataFormats]::Text) }
  if ($t -and -not $txtUrl.ReadOnly) { if ($txtUrl.Text.Trim()) { $txtUrl.AppendText("`r`n" + $t) } else { $txtUrl.Text = [string]$t } }
}
$form.Add_DragEnter($onEnter); $form.Add_DragDrop($onDrop); $txtUrl.Add_DragEnter($onEnter); $txtUrl.Add_DragDrop($onDrop)

$form.Add_Shown({
  $form.Activate()
  if ($SelfTest -like 'shot:*') {   # 只存一張視窗畫面就關（做說明圖用）
    $txtUrl.Text = 'https://www.youtube.com/watch?v=xxxxxxxxxxx'; $form.Refresh()
    $bmp = New-Object System.Drawing.Bitmap($form.Width, $form.Height); $form.DrawToBitmap($bmp, (New-Object System.Drawing.Rectangle(0, 0, $form.Width, $form.Height)))
    $bmp.Save($SelfTest.Substring(5), [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose(); $form.Close(); return
  }
  if ($SelfTest) { $txtUrl.Text = $SelfTest; $btnGo.PerformClick(); return }
  try { $c = [System.Windows.Forms.Clipboard]::GetText(); if ($c -match '^\s*https?://(www\.|m\.|music\.)?(youtube\.com|youtu\.be)/\S+\s*$') { $txtUrl.Text = $c.Trim(); $lblStat.Text = '已經幫你貼上剪貼簿裡的連結，按「開始轉換」就好' } } catch { }
  [void](Start-Setup $true)
})
$form.Add_FormClosing({
  $timer.Stop()
  if ($script:proc -and -not $script:proc.HasExited) { try { & taskkill.exe /T /F /PID $script:proc.Id 2>$null | Out-Null } catch { } }
})

[void]$form.ShowDialog()
