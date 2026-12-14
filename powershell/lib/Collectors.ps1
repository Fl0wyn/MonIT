#Requires -Version 5.1
<#
    Collecteurs MonIT. Chaque fonction renvoie des objets simples (texte, nombres, dates ISO)
    sérialisés ensuite par ConvertTo-Json : jamais de JSON construit à la main.

    Convention de retour :
      - un objet ou un tableau (,@(...))  -> section « ok »
      - New-Unavailable 'raison'          -> fonctionnalité absente sur ce serveur
      - une exception                     -> section « erreur » (le rapport continue)
#>
Set-StrictMode -Version Latest

#region Système ----------------------------------------------------------------

function Get-MonSystemInfo {
    $os = Get-CimInstance -ClassName Win32_OperatingSystem
    $cs = Get-CimInstance -ClassName Win32_ComputerSystem
    $bios = Get-CimInstance -ClassName Win32_BIOS
    $cpu = @(Get-CimInstance -ClassName Win32_Processor)
    $nt = Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue

    $build = [string]$os.BuildNumber
    $ubr = Get-PropValue $nt 'UBR'
    if ($null -ne $ubr) { $build = "$build.$ubr" }
    $release = Get-PropValue $nt 'DisplayVersion'
    if (-not $release) { $release = Get-PropValue $nt 'ReleaseId' }

    $model = [string]$cs.Model
    $manufacturer = [string]$cs.Manufacturer
    $isVirtual = "$manufacturer $model" -match 'Virtual|VMware|KVM|QEMU|Xen|Hyper-V|VirtualBox|Bochs|Nutanix|Proxmox'

    [pscustomobject]@{
        hostname        = [string]$cs.Name
        domain          = if ($cs.PartOfDomain) { [string]$cs.Domain } else { $null }
        workgroup       = if (-not $cs.PartOfDomain) { [string]$cs.Workgroup } else { $null }
        os              = ([string]$os.Caption).Trim()
        osRelease       = $release
        osBuild         = $build
        architecture    = [string]$os.OSArchitecture
        installDate     = ConvertTo-IsoDate $os.InstallDate
        lastBoot        = ConvertTo-IsoDate $os.LastBootUpTime
        uptimeSeconds   = [int64]((Get-Date) - $os.LastBootUpTime).TotalSeconds
        manufacturer    = $manufacturer.Trim()
        model           = $model.Trim()
        isVirtual       = [bool]$isVirtual
        serialNumber    = ([string]$bios.SerialNumber).Trim()
        biosVersion     = [string]$bios.SMBIOSBIOSVersion
        cpu             = ([string]$cpu[0].Name).Trim()
        cpuSockets      = $cpu.Count
        cpuCores        = [int]($cpu | Measure-Object -Property NumberOfCores -Sum).Sum
        cpuThreads      = [int]($cpu | Measure-Object -Property NumberOfLogicalProcessors -Sum).Sum
        memoryBytes     = [int64]$cs.TotalPhysicalMemory
        memoryFreeBytes = [int64]$os.FreePhysicalMemory * 1024
        timeZone        = (Get-TimeZone).DisplayName
    }
}

#endregion

#region Stockage ---------------------------------------------------------------

function Get-MonDisk {
    $volumes = Get-CimInstance -ClassName Win32_LogicalDisk -Filter 'DriveType = 3' |
        Sort-Object -Property DeviceID |
        ForEach-Object {
            $size = [int64]$_.Size
            $free = [int64]$_.FreeSpace
            [pscustomobject]@{
                name       = [string]$_.DeviceID
                label      = [string]$_.VolumeName
                fileSystem = [string]$_.FileSystem
                sizeBytes  = $size
                freeBytes  = $free
                usedBytes  = $size - $free
            }
        }
    , @($volumes)
}

