# NA Connect - check.  Collects NO passwords and NO personal files.
# It checks two things and writes a report to your Desktop (NA-Connect-report.txt):
#   1. is the program complete and does it start (files removed by an antivirus, crashes),
#   2. can this computer reach the server NA Connect needs.
# Works on Windows 7 SP1 up to Windows 11 (PowerShell 2.0 or newer).
$ErrorActionPreference = 'SilentlyContinue'
$report = New-Object System.Collections.ArrayList
function Say($text) { [void]$report.Add($text); Write-Host $text }
function Head($text) { Say ''; Say ('=== ' + $text) }

function Test-Tcp($hostName, $port, $ms) {
    $c = New-Object System.Net.Sockets.TcpClient
    try {
        $ar = $c.BeginConnect($hostName, $port, $null, $null)
        if ($ar.AsyncWaitHandle.WaitOne($ms, $false) -and $c.Connected) { $c.EndConnect($ar); return $true }
        return $false
    } catch { return $false } finally { $c.Close() }
}
function Resolve-Host($hostName) {
    try {
        $ips = [System.Net.Dns]::GetHostAddresses($hostName) | ForEach-Object { $_.IPAddressToString }
        if ($ips) { return ($ips -join ', ') }
    } catch { }
    return $null
}

function Get-Sha256($path) {
    $sha = [System.Security.Cryptography.SHA256]::Create()
    $fs = [System.IO.File]::OpenRead($path)
    try { return ([System.BitConverter]::ToString($sha.ComputeHash($fs)) -replace '-', '').ToLower() }
    finally { $fs.Close(); $sha.Clear() }
}
function Short($text, $max) { if ($text.Length -gt $max) { return $text.Substring(0, $max) } return $text }
$here = Split-Path -Parent $MyInvocation.MyCommand.Definition

$server = 'rs-ny.rustdesk.com'
$app = 'NA-Connect'

Head 'Computer'
Say ('Date/time      : ' + (Get-Date).ToString('yyyy-MM-dd HH:mm:ss') + '  (' + [System.TimeZone]::CurrentTimeZone.StandardName + ')')
$os = Get-WmiObject Win32_OperatingSystem
Say ('Windows        : ' + $os.Caption + ' ' + $os.OSArchitecture + ' build ' + $os.BuildNumber + ' ' + $os.CSDVersion)
Say ('PowerShell     : ' + $PSVersionTable.PSVersion)

