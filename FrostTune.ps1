#requires -Version 5.1
<#
FrostTune - Windows Configuration & Hardware Report
Version: 1.0.0
License: MIT (when you publish, include a LICENSE file and review third-party notices)

IMPORTANT:
- This script intentionally does NOT promise FPS gains or absolute/100% rollback.
- Registry and service settings are snapshotted before modification.
- Cache files are MOVED to a quarantine folder (not permanently deleted) so they can
  usually be moved back. Files in use, cross-volume files, and files recreated by apps
  may not be restorable.
- MSI mode changes are report-only in v1. Forcing MSI/interrupt priority can make a
  driver or Windows unstable; the UI reports candidates but does not force them.
- BCD changes are optional, separately confirmed, BitLocker-guarded, and backed up.
  A BCD backup is not a substitute for independent recovery media.
- Restore points are best-effort and Windows may refuse a new point within 24 hours.
  If a restore point cannot be created/reused from this app, a new change transaction
  is aborted.

For irm | iex use, the bootstrap attempts to materialize this script to a temporary
.ps1 before elevation. For production, prefer a signed release and a pinned hash.
#>

$AppName       = 'FrostTune'
$AppVersion    = '1.0.0'
$GitHubRawUrl  = 'https://raw.githubusercontent.com/Emirrses/FrostTune/main/FrostTune.ps1' # Change after publishing.

# Fill these in before publishing:
$ShopierProUrl     = 'https://shopier.com'
$ShopierExtremeUrl = 'https://shopier.com'
$LicenseApiUrl     = 'https://example.com' # Expected JSON API contract is documented in Test-LicenseKey below.

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

# ---------- Bootstrap: Windows / PowerShell / STA / Administrator ----------
if ($env:OS -ne 'Windows_NT') { throw 'FrostTune is supported on Windows only.' }
if ($PSVersionTable.PSVersion.Major -lt 5) { throw 'PowerShell 5.1 or newer is required.' }

$identity  = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = New-Object Security.Principal.WindowsPrincipal($identity)
$isAdmin   = $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
$isSTA     = [Threading.Thread]::CurrentThread.ApartmentState -eq [Threading.ApartmentState]::STA