function Get-MonPhysicalDisk {
    if (-not (Get-Command -Name Get-PhysicalDisk -ErrorAction SilentlyContinue)) {
        return New-Unavailable 'Module Storage absent'
    }
    $disks = Get-PhysicalDisk | Sort-Object -Property { $_.DeviceId -as [int] } | ForEach-Object {
        [pscustomobject]@{
            id          = [string]$_.DeviceId
            name        = ([string]$_.FriendlyName).Trim()
            mediaType   = [string]$_.MediaType
            busType     = [string]$_.BusType
            health      = [string]$_.HealthStatus
            operational = (@($_.OperationalStatus) | ForEach-Object { [string]$_ }) -join ', '
            sizeBytes   = [int64]$_.Size
            serial      = ([string]$_.SerialNumber).Trim()
        }
    }
    , @($disks)
}

#endregion

#region Dell OpenManage --------------------------------------------------------

function Find-OmReport {
    # Emplacements d'installation d'abord (ProgramW6432 : vrai Program Files même depuis un PowerShell 32 bits),
    # le PATH ensuite.
    foreach ($root in @($env:ProgramW6432, $env:ProgramFiles, ${env:ProgramFiles(x86)})) {
        if (-not $root) { continue }
        $candidate = Join-Path $root 'Dell\SysMgt\oma\bin\omreport.exe'
        if (Test-Path -LiteralPath $candidate) { return $candidate }
    }
    $command = Get-Command -Name omreport.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($command) { return $command.Source }
    $null
}

function ConvertFrom-OmReportSsv {
    <#
        Analyse la sortie « omreport -fmt ssv » (valeurs séparées par « ; »).
        Le format ssv ne dépend d'aucune préférence globale : l'ancienne version modifiait
        la préférence cdvformat d'OpenManage sur chaque serveur.
        Chaque bloc commence par une ligne d'en-tête correspondant à $HeaderPattern
        et se termine par une ligne vide.
    #>
    param(
        [AllowEmptyCollection()][AllowEmptyString()][string[]]$Lines,
        [Parameter(Mandatory)][string]$HeaderPattern
    )
    $rows = New-Object Collections.Generic.List[object]
    $block = $null
    foreach ($line in @($Lines) + @('')) {
        if ($null -eq $block) {
            if ($line -match $HeaderPattern) {
                $block = New-Object Collections.Generic.List[string]
                $block.Add($line)
            }
            continue
        }
        if ([string]::IsNullOrWhiteSpace($line)) {
            if ($block.Count -gt 1) {
                foreach ($row in ($block | ConvertFrom-Csv -Delimiter ';')) { $rows.Add($row) }
            }
            $block = $null
            continue
        }
        $block.Add($line)
    }
    , $rows.ToArray()
}

function ConvertFrom-OmCapacity {
    <# « 558.38 GB (599550590976 bytes) » -> 599550590976 #>
    param([string]$Text)
    if ($Text -match '\(([\d,\.\s ]+)\s*bytes\)') {
        $digits = $Matches[1] -replace '[^\d]', ''
        if ($digits) { return [int64]$digits }
    }
    $null
}

function Invoke-OmReport {
    param([Parameter(Mandatory)][string]$OmReport, [Parameter(Mandatory)][string[]]$Arguments)
    $result = Invoke-NativeCommand -FilePath $OmReport -ArgumentList ($Arguments + @('-fmt', 'ssv')) -TimeoutSec 120
    if ($result.ExitCode -ne 0) {
        throw ("omreport {0} : code {1} {2}" -f ($Arguments -join ' '), $result.ExitCode, $result.StdErr.Trim())
    }
    , @($result.StdOut -split '\r?\n')
}

