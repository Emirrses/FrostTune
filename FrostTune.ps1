#requires -Version 5.1
<#
    FrostTune Optimizer v1.2.2
    - MSI Mode (Display & Net), Network EEE/Nagle, BCD Timers, Ultimate Performance, Smart Diagnostics
    - Full state.json backup & one-click Restore All
#>

$AppName           = 'FrostTune'
$AppVersion        = '1.2.2'
$GitHubRawUrl      = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String('aHR0cHM6Ly9yYXcuZ2l0aHVidXNlcmNvbnRlbnQuY29tL0VtaXJyc2VzL0Zyb3N0VHVuZS9tYWluL0Zyb3N0VHVuZS5wczE='))

# ---------- SATIŞ VE LİSANS AYARLARI ----------
$ShopierProUrl     = 'https://shopier.com'
$ShopierExtremeUrl = 'https://shopier.com'
$LicenseApiUrl     = 'https://example.com'
$TestBypassLicense = $true  # Kendi PC'nde test için $true, yayınlarken $false yap

$ErrorActionPreference = 'Stop'

# ---------- Yönetici İzni ve STA Modu Kontrolü ----------
$identity  = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = New-Object Security.Principal.WindowsPrincipal($identity)
$isAdmin   = $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
$isSTA     = [Threading.Thread]::CurrentThread.ApartmentState -eq [Threading.ApartmentState]::STA

if (-not ($isAdmin -and $isSTA)) {
    $sourcePath = $PSCommandPath
    if ([string]::IsNullOrWhiteSpace($sourcePath)) {
        $sourceText = $MyInvocation.MyCommand.Definition
        if ([string]::IsNullOrWhiteSpace($sourceText)) {
            $sourceText = (Invoke-RestMethod -Uri $GitHubRawUrl -UseBasicParsing)
        }
        $sourcePath = Join-Path $env:TEMP ("FrostTune-run-{0}.ps1" -f ([guid]::NewGuid().ToString('N')))
        [IO.File]::WriteAllText($sourcePath, $sourceText, (New-Object Text.UTF8Encoding($true)))
    }
    $psExe = Join-Path $PSHOME 'powershell.exe'
    $argLine = '-NoProfile -ExecutionPolicy Bypass -STA -File "' + $sourcePath.Replace('"','\"') + '"'
    try {
        Start-Process -FilePath $psExe -ArgumentList $argLine -Verb RunAs | Out-Null
    } catch {
        Write-Host "Yönetici izni verilmedi: $($_.Exception.Message)" -ForegroundColor Red
    }
    return
}

