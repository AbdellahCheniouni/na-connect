# NA Connect - network check.  Collects NO passwords and NO personal files.
# It tests whether this computer can reach the server NA Connect needs, and writes a report
# to your Desktop (NA-Connect-network-report.txt).  Works on Windows 7 SP1 up to Windows 11.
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

$server = 'rs-ny.rustdesk.com'
$app = 'NA-Connect'

Head 'Computer'
Say ('Date/time      : ' + (Get-Date).ToString('yyyy-MM-dd HH:mm:ss') + '  (' + [System.TimeZone]::CurrentTimeZone.StandardName + ')')
$os = Get-WmiObject Win32_OperatingSystem
Say ('Windows        : ' + $os.Caption + ' ' + $os.OSArchitecture + ' build ' + $os.BuildNumber + ' ' + $os.CSDVersion)
Say ('PowerShell     : ' + $PSVersionTable.PSVersion)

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

Head 'Protection software'
$av = Get-WmiObject -Namespace 'root\SecurityCenter2' -Class AntiVirusProduct | ForEach-Object { $_.displayName }
Say ('Antivirus (Windows Security Center): ' + $(if ($av) { $av -join '; ' } else { 'not reported' }))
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
if (-not $g443) {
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
$file = Join-Path $desktop 'NA-Connect-network-report.txt'
$utf8bom = New-Object System.Text.UTF8Encoding($true)
[System.IO.File]::WriteAllLines($file, [string[]]$report.ToArray(), $utf8bom)
Say ''
Say ('Report saved to: ' + $file)