function Get-MonOpenManage {
    $omreport = Find-OmReport
    if (-not $omreport) { return New-Unavailable 'Dell OpenManage Server Administrator non installé' }

    # Contrôleurs : l'ancienne version n'interrogeait que controller=0
    # Attention : ces fonctions renvoient déjà un tableau, ne pas les entourer de @() (tableau imbriqué).
    $controllers = ConvertFrom-OmReportSsv -Lines (Invoke-OmReport $omreport @('storage', 'controller')) -HeaderPattern '^ID;Status;'
    $controllerIds = @($controllers | ForEach-Object { Get-PropValue $_ 'ID' } | Where-Object { "$_" -match '^\d+$' })
    if ($controllerIds.Count -eq 0) { $controllerIds = @('0') }

    $physical = New-Object Collections.Generic.List[object]
    foreach ($id in $controllerIds) {
        $lines = Invoke-OmReport $omreport @('storage', 'pdisk', "controller=$id")
        foreach ($row in (ConvertFrom-OmReportSsv -Lines $lines -HeaderPattern '^ID;Status;')) {
            $physical.Add([pscustomobject]@{
                    controller       = [string]$id
                    id               = [string](Get-PropValue $row 'ID')
                    name             = [string](Get-PropValue $row 'Name')
                    status           = [string](Get-PropValue $row 'Status')
                    state            = [string](Get-PropValue $row 'State')
                    failurePredicted = [string](Get-PropValue $row 'Failure Predicted')
                    media            = [string](Get-PropValue $row 'Media')
                    busProtocol      = [string](Get-PropValue $row 'Bus Protocol')
                    capacityBytes    = ConvertFrom-OmCapacity ([string](Get-PropValue $row 'Capacity'))
                    model            = ([string](Get-PropValue $row 'Product ID')).Trim()
                    serial           = ([string](Get-PropValue $row 'Serial No.')).Trim()
                })
        }
    }

    $virtual = foreach ($row in (ConvertFrom-OmReportSsv -Lines (Invoke-OmReport $omreport @('storage', 'vdisk')) -HeaderPattern '^ID;Status;')) {
        $name = [string](Get-PropValue $row 'Name')
        if (-not $name) { continue }
        [pscustomobject]@{
            id            = [string](Get-PropValue $row 'ID')
            name          = $name
            status        = [string](Get-PropValue $row 'Status')
            state         = [string](Get-PropValue $row 'State')
            layout        = [string](Get-PropValue $row 'Layout')
            media         = [string](Get-PropValue $row 'Media')
            capacityBytes = ConvertFrom-OmCapacity ([string](Get-PropValue $row 'Size'))
        }
    }

    $chassis = foreach ($row in (ConvertFrom-OmReportSsv -Lines (Invoke-OmReport $omreport @('chassis')) -HeaderPattern '^SEVERITY;COMPONENT')) {
        [pscustomobject]@{
            component = [string](Get-PropValue $row 'COMPONENT')
            severity  = [string](Get-PropValue $row 'SEVERITY')
        }
    }

    [pscustomobject]@{
        physicalDisks = @($physical.ToArray())
        virtualDisks  = @($virtual)
        chassis       = @($chassis)
    }
}

#endregion

#region Sauvegardes ------------------------------------------------------------

function Get-MonWindowsServerBackup {
    if (-not (Get-Command -Name Get-WBSummary -ErrorAction SilentlyContinue)) {
        return New-Unavailable 'Sauvegarde Windows Server non installée'
    }
    $summary = Get-WBSummary
    [pscustomobject]@{
        lastSuccess    = ConvertTo-IsoDate (Get-PropValue $summary 'LastSuccessfulBackupTime')
        lastBackup     = ConvertTo-IsoDate (Get-PropValue $summary 'LastBackupTime')
        nextBackup     = ConvertTo-IsoDate (Get-PropValue $summary 'NextBackupTime')
        lastResultCode = [int64](Get-PropValue $summary 'LastBackupResultHR')
        detail         = [string](Get-PropValue $summary 'DetailedMessage')
        versions       = [int](Get-PropValue $summary 'NumberOfVersions')
        target         = [string](Get-PropValue $summary 'LastBackupTarget')
    }
}