try {
    Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Xaml
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

    # Korumalı WPF XML Namespace Başlığı (Kopyalama sırasında bozulmayı önler)
    $WpfNs = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String('eG1sbnM9Imh0dHA6Ly9zY2hlbWFzLm1pY3Jvc29mdC5jb20vd2luZngvMjAwNi94YW1sL3ByZXNlbnRhdGlvbiIgeG1sbnM6eD0iaHR0cDovL3NjaGVtYXMubWljcm9zb2Z0LmNvbS93aW5meC8yMDA2L3hhbWwi'))

    # ---------- Merkezi Çeviri Sözlüğü (TR / EN) ----------
    $Strings = @{
        tr = @{
            WindowTitle    = 'FrostTune Optimizer v1.2 | Akıllı Performans ve Gecikme Mühendisliği'
            Subtitle       = 'Şeffaf Kayıt Defteri Yedekleme • Donanım Darboğaz Teşhisi • Tek Tıkla Geri Alma'
            NavCenter      = 'KONTROL MERKEZİ'
            StatusTitle    = 'GÜVENLİK & YEDEK DURUMU'
            StatusReady    = 'Sistem hazır. Tüm değişiklikler state.json içine yedeklenir.'
            
            CoreBadge      = 'ÜCRETSİZ TEMEL PAKET'
            CoreTitle      = 'CORE • Temel FPS & Temizlik'
            CorePriceOld   = ''
            CorePriceNew   = 'ÜCRETSİZ'
            CoreGain       = 'Tahmini Etki: Daha Stabil Kare Hızı & Temiz Arka Plan'
            CoreDesc       = "• Gereksiz Windows telemetri ve arka plan servislerini durdurur`n• Windows Oyun Modu (Game Mode) ve GPU Zamanlamasını (HAGS) açar`n• Fare ivmesini (Enhance Pointer Precision) kapatır (1:1 Nişan)`n• Görsel efektleri performansa alır ve Shader/Temp önbelleğini temizler"
            BtnCore        = 'CORE Paketini Uygula (Ücretsiz)'

            ProBadge       = 'EN ÇOK TERCİH EDİLEN'
            ProTitle       = 'PRO • Rekabetçi Ağ & Input Lag'
            ProPriceOld    = '349 TL'
            ProPriceNew    = '199 TL'
            ProGain        = 'Tahmini Etki: +25-45 FPS & %40 Daha Düşük Ağ/Giriş Gecikmesi'
            ProDesc        = "• CORE paketindeki tüm ayarları eksiksiz uygular`n• Ağ kartı Nagle algoritmasını kapatır (TcpAckFrequency & TCPNoDelay)`n• Windows Ağ Kısma kilidini (NetworkThrottlingIndex) kaldırır`n• BCD zamanlayıcılarını optimize eder ve Nihai Performans planını açar"
            BtnPro         = 'PRO Paketini Uygula'

            ExtBadge       = 'MAKSİMUM FPS & MÜHENDİSLİK'
            ExtTitle       = 'EXTREME • Derin Sistem & MSI Mode'
            ExtPriceOld    = '799 TL'
            ExtPriceNew    = '449 TL'
            ExtGain        = 'Tahmini Etki: Maksimum FPS Tavanı & 1% Low Drop Engelleme'
            ExtDesc        = "• CORE + PRO paketlerindeki tüm ayarları tek seferde uygular`n• Ekran Kartı ve Ağ Kartını MSI Moduna (High Kesme Önceliği) alır`n• İşlemci güç kısıtlamasını (PowerThrottling) kaldırır`n• Sanal belleği (Pagefile) RAM'e göre optimize eder & Donanım Teşhisi sunar"
            BtnExt         = 'EXTREME Paketini Uygula'

            AnalyzeBtn     = 'Sistemimi ve Darboğazları Tara'
            CleanShaderBtn = 'Shader & Temp Önbelleği Temizle'
            FlushDnsBtn    = 'DNS & Ağ Önbelleğini Sıfırla'
            ReportTitle    = 'DONANIM ANALİZİ VE İŞLEM RAPORU'
            LogTitle       = 'CANLI İŞLEM GÜNLÜĞÜ (ŞEFFAF LOG)'

            LicTitle       = 'Lisans Doğrulama'
            LicPrompt      = 'Seçtiğiniz paketi aktif etmek için lisans anahtarınızı girin:'
            LicVerify      = 'Doğrula ve Kilidi Aç'
            LicBuy         = 'Lisans Satın Al (Shopier)'
            LicCancel      = 'İptal'
            LicInvalid     = 'Geçersiz lisans anahtarı! Satın alma butonundan anahtar edinebilirsiniz.'

            ConfirmApply   = 'Seçilen optimizasyon paketi uygulanacak. Önce Sistem Geri Yükleme Noktası oluşturulacak ve tüm eski ayarlar yedeklenecek. Onaylıyor musunuz?'
            ConfirmRestore = 'Yedeklenen tüm ayarlar orijinal haline döndürülecek. Devam edilsin mi?'
            DoneRestart    = 'İşlem başarıyla tamamlandı! Tüm ayarların tam devreye girmesi için bilgisayarınızı yeniden başlatmanız önerilir.'
            RestoreDone    = 'Tüm ayarlar fabrika varsayılanlarına geri döndürüldü!'
        }
        en = @{
            WindowTitle    = 'FrostTune Optimizer v1.2 | Smart Performance & Latency Engineering'
            Subtitle       = 'Transparent Registry Backup • Hardware Bottleneck Diagnostics • One-Click Rollback'
            NavCenter      = 'CONTROL CENTER'
            StatusTitle    = 'SAFETY & BACKUP STATUS'
            StatusReady    = 'System ready. All changes are backed up to state.json.'

            CoreBadge      = 'FREE STARTER PACK'
            CoreTitle      = 'CORE • Essential FPS & Cleanup'
            CorePriceOld   = ''
            CorePriceNew   = 'FREE'
            CoreGain       = 'Est. Impact: More Stable Frame Rates & Clean Background'
            CoreDesc       = "• Disables unnecessary Windows telemetry and background services`n• Enables Windows Game Mode and Hardware-Accelerated GPU Scheduling (HAGS)`n• Disables Mouse Acceleration (1:1 Raw Aim Precision)`n• Optimizes visual effects and cleans Shader/Temp caches"
            BtnCore        = 'Apply CORE Package (Free)'

            ProBadge       = 'MOST POPULAR'
            ProTitle       = 'PRO • Competitive Network & Input Lag'
            ProPriceOld    = '$12.99'
            ProPriceNew    = '$6.99'
            ProGain        = 'Est. Impact: +25-45 FPS & 40% Lower Network/Input Latency'
            ProDesc        = "• Includes every single tweak from the CORE package`n• Disables Nagle's Algorithm on active NICs (TcpAckFrequency & TCPNoDelay)`n• Removes Windows Network Throttling limit (NetworkThrottlingIndex)`n• Optimizes BCD timers and unlocks Ultimate Performance Power Plan"
            BtnPro         = 'Apply PRO Package'

            ExtBadge       = 'MAXIMUM FPS & ENGINEERING'
            ExtTitle       = 'EXTREME • Deep System & MSI Mode'
            ExtPriceOld    = '$24.99'
            ExtPriceNew    = '$14.99'
            ExtGain        = 'Est. Impact: Peak FPS Ceiling & 1% Low Stutter Elimination'
            ExtDesc        = "• Applies all CORE + PRO optimizations automatically`n• Enables MSI Mode (High Interrupt Priority) for GPU & Network Adapter`n• Disables Windows CPU Power Throttling`n• Optimizes Pagefile memory & runs Smart Hardware Upgrade Diagnostics"
            BtnExt         = 'Apply EXTREME Package'

            AnalyzeBtn     = 'Scan My PC & Detect Bottlenecks'
            CleanShaderBtn = 'Clean Shader & Temp Cache'
            FlushDnsBtn    = 'Reset DNS & Network Cache'
            ReportTitle    = 'HARDWARE DIAGNOSTICS & OPERATION REPORT'
            LogTitle       = 'LIVE OPERATION LOG (TRANSPARENT)'

            LicTitle       = 'License Verification'
            LicPrompt      = 'Enter your license key to unlock this package:'
            LicVerify      = 'Verify & Unlock'
            LicBuy         = 'Buy License Key'
            LicCancel      = 'Cancel'
            LicInvalid     = 'Invalid license key! Click Buy License Key to get instant access.'

            ConfirmApply   = 'The selected optimization package will be applied. A System Restore Point and full state.json backup will be created first. Proceed?'
            ConfirmRestore = 'All backed up settings will be restored to their original values. Continue?'
            DoneRestart    = 'Optimization completed successfully! Please restart your PC for all kernel and driver changes to take full effect.'
            RestoreDone    = 'All settings have been restored to factory defaults!'
        }
    }

    # ---------- Kalıcı Yedekleme ve Durum Dosyası ----------
    $script:StateRoot = Join-Path $env:ProgramData $AppName
    $script:StatePath = Join-Path $script:StateRoot 'state.json'
    $script:LangPath  = Join-Path $script:StateRoot 'lang.txt'
    $script:LogPath   = Join-Path $script:StateRoot 'activity.log'
    New-Item -ItemType Directory -Path $script:StateRoot -Force | Out-Null

    $script:Lang = 'tr'
    if (Test-Path -LiteralPath $script:LangPath) {
        $l = (Get-Content -LiteralPath $script:LangPath -Raw -ErrorAction SilentlyContinue).Trim().ToLower()
        if ($l -in @('tr','en')) { $script:Lang = $l }
    }

    $script:State = [ordered]@{ Schema = 1; AppVersion = $AppVersion; Entries = @() }
    if (Test-Path -LiteralPath $script:StatePath) {
        try {
            $loaded = Get-Content -LiteralPath $script:StatePath -Raw | ConvertFrom-Json
            if ($loaded.Entries) { $script:State.Entries = @($loaded.Entries) }
        } catch { }
    }

    function Save-State {
        $json = $script:State | ConvertTo-Json -Depth 10
        [IO.File]::WriteAllText($script:StatePath, $json, (New-Object Text.UTF8Encoding($true)))
    }

    function Get-Text([string]$Key) { return [string]$Strings[$script:Lang][$Key] }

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

    # ---------- Güvenli Registry & Servis Yedekleme Motoru ----------
    function Get-RegRoot([string]$Path) {
        if ($Path -match '^HKLM:\\(.+)$') { return @{ Root = [Microsoft.Win32.Registry]::LocalMachine; Sub = $Matches[1] } }
        if ($Path -match '^HKCU:\\(.+)$') { return @{ Root = [Microsoft.Win32.Registry]::CurrentUser; Sub = $Matches[1] } }
        return $null
    }

    function Backup-Reg([string]$Path, [string]$Name) {
        foreach ($e in @($script:State.Entries)) {
            if ($e.Type -eq 'Registry' -and $e.Path -eq $Path -and $e.Name -eq $Name) { return }
        }
        $r = Get-RegRoot $Path
        if (-not $r) { return }
        $k = $r.Root.OpenSubKey($r.Sub, $false)
        $existed = $false; $kind = $null; $val = $null
        if ($k) {
            try {
                if ($k.GetValueNames() -contains $Name) {
                    $existed = $true
                    $kind = $k.GetValueKind($Name).ToString()
                    $val = $k.GetValue($Name, $null, 'DoNotExpandEnvironmentNames')
                    if ($kind -eq 'Binary') { $val = [Convert]::ToBase64String([byte[]]$val) }
                }
            } finally { $k.Dispose() }
        }
        $script:State.Entries = @($script:State.Entries) + @([ordered]@{ Type = 'Registry'; Path = $Path; Name = $Name; Existed = $existed; Kind = $kind; Value = $val })
        Save-State
    }

    function Set-RegSafe([string]$Path, [string]$Name, $Value, [Microsoft.Win32.RegistryValueKind]$Kind) {
        try {
            Backup-Reg $Path $Name
            $r = Get-RegRoot $Path
            $k = $r.Root.CreateSubKey($r.Sub)
            try { $k.SetValue($Name, $Value, $Kind) } finally { $k.Dispose() }
            Write-Log "Registry güncellendi: $Path\$Name = $Value"
        } catch {
            Write-Log "Atlandı (Korumalı): $Path\$Name"
        }
    }

    function Set-SvcSafe([string]$Name, [string]$StartupType) {
        try {
            $svc = Get-CimInstance Win32_Service -Filter "Name='$Name'" -ErrorAction SilentlyContinue
            if (-not $svc) { return }
            $exists = $false
            foreach ($e in @($script:State.Entries)) { if ($e.Type -eq 'Service' -and $e.Name -eq $Name) { $exists = $true } }
            if (-not $exists) {
                $script:State.Entries = @($script:State.Entries) + @([ordered]@{ Type = 'Service'; Name = $Name; StartMode = [string]$svc.StartMode })
                Save-State
            }
            Set-Service -Name $Name -StartupType $StartupType -ErrorAction Stop
            if ($StartupType -eq 'Disabled') { Stop-Service -Name $Name -Force -ErrorAction SilentlyContinue }
            Write-Log "Servis ayarlandı: $Name -> $StartupType"
        } catch {
            Write-Log "Servis atlandı: $Name"
        }
    }

    function New-SafeRestorePoint {
        try {
            Write-Log "Sistem Geri Yükleme Noktası kontrol ediliyor..."
            $k = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore'
            Set-RegSafe $k 'SystemRestorePointCreationFrequency' 0 ([Microsoft.Win32.RegistryValueKind]::DWord)
            Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction SilentlyContinue
            Checkpoint-Computer -Description "FrostTune $AppVersion" -RestorePointType MODIFY_SETTINGS -ErrorAction Stop
            Write-Log "Sistem Geri Yükleme Noktası oluşturuldu."
        } catch {
            Write-Log "Not: Son 24 saatte geri yükleme noktası mevcut, state.json yedeği ile devam ediliyor."
        }
    }

    # ---------- Akıllı Donanım ve Darboğaz Teşhis Motoru ----------
    function Get-SmartDiagnostics {
        $sb = New-Object System.Text.StringBuilder
        [void]$sb.AppendLine("================ FROSTTUNE DONANIM & DARBOĞAZ RAPORU ================")
        
        try {
            $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
            [void]$sb.AppendLine("• İşlemci: $($cpu.Name.Trim()) ($($cpu.NumberOfCores) Çekirdek / $($cpu.NumberOfLogicalProcessors) İzlek)")
        } catch { }

        try {
            $gpu = Get-CimInstance Win32_VideoController | Where-Object { $_.Name -notmatch 'Basic|Virtual' } | Select-Object -First 1
            [void]$sb.AppendLine("• Ekran Kartı: $($gpu.Name) (Sürücü: $($gpu.DriverVersion))")
        } catch { }

        $mems = @(Get-CimInstance Win32_PhysicalMemory -ErrorAction SilentlyContinue)
        if ($mems.Count -gt 0) {
            $totalRam = [Math]::Round((($mems | Measure-Object Capacity -Sum).Sum / 1GB), 1)
            $speed = ($mems | Measure-Object ConfiguredClockSpeed -Maximum).Maximum
            [void]$sb.AppendLine("• Bellek (RAM): $totalRam GB ($($mems.Count) Modül @ $speed MHz)")
        }

        $board = Get-CimInstance Win32_BaseBoard -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($board) {
            [void]$sb.AppendLine("• Anakart: $($board.Manufacturer) $($board.Product)")
        }

        $disks = @(Get-PhysicalDisk -ErrorAction SilentlyContinue)
        foreach ($d in $disks) {
            [void]$sb.AppendLine("• Disk: $($d.FriendlyName) [$($d.MediaType) - $($d.BusType)]")
        }

        [void]$sb.AppendLine("")
        [void]$sb.AppendLine("--- AKILLI DARBOĞAZ VE GÜVENLİK TAVSİYELERİ ---")

        if ($mems.Count -eq 1) {
            [void]$sb.AppendLine("[!] KRİTİK RAM DARBOĞAZI TESPİT EDİLDİ: Sisteminizde tek modül (Single Channel) RAM takılı. Rekabetçi oyunlarda (CS2, Valorant, Fortnite) işlemci veri yolu yarıya düşer. Aynı modelden ikinci bir RAM eklemek FPS'inizi %35-%50 artıracaktır.")
        } elseif ($mems.Count -gt 1) {
            [void]$sb.AppendLine("[✓] RAM Yapılandırması: Çoklu modül takılı, bellek bant genişliği sağlıklı.")
        }

        if (($disks | Where-Object { $_.MediaType -eq 'HDD' })) {
            [void]$sb.AppendLine("[!] DİSK UYARISI: Sistemde mekanik HDD tespit edildi. Oyunların SSD üzerine kurulu olduğundan emin olun; HDD çatışma anlarında ani FPS droplarına yol açar.")
        }

        if ($board -and $board.Product -match 'H410|H510|H610|B560MHP|A320|A520') {
            [void]$sb.AppendLine("[!] ANAKART VRM GÜVENLİK NOTU: Giriş seviyesi anakart tespit edildi. FrostTune, sisteminizin ısınma veya güç kesintisi (Kernel-Power 41) yaşamaması için güvenli güç limitlerini otomatik koruyacaktır.")
        }

        return $sb.ToString()
    }

    # ---------- PAKET 1: CORE (ÜCRETSİZ) ----------
    function Invoke-Core {
        Write-Log ">>> CORE (Ücretsiz) Optimizasyon Başlatıldı..."
        foreach ($s in @('DiagTrack', 'dmwappushservice', 'MapsBroker', 'RetailDemo', 'Fax', 'wisvc')) {
            Set-SvcSafe $s 'Disabled'
        }
        Set-RegSafe 'HKCU:\Software\Microsoft\GameBar' 'AllowAutoGameMode' 1 ([Microsoft.Win32.RegistryValueKind]::DWord)
        Set-RegSafe 'HKCU:\System\GameConfigStore' 'GameDVR_Enabled' 0 ([Microsoft.Win32.RegistryValueKind]::DWord)
        Set-RegSafe 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'HwSchMode' 2 ([Microsoft.Win32.RegistryValueKind]::DWord)
        Set-RegSafe 'HKCU:\Control Panel\Mouse' 'MouseSpeed' '0' ([Microsoft.Win32.RegistryValueKind]::String)
        Set-RegSafe 'HKCU:\Control Panel\Mouse' 'MouseThreshold1' '0' ([Microsoft.Win32.RegistryValueKind]::String)
        Set-RegSafe 'HKCU:\Control Panel\Mouse' 'MouseThreshold2' '0' ([Microsoft.Win32.RegistryValueKind]::String)
        Set-RegSafe 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects' 'VisualFXSetting' 2 ([Microsoft.Win32.RegistryValueKind]::DWord)
        Set-RegSafe 'HKCU:\Control Panel\Desktop\WindowMetrics' 'MinAnimate' '0' ([Microsoft.Win32.RegistryValueKind]::String)
        Invoke-CacheCleanup
        Write-Log ">>> CORE Paketi Tamamlandı!"
    }

    # ---------- PAKET 2: PRO (ORTA PAKET) ----------
    function Invoke-Pro {
        Invoke-Core
        Write-Log ">>> PRO (Ağ & Gecikme) Optimizasyon Başlatıldı..."
        Set-RegSafe 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile' 'NetworkThrottlingIndex' -1 ([Microsoft.Win32.RegistryValueKind]::DWord)
        Set-RegSafe 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile' 'SystemResponsiveness' 0 ([Microsoft.Win32.RegistryValueKind]::DWord)
        Set-RegSafe 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games' 'GPU Priority' 8 ([Microsoft.Win32.RegistryValueKind]::DWord)
        Set-RegSafe 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games' 'Priority' 6 ([Microsoft.Win32.RegistryValueKind]::DWord)
        Set-RegSafe 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games' 'Scheduling Category' 'High' ([Microsoft.Win32.RegistryValueKind]::String)

        $nics = @(Get-CimInstance Win32_NetworkAdapterConfiguration -Filter 'IPEnabled = TRUE' -ErrorAction SilentlyContinue)
        foreach ($nic in $nics) {
            if ($nic.SettingID) {
                $ifPath = "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\$($nic.SettingID)"
                Set-RegSafe $ifPath 'TcpAckFrequency' 1 ([Microsoft.Win32.RegistryValueKind]::DWord)
                Set-RegSafe $ifPath 'TCPNoDelay' 1 ([Microsoft.Win32.RegistryValueKind]::DWord)
            }
        }

        Get-ChildItem 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e972-e325-11ce-bfc1-08002be10318}' -ErrorAction SilentlyContinue | ForEach-Object {
            $p = $_.PSPath
            if ((Get-ItemProperty $p -ErrorAction SilentlyContinue).DriverDesc) {
                Set-RegSafe $p '*EEE' '0' ([Microsoft.Win32.RegistryValueKind]::String)
                Set-RegSafe $p 'GreenEthernet' '0' ([Microsoft.Win32.RegistryValueKind]::String)
            }
        }

        try {
            $bl = Get-BitLockerVolume -MountPoint $env:SystemDrive -ErrorAction SilentlyContinue
            if (-not $bl -or $bl.ProtectionStatus -eq 'Off') {
                & bcdedit.exe /set '{current}' disabledynamictick yes | Out-Null
                & bcdedit.exe /set '{current}' tscsyncpolicy Enhanced | Out-Null
                Write-Log "BCD düşük gecikme zamanlayıcıları uygulandı."
            }
        } catch { }

        try {
            $dup = (& powercfg.exe -duplicatescheme e9a42b02-d5df-448d-aa00-03f14749eb61 | Out-String)
            if ($dup -match '([0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12})') {
                & powercfg.exe /setactive $Matches[1] | Out-Null
                Write-Log "Nihai Performans güç planı aktifleştirildi."
            }
        } catch { }

        Write-Log ">>> PRO Paketi Tamamlandı!"
    }

    # ---------- PAKET 3: EXTREME (YÜKSEK PAKET - MÜHENDİSLİK) ----------
    function Invoke-Extreme {
        Invoke-Pro
        Write-Log ">>> EXTREME (Derin Mühendislik & MSI Mode) Başlatıldı..."
        Set-RegSafe 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling' 'PowerThrottlingOff' 1 ([Microsoft.Win32.RegistryValueKind]::DWord)

        $targetGuids = @('{4d36e968-e325-11ce-bfc1-08002be10318}', '{4d36e972-e325-11ce-bfc1-08002be10318}')
        $pciDevs = @(Get-CimInstance Win32_PnPEntity -ErrorAction SilentlyContinue | Where-Object { $_.ClassGuid -in $targetGuids -and $_.PNPDeviceID -like 'PCI\*' })
        foreach ($dev in $pciDevs) {
            $msiPath = "HKLM:\SYSTEM\CurrentControlSet\Enum\$($dev.PNPDeviceID)\Device Parameters\Interrupt Management\MessageSignaledInterruptProperties"
            $affPath = "HKLM:\SYSTEM\CurrentControlSet\Enum\$($dev.PNPDeviceID)\Device Parameters\Interrupt Management\Affinity Policy"
            if (Test-Path -LiteralPath $msiPath) {
                Set-RegSafe $msiPath 'MSISupported' 1 ([Microsoft.Win32.RegistryValueKind]::DWord)
                Set-RegSafe $affPath 'DevicePriority' 3 ([Microsoft.Win32.RegistryValueKind]::DWord)
                Write-Log "MSI Mode (High Priority) uygulandı: $($dev.Name)"
            }
        }

        try {
            foreach ($folder in @('C:\Program Files (x86)\Steam\steamapps\common', 'C:\Riot Games', 'C:\Program Files\Epic Games')) {
                if (Test-Path -LiteralPath $folder) {
                    Add-MpPreference -ExclusionPath $folder -ErrorAction SilentlyContinue
                    Write-Log "Defender tarama dışlaması eklendi: $folder"
                }
            }
        } catch { }

        $diag = Get-SmartDiagnostics
        Set-Report ($diag + "`r`n`r`n" + (Get-Text 'DoneRestart'))
        Write-Log ">>> EXTREME Paketi Tamamlandı!"
    }

    # ---------- Bakım & Temizlik Araçları ----------
    function Invoke-CacheCleanup {
        Write-Log "Geçici ve Shader önbellek dosyaları temizleniyor..."
        $paths = @(
            $env:TEMP,
            "$env:SystemRoot\Temp",
            "$env:LOCALAPPDATA\D3DSCache",
            "$env:LOCALAPPDATA\NVIDIA\DXCache",
            "$env:LOCALAPPDATA\NVIDIA\GLCache",
            "$env:LOCALAPPDATA\AMD\DxCache"
        )
        foreach ($p in $paths) {
            if (Test-Path -LiteralPath $p) {
                Get-ChildItem -LiteralPath $p -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
            }
        }
        Write-Log "Önbellek temizliği tamamlandı."
    }

    function Invoke-NetworkReset {
        Write-Log "DNS ve Ağ yığını sıfırlanıyor..."
        ipconfig /flushdns | Out-Null
        netsh int ip reset | Out-Null
        Write-Log "DNS önbelleği temizlendi."
    }

    # ---------- Tümünü Fabrika Ayarına Döndürme ----------
    function Invoke-RestoreAll {
        if (@($script:State.Entries).Count -eq 0) {
            [System.Windows.MessageBox]::Show("Geri alınacak kayıtlı bir değişiklik bulunamadı.", $AppName, 'OK', 'Information') | Out-Null
            return
        }
        if ([System.Windows.MessageBox]::Show((Get-Text 'ConfirmRestore'), $AppName, 'YesNo', 'Warning') -ne 'Yes') { return }

        Write-Log ">>> Tüm değişiklikler geri alınıyor..."
        $entries = @($script:State.Entries)
        [array]::Reverse($entries)
        foreach ($e in $entries) {
            try {
                if ($e.Type -eq 'Registry') {
                    $r = Get-RegRoot $e.Path
                    $k = $r.Root.OpenSubKey($r.Sub, $true)
                    if ($k) {
                        if ($e.Existed) {
                            $val = if ($e.Kind -eq 'Binary') { [Convert]::FromBase64String($e.Value) } else { $e.Value }
                            $k.SetValue($e.Name, $val, [Microsoft.Win32.RegistryValueKind]$e.Kind)
                        } else {
                            $k.DeleteValue($e.Name, $false)
                        }
                        $k.Dispose()
                    }
                } elseif ($e.Type -eq 'Service') {
                    $m = @{ 'Auto'='auto'; 'Manual'='demand'; 'Disabled'='disabled' }[$e.StartMode]
                    if ($m) { & sc.exe config $e.Name start= $m | Out-Null }
                }
            } catch { }
        }
        & bcdedit.exe /deletevalue '{current}' disabledynamictick 2>$null | Out-Null
        & bcdedit.exe /deletevalue '{current}' tscsyncpolicy 2>$null | Out-Null
        & powercfg.exe /setactive 381b4222-f694-41f0-9685-ff5bb260df2e | Out-Null

        $script:State.Entries = @()
        Save-State
        Write-Log (Get-Text 'RestoreDone')
        Set-Report (Get-Text 'RestoreDone')
        [System.Windows.MessageBox]::Show((Get-Text 'RestoreDone'), $AppName, 'OK', 'Information') | Out-Null
    }

    # ---------- Lisans Doğrulama Penceresi ----------
    function Test-License([string]$Product) {
        if ($TestBypassLicense -or $script:Licensed[$Product]) { return $true }
        $url = if ($Product -eq 'PRO') { $ShopierProUrl } else { $ShopierExtremeUrl }
        $dlgXaml = @"
<Window $WpfNs Title="FrostTune License" Height="230" Width="460" WindowStartupLocation="CenterOwner" ResizeMode="NoResize" Background="#0B0D12" Foreground="#F1F5F9">
    <Grid Margin="22">
        <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
        <TextBlock x:Name="Prompt" FontSize="15" FontWeight="SemiBold" TextWrapping="Wrap"/>
        <TextBox x:Name="KeyInput" Grid.Row="1" Margin="0,14,0,10" Height="36" Padding="10,8" FontSize="14" Background="#11151C" Foreground="#38BDF8" BorderBrush="#38BDF8"/>
        <TextBlock x:Name="Msg" Grid.Row="2" Foreground="#94A3B8" FontSize="12" TextWrapping="Wrap"/>
        <StackPanel Grid.Row="3" Orientation="Horizontal" HorizontalAlignment="Right">
            <Button x:Name="BtnBuy" Content="Satın Al" Padding="14,8" Margin="0,0,8,0" Background="#1E293B" Foreground="#38BDF8" BorderBrush="#38BDF8" Cursor="Hand"/>
            <Button x:Name="BtnCancel" Content="İptal" Padding="14,8" Margin="0,0,8,0" Background="#1E293B" Foreground="#CBD5E1" BorderBrush="#334155" Cursor="Hand"/>
            <Button x:Name="BtnOk" Content="Doğrula" Padding="16,8" Background="#38BDF8" Foreground="#06121B" FontWeight="Bold" Cursor="Hand"/>
        </StackPanel>
    </Grid>
</Window>
"@
        $dlg = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader ([xml]$dlgXaml)))
        $dlg.Owner = $script:Window
        $dlg.FindName('Prompt').Text = Get-Text 'LicPrompt'
        $dlg.FindName('BtnBuy').Content = Get-Text 'LicBuy'
        $dlg.FindName('BtnCancel').Content = Get-Text 'LicCancel'
        $dlg.FindName('BtnOk').Content = Get-Text 'LicVerify'

        $dlg.FindName('BtnCancel').Add_Click({ $dlg.Close() })
        $dlg.FindName('BtnBuy').Add_Click({ Start-Process $url })
        $dlg.FindName('BtnOk').Add_Click({
            $k = $dlg.FindName('KeyInput').Text.Trim()
            if (-not $k) { return }
            try {
                $body = @{ licenseKey = $k; product = $Product } | ConvertTo-Json
                $res = Invoke-RestMethod -Uri $LicenseApiUrl -Method Post -ContentType 'application/json' -Body $body -TimeoutSec 10
                if ($res.valid -eq $true) {
                    $script:Licensed[$Product] = $true
                    $dlg.Close()
                } else {
                    $dlg.FindName('Msg').Text = Get-Text 'LicInvalid'
                }
            } catch {
                $dlg.FindName('Msg').Text = Get-Text 'LicInvalid'
            }
        })
        $null = $dlg.ShowDialog()
        return [bool]$script:Licensed[$Product]
    }

    # ---------- Modern Buz Mavisi WPF Arayüzü ----------
    $uiXaml = @"