if (-not ($isAdmin -and $isSTA)) {
    $sourcePath = $PSCommandPath
    if ([string]::IsNullOrWhiteSpace($sourcePath)) {
        # When invoked through irm | iex, there may be no PSCommandPath. Capture the
        # current script-block definition so the elevated process can run a real file.
        $sourceText = $MyInvocation.MyCommand.Definition
        if ([string]::IsNullOrWhiteSpace($sourceText)) {
            throw 'Elevation/STA relaunch could not recover the script text. Save FrostTune.ps1 and run it from PowerShell.'
        }
        $sourcePath = Join-Path $env:TEMP ("FrostTune-bootstrap-{0}.ps1" -f ([guid]::NewGuid().ToString('N')))
        [IO.File]::WriteAllText($sourcePath, $sourceText, (New-Object Text.UTF8Encoding($true)))
    }

    $psExe = Join-Path $PSHOME 'powershell.exe'
    if (-not (Test-Path -LiteralPath $psExe)) { $psExe = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe' }
    $quotedPath = '"' + $sourcePath.Replace('"','\"') + '"'
    $argLine = '-NoProfile -ExecutionPolicy Bypass -STA -File ' + $quotedPath
    try {
        Start-Process -FilePath $psExe -ArgumentList $argLine -Verb RunAs -WindowStyle Hidden | Out-Null
    } catch {
        Write-Error ("FrostTune needs administrator rights and STA mode: {0}" -f $_.Exception.Message)
    }
    return
}

# Avoid modifying the wrong HKCU hive if elevation used different credentials.
try {
    $loggedOn = (Get-CimInstance Win32_ComputerSystem -ErrorAction Stop).UserName
    if ($loggedOn) {
        $loggedSid = (New-Object Security.Principal.NTAccount($loggedOn)).Translate([Security.Principal.SecurityIdentifier]).Value
        if ($loggedSid -ne $identity.User.Value) {
            throw 'FrostTune must be elevated using the same Windows account that is signed in. HKCU settings were not changed.'
        }
    }
} catch {
    if ($_.Exception.Message -like 'FrostTune must be elevated*') { throw }
    # If Windows cannot report the console user (for example, no interactive session),
    # continue but log the limitation once the UI is available.
}

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Xaml
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

# ---------- Centralized language strings ----------
$Strings = @{
    tr = @{
        WindowTitle = 'FrostTune | Windows Sistem Yapılandırma'
        Subtitle = 'Şeffaf yapılandırma • Donanım analizi • Geri alınabilir işlemler'
        Language = 'Dil'
        NavTitle = 'KONTROL MERKEZİ'
        NavAnalyze = 'Sistem Analizi'
        NavCore = 'CORE • Ücretsiz'
        NavPro = 'PRO • Lisanslı'
        NavExtreme = 'EXTREME • Lisanslı'
        NavRestore = 'Tümünü Geri Al'
        StatusTitle = 'SİSTEM DURUMU'
        StatusText = 'Değişiklikler yalnızca açık onaydan sonra uygulanır.'
        CoreTitle = 'CORE | Temel Yapılandırma'
        CoreDesc = 'Servis başlangıç türleri, Oyun Modu, HAGS, fare ivmesi ve önbellek karantinası.'
        ProTitle = 'PRO | Ağ ve Sistem Tepkiselliği'
        ProDesc = 'Ağ arayüzü TCP seçenekleri, multimedya oyun profili ve Nihai Performans güç planı.'
        ExtremeTitle = 'EXTREME | Donanım ve Güç Analizi'
        ExtremeDesc = 'CPU, GPU, RAM modülleri, disk türü, MSI uygunluk raporu ve güç kısıtlama ayarı.'
        Analyze = 'Donanımı Tara'
        RunCore = 'CORE Paketini Uygula'
        RunPro = 'PRO Paketini Uygula'
        RunExtreme = 'EXTREME Paketini Uygula'
        Restore = 'Tümünü Geri Al'
        LogTitle = 'CANLI İŞLEM GÜNLÜĞÜ'
        ReportTitle = 'ANALİZ / İŞLEM SONUCU'
        Ready = 'Hazır. Henüz değişiklik yapılmadı.'
        ConfirmCore = 'CORE işlemleri için geri yükleme noktası oluşturulacak. Bazı eski önbellek dosyaları kalıcı silinmek yerine karantinaya taşınacak. Devam edilsin mi?'
        ConfirmPro = 'PRO ayarları ağ ve güç davranışını değiştirebilir. Devam edilsin mi?'
        ConfirmExtreme = 'EXTREME güç ayarı daha yüksek güç tüketimine neden olabilir. MSI aygıtları yalnızca raporlanacak; sürücü ayarları zorlanmayacak. Devam edilsin mi?'
        ConfirmRestore = 'Yedeklerde bulunan ayarlar geri yüklenecek. Karantinadaki dosyalar yalnızca özgün konumları boşsa geri taşınacak. Devam edilsin mi?'
        RestorePointFail = 'Geri yükleme noktası oluşturulamadı. Hiçbir sistem değişikliği uygulanmadı.'
        RestorePointReuse = 'Son 24 saat içinde FrostTune geri yükleme noktası bulundu; yeniden kullanılıyor.'
        RestorePointCreated = 'Windows geri yükleme noktası oluşturuldu.'
        LicenseTitle = 'Lisans doğrulama'
        LicensePrompt = 'Lisans anahtarını girin:'
        Verify = 'Doğrula ve Aç'
        Buy = 'Satın Al'
        Cancel = 'İptal'
        LicenseMissing = 'Lisans API adresi yapılandırılmamış. Önce script içindeki LicenseApiUrl değerini ayarlayın.'
        LicenseInvalid = 'Lisans doğrulanamadı. Anahtarı ve API yanıtını kontrol edin.'
        LicenseValid = 'Lisans doğrulandı. Paket bu oturum için açıldı.'
        APIError = 'Lisans sunucusuna ulaşılamadı veya yanıt biçimi hatalı.'
        RestoreDone = 'Geri alma tamamlandı. Başarısız veya çakışan kayıtlar state.json içinde tutuldu.'
        NoBackup = 'Geri alınacak yedek bulunamadı.'
        NeedRestart = 'Bazı ayarlar Windows oturumu veya yeniden başlatma sonrasında etkili olabilir.'
        BcdQuestion = 'İsteğe bağlı BCD zamanlayıcı değişikliklerini de uygulamak istiyor musunuz? Bu ayarlar FPS artışı garanti etmez ve bazı sistemlerde davranışı kötüleştirebilir.'
        BitLockerSkip = 'BitLocker durumunun tamamen kapalı olduğu doğrulanamadı; BCD ayarı atlandı.'
        BcdApplied = 'BCD ayarları uygulandı. Etki için yeniden başlatma gerekebilir.'
        MsiReadOnly = 'MSI modu v1 içinde salt okunur analiz edilir. MSISupported/DevicePriority zorlanmaz; hatalı MSI değişikliği sürücü kararsızlığına yol açabilir.'
        CacheQuarantine = 'Eski geçici/önbellek dosyaları silinmedi; geri taşınabilmeleri için karantinaya alındı.'
        NoCache = 'Taşınabilecek eski önbellek dosyası bulunamadı.'
        HardwareHeader = 'DONANIM RAPORU'
        HardwareCaveat = 'WMI RAM modül adedini gösterir; gerçek bellek kanal modunu kesin doğrulamaz. Sıcaklık sensörleri de standart WMI ile her sistemde güvenilir değildir.'
        SingleRam = 'Tek RAM modülü tespit edildi. Bu, tek modül kurulumudur; gerçek kanal modu BIOS/anakart slotlarına göre doğrulanmalıdır. Uyumlu ikinci modül çift kanal çalışmayı sağlayabilir.'
        MultiRam = 'Birden fazla RAM modülü tespit edildi. Çift kanalın aktif olduğu yalnızca modül sayısından kesinleştirilemez.'
        HddNote = 'HDD tespit edildi. Oyun yükleme ve takılma süreleri için SSD yükseltmesi değerlendirilebilir.'
        SsdNote = 'SSD tespit edildi.'
        ReportUnavailable = 'Bilgi alınamadı'
        CoreDone = 'CORE işlemi tamamlandı.'
        ProDone = 'PRO işlemi tamamlandı.'
        ExtremeDone = 'EXTREME işlemi tamamlandı.'
        LogCleared = 'Günlük paneli temizlendi.'
        OnlyWindows = 'Bu araç yalnızca Windows 10/11 istemci sürümleri için tasarlanmıştır.'
    }
    en = @{
        WindowTitle = 'FrostTune | Windows Configuration'
        Subtitle = 'Transparent configuration • Hardware analysis • Reversible operations'
        Language = 'Language'
        NavTitle = 'CONTROL CENTER'
        NavAnalyze = 'System Analysis'
        NavCore = 'CORE • Free'
        NavPro = 'PRO • Licensed'
        NavExtreme = 'EXTREME • Licensed'
        NavRestore = 'Restore All'
        StatusTitle = 'SYSTEM STATUS'
        StatusText = 'Changes are applied only after explicit confirmation.'
        CoreTitle = 'CORE | Basic Configuration'
        CoreDesc = 'Service startup types, Game Mode, HAGS, mouse acceleration and cache quarantine.'
        ProTitle = 'PRO | Network and Responsiveness'
        ProDesc = 'Network TCP options, multimedia game profile and Ultimate Performance power plan.'
        ExtremeTitle = 'EXTREME | Hardware and Power Analysis'
        ExtremeDesc = 'CPU, GPU, RAM modules, disk type, MSI compatibility report and power-throttling setting.'
        Analyze = 'Scan Hardware'
        RunCore = 'Apply CORE Package'
        RunPro = 'Apply PRO Package'
        RunExtreme = 'Apply EXTREME Package'
        Restore = 'Restore All'
        LogTitle = 'LIVE OPERATION LOG'
        ReportTitle = 'ANALYSIS / OPERATION RESULT'
        Ready = 'Ready. No changes have been made.'
        ConfirmCore = 'A restore point will be created for CORE operations. Older cache files will be moved to quarantine instead of being permanently deleted. Continue?'
        ConfirmPro = 'PRO settings can change network and power behavior. Continue?'
        ConfirmExtreme = 'The EXTREME power setting may increase power consumption. MSI devices will only be reported; driver settings will not be forced. Continue?'
        ConfirmRestore = 'Settings recorded in the backup will be restored. Quarantined files will be moved back only if their original paths are empty. Continue?'
        RestorePointFail = 'A restore point could not be created. No system changes were applied.'
        RestorePointReuse = 'A FrostTune restore point from the last 24 hours was found; reusing it.'
        RestorePointCreated = 'Windows restore point created.'
        LicenseTitle = 'License verification'
        LicensePrompt = 'Enter your license key:'
        Verify = 'Verify and Unlock'
        Buy = 'Purchase'
        Cancel = 'Cancel'
        LicenseMissing = 'License API is not configured. Set LicenseApiUrl in the script first.'
        LicenseInvalid = 'The license could not be verified. Check the key and API response.'
        LicenseValid = 'License verified. The package is unlocked for this session.'
        APIError = 'Could not reach the license server or the response format was invalid.'
        RestoreDone = 'Restore finished. Failed or conflicting entries remain in state.json.'
        NoBackup = 'No backups were found to restore.'
        NeedRestart = 'Some settings may take effect after sign-out or restart.'
        BcdQuestion = 'Do you also want to apply optional BCD timer changes? These settings do not guarantee more FPS and may worsen behavior on some systems.'
        BitLockerSkip = 'Could not verify that BitLocker is fully off; BCD changes were skipped.'
        BcdApplied = 'BCD settings applied. A restart may be required.'
        MsiReadOnly = 'MSI mode is read-only in v1. MSISupported/DevicePriority will not be forced; incorrect MSI changes can destabilize drivers.'
        CacheQuarantine = 'Older temporary/cache files were quarantined instead of deleted so they can be moved back.'
        NoCache = 'No eligible older cache files were found.'
        HardwareHeader = 'HARDWARE REPORT'
        HardwareCaveat = 'WMI reports RAM module count; it cannot conclusively confirm active memory channel mode. Standard WMI temperature sensors are also not reliable on every system.'
        SingleRam = 'One RAM module detected. This is a single-module configuration; actual channel mode must be verified against motherboard slots/BIOS. A compatible second module may enable dual-channel operation.'
        MultiRam = 'More than one RAM module detected. Dual-channel operation cannot be confirmed from module count alone.'
        HddNote = 'An HDD was detected. Consider an SSD upgrade for game loading and streaming-stutter improvements.'
        SsdNote = 'An SSD was detected.'
        ReportUnavailable = 'Unavailable'
        CoreDone = 'CORE operation completed.'
        ProDone = 'PRO operation completed.'
        ExtremeDone = 'EXTREME operation completed.'
        LogCleared = 'Log panel cleared.'
        OnlyWindows = 'This tool is designed for Windows 10/11 client editions only.'
    }
}

# ---------- Persistent paths and state ----------
$script:StateRoot = Join-Path $env:ProgramData $AppName
$script:QuarantineRoot = Join-Path $script:StateRoot 'Quarantine'
$script:StatePath = Join-Path $script:StateRoot 'state.json'
$script:LangPath = Join-Path $script:StateRoot 'lang.txt'
$script:LogPath = Join-Path $script:StateRoot 'activity.log'
New-Item -ItemType Directory -Path $script:StateRoot -Force | Out-Null
New-Item -ItemType Directory -Path $script:QuarantineRoot -Force | Out-Null

$script:Lang = 'tr'
if (Test-Path -LiteralPath $script:LangPath) {
    $storedLang = (Get-Content -LiteralPath $script:LangPath -Raw -ErrorAction SilentlyContinue).Trim().ToLowerInvariant()
    if ($storedLang -in @('tr','en')) { $script:Lang = $storedLang }
}

$script:State = [ordered]@{ Schema = 1; AppVersion = $AppVersion; UpdatedUtc = [DateTime]::UtcNow.ToString('o'); Entries = @() }
if (Test-Path -LiteralPath $script:StatePath) {
    try {
        $loaded = Get-Content -LiteralPath $script:StatePath -Raw | ConvertFrom-Json -ErrorAction Stop
        if ($loaded.Schema -eq 1) {
            $script:State = [ordered]@{
                Schema = 1
                AppVersion = [string]$loaded.AppVersion
                UpdatedUtc = [string]$loaded.UpdatedUtc
                Entries = @($loaded.Entries)
            }
        }
    } catch {
        throw "state.json could not be read. No changes were made. Back up the file and inspect it: $($_.Exception.Message)"
    }
}

function Save-State {
    $script:State.UpdatedUtc = [DateTime]::UtcNow.ToString('o')
    $json = $script:State | ConvertTo-Json -Depth 12
    $tmp = $script:StatePath + '.tmp'
    [IO.File]::WriteAllText($tmp, $json, (New-Object Text.UTF8Encoding($true)))
    Move-Item -LiteralPath $tmp -Destination $script:StatePath -Force
}

function Get-Text([string]$Key) { return [string]$Strings[$script:Lang][$Key] }

$script:Window = $null
$script:ReportBox = $null
$script:LogBox = $null
$script:Licensed = @{ PRO = $false; EXTREME = $false }

function Write-Log([string]$Message) {
    $line = '[{0}] {1}' -f (Get-Date -Format 'HH:mm:ss'), $Message
    try { Add-Content -LiteralPath $script:LogPath -Value $line -Encoding UTF8 } catch { }
    if ($script:LogBox) {
        $script:LogBox.AppendText($line + [Environment]::NewLine)
        $script:LogBox.ScrollToEnd()
    }
}

function Set-Report([string]$Message) {
    if ($script:ReportBox) { $script:ReportBox.Text = $Message }
}

# ---------- Registry snapshot helpers ----------
function Get-RegistryRootAndSubPath([string]$Path) {
    if ($Path -match '^HKLM:\\(.+)$') { return @{ Root = [Microsoft.Win32.Registry]::LocalMachine; SubPath = $Matches[1] } }
    if ($Path -match '^HKCU:\\(.+)$') { return @{ Root = [Microsoft.Win32.Registry]::CurrentUser; SubPath = $Matches[1] } }
    throw "Unsupported registry path: $Path"
}

function Get-RegistrySnapshot([string]$Path, [string]$Name) {
    $resolved = Get-RegistryRootAndSubPath $Path
    $key = $resolved.Root.OpenSubKey($resolved.SubPath, $false)
    $keyExists = $null -ne $key
    $valueExists = $false
    $kind = $null
    $value = $null
    if ($key) {
        try {
            $valueExists = $key.GetValueNames() -contains $Name
            if ($valueExists) {
                $kind = $key.GetValueKind($Name).ToString()
                $value = $key.GetValue($Name, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
                if ($kind -eq 'Binary') { $value = [Convert]::ToBase64String([byte[]]$value) }
            }
        } finally { $key.Dispose() }
    }
    return [ordered]@{ Type = 'Registry'; Path = $Path; Name = $Name; KeyExisted = $keyExists; ValueExisted = $valueExists; Kind = $kind; Value = $value }
}

function Find-BackupEntry([string]$Type, [string]$Path, [string]$Name) {
    foreach ($entry in @($script:State.Entries)) {
        if ($entry.Type -eq $Type -and $entry.Path -eq $Path -and $entry.Name -eq $Name) { return $entry }
    }
    return $null
}

function Backup-RegistryValue([string]$Path, [string]$Name) {
    if (Find-BackupEntry 'Registry' $Path $Name) { return }
    $entry = Get-RegistrySnapshot $Path $Name
    $script:State.Entries = @($script:State.Entries) + @($entry)
    Save-State # durable snapshot BEFORE the write
}

function Set-RegistryValueSafe([string]$Path, [string]$Name, $Value, [Microsoft.Win32.RegistryValueKind]$Kind) {
    Backup-RegistryValue $Path $Name
    $resolved = Get-RegistryRootAndSubPath $Path
    $key = $resolved.Root.CreateSubKey($resolved.SubPath)
    try { $key.SetValue($Name, $Value, $Kind) } finally { $key.Dispose() }
    Write-Log ("Registry set: {0}\{1} = {2} ({3})" -f $Path, $Name, $Value, $Kind)
}

function Restore-RegistryEntry($Entry) {
    $resolved = Get-RegistryRootAndSubPath ([string]$Entry.Path)
    $key = $resolved.Root.OpenSubKey($resolved.SubPath, $true)
    if ($Entry.ValueExisted) {
        if (-not $key) { $key = $resolved.Root.CreateSubKey($resolved.SubPath) }
        $kind = [Microsoft.Win32.RegistryValueKind]([Enum]::Parse([Microsoft.Win32.RegistryValueKind], [string]$Entry.Kind))
        $value = $Entry.Value
        switch ([string]$Entry.Kind) {
            'Binary' { $value = [Convert]::FromBase64String([string]$Entry.Value) }
            'DWord' { $value = [int]$Entry.Value }
            'QWord' { $value = [long]$Entry.Value }
            'String' { $value = [string]$Entry.Value }
            'ExpandString' { $value = [string]$Entry.Value }
            'MultiString' { $value = [string[]]@($Entry.Value) }
        }
        $key.SetValue([string]$Entry.Name, $value, $kind)
        $key.Dispose()
    } else {
        if ($key) {
            try { $key.DeleteValue([string]$Entry.Name, $false) } catch { }
            $empty = ($key.ValueCount -eq 0 -and $key.SubKeyCount -eq 0)
            $key.Dispose()
            if (-not [bool]$Entry.KeyExisted -and $empty) {
                try { $resolved.Root.DeleteSubKey($resolved.SubPath, $false) } catch { }
            }
        }
    }
    Write-Log ("Registry restored: {0}\{1}" -f $Entry.Path, $Entry.Name)
}

# ---------- Service snapshot helpers ----------
function Backup-Service([string]$Name) {
    foreach ($entry in @($script:State.Entries)) {
        if ($entry.Type -eq 'Service' -and $entry.Name -eq $Name) { return }
    }
    $svc = Get-CimInstance Win32_Service -Filter "Name='$Name'" -ErrorAction SilentlyContinue
    if (-not $svc) { Write-Log "Service not found; skipped: $Name"; return }
    $entry = [ordered]@{ Type = 'Service'; Name = $Name; StartMode = [string]$svc.StartMode }
    $script:State.Entries = @($script:State.Entries) + @($entry)
    Save-State # durable snapshot BEFORE the change
}

function Set-ServiceManualSafe([string]$Name) {
    $svc = Get-CimInstance Win32_Service -Filter "Name='$Name'" -ErrorAction SilentlyContinue
    if (-not $svc) { Write-Log "Service not found; skipped: $Name"; return }
    Backup-Service $Name
    Set-Service -Name $Name -StartupType Manual -ErrorAction Stop
    Write-Log "Service startup set to Manual: $Name (service was not forcibly stopped)"
}

function Restore-ServiceEntry($Entry) {
    $map = @{ 'Auto' = 'auto'; 'Manual' = 'demand'; 'Disabled' = 'disabled'; 'Boot' = 'boot'; 'System' = 'system' }
    $mode = [string]$Entry.StartMode
    if (-not $map.ContainsKey($mode)) { throw "Unknown service start mode '$mode' for $($Entry.Name)" }
    & sc.exe config ([string]$Entry.Name) 'start=' $map[$mode] | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "sc.exe failed restoring $($Entry.Name)" }
    Write-Log "Service restored: $($Entry.Name) -> $mode"
}

# ---------- Restore point and transaction gate ----------
function Ensure-RestorePoint {
    $recent = $null
    try {
        $recent = Get-ComputerRestorePoint -ErrorAction Stop | Where-Object {
            $_.Description -like 'FrostTune*' -and ([Management.ManagementDateTimeConverter]::ToDateTime($_.CreationTime) -gt (Get-Date).AddHours(-24))
        } | Select-Object -First 1
    } catch { }
    if ($recent) {
        Write-Log (Get-Text 'RestorePointReuse')
        return $true
    }
    try {
        Checkpoint-Computer -Description ("FrostTune {0} {1}" -f $AppVersion, (Get-Date -Format 'yyyyMMdd-HHmm')) -RestorePointType MODIFY_SETTINGS -ErrorAction Stop
        Write-Log (Get-Text 'RestorePointCreated')
        return $true
    } catch {
        Write-Log ((Get-Text 'RestorePointFail') + ' ' + $_.Exception.Message)
        [System.Windows.MessageBox]::Show((Get-Text 'RestorePointFail') + "`n`n$($_.Exception.Message)", $AppName, 'OK', 'Warning') | Out-Null
        return $false
    }
}

# ---------- Quarantine cache files (reversible move, not permanent delete) ----------
function Move-OldCacheFilesToQuarantine {
    $targets = @(
        $env:TEMP,
        (Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\INetCache'),
        (Join-Path $env:LOCALAPPDATA 'D3DSCache'),
        (Join-Path $env:LOCALAPPDATA 'NVIDIA\DXCache'),
        (Join-Path $env:LOCALAPPDATA 'NVIDIA\GLCache'),
        (Join-Path $env:LOCALAPPDATA 'AMD\DxCache')
    ) | Where-Object { $_ -and (Test-Path -LiteralPath $_) }

    $cutoff = (Get-Date).AddDays(-2)
    $moved = 0
    $maxFiles = 1500
    $txn = Join-Path $script:QuarantineRoot ((Get-Date -Format 'yyyyMMdd-HHmmss') + '-' + [guid]::NewGuid().ToString('N').Substring(0,8))
    $rootIndex = 0
    foreach ($root in $targets) {
        $rootIndex++
        if ($moved -ge $maxFiles) { break }
        try {
            $files = Get-ChildItem -LiteralPath $root -File -Recurse -Force -ErrorAction SilentlyContinue |
                Where-Object { $_.LastWriteTime -lt $cutoff -and $_.Length -lt 268435456 } |
                Select-Object -First ($maxFiles - $moved)
        } catch { continue }
        foreach ($file in $files) {
            try {
                if ([IO.Path]::GetPathRoot($file.FullName) -ne [IO.Path]::GetPathRoot($script:QuarantineRoot)) {
                    Write-Log "Cache skipped (different volume): $($file.FullName)"
                    continue
                }
                $relative = $file.FullName.Substring($root.Length).TrimStart('\')
                $destination = Join-Path (Join-Path $txn ([string]$rootIndex)) $relative
                New-Item -ItemType Directory -Path (Split-Path -Parent $destination) -Force | Out-Null
                $entry = [ordered]@{ Type = 'FileMove'; OriginalPath = $file.FullName; QuarantinePath = $destination; Status = 'Prepared' }
                $script:State.Entries = @($script:State.Entries) + @($entry)
                Save-State # journal intent before moving
                Move-Item -LiteralPath $file.FullName -Destination $destination -ErrorAction Stop
                $entry.Status = 'Moved'
                Save-State
                $moved++
                Write-Log "Cache quarantined: $($file.FullName)"
            } catch {
                # Keep only successfully moved files in the rollback journal.
                $script:State.Entries = @($script:State.Entries | Where-Object { -not ($_.Type -eq 'FileMove' -and $_.OriginalPath -eq $file.FullName -and $_.Status -eq 'Prepared') })
                Save-State
                Write-Log "Cache file skipped (in use/locked): $($file.FullName)"
            }
            if ($moved -ge $maxFiles) { break }
        }
    }
    if ($moved -gt 0) { Write-Log (Get-Text 'CacheQuarantine') } else { Write-Log (Get-Text 'NoCache') }
}

# ---------- BCD backup / guarded optional changes ----------
function Test-BitLockerOff {
    try {
        if (-not (Get-Command Get-BitLockerVolume -ErrorAction SilentlyContinue)) { return $false }
        $volume = Get-BitLockerVolume -MountPoint $env:SystemDrive -ErrorAction Stop
        return ([string]$volume.VolumeStatus -eq 'FullyDecrypted' -and [string]$volume.ProtectionStatus -eq 'Off')
    } catch { return $false }
}

function Apply-OptionalBcdTweaks {
    if (-not (Test-BitLockerOff)) {
        Write-Log (Get-Text 'BitLockerSkip')
        return
    }
    $backupFile = Join-Path $script:StateRoot ("bcd-backup-{0}.bak" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
    & bcdedit.exe /export $backupFile | Out-Null
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $backupFile)) {
        Write-Log 'BCD export failed; no BCD settings were changed.'
        return
    }
    $entry = [ordered]@{ Type = 'BcdStore'; BackupPath = $backupFile }
    $script:State.Entries = @($script:State.Entries) + @($entry)
    Save-State
    try {
        & bcdedit.exe /set '{current}' disabledynamictick yes | Out-Null
        if ($LASTEXITCODE -ne 0) { throw 'bcdedit disabledynamictick failed' }
        & bcdedit.exe /set '{current}' tscsyncpolicy Enhanced | Out-Null
        if ($LASTEXITCODE -ne 0) { throw 'bcdedit tscsyncpolicy failed or is unsupported' }
        Write-Log (Get-Text 'BcdApplied')
    } catch {
        Write-Log "BCD change failed; attempting immediate BCD restore: $($_.Exception.Message)"
        & bcdedit.exe /import $backupFile | Out-Null
        if ($LASTEXITCODE -eq 0) {
            $script:State.Entries = @($script:State.Entries | Where-Object { $_.Type -ne 'BcdStore' -or $_.BackupPath -ne $backupFile })
            Save-State
            Write-Log 'Original BCD store imported successfully.'
        } else {
            Write-Log 'WARNING: automatic BCD restore failed; retain backup file and use Windows Recovery Environment.'
        }
    }
}

# ---------- Power plan snapshot ----------
function Get-ActivePowerPlanGuid {
    $output = (& powercfg.exe /getactivescheme 2>&1 | Out-String)
    if ($output -match '([0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12})') { return $Matches[1] }
    return $null
}

function Enable-UltimatePerformance {
    $existing = $null
    foreach ($entry in @($script:State.Entries)) { if ($entry.Type -eq 'PowerPlan') { $existing = $entry; break } }
    if ($existing -and $existing.CreatedGuid) {
        & powercfg.exe /setactive ([string]$existing.CreatedGuid) | Out-Null
        if ($LASTEXITCODE -eq 0) { Write-Log 'Existing FrostTune Ultimate Performance plan activated.'; return }
    }
    $original = Get-ActivePowerPlanGuid
    if (-not $original) { Write-Log 'Could not identify active power plan; skipped.'; return }
    $entry = [ordered]@{ Type = 'PowerPlan'; OriginalGuid = $original; CreatedGuid = $null }
    $script:State.Entries = @($script:State.Entries) + @($entry)
    Save-State
    $output = (& powercfg.exe /duplicatescheme 'e9a42b02-d5df-448d-aa00-03f14749eb61' 2>&1 | Out-String)
    if ($output -match '([0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12})') {
        $created = $Matches[1]
        $entry.CreatedGuid = $created
        Save-State
        & powercfg.exe /setactive $created | Out-Null
        if ($LASTEXITCODE -ne 0) { throw 'Could not activate Ultimate Performance power plan.' }
        Write-Log "Ultimate Performance plan activated: $created"
    } else {
        $script:State.Entries = @($script:State.Entries | Where-Object { $_.Type -ne 'PowerPlan' -or $_.OriginalGuid -ne $original })
        Save-State
        Write-Log 'Ultimate Performance plan is unavailable on this Windows edition; skipped.'
    }
}

# ---------- Hardware analysis ----------
function Get-HardwareReport {
    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add((Get-Text 'HardwareHeader'))
    $lines.Add('')
    try {
        $cpus = @(Get-CimInstance Win32_Processor -ErrorAction Stop)
        foreach ($cpu in $cpus) { $lines.Add(('CPU: {0} | Cores: {1} | Threads: {2}' -f $cpu.Name, $cpu.NumberOfCores, $cpu.NumberOfLogicalProcessors)) }
    } catch { $lines.Add('CPU: ' + (Get-Text 'ReportUnavailable')) }
    try {
        $gpus = @(Get-CimInstance Win32_VideoController -ErrorAction Stop)
        foreach ($gpu in $gpus) { $lines.Add(('GPU: {0} | Driver: {1}' -f $gpu.Name, $gpu.DriverVersion)) }
    } catch { $lines.Add('GPU: ' + (Get-Text 'ReportUnavailable')) }
    try {
        $modules = @(Get-CimInstance Win32_PhysicalMemory -ErrorAction Stop)
        $ramGb = [Math]::Round((($modules | Measure-Object -Property Capacity -Sum).Sum / 1GB), 1)
        $lines.Add(('RAM: {0} GB | Modules: {1}' -f $ramGb, $modules.Count))
        if ($modules.Count -eq 1) { $lines.Add((Get-Text 'SingleRam')) } else { $lines.Add((Get-Text 'MultiRam')) }
        foreach ($m in $modules) { $lines.Add(('  • {0} GB | {1} MHz | {2}' -f [Math]::Round($m.Capacity / 1GB,1), $m.ConfiguredClockSpeed, $m.PartNumber)) }
    } catch { $lines.Add('RAM: ' + (Get-Text 'ReportUnavailable')) }
    $diskTypes = New-Object System.Collections.Generic.List[string]
    try {
        if (Get-Command Get-PhysicalDisk -ErrorAction SilentlyContinue) {
            foreach ($disk in @(Get-PhysicalDisk -ErrorAction Stop)) {
                $diskTypes.Add(('{0}: {1} ({2})' -f $disk.FriendlyName, $disk.MediaType, $disk.BusType))
            }
        }
    } catch { }
    if ($diskTypes.Count -eq 0) {
        try { foreach ($disk in @(Get-CimInstance Win32_DiskDrive -ErrorAction Stop)) { $diskTypes.Add(('{0}: {1}' -f $disk.Model, $disk.MediaType)) } } catch { }
    }
    if ($diskTypes.Count -gt 0) {
        $lines.Add('DISKS:')
        foreach ($diskText in $diskTypes) { $lines.Add('  • ' + $diskText) }
        if (($diskTypes -join ' ') -match 'HDD|Hard Disk') { $lines.Add((Get-Text 'HddNote')) }
        if (($diskTypes -join ' ') -match 'SSD|NVMe') { $lines.Add((Get-Text 'SsdNote')) }
    } else { $lines.Add('DISKS: ' + (Get-Text 'ReportUnavailable')) }

    $lines.Add('')
    $lines.Add((Get-Text 'MsiReadOnly'))
    try {
        $displayGuid = '{4d36e968-e325-11ce-bfc1-08002be10318}'
        $netGuid = '{4d36e972-e325-11ce-bfc1-08002be10318}'
        $devices = @(Get-CimInstance Win32_PnPEntity -ErrorAction Stop | Where-Object { $_.ClassGuid -in @($displayGuid,$netGuid) -and $_.PNPDeviceID -like 'PCI\*' })
        foreach ($device in $devices) {
            $devicePath = 'HKLM:\SYSTEM\CurrentControlSet\Enum\' + $device.PNPDeviceID + '\Device Parameters\Interrupt Management\MessageSignaledInterruptProperties'
            $msiValue = 'not present'
            try {
                $snap = Get-RegistrySnapshot $devicePath 'MSISupported'
                if ($snap.ValueExisted) { $msiValue = [string]$snap.Value }
            } catch { }
            $lines.Add(('MSI candidate: {0} | MSISupported={1}' -f $device.Name, $msiValue))
        }
    } catch { $lines.Add('MSI candidates: ' + (Get-Text 'ReportUnavailable')) }
    $lines.Add('')
    $lines.Add((Get-Text 'HardwareCaveat'))
    return ($lines -join [Environment]::NewLine)
}

# ---------- License flow ----------
function Test-LicenseKey([string]$Key, [string]$Product) {
    # Generic HTTPS JSON contract; this is NOT a drop-in KeyAuth endpoint.
    # Request:  POST { "licenseKey": "...", "product": "PRO|EXTREME", "appVersion": "1.0.0" }
    # Response: { "valid": true, "product": "PRO|EXTREME" }
    # Never place a seller/master API secret in this client-side script.
    if ([string]::IsNullOrWhiteSpace($LicenseApiUrl) -or $LicenseApiUrl -match 'example\.com') {
        [System.Windows.MessageBox]::Show((Get-Text 'LicenseMissing'), $AppName, 'OK', 'Warning') | Out-Null
        return $false
    }
    try {
        $apiUri = [Uri]$LicenseApiUrl
        if ($apiUri.Scheme -ne 'https') { throw 'License API must use HTTPS.' }
        $payload = @{ licenseKey = $Key.Trim(); product = $Product; appVersion = $AppVersion } | ConvertTo-Json -Compress
        $response = Invoke-RestMethod -Uri $apiUri.AbsoluteUri -Method Post -ContentType 'application/json' -Body $payload -TimeoutSec 15 -ErrorAction Stop
        if ($response.valid -eq $true -and ([string]$response.product).ToUpperInvariant() -eq $Product) {
            Write-Log ("License validated for product: {0}" -f $Product)
            [System.Windows.MessageBox]::Show((Get-Text 'LicenseValid'), $AppName, 'OK', 'Information') | Out-Null
            return $true
        }
        [System.Windows.MessageBox]::Show((Get-Text 'LicenseInvalid'), $AppName, 'OK', 'Warning') | Out-Null
        return $false
    } catch {
        Write-Log ('License API error: ' + $_.Exception.Message)
        [System.Windows.MessageBox]::Show((Get-Text 'APIError'), $AppName, 'OK', 'Warning') | Out-Null
        return $false
    }
}

function Show-LicenseDialog([string]$Product) {
    $purchaseUrl = if ($Product -eq 'PRO') { $ShopierProUrl } else { $ShopierExtremeUrl }
    $xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="License" Height="245" Width="470" WindowStartupLocation="CenterOwner" ResizeMode="NoResize" Background="#0B0D12" Foreground="#E5EEF7">
 <Grid Margin="20"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
  <TextBlock x:Name="Prompt" FontSize="16" FontWeight="SemiBold" TextWrapping="Wrap"/>
  <PasswordBox x:Name="KeyBox" Grid.Row="1" Margin="0,14,0,12" Height="34" Padding="8" Background="#11151C" Foreground="#FFFFFF" BorderBrush="#334155"/>
  <TextBlock x:Name="Status" Grid.Row="2" Foreground="#38BDF8" TextWrapping="Wrap"/>
  <StackPanel Grid.Row="3" Orientation="Horizontal" HorizontalAlignment="Right">
   <Button x:Name="BuyButton" Width="100" Margin="0,0,8,0" Padding="8" Background="#1E293B" Foreground="#E5EEF7" BorderBrush="#334155"/>
   <Button x:Name="CancelButton" Width="90" Margin="0,0,8,0" Padding="8" Background="#1E293B" Foreground="#E5EEF7" BorderBrush="#334155"/>
   <Button x:Name="VerifyButton" Width="130" Padding="8" Background="#0EA5E9" Foreground="#06121B" BorderBrush="#38BDF8" FontWeight="Bold"/>
  </StackPanel>
 </Grid>
</Window>
'@
    $reader = New-Object System.Xml.XmlNodeReader ([xml]$xaml)
    $dialog = [Windows.Markup.XamlReader]::Load($reader)
    $dialog.Owner = $script:Window
    $dialog.FindName('Prompt').Text = Get-Text 'LicensePrompt'
    $dialog.FindName('BuyButton').Content = Get-Text 'Buy'
    $dialog.FindName('CancelButton').Content = Get-Text 'Cancel'
    $dialog.FindName('VerifyButton').Content = Get-Text 'Verify'
    $dialog.FindName('CancelButton').Add_Click({ $dialog.DialogResult = $false; $dialog.Close() })
    $dialog.FindName('BuyButton').Add_Click({
        if ($purchaseUrl -and $purchaseUrl -notmatch '^https://shopier\.com/?$') { Start-Process $purchaseUrl }
        else { [System.Windows.MessageBox]::Show('Set the corresponding Shopier URL in the script first.', $AppName, 'OK', 'Information') | Out-Null }
    })
    $dialog.FindName('VerifyButton').Add_Click({
        $key = $dialog.FindName('KeyBox').Password
        if (Test-LicenseKey -Key $key -Product $Product) { $script:Licensed[$Product] = $true; $dialog.DialogResult = $true; $dialog.Close() }
    })
    $null = $dialog.ShowDialog()
    return [bool]$script:Licensed[$Product]
}

# ---------- Package actions ----------
function Invoke-CorePackage {
    $answer = [System.Windows.MessageBox]::Show((Get-Text 'ConfirmCore'), $AppName, 'YesNo', 'Warning')
    if ($answer -ne 'Yes') { return }
    if (-not (Ensure-RestorePoint)) { return }
    Write-Log '--- CORE transaction started ---'
    foreach ($serviceName in @('DiagTrack','Fax','MapsBroker','RetailDemo')) {
        try { Set-ServiceManualSafe $serviceName } catch { Write-Log "Service skipped ($serviceName): $($_.Exception.Message)" }
    }
    try {
        Set-RegistryValueSafe 'HKCU:\Software\Microsoft\GameBar' 'AllowAutoGameMode' 1 ([Microsoft.Win32.RegistryValueKind]::DWord)
        Set-RegistryValueSafe 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'HwSchMode' 2 ([Microsoft.Win32.RegistryValueKind]::DWord)
        Set-RegistryValueSafe 'HKCU:\Control Panel\Mouse' 'MouseSpeed' '0' ([Microsoft.Win32.RegistryValueKind]::String)
        Set-RegistryValueSafe 'HKCU:\Control Panel\Mouse' 'MouseThreshold1' '0' ([Microsoft.Win32.RegistryValueKind]::String)
        Set-RegistryValueSafe 'HKCU:\Control Panel\Mouse' 'MouseThreshold2' '0' ([Microsoft.Win32.RegistryValueKind]::String)
    } catch { Write-Log ('CORE registry setting warning: ' + $_.Exception.Message) }
    try { Move-OldCacheFilesToQuarantine } catch { Write-Log ('Cache quarantine warning: ' + $_.Exception.Message) }
    Write-Log (Get-Text 'CoreDone')
    Write-Log (Get-Text 'NeedRestart')
    Set-Report ((Get-Text 'CoreDone') + "`r`n" + (Get-Text 'CacheQuarantine') + "`r`n" + (Get-Text 'NeedRestart'))
}

function Invoke-ProPackage {
    if (-not $script:Licensed.PRO -and -not (Show-LicenseDialog 'PRO')) { return }
    $answer = [System.Windows.MessageBox]::Show((Get-Text 'ConfirmPro'), $AppName, 'YesNo', 'Warning')
    if ($answer -ne 'Yes') { return }
    if (-not (Ensure-RestorePoint)) { return }
    Write-Log '--- PRO transaction started ---'
    try {
        Set-RegistryValueSafe 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile' 'NetworkThrottlingIndex' -1 ([Microsoft.Win32.RegistryValueKind]::DWord)
        Set-RegistryValueSafe 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile' 'SystemResponsiveness' 0 ([Microsoft.Win32.RegistryValueKind]::DWord)
        Set-RegistryValueSafe 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games' 'GPU Priority' 8 ([Microsoft.Win32.RegistryValueKind]::DWord)
        Set-RegistryValueSafe 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games' 'Priority' 6 ([Microsoft.Win32.RegistryValueKind]::DWord)
    } catch { Write-Log ('PRO multimedia registry warning: ' + $_.Exception.Message) }
    try {
        $adapters = @(Get-CimInstance Win32_NetworkAdapterConfiguration -Filter 'IPEnabled = TRUE' -ErrorAction Stop)
        foreach ($adapter in $adapters) {
            if ($adapter.SettingID -match '^\{[0-9A-Fa-f-]+\}$') {
                $path = 'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\' + $adapter.SettingID
                Set-RegistryValueSafe $path 'TcpAckFrequency' 1 ([Microsoft.Win32.RegistryValueKind]::DWord)
                Set-RegistryValueSafe $path 'TCPNoDelay' 1 ([Microsoft.Win32.RegistryValueKind]::DWord)
                Write-Log ("TCP latency values set for adapter: {0}" -f $adapter.Description)
            }
        }
    } catch { Write-Log ('Network adapter setting warning: ' + $_.Exception.Message) }
    try { Enable-UltimatePerformance } catch { Write-Log ('Power plan warning: ' + $_.Exception.Message) }
    $bcdAnswer = [System.Windows.MessageBox]::Show((Get-Text 'BcdQuestion'), $AppName, 'YesNo', 'Warning')
    if ($bcdAnswer -eq 'Yes') { Apply-OptionalBcdTweaks }
    Write-Log (Get-Text 'ProDone')
    Write-Log (Get-Text 'NeedRestart')
    Set-Report ((Get-Text 'ProDone') + "`r`n" + (Get-Text 'NeedRestart'))
}

function Invoke-ExtremePackage {
    if (-not $script:Licensed.EXTREME -and -not (Show-LicenseDialog 'EXTREME')) { return }
    $answer = [System.Windows.MessageBox]::Show((Get-Text 'ConfirmExtreme'), $AppName, 'YesNo', 'Warning')
    if ($answer -ne 'Yes') { return }
    if (-not (Ensure-RestorePoint)) { return }
    Write-Log '--- EXTREME transaction started ---'
    try {
        Set-RegistryValueSafe 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling' 'PowerThrottlingOff' 1 ([Microsoft.Win32.RegistryValueKind]::DWord)
    } catch { Write-Log ('Power throttling setting warning: ' + $_.Exception.Message) }
    $report = Get-HardwareReport
    Write-Log 'Hardware scan completed.'
    Write-Log (Get-Text 'MsiReadOnly')
    Write-Log (Get-Text 'ExtremeDone')
    Set-Report ($report + "`r`n`r`n" + (Get-Text 'ExtremeDone'))
}

# ---------- Restore all journaled state ----------
function Invoke-RestoreAll {
    if (@($script:State.Entries).Count -eq 0) {
        [System.Windows.MessageBox]::Show((Get-Text 'NoBackup'), $AppName, 'OK', 'Information') | Out-Null
        return
    }
    $answer = [System.Windows.MessageBox]::Show((Get-Text 'ConfirmRestore'), $AppName, 'YesNo', 'Warning')
    if ($answer -ne 'Yes') { return }
    Write-Log '--- RESTORE transaction started ---'
    $remaining = New-Object System.Collections.Generic.List[object]
    $entries = @($script:State.Entries)
    [array]::Reverse($entries)
    foreach ($entry in $entries) {
        try {
            switch ([string]$entry.Type) {
                'Registry' { Restore-RegistryEntry $entry }
                'Service' { Restore-ServiceEntry $entry }
                'PowerPlan' {
                    if ($entry.OriginalGuid) {
                        & powercfg.exe /setactive ([string]$entry.OriginalGuid) | Out-Null
                        if ($LASTEXITCODE -ne 0) { throw 'Could not restore original power plan.' }
                    }
                    if ($entry.CreatedGuid) { & powercfg.exe /delete ([string]$entry.CreatedGuid) | Out-Null }
                    Write-Log 'Original power plan restored.'
                }
                'BcdStore' {
                    if (-not (Test-Path -LiteralPath ([string]$entry.BackupPath))) { throw 'BCD backup file is missing.' }
                    & bcdedit.exe /import ([string]$entry.BackupPath) | Out-Null
                    if ($LASTEXITCODE -ne 0) { throw 'bcdedit import failed.' }
                    Write-Log 'Original BCD store imported.'
                }
                'FileMove' {
                    $original = [string]$entry.OriginalPath
                    $quarantine = [string]$entry.QuarantinePath
                    if (Test-Path -LiteralPath $quarantine) {
                        if (Test-Path -LiteralPath $original) { throw "Original path now exists; kept quarantine copy: $original" }
                        New-Item -ItemType Directory -Path (Split-Path -Parent $original) -Force | Out-Null
                        Move-Item -LiteralPath $quarantine -Destination $original -ErrorAction Stop
                        Write-Log "Quarantined file restored: $original"
                    }
                }
                default { throw "Unknown backup entry type: $($entry.Type)" }
            }
        } catch {
            $remaining.Add($entry)
            Write-Log ('RESTORE WARNING: ' + $_.Exception.Message)
        }
    }
    $script:State.Entries = @($remaining)
    Save-State
    Write-Log (Get-Text 'RestoreDone')
    Set-Report (Get-Text 'RestoreDone')
    [System.Windows.MessageBox]::Show((Get-Text 'RestoreDone'), $AppName, 'OK', 'Information') | Out-Null
}

# ---------- WPF UI ----------
$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="FrostTune" Height="820" Width="1180" MinHeight="700" MinWidth="1000" WindowStartupLocation="CenterScreen" Background="#0B0D12" Foreground="#E5EEF7">
 <Window.Resources>
  <Style TargetType="Button"><Setter Property="Foreground" Value="#06121B"/><Setter Property="Background" Value="#38BDF8"/><Setter Property="BorderBrush" Value="#38BDF8"/><Setter Property="BorderThickness" Value="1"/><Setter Property="Padding" Value="12,9"/><Setter Property="FontWeight" Value="SemiBold"/><Setter Property="Cursor" Value="Hand"/><Setter Property="Margin" Value="0,5,0,5"/></Style>
 </Window.Resources>
 <Grid Margin="20">
  <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/></Grid.RowDefinitions>
  <Grid Grid.Row="0" Margin="0,0,0,18">
   <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
   <StackPanel>
    <TextBlock x:Name="AppTitle" Text="FROSTTUNE" FontSize="27" FontWeight="Bold" Foreground="#38BDF8"/>
    <TextBlock x:Name="Subtitle" Text="Windows configuration" Foreground="#94A3B8" FontSize="12" Margin="0,4,0,0"/>
   </StackPanel>
   <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center">
    <TextBlock x:Name="LanguageLabel" Text="Language" Foreground="#94A3B8" VerticalAlignment="Center" Margin="0,0,10,0"/>
    <Button x:Name="BtnTR" Content="Türkçe" Width="72" Background="#11151C" Foreground="#E5EEF7" BorderBrush="#334155"/>
    <Button x:Name="BtnEN" Content="English" Width="72" Background="#11151C" Foreground="#E5EEF7" BorderBrush="#334155"/>
   </StackPanel>
  </Grid>
  <Grid Grid.Row="1">
   <Grid.ColumnDefinitions><ColumnDefinition Width="225"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
   <Border Grid.Column="0" Background="#11151C" CornerRadius="16" BorderBrush="#263244" BorderThickness="1" Padding="14" Margin="0,0,16,0">
    <DockPanel LastChildFill="True">
     <StackPanel DockPanel.Dock="Top">
      <TextBlock x:Name="NavTitle" Text="CONTROL CENTER" Foreground="#64748B" FontSize="11" FontWeight="Bold" Margin="4,6,4,15"/>
      <Button x:Name="BtnAnalyze" Content="System Analysis" HorizontalContentAlignment="Left" Background="#172131" Foreground="#E5EEF7" BorderBrush="#263244"/>
      <Button x:Name="BtnCore" Content="CORE" HorizontalContentAlignment="Left" Background="#172131" Foreground="#E5EEF7" BorderBrush="#263244"/>
      <Button x:Name="BtnPro" Content="PRO" HorizontalContentAlignment="Left" Background="#172131" Foreground="#E5EEF7" BorderBrush="#263244"/>
      <Button x:Name="BtnExtreme" Content="EXTREME" HorizontalContentAlignment="Left" Background="#172131" Foreground="#E5EEF7" BorderBrush="#263244"/>
     </StackPanel>
     <StackPanel DockPanel.Dock="Bottom" VerticalAlignment="Bottom">
      <Border Background="#0B0D12" CornerRadius="12" Padding="12" Margin="0,18,0,10" BorderBrush="#263244" BorderThickness="1">
       <StackPanel>
        <TextBlock x:Name="StatusTitle" Text="SYSTEM STATUS" Foreground="#38BDF8" FontWeight="Bold" FontSize="11"/>
        <TextBlock x:Name="StatusText" Text="No changes yet" Foreground="#94A3B8" FontSize="11" TextWrapping="Wrap" Margin="0,7,0,0"/>
       </StackPanel>
      </Border>
      <Button x:Name="BtnRestore" Content="Restore All" Background="#3B1F26" Foreground="#FCA5A5" BorderBrush="#7F1D1D" HorizontalContentAlignment="Center"/>
     </StackPanel>
    </DockPanel>
   </Border>
   <ScrollViewer Grid.Column="1" VerticalScrollBarVisibility="Auto">
    <StackPanel>
     <Border Background="#11151C" CornerRadius="16" Padding="18" BorderBrush="#263244" BorderThickness="1" Margin="0,0,0,14">
      <StackPanel>
       <TextBlock x:Name="CoreTitle" Text="CORE | Basic Configuration" FontSize="18" FontWeight="Bold" Foreground="#F1F5F9"/>
       <TextBlock x:Name="CoreDesc" Text="Basic Windows settings" Foreground="#94A3B8" TextWrapping="Wrap" Margin="0,8,0,8"/>
       <Button x:Name="BtnRunCore" Content="Apply CORE Package" HorizontalAlignment="Left" MinWidth="210"/>
      </StackPanel>
     </Border>
     <Border Background="#11151C" CornerRadius="16" Padding="18" BorderBrush="#263244" BorderThickness="1" Margin="0,0,0,14">
      <StackPanel>
       <TextBlock x:Name="ProTitle" Text="PRO | Network and Responsiveness" FontSize="18" FontWeight="Bold" Foreground="#F1F5F9"/>
       <TextBlock x:Name="ProDesc" Text="Advanced settings" Foreground="#94A3B8" TextWrapping="Wrap" Margin="0,8,0,8"/>
       <Button x:Name="BtnRunPro" Content="Apply PRO Package" HorizontalAlignment="Left" MinWidth="210" Background="#0EA5E9"/>
      </StackPanel>
     </Border>
     <Border Background="#11151C" CornerRadius="16" Padding="18" BorderBrush="#263244" BorderThickness="1" Margin="0,0,0,14">
      <StackPanel>
       <TextBlock x:Name="ExtremeTitle" Text="EXTREME | Hardware and Power Analysis" FontSize="18" FontWeight="Bold" Foreground="#F1F5F9"/>
       <TextBlock x:Name="ExtremeDesc" Text="Hardware scan and power profile" Foreground="#94A3B8" TextWrapping="Wrap" Margin="0,8,0,8"/>
       <Button x:Name="BtnRunExtreme" Content="Apply EXTREME Package" HorizontalAlignment="Left" MinWidth="230" Background="#0EA5E9"/>
      </StackPanel>
     </Border>
     <Border Background="#11151C" CornerRadius="16" Padding="18" BorderBrush="#263244" BorderThickness="1" Margin="0,0,0,14">
      <StackPanel>
       <TextBlock x:Name="ReportTitle" Text="ANALYSIS / RESULT" Foreground="#38BDF8" FontSize="12" FontWeight="Bold" Margin="0,0,0,10"/>
       <TextBox x:Name="ReportBox" Text="Ready" IsReadOnly="True" AcceptsReturn="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto" MinHeight="125" MaxHeight="230" Background="#0B0D12" Foreground="#CBD5E1" BorderBrush="#263244" Padding="10" FontFamily="Consolas"/>
      </StackPanel>
     </Border>
     <Border Background="#11151C" CornerRadius="16" Padding="18" BorderBrush="#263244" BorderThickness="1">
      <StackPanel>
       <TextBlock x:Name="LogTitle" Text="LIVE OPERATION LOG" Foreground="#38BDF8" FontSize="12" FontWeight="Bold" Margin="0,0,0,10"/>
       <TextBox x:Name="LogBox" IsReadOnly="True" AcceptsReturn="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto" MinHeight="155" MaxHeight="280" Background="#0B0D12" Foreground="#94A3B8" BorderBrush="#263244" Padding="10" FontFamily="Consolas"/>
      </StackPanel>
     </Border>
     <TextBlock Text="FrostTune v1.0.0 • No guaranteed FPS claims • Review every change" Foreground="#475569" FontSize="10" Margin="2,12,0,8"/>
    </StackPanel>
   </ScrollViewer>
  </Grid>
 </Grid>
</Window>
'@

$xmlReader = New-Object System.Xml.XmlNodeReader ([xml]$xaml)
$script:Window = [Windows.Markup.XamlReader]::Load($xmlReader)
$script:ReportBox = $script:Window.FindName('ReportBox')
$script:LogBox = $script:Window.FindName('LogBox')

function Set-Language([string]$Language) {
    if ($Language -notin @('tr','en')) { return }
    $script:Lang = $Language
    [IO.File]::WriteAllText($script:LangPath, $Language, (New-Object Text.UTF8Encoding($false)))
    $script:Window.Title = Get-Text 'WindowTitle'
    $script:Window.FindName('Subtitle').Text = Get-Text 'Subtitle'
    $script:Window.FindName('LanguageLabel').Text = Get-Text 'Language'
    $script:Window.FindName('NavTitle').Text = Get-Text 'NavTitle'
    $script:Window.FindName('BtnAnalyze').Content = Get-Text 'NavAnalyze'
    $script:Window.FindName('BtnCore').Content = Get-Text 'NavCore'
    $script:Window.FindName('BtnPro').Content = Get-Text 'NavPro'
    $script:Window.FindName('BtnExtreme').Content = Get-Text 'NavExtreme'
    $script:Window.FindName('BtnRestore').Content = Get-Text 'NavRestore'
    $script:Window.FindName('CoreTitle').Text = Get-Text 'CoreTitle'
    $script:Window.FindName('CoreDesc').Text = Get-Text 'CoreDesc'
    $script:Window.FindName('ProTitle').Text = Get-Text 'ProTitle'
    $script:Window.FindName('ProDesc').Text = Get-Text 'ProDesc'
    $script:Window.FindName('ExtremeTitle').Text = Get-Text 'ExtremeTitle'
    $script:Window.FindName('ExtremeDesc').Text = Get-Text 'ExtremeDesc'
    $script:Window.FindName('BtnRunCore').Content = Get-Text 'RunCore'
    $script:Window.FindName('BtnRunPro').Content = Get-Text 'RunPro'
    $script:Window.FindName('BtnRunExtreme').Content = Get-Text 'RunExtreme'
    $script:Window.FindName('ReportTitle').Text = Get-Text 'ReportTitle'
    $script:Window.FindName('LogTitle').Text = Get-Text 'LogTitle'
    $script:Window.FindName('StatusTitle').Text = Get-Text 'StatusTitle'
    $script:Window.FindName('StatusText').Text = Get-Text 'StatusText'
    if (-not $script:ReportBox.Text -or $script:ReportBox.Text -eq 'Ready') { $script:ReportBox.Text = Get-Text 'Ready' }
}

$script:Window.FindName('BtnTR').Add_Click({ Set-Language 'tr' })
$script:Window.FindName('BtnEN').Add_Click({ Set-Language 'en' })
$script:Window.FindName('BtnAnalyze').Add_Click({
    $report = Get-HardwareReport
    Set-Report $report
    Write-Log 'Read-only hardware analysis completed.'
})
$script:Window.FindName('BtnCore').Add_Click({ Invoke-CorePackage })
$script:Window.FindName('BtnRunCore').Add_Click({ Invoke-CorePackage })
$script:Window.FindName('BtnPro').Add_Click({ Invoke-ProPackage })
$script:Window.FindName('BtnRunPro').Add_Click({ Invoke-ProPackage })
$script:Window.FindName('BtnExtreme').Add_Click({ Invoke-ExtremePackage })
$script:Window.FindName('BtnRunExtreme').Add_Click({ Invoke-ExtremePackage })
$script:Window.FindName('BtnRestore').Add_Click({ Invoke-RestoreAll })

Set-Language $script:Lang
$script:ReportBox.Text = Get-Text 'Ready'
if (Test-Path -LiteralPath $script:LogPath) {
    try { $script:LogBox.Text = (Get-Content -LiteralPath $script:LogPath -Tail 120 -ErrorAction Stop) -join [Environment]::NewLine } catch { }
}
Write-Log ("{0} v{1} started. Existing backup entries: {2}" -f $AppName, $AppVersion, @($script:State.Entries).Count)
$script:Window.Add_Closed({ try { Save-State } catch { } })
$null = $script:Window.ShowDialog()