function Get-MonVeeamAgent {
    param([int]$Max = 5)
    if (-not [Diagnostics.EventLog]::Exists('Veeam Agent')) {
        return New-Unavailable 'Veeam Agent non détecté'
    }
    # Événement 190 : fin d'une tâche de sauvegarde Veeam Agent
    $events = @(Get-WinEvent -FilterHashtable @{ LogName = 'Veeam Agent'; Id = 190 } -MaxEvents $Max -ErrorAction SilentlyContinue)
    if ($events.Count -eq 0) { return New-Unavailable 'Aucune sauvegarde Veeam Agent journalisée' }
    $items = foreach ($event in $events) {
        $message = ([string]$event.Message -replace '\s+', ' ').Trim()
        $result = switch ($event.Level) {
            1 { 'error' }
            2 { 'error' }
            3 { 'warning' }
            default {
                if ($message -match '\bFailed\b|échec') { 'error' }
                elseif ($message -match '\bWarning\b|avertissement') { 'warning' }
                else { 'success' }
            }
        }
        [pscustomobject]@{
            time    = ConvertTo-IsoDate $event.TimeCreated
            result  = $result
            message = $message
        }
    }
    , @($items)
}

#endregion

#region Sécurité ---------------------------------------------------------------

function ConvertFrom-HotfixDate {
    <# InstalledOn est selon les versions un DateTime, une date US « M/d/yyyy » ou un FILETIME hexadécimal. #>
    param($Value)
    if ($Value -is [datetime]) { return $Value }
    $Text = [string]$Value
    if ([string]::IsNullOrWhiteSpace($Text)) { return $null }
    $date = [datetime]::MinValue
    $formats = [string[]]@('M/d/yyyy', 'MM/dd/yyyy', 'M/d/yyyy h:mm:ss tt', 'MM/dd/yyyy HH:mm:ss')
    if ([datetime]::TryParseExact($Text, $formats, [Globalization.CultureInfo]::InvariantCulture,
            [Globalization.DateTimeStyles]::None, [ref]$date)) { return $date }
    if ($Text -match '^[0-9A-Fa-f]{15,16}$') {
        try { return [datetime]::FromFileTime([Convert]::ToInt64($Text, 16)) } catch { return $null }
    }
    $null
}

function Get-MonPendingReboot {
    $reasons = New-Object Collections.Generic.List[string]
    if (Test-Path -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending') {
        $reasons.Add('Maintenance des composants Windows')
    }
    if (Test-Path -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired') {
        $reasons.Add('Windows Update')
    }
    $sessionManager = Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager' -ErrorAction SilentlyContinue
    if (Get-PropValue $sessionManager 'PendingFileRenameOperations') {
        $reasons.Add('Fichiers à remplacer au redémarrage')
    }
    , $reasons.ToArray()
}

function Get-MonSecurity {
    # Dernière mise à jour installée
    $hotfixes = @(Get-CimInstance -ClassName Win32_QuickFixEngineering)
    $lastHotfix = $null
    $lastDate = [datetime]::MinValue
    foreach ($hotfix in $hotfixes) {
        $date = ConvertFrom-HotfixDate $hotfix.InstalledOn
        if ($date -and $date -gt $lastDate) { $lastDate = $date; $lastHotfix = $hotfix }
    }

    # Microsoft Defender (absent ou passif si un autre antivirus est installé)
    $defender = $null
    if (Get-Command -Name Get-MpComputerStatus -ErrorAction SilentlyContinue) {
        try {
            $mp = Get-MpComputerStatus -ErrorAction Stop
            $defender = [pscustomobject]@{
                antivirusEnabled = [bool](Get-PropValue $mp 'AntivirusEnabled')
                realTime         = [bool](Get-PropValue $mp 'RealTimeProtectionEnabled')
                tamperProtected  = [bool](Get-PropValue $mp 'IsTamperProtected')
                signatureUpdated = ConvertTo-IsoDate (Get-PropValue $mp 'AntivirusSignatureLastUpdated')
                signatureAgeDays = [int](Get-PropValue $mp 'AntivirusSignatureAge')
                lastQuickScan    = ConvertTo-IsoDate (Get-PropValue $mp 'QuickScanEndTime')
            }
        }
        catch { Write-Verbose "Defender : $($_.Exception.Message)" }
    }

    $firewall = @()
    if (Get-Command -Name Get-NetFirewallProfile -ErrorAction SilentlyContinue) {
        $firewall = @(Get-NetFirewallProfile | ForEach-Object {
                [pscustomobject]@{ name = [string]$_.Name; enabled = ([string]$_.Enabled -eq 'True') }
            })
    }

    $smb1 = $null
    if (Get-Command -Name Get-SmbServerConfiguration -ErrorAction SilentlyContinue) {
        try { $smb1 = [bool](Get-SmbServerConfiguration -ErrorAction Stop).EnableSMB1Protocol } catch { $smb1 = $null }
    }

    $ts = Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server' -ErrorAction SilentlyContinue
    $rdpTcp = Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server\WinStations\RDP-Tcp' -ErrorAction SilentlyContinue
    $policies = Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' -ErrorAction SilentlyContinue

    [pscustomobject]@{
        lastHotfix    = if ($lastHotfix) {
            [pscustomobject]@{
                id          = [string]$lastHotfix.HotFixID
                description = [string]$lastHotfix.Description
                installedOn = ConvertTo-IsoDate $lastDate
            }
        }
        else { $null }
        hotfixCount   = $hotfixes.Count
        pendingReboot = Get-MonPendingReboot
        defender      = $defender
        firewall      = $firewall
        smb1Enabled   = $smb1
        rdpEnabled    = (Get-PropValue $ts 'fDenyTSConnections') -eq 0
        rdpNla        = (Get-PropValue $rdpTcp 'UserAuthentication') -eq 1
        uacEnabled    = (Get-PropValue $policies 'EnableLUA') -ne 0
    }
}