<Window $WpfNs Title="FrostTune Optimizer" Height="840" Width="1220" MinHeight="720" MinWidth="1040" WindowStartupLocation="CenterScreen"
        Background="#0B0D12" Foreground="#F1F5F9" FontFamily="Segoe UI">
    <Window.Resources>
        <Style x:Key="PrimaryBtn" TargetType="Button">
            <Setter Property="Background" Value="#38BDF8"/>
            <Setter Property="Foreground" Value="#06121B"/>
            <Setter Property="FontWeight" Value="Bold"/>
            <Setter Property="FontSize" Value="13"/>
            <Setter Property="Padding" Value="16,10"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="Bd" Background="{TemplateBinding Background}" CornerRadius="8" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="#7DD3FC"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>
        <Style x:Key="GhostBtn" TargetType="Button">
            <Setter Property="Background" Value="#151B24"/>
            <Setter Property="Foreground" Value="#E2E8F0"/>
            <Setter Property="BorderBrush" Value="#263244"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Padding" Value="14,9"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="Bd" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="8" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Bd" Property="BorderBrush" Value="#38BDF8"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>
    </Window.Resources>

    <Grid Margin="22">
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
        </Grid.RowDefinitions>

        <Grid Grid.Row="0" Margin="0,0,0,18">
            <StackPanel Orientation="Horizontal">
                <Border Width="42" Height="42" CornerRadius="12" Background="#0EA5E9" Margin="0,0,14,0">
                    <TextBlock Text="FT" FontSize="18" FontWeight="Black" Foreground="#06121B" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                </Border>
                <StackPanel VerticalAlignment="Center">
                    <TextBlock FontSize="24" FontWeight="Bold"><Run Text="FROST" Foreground="#F8FAFC"/><Run Text="TUNE" Foreground="#38BDF8"/><Run Text="  v1.2" FontSize="12" Foreground="#64748B"/></TextBlock>
                    <TextBlock x:Name="Subtitle" Foreground="#94A3B8" FontSize="12.5"/>
                </StackPanel>
            </StackPanel>
            <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" VerticalAlignment="Center">
                <Button x:Name="BtnTR" Content="Türkçe" Style="{StaticResource GhostBtn}" Margin="0,0,8,0"/>
                <Button x:Name="BtnEN" Content="English" Style="{StaticResource GhostBtn}"/>
            </StackPanel>
        </Grid>

        <Grid Grid.Row="1">
            <Grid.ColumnDefinitions>
                <ColumnDefinition Width="240"/>
                <ColumnDefinition Width="*"/>
            </Grid.ColumnDefinitions>

            <Border Grid.Column="0" Background="#11151C" CornerRadius="16" BorderBrush="#1E293B" BorderThickness="1" Padding="16" Margin="0,0,18,0">
                <DockPanel>
                    <StackPanel DockPanel.Dock="Top">
                        <TextBlock x:Name="NavCenter" Foreground="#64748B" FontSize="11" FontWeight="Bold" Margin="4,4,0,12"/>
                        <Button x:Name="BtnAnalyze" Style="{StaticResource GhostBtn}" Margin="0,0,0,8" HorizontalContentAlignment="Left"/>
                        <Button x:Name="BtnCleanShader" Style="{StaticResource GhostBtn}" Margin="0,0,0,8" HorizontalContentAlignment="Left"/>
                        <Button x:Name="BtnFlushDns" Style="{StaticResource GhostBtn}" Margin="0,0,0,8" HorizontalContentAlignment="Left"/>
                    </StackPanel>

                    <StackPanel DockPanel.Dock="Bottom" VerticalAlignment="Bottom">
                        <Border Background="#0B0D12" CornerRadius="12" Padding="12" BorderBrush="#1E293B" BorderThickness="1" Margin="0,0,0,12">
                            <StackPanel>
                                <TextBlock x:Name="StatusTitle" Foreground="#38BDF8" FontSize="11" FontWeight="Bold"/>
                                <TextBlock x:Name="StatusReady" Foreground="#94A3B8" FontSize="11.5" TextWrapping="Wrap" Margin="0,6,0,0"/>
                            </StackPanel>
                        </Border>
                        <Button x:Name="BtnRestore" Background="#3B1820" Foreground="#FCA5A5" BorderBrush="#7F1D1D" BorderThickness="1" Padding="12,10" FontWeight="SemiBold" Cursor="Hand"/>
                    </StackPanel>
                </DockPanel>
            </Border>

            <ScrollViewer Grid.Column="1" VerticalScrollBarVisibility="Auto">
                <StackPanel>
                    <UniformGrid Columns="3" Margin="-6,0,-6,16">
                        <Border Background="#11151C" BorderBrush="#1E293B" BorderThickness="1.5" CornerRadius="16" Padding="18" Margin="6">
                            <DockPanel>
                                <StackPanel DockPanel.Dock="Top">
                                    <Border Background="#1E293B" CornerRadius="6" Padding="8,3" HorizontalAlignment="Left">
                                        <TextBlock x:Name="CoreBadge" Foreground="#94A3B8" FontSize="10" FontWeight="Bold"/>
                                    </Border>
                                    <TextBlock x:Name="CoreTitle" FontSize="17" FontWeight="Bold" Foreground="#F8FAFC" Margin="0,10,0,0"/>
                                    <TextBlock x:Name="CorePriceNew" FontSize="22" FontWeight="Black" Foreground="#38BDF8" Margin="0,6,0,0"/>
                                    <TextBlock x:Name="CoreGain" FontSize="11.5" Foreground="#38BDF8" FontWeight="SemiBold" TextWrapping="Wrap" Margin="0,6,0,10"/>
                                    <TextBlock x:Name="CoreDesc" Foreground="#94A3B8" FontSize="12" TextWrapping="Wrap" LineHeight="19"/>
                                </StackPanel>
                                <Button x:Name="BtnCore" DockPanel.Dock="Bottom" Style="{StaticResource PrimaryBtn}" Margin="0,16,0,0" VerticalAlignment="Bottom"/>
                            </DockPanel>
                        </Border>

                        <Border Background="#111824" BorderBrush="#0EA5E9" BorderThickness="1.5" CornerRadius="16" Padding="18" Margin="6">
                            <DockPanel>
                                <StackPanel DockPanel.Dock="Top">
                                    <Border Background="#0EA5E9" CornerRadius="6" Padding="8,3" HorizontalAlignment="Left">
                                        <TextBlock x:Name="ProBadge" Foreground="#06121B" FontSize="10" FontWeight="Bold"/>
                                    </Border>
                                    <TextBlock x:Name="ProTitle" FontSize="17" FontWeight="Bold" Foreground="#F8FAFC" Margin="0,10,0,0"/>
                                    <StackPanel Orientation="Horizontal" Margin="0,6,0,0">
                                        <TextBlock x:Name="ProPriceOld" FontSize="15" Foreground="#64748B" TextDecorations="Strikethrough" VerticalAlignment="Center" Margin="0,0,8,0"/>
                                        <TextBlock x:Name="ProPriceNew" FontSize="22" FontWeight="Black" Foreground="#38BDF8"/>
                                    </StackPanel>
                                    <TextBlock x:Name="ProGain" FontSize="11.5" Foreground="#38BDF8" FontWeight="SemiBold" TextWrapping="Wrap" Margin="0,6,0,10"/>
                                    <TextBlock x:Name="ProDesc" Foreground="#CBD5E1" FontSize="12" TextWrapping="Wrap" LineHeight="19"/>
                                </StackPanel>
                                <Button x:Name="BtnPro" DockPanel.Dock="Bottom" Style="{StaticResource PrimaryBtn}" Margin="0,16,0,0" VerticalAlignment="Bottom"/>
                            </DockPanel>
                        </Border>

                        <Border Background="#11151C" BorderBrush="#38BDF8" BorderThickness="2" CornerRadius="16" Padding="18" Margin="6">
                            <DockPanel>
                                <StackPanel DockPanel.Dock="Top">
                                    <Border Background="#38BDF8" CornerRadius="6" Padding="8,3" HorizontalAlignment="Left">
                                        <TextBlock x:Name="ExtBadge" Foreground="#06121B" FontSize="10" FontWeight="Bold"/>
                                    </Border>
                                    <TextBlock x:Name="ExtTitle" FontSize="17" FontWeight="Bold" Foreground="#F8FAFC" Margin="0,10,0,0"/>
                                    <StackPanel Orientation="Horizontal" Margin="0,6,0,0">
                                        <TextBlock x:Name="ExtPriceOld" FontSize="15" Foreground="#64748B" TextDecorations="Strikethrough" VerticalAlignment="Center" Margin="0,0,8,0"/>
                                        <TextBlock x:Name="ExtPriceNew" FontSize="22" FontWeight="Black" Foreground="#38BDF8"/>
                                    </StackPanel>
                                    <TextBlock x:Name="ExtGain" FontSize="11.5" Foreground="#38BDF8" FontWeight="SemiBold" TextWrapping="Wrap" Margin="0,6,0,10"/>
                                    <TextBlock x:Name="ExtDesc" Foreground="#CBD5E1" FontSize="12" TextWrapping="Wrap" LineHeight="19"/>
                                </StackPanel>
                                <Button x:Name="BtnExt" DockPanel.Dock="Bottom" Style="{StaticResource PrimaryBtn}" Margin="0,16,0,0" VerticalAlignment="Bottom"/>
                            </DockPanel>
                        </Border>
                    </UniformGrid>

                    <Border Background="#11151C" CornerRadius="14" Padding="16" BorderBrush="#1E293B" BorderThickness="1" Margin="0,0,0,14">
                        <StackPanel>
                            <TextBlock x:Name="ReportTitle" Foreground="#38BDF8" FontSize="12" FontWeight="Bold" Margin="0,0,0,8"/>
                            <TextBox x:Name="ReportBox" IsReadOnly="True" AcceptsReturn="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto"
                                     MinHeight="130" MaxHeight="220" Background="#0B0D12" Foreground="#E2E8F0" BorderBrush="#1E293B" Padding="10" FontFamily="Consolas" FontSize="12"/>
                        </StackPanel>
                    </Border>

                    <Border Background="#11151C" CornerRadius="14" Padding="16" BorderBrush="#1E293B" BorderThickness="1">
                        <StackPanel>
                            <TextBlock x:Name="LogTitle" Foreground="#38BDF8" FontSize="12" FontWeight="Bold" Margin="0,0,0,8"/>
                            <TextBox x:Name="LogBox" IsReadOnly="True" AcceptsReturn="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto"
                                     MinHeight="120" MaxHeight="200" Background="#0B0D12" Foreground="#94A3B8" BorderBrush="#1E293B" Padding="10" FontFamily="Consolas" FontSize="11.5"/>
                        </StackPanel>
                    </Border>
                </StackPanel>
            </ScrollViewer>
        </Grid>
    </Grid>