Head 'Program files (did an antivirus remove something?)'
$missingTotal = 0; $changedTotal = 0; $checkedFolders = 0
$folders = @((Join-Path $env:ProgramFiles $app), (Join-Path $env:LOCALAPPDATA 'na-connect'), $here) | Select-Object -Unique
foreach ($dir in $folders) {
    if (-not $dir -or -not (Test-Path (Join-Path $dir ($app + '.exe')))) { continue }
    $checkedFolders++
    $manifest = Join-Path $dir 'files-sha256.txt'
    if (Test-Path $manifest) {
        $missing = New-Object System.Collections.ArrayList
        $changed = New-Object System.Collections.ArrayList
        $count = 0
        foreach ($line in (Get-Content $manifest)) {
            if ($line -notmatch '^([0-9a-f]{64})\s+\*?(.+)$') { continue }
            $want = $matches[1]; $rel = $matches[2].Trim()
            $count++
            $f = Join-Path $dir ($rel -replace '/', '\')
            if (-not (Test-Path $f)) { [void]$missing.Add($rel) }
            elseif ((Get-Sha256 $f) -ne $want) { [void]$changed.Add($rel) }
        }
        $missingTotal += $missing.Count; $changedTotal += $changed.Count
        Say ($dir + ' : ' + $count + ' files checked, ' + $missing.Count + ' missing, ' + $changed.Count + ' changed')
        $missing | Select-Object -First 25 | ForEach-Object { Say ('  MISSING  ' + $_) }
        $changed | Select-Object -First 25 | ForEach-Object { Say ('  CHANGED  ' + $_) }
    } else {
        $key = @('librustdesk.dll', 'flutter_windows.dll', 'data\app.so', 'data\icudtl.dat')
        $gone = $key | Where-Object { -not (Test-Path (Join-Path $dir $_)) }
        $missingTotal += @($gone).Count
        Say ($dir + ' : no file list (older build); key files missing: ' + $(if ($gone) { $gone -join ', ' } else { 'none' }))
    }
}
if ($checkedFolders -eq 0) { Say 'NA Connect was not found in Program Files, in the portable folder or next to this check.' }

Head 'Does the program start? (it is started for 20 seconds if it is not running)'
$guiRunning = Get-WmiObject Win32_Process | Where-Object { $_.Name -eq ($app + '.exe') -and ($_.CommandLine -notmatch '--(service|server|tray|cm|portable-service)') }
$startExe = $null
foreach ($dir in $folders) { if ($dir -and (Test-Path (Join-Path $dir ($app + '.exe')))) { $startExe = Join-Path $dir ($app + '.exe'); break } }
$startResult = 'not tested'
if ($guiRunning) {
    $startResult = 'already running'
    Say 'The program window is already running.'
} elseif ($startExe) {
    $p = Start-Process -FilePath $startExe -PassThru
    $null = $p.Handle   # keeps the exit code readable after the process ends
    $alive = $true
    for ($i = 0; $i -lt 20; $i++) { Start-Sleep 1; if ($p.HasExited) { $alive = $false; break } }
    if ($alive) {
        $startResult = 'stays open'
        Say ('Started ' + $startExe + ' : still running after 20 s (good).')
    } else {
        $code = $p.ExitCode
        $startResult = 'closed'
        Say ('Started ' + $startExe + ' : it CLOSED after ' + $i + ' s, exit code ' + $code + ' (0x' + ('{0:X8}' -f $code) + ')')
    }
}

Head 'Crashes recorded by Windows (last 14 days)'
$crashes = @()
try {
    $crashes = @(Get-WinEvent -FilterHashtable @{ LogName = 'Application'; Id = 1000, 1002; StartTime = (Get-Date).AddDays(-14) } -ErrorAction Stop |
        Where-Object { $_.Message -match 'NA-Connect' } | Select-Object -First 8)
} catch { }
if ($crashes.Count -eq 0) { Say 'none' }
foreach ($e in $crashes) {
    $lines = ($e.Message -split "`r?`n" | Where-Object { $_.Trim() } | Select-Object -First 6) -join ' | '
    Say ($e.TimeCreated.ToString('yyyy-MM-dd HH:mm') + '  ' + (Short $lines 400))
}

Head 'Antivirus detections of NA Connect'
$av = Get-WmiObject -Namespace 'root\SecurityCenter2' -Class AntiVirusProduct | ForEach-Object { $_.displayName }
Say ('Antivirus (Windows Security Center): ' + $(if ($av) { $av -join '; ' } else { 'not reported' }))
$defenderHits = @()
try {
    $threats = @{}
    Get-MpThreat -ErrorAction Stop | ForEach-Object { $threats[$_.ThreatID] = $_.ThreatName }
    $defenderHits = @(Get-MpThreatDetection -ErrorAction Stop | Where-Object { ($_.Resources -join ' ') -match 'NA-Connect|na-connect|librustdesk' })
    foreach ($d in $defenderHits | Select-Object -First 10) {
        Say ('Microsoft Defender: ' + $threats[$d.ThreatID] + '  ' + $d.InitialDetectionTime + '  ' + (Short (($d.Resources -join ' ; ')) 300))
    }
} catch { Say 'Microsoft Defender history: not available' }
if ($defenderHits.Count -eq 0) { Say 'Microsoft Defender: no detection of NA Connect recorded' }
$kaspersky = ($av -join ' ') -match 'Kaspersky'
if ($kaspersky) { Say 'Kaspersky is installed: its detections are not visible to this check. Open Kaspersky > More tools > Quarantine / Reports.' }

Head 'Program log (last lines)'
$logDir = Join-Path $env:APPDATA ($app + '\log')
$lastLog = Get-ChildItem $logDir -Filter '*.log' | Where-Object { $_.Length -gt 0 } | Sort-Object LastWriteTime | Select-Object -Last 1
if ($lastLog) {
    Say ('(' + $lastLog.FullName + ')')
    Get-Content $lastLog.FullName | Where-Object { $_ -notmatch 'password|secret|\bpk\b|\bsk\b|hwcodec|HwCodec' } | Select-Object -Last 20 | ForEach-Object { Say ('  ' + (Short $_ 220)) }
} else { Say 'no program log yet' }

Head 'Names (DNS)'
$dnsServer = Resolve-Host $server
$dnsGoogle = Resolve-Host 'www.google.com'
$dnsGithub = Resolve-Host 'github.com'
Say ($server + '  ->  ' + $(if ($dnsServer) { $dnsServer } else { 'FAILED' }))
Say ('www.google.com  ->  ' + $(if ($dnsGoogle) { $dnsGoogle } else { 'FAILED' }))
Say ('github.com  ->  ' + $(if ($dnsGithub) { $dnsGithub } else { 'FAILED' }))
Say 'DNS servers in use:'
ipconfig /all | Select-String 'DNS Servers' -Context 0,1 | ForEach-Object { Say ('  ' + $_.Line.Trim() + ' ' + ($_.Context.PostContext -join ' ').Trim()) }

Head 'Ports (TCP, 6 s each)'
$p21116 = Test-Tcp $server 21116 6000
$p21115 = Test-Tcp $server 21115 6000
$p21117 = Test-Tcp $server 21117 6000
$p443   = Test-Tcp $server 443 6000
$g443   = Test-Tcp 'www.google.com' 443 6000
Say ($server + ':21116 (ID server)   : ' + $(if ($p21116) { 'OK' } else { 'BLOCKED / no answer' }))
Say ($server + ':21115 (NAT test)    : ' + $(if ($p21115) { 'OK' } else { 'BLOCKED / no answer' }))
Say ($server + ':21117 (relay)       : ' + $(if ($p21117) { 'OK' } else { 'BLOCKED / no answer' }))
Say ($server + ':443   (web/WebSocket): ' + $(if ($p443) { 'OK' } else { 'BLOCKED / no answer' }))
Say ('www.google.com:443 (normal web): ' + $(if ($g443) { 'OK' } else { 'BLOCKED / no answer' }))

Head 'Proxy / VPN'
$ie = Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings'
Say ('Windows proxy enabled : ' + $ie.ProxyEnable + '   server: ' + $ie.ProxyServer + '   auto-config: ' + $ie.AutoConfigURL)
netsh winhttp show proxy | ForEach-Object { if ($_.Trim()) { Say ('  ' + $_.Trim()) } }
$vpn = Get-WmiObject Win32_NetworkAdapter | Where-Object { $_.NetEnabled -and $_.Name -match 'VPN|TAP|TUN|WireGuard|Tunnel|OpenVPN|Fortinet|Cisco|NordLynx' } | ForEach-Object { $_.Name }
Say ('VPN-like adapters up   : ' + $(if ($vpn) { $vpn -join '; ' } else { 'none' }))

Head 'Windows Firewall'
netsh advfirewall show allprofiles state | ForEach-Object { if ($_.Trim()) { Say ('  ' + $_.Trim()) } }
$fw = netsh advfirewall firewall show rule name=all | Select-String -Pattern $app -Context 0,6
Say ('Firewall rules for ' + $app + ': ' + $(if ($fw) { 'present' } else { 'NONE' }))

Head 'NA Connect on this computer'
$exe = Join-Path $env:ProgramFiles ($app + '\' + $app + '.exe')
Say ('Installed program   : ' + $(if (Test-Path $exe) { $exe } else { 'not found in Program Files (portable mode?)' }))
$svc = Get-Service -Name $app
Say ('Windows service     : ' + $(if ($svc) { [string]$svc.Status } else { 'not installed' }))
$procs = Get-WmiObject Win32_Process | Where-Object { $_.Name -like ($app + '*') } | ForEach-Object { $_.CommandLine }
Say ('Running processes   : ' + $(if ($procs) { ($procs.Count) } else { 0 }))
$cfgRoots = @("$env:windir\ServiceProfiles\LocalService\AppData\Roaming\$app\config", "$env:APPDATA\$app\config")
foreach ($d in $cfgRoots) {
    if (Test-Path $d) {
        Get-ChildItem $d -Filter '*.toml' | ForEach-Object {
            $line = Select-String -Path $_.FullName -Pattern '^key_confirmed' | Select-Object -First 1
            if ($line) { Say ('  ' + $_.FullName + ' : ' + $line.Line.Trim()) }
        }
    }
}
$serverLog = "$env:windir\ServiceProfiles\LocalService\AppData\Roaming\$app\log\server\${app}_rCURRENT.log"
if (Test-Path $serverLog) {
    Say ('Last server log lines (' + $serverLog + '):')
    Get-Content $serverLog | Where-Object { $_ -notmatch 'password|secret|\bpk\b|\bsk\b|hwcodec|HwCodec' } | Select-Object -Last 25 | ForEach-Object { if ($_.Length -gt 220) { Say ('  ' + $_.Substring(0, 220)) } else { Say ('  ' + $_) } }
} else {
    Say 'No server log found (run the program once, wait a minute, then run this check again).'
}

Head 'Result / النتيجة'
if ($missingTotal -gt 0 -or $changedTotal -gt 0 -or $defenderHits.Count -gt 0) {
    Say 'Program files are missing or were changed. This is almost always a security program (antivirus) that moved them to quarantine, and it explains a program that closes by itself.'
    Say 'ملفات البرنامج ناقصة أو تغيّرت. السبب في الغالب برنامج حماية نقلها إلى الحجر، وهذا يفسّر إغلاق البرنامج من تلقاء نفسه. افتح الحجر أو التقارير في برنامج الحماية، وتأكد أن البرنامج من صفحته الرسمية، ثم استرجع الملفات أو أبلغ الشركة بأنه إيجابي كاذب (docs/ANTIVIRUS.md) وأعد التثبيت.'
    if ($kaspersky) { Say 'كاسبرسكي مثبت: ابحث في الحجر عن NA Connect أو librustdesk.dll.' }
} elseif ($startResult -eq 'closed') {
    Say 'The files are complete but the program closes by itself. Send this whole report to the developer.'
    Say 'الملفات كاملة لكن البرنامج يُغلق من تلقاء نفسه. أرسل هذا التقرير كاملاً إلى المطوّر، ففيه سبب الإغلاق (رمز الخروج وأحداث الأعطال).'
    if ($kaspersky) { Say 'كاسبرسكي مثبت: قد يوقف البرنامج أثناء التشغيل دون حذف ملفات. انظر تقارير كاسبرسكي.' }
} elseif (-not $g443) {
    Say 'This computer has NO working internet right now (even google.com:443 fails).'
    Say 'لا يوجد إنترنت يعمل على هذا الجهاز الآن. تحقق من الشبكة أو الراوتر ثم أعد الفحص.'
} elseif (-not $dnsServer) {
    Say 'The internet works but the server NAME cannot be resolved: your DNS blocks or cannot find it.'
    Say 'الإنترنت يعمل لكن اسم الخادم لا يُحلّ: خادم DNS عندك يحجبه. غيّر DNS إلى 8.8.8.8 و 1.1.1.1 (إعدادات الشبكة > خصائص IPv4) ثم أعد التشغيل.'
} elseif (-not $p21116 -and $p443) {
    Say 'Port 21116 is blocked on your network (router, provider or firewall) but port 443 works.'
    Say 'المنفذ 21116 محجوب في شبكتك لكن 443 يعمل. فعّل WebSocket: الإعدادات > الشبكة > Use WebSocket، أو جرّب نقطة اتصال الهاتف (hotspot) للتأكد.'
} elseif (-not $p21116 -and -not $p443) {
    Say 'The server is not reachable at all from this network (ports 21116 and 443 both fail).'
    Say 'الخادم غير قابل للوصول من هذه الشبكة إطلاقاً. جرّب شبكة أخرى (hotspot الهاتف). إن عمل البرنامج هناك فالحجب من مزوّد الإنترنت أو الراوتر.'
} elseif ($p21116 -and -not $fw -and ($svc -or (Test-Path $exe))) {
    Say 'The network is fine but Windows Firewall has no NA Connect rule. Re-run the installer (it adds the rules).'
    Say 'الشبكة سليمة لكن لا توجد قاعدة للبرنامج في جدار الحماية. أعد تشغيل المثبّت.'
} else {
    Say 'The network path to the server is open. If the program still says "not ready", a security program may be blocking it:'
    Say 'مسار الشبكة إلى الخادم مفتوح. إن بقي البرنامج «غير جاهز» فقد يحجبه برنامج حماية: تحقق من الملف أولاً (README ← مضادات الفيروسات ، docs/ANTIVIRUS.md) قبل إضافة أي استثناء.'
}

$desktop = [Environment]::GetFolderPath('Desktop')
if (-not $desktop) { $desktop = $env:TEMP }
$file = Join-Path $desktop 'NA-Connect-report.txt'
$utf8bom = New-Object System.Text.UTF8Encoding($true)
[System.IO.File]::WriteAllLines($file, [string[]]$report.ToArray(), $utf8bom)
Say ''
Say ('Report saved to: ' + $file)