#endregion

#region Réseau -----------------------------------------------------------------

function Get-MonNetwork {
    $adapters = @{}
    Get-CimInstance -ClassName Win32_NetworkAdapter -Filter 'NetEnabled = TRUE' | ForEach-Object {
        $adapters[[int]$_.InterfaceIndex] = $_
    }
    $items = Get-CimInstance -ClassName Win32_NetworkAdapterConfiguration -Filter 'IPEnabled = TRUE' | ForEach-Object {
        $adapter = $adapters[[int]$_.InterfaceIndex]
        $speed = if ($adapter) { [uint64]$adapter.Speed } else { 0 }
        $addresses = ConvertTo-CleanArray $_.IPAddress
        [pscustomobject]@{
            name       = if ($adapter -and $adapter.NetConnectionID) { [string]$adapter.NetConnectionID } else { [string]$_.Description }
            description = [string]$_.Description
            macAddress = [string]$_.MACAddress
            dhcp       = [bool]$_.DHCPEnabled
            ipv4       = @($addresses | Where-Object { $_ -match '^\d{1,3}(\.\d{1,3}){3}$' })
            ipv6       = @($addresses | Where-Object { $_ -match ':' })
            gateways   = ConvertTo-CleanArray $_.DefaultIPGateway
            dnsServers = ConvertTo-CleanArray $_.DNSServerSearchOrder
            speedBps   = if ($speed -gt 0 -and $speed -lt 1e12) { [int64]$speed } else { $null }
        }
    }
    , @($items)
}

function Get-MonSpeedTest {
    <#
        Test de débit Ookla : optionnel (-SpeedTest) car il contacte un service tiers
        et accepte la licence et la politique RGPD d'Ookla au nom de l'utilisateur.
    #>
    param([string[]]$SearchPath = @())
    $exe = Get-Command -Name speedtest.exe -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty Source
    if (-not $exe) {
        $exe = $SearchPath | ForEach-Object { Join-Path $_ 'speedtest.exe' } |
            Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
    }
    if (-not $exe) {
        return New-Unavailable 'Speedtest CLI introuvable (winget install Ookla.Speedtest.CLI)'
    }
    $run = Invoke-NativeCommand -FilePath $exe -ArgumentList @('--format=json', '--accept-license', '--accept-gdpr') -TimeoutSec 180
    $line = @($run.StdOut -split '\r?\n' | Where-Object { $_ -match '^\s*\{.*"type"\s*:\s*"result"' }) | Select-Object -Last 1
    if ($run.ExitCode -ne 0 -or -not $line) {
        throw ("speedtest : {0}" -f (($run.StdErr + ' ' + $run.StdOut).Trim()))
    }
    $json = $line | ConvertFrom-Json
    [pscustomobject]@{
        time        = [string]$json.timestamp
        pingMs      = [math]::Round([double]$json.ping.latency, 1)
        jitterMs    = [math]::Round([double]$json.ping.jitter, 1)
        downloadBps = [int64]$json.download.bandwidth * 8
        uploadBps   = [int64]$json.upload.bandwidth * 8
        isp         = [string]$json.isp
        externalIp  = [string]$json.interface.externalIp
        server      = ("{0} ({1})" -f $json.server.name, $json.server.location)
        resultUrl   = [string](Get-PropValue $json.result 'url')
    }
}