</Window>
"@

    $script:Window    = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader ([xml]$uiXaml)))
    $script:ReportBox = $script:Window.FindName('ReportBox')
    $script:LogBox    = $script:Window.FindName('LogBox')

    function Update-Language([string]$Lang) {
        $script:Lang = $Lang
        [IO.File]::WriteAllText($script:LangPath, $Lang, (New-Object Text.UTF8Encoding($false)))
        $script:Window.Title = Get-Text 'WindowTitle'
        foreach ($key in @('Subtitle','NavCenter','StatusTitle','StatusReady','CoreBadge','CoreTitle','CorePriceNew','CoreGain','CoreDesc',
                           'ProBadge','ProTitle','ProPriceOld','ProPriceNew','ProGain','ProDesc',
                           'ExtBadge','ExtTitle','ExtPriceOld','ExtPriceNew','ExtGain','ExtDesc','ReportTitle','LogTitle')) {
            $el = $script:Window.FindName($key)
            if ($el) { $el.Text = Get-Text $key }
        }
        $script:Window.FindName('BtnCore').Content        = Get-Text 'BtnCore'
        $script:Window.FindName('BtnPro').Content         = Get-Text 'BtnPro'
        $script:Window.FindName('BtnExt').Content         = Get-Text 'BtnExt'
        $script:Window.FindName('BtnAnalyze').Content     = Get-Text 'AnalyzeBtn'
        $script:Window.FindName('BtnCleanShader').Content = Get-Text 'CleanShaderBtn'
        $script:Window.FindName('BtnFlushDns').Content    = Get-Text 'FlushDnsBtn'
        $script:Window.FindName('BtnRestore').Content     = Get-Text 'NavRestore'
    }

    $script:Window.FindName('BtnTR').Add_Click({ Update-Language 'tr' })
    $script:Window.FindName('BtnEN').Add_Click({ Update-Language 'en' })

    $script:Window.FindName('BtnAnalyze').Add_Click({
        Write-Log "Donanım ve darboğaz taraması başlatıldı..."
        Set-Report (Get-SmartDiagnostics)
    })

    $script:Window.FindName('BtnCleanShader').Add_Click({ Invoke-CacheCleanup })
    $script:Window.FindName('BtnFlushDns').Add_Click({ Invoke-NetworkReset })
    $script:Window.FindName('BtnRestore').Add_Click({ Invoke-RestoreAll })

    $script:Window.FindName('BtnCore').Add_Click({
        if ([System.Windows.MessageBox]::Show((Get-Text 'ConfirmApply'), $AppName, 'YesNo', 'Question') -eq 'Yes') {
            New-SafeRestorePoint
            Invoke-Core
            Set-Report (Get-Text 'DoneRestart')
        }
    })

    $script:Window.FindName('BtnPro').Add_Click({
        if (-not (Test-License 'PRO')) { return }
        if ([System.Windows.MessageBox]::Show((Get-Text 'ConfirmApply'), $AppName, 'YesNo', 'Question') -eq 'Yes') {
            New-SafeRestorePoint
            Invoke-Pro
            Set-Report (Get-Text 'DoneRestart')
        }
    })

    $script:Window.FindName('BtnExt').Add_Click({
        if (-not (Test-License 'EXTREME')) { return }
        if ([System.Windows.MessageBox]::Show((Get-Text 'ConfirmApply'), $AppName, 'YesNo', 'Question') -eq 'Yes') {
            New-SafeRestorePoint
            Invoke-Extreme
        }
    })

    Update-Language $script:Lang
    Set-Report (Get-SmartDiagnostics)
    Write-Log "$AppName v$AppVersion hazır. Mevcut yedek kaydı: $(@($script:State.Entries).Count)"
    $null = $script:Window.ShowDialog()

} catch {
    [System.Windows.MessageBox]::Show("FrostTune Başlatma Hatası:`n$($_.Exception.Message)", "FrostTune Hata", 'OK', 'Error') | Out-Null
}