#endregion

#region Historique de fiabilité -------------------------------------------------

function Get-MonReliability {
    <#
        Historique de fiabilité des N derniers jours : les installations réussies sont comptées,
        seuls les incidents (plantages, arrêts inattendus, échecs de mise à jour...) sont listés.
    #>
    param([int]$Days = 30, [int]$Max = 15)
    $since = [Management.ManagementDateTimeConverter]::ToDmtfDateTime((Get-Date).AddDays(-$Days))
    try {
        $records = @(Get-CimInstance -ClassName Win32_ReliabilityRecords -Filter "TimeGenerated >= '$since'" -ErrorAction Stop)
    }
    catch [Microsoft.Management.Infrastructure.CimException] {
        return New-Unavailable 'Historique de fiabilité désactivé sur ce serveur'
    }

    # Événements purement informatifs (installation / modification réussie)
    $informational = @(
        'Microsoft-Windows-WindowsUpdateClient:19', 'MsiInstaller:1033', 'MsiInstaller:1034',
        'MsiInstaller:1035', 'MsiInstaller:1036', 'MsiInstaller:1037', 'MsiInstaller:11707',
        'MsiInstaller:11724', 'MsiInstaller:11728'
    )
    # Incidents graves
    $critical = @(
        'Microsoft-Windows-WindowsUpdateClient:20', 'MsiInstaller:11708', 'Application Error:1000',
        'Application Hang:1002', 'Windows Error Reporting:1001', 'EventLog:6008',
        'Microsoft-Windows-Kernel-Power:41', 'Microsoft-Windows-WER-SystemErrorReporting:1001'
    )

    $installs = 0
    $incidents = New-Object Collections.Generic.List[object]
    foreach ($record in ($records | Sort-Object -Property TimeGenerated -Descending)) {
        $key = '{0}:{1}' -f $record.SourceName, $record.EventIdentifier
        if ($informational -contains $key) { $installs++; continue }
        if ($incidents.Count -ge $Max) { continue }
        $message = ([string]$record.Message -replace '\s+', ' ').Trim()
        if ($message.Length -gt 600) { $message = $message.Substring(0, 600) + '…' }
        $incidents.Add([pscustomobject]@{
                time     = ConvertTo-IsoDate $record.TimeGenerated
                source   = [string]$record.SourceName
                product  = [string]$record.ProductName
                eventId  = [int]$record.EventIdentifier
                severity = if ($critical -contains $key) { 'error' } else { 'warning' }
                message  = $message
            })
    }

    # Indice de stabilité Windows (1 à 10), le plus récent
    $stability = $null
    try {
        $recent = [Management.ManagementDateTimeConverter]::ToDmtfDateTime((Get-Date).AddDays(-2))
        $metric = Get-CimInstance -ClassName Win32_ReliabilityStabilityMetrics -Filter "TimeGenerated >= '$recent'" -ErrorAction Stop |
            Sort-Object -Property TimeGenerated -Descending | Select-Object -First 1
        if ($metric) { $stability = [math]::Round([double]$metric.SystemStabilityIndex, 1) }
    }
    catch { Write-Verbose "Indice de stabilité : $($_.Exception.Message)" }

    [pscustomobject]@{
        days           = $Days
        stabilityIndex = $stability
        installs       = $installs
        incidentCount  = @($records).Count - $installs
        incidents      = $incidents.ToArray()
    }
}

#endregion
