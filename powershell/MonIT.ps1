#Requires -Version 5.1
<#
.SYNOPSIS
    MonIT : génère un rapport d'état du serveur Windows local.

.DESCRIPTION
    Collecte les informations du serveur (système, disques, santé matériel Dell OpenManage,
    sauvegardes WSB et Veeam Agent, sécurité, réseau, historique de fiabilité) et produit
    un rapport HTML autonome, ouvert dans le navigateur par défaut.

    Aucun serveur web n'est démarré et aucune donnée ne quitte le serveur, sauf :
      - la vérification de nouvelle version (API GitHub, désactivable avec -NoUpdateCheck) ;
      - le test de débit Ookla, uniquement avec -SpeedTest.

.PARAMETER OutputDirectory
    Dossier des rapports. Par défaut : %LOCALAPPDATA%\MonIT\Rapports (privé à l'utilisateur).

.PARAMETER SpeedTest
    Ajoute un test de débit Ookla Speedtest CLI (service tiers).

.PARAMETER Pdf
    Produit aussi un PDF à côté du rapport HTML (nécessite Edge ou Chrome).

.PARAMETER NoOpen
    N'ouvre pas le rapport à la fin (exécution planifiée).

.PARAMETER NoUpdateCheck
    Ne contacte pas GitHub pour vérifier la présence d'une nouvelle version.

.PARAMETER Update
    Installe la dernière version publiée (téléchargement vérifié par SHA-256, élévation UAC).

.PARAMETER KeepReports
    Nombre de rapports conservés dans le dossier de sortie (30 par défaut).

.PARAMETER PassThru
    Renvoie l'objet du rapport (pour l'automatisation).

.EXAMPLE
    .\MonIT.ps1

.EXAMPLE
    .\MonIT.ps1 -Pdf -NoOpen -OutputDirectory D:\Rapports
#>
[CmdletBinding()]
param(
    [string]$OutputDirectory = (Join-Path $env:LOCALAPPDATA 'MonIT\Rapports'),
    [switch]$SpeedTest,
    [switch]$Pdf,
    [switch]$NoOpen,
    [switch]$NoUpdateCheck,
    [switch]$Update,
    [ValidateRange(1, 1000)][int]$KeepReports = 30,
    [switch]$PassThru
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$AppName = 'MonIT'
$Repository = 'Fl0wyn/MonIT'

. (Join-Path $PSScriptRoot 'lib\Common.ps1')
. (Join-Path $PSScriptRoot 'lib\Collectors.ps1')

$Version = (Get-Content -LiteralPath (Join-Path $PSScriptRoot 'VERSION') -TotalCount 1).Trim()
$TemplatePath = Join-Path $PSScriptRoot 'report.template.html'

if ($Update) {
    Start-AppUpdate -InstallerPath (Join-Path $PSScriptRoot 'install.ps1')
    return
}

Write-AppBanner -Name $AppName -Version $Version -Subtitle "Rapport d'état de $env:COMPUTERNAME"

$updateJob = if ($NoUpdateCheck) { $null } else { Start-UpdateCheck -Repository $Repository }

# Avertissements affichés en tête du rapport
$warnings = New-Object Collections.Generic.List[string]
$elevated = Test-IsAdministrator
if (-not $elevated) {
    $warnings.Add("MonIT a été exécuté sans droits administrateur : les sections Sauvegarde Windows Server, OpenManage et SMB peuvent être incomplètes.")
}
$aclWarning = Get-InstallationWarning -Root $PSScriptRoot -AppName $AppName
if ($aclWarning) {
    $warnings.Add($aclWarning)
    Write-Warning $aclWarning
}

# Sections collectées en parallèle ; « Command » est appelée dans un runspace séparé.
$steps = @(
    [pscustomobject]@{ Key = 'system'; Label = 'Système'; Command = 'Get-MonSystemInfo' }
    [pscustomobject]@{ Key = 'disks'; Label = 'Volumes'; Command = 'Get-MonDisk' }
    [pscustomobject]@{ Key = 'physicalDisks'; Label = 'Disques physiques'; Command = 'Get-MonPhysicalDisk' }
    [pscustomobject]@{ Key = 'openManage'; Label = 'Santé matériel (OpenManage)'; Command = 'Get-MonOpenManage' }
    [pscustomobject]@{ Key = 'wsb'; Label = 'Sauvegarde Windows Server'; Command = 'Get-MonWindowsServerBackup' }
    [pscustomobject]@{ Key = 'veeam'; Label = 'Sauvegarde Veeam Agent'; Command = 'Get-MonVeeamAgent' }
    [pscustomobject]@{ Key = 'security'; Label = 'Sécurité'; Command = 'Get-MonSecurity' }
    [pscustomobject]@{ Key = 'network'; Label = 'Réseau'; Command = 'Get-MonNetwork' }
    [pscustomobject]@{ Key = 'speedtest'; Label = 'Test de débit'; Command = 'Get-MonSpeedTestStep' }
    [pscustomobject]@{ Key = 'reliability'; Label = 'Historique de fiabilité'; Command = 'Get-MonReliability' }
)

$context = [pscustomobject]@{ Root = $PSScriptRoot; SpeedTest = [bool]$SpeedTest }
$state = @{ Done = 0; Sections = @{} }
$collect = {
    param($Item, $Context)
    function Get-MonSpeedTestStep {
        if ($Context.SpeedTest) { Get-MonSpeedTest -SearchPath @($Context.Root) }
        else { New-Unavailable 'Non demandé (paramètre -SpeedTest)' }
    }
    Invoke-Section -Name $Item.Key -ScriptBlock ([scriptblock]::Create($Item.Command))
}
$onResult = {
    param($Item, $Result)
    if (@($Result.PSObject.TypeNames) -contains 'Mon.ParallelError') {
        $Result = [pscustomobject]@{ status = 'error'; message = $Result.Message; data = $null; durationMs = 0 }
    }
    $state.Done++
    $state.Sections[$Item.Key] = $Result
    Write-StepStart -Index $state.Done -Total $steps.Count -Label $Item.Label
    Write-StepEnd -Result $Result
}

$watch = [Diagnostics.Stopwatch]::StartNew()
Invoke-Parallel -InputObject $steps -ScriptBlock $collect -Context $context -ThrottleLimit 6 -OnResult $onResult `
    -ImportScript @((Join-Path $PSScriptRoot 'lib\Common.ps1'), (Join-Path $PSScriptRoot 'lib\Collectors.ps1'))
Write-Host (' Collecte terminée en {0:N1} s' -f $watch.Elapsed.TotalSeconds) -ForegroundColor DarkGray

# Ordre d'affichage stable dans le rapport
$sections = [ordered]@{}
foreach ($step in $steps) { $sections[$step.Key] = $state.Sections[$step.Key] }

$report = [ordered]@{
    schema      = 2
    app         = [ordered]@{ name = $AppName; version = $Version; repository = "https://github.com/$Repository" }
    generatedAt = ConvertTo-IsoDate (Get-Date)
    computer    = $env:COMPUTERNAME
    elevated    = $elevated
    warnings    = @($warnings.ToArray())
    update      = Receive-UpdateCheck -Job $updateJob -CurrentVersion $Version
    sections    = $sections
}

$stamp = Get-Date -Format 'yyyy-MM-dd_HHmmss'
$htmlPath = Join-Path $OutputDirectory ("{0}_{1}_{2}.html" -f $AppName, $env:COMPUTERNAME, $stamp)
Write-HtmlReport -TemplatePath $TemplatePath -Data $report -Path $htmlPath
Write-Host ''
Write-Host ' Rapport : ' -NoNewline
Write-Host $htmlPath -ForegroundColor Green

if ($Pdf) {
    $pdfPath = [IO.Path]::ChangeExtension($htmlPath, '.pdf')
    try {
        Export-PdfReport -HtmlPath $htmlPath -PdfPath $pdfPath
        Write-Host ' PDF     : ' -NoNewline
        Write-Host $pdfPath -ForegroundColor Green
    }
    catch {
        Write-Warning $_.Exception.Message
    }
}

if ($report.update -and $report.update.available) {
    Write-Host ''
    Write-Host (" Nouvelle version disponible : v{0} (installée : v{1})." -f $report.update.latest, $Version) -ForegroundColor Yellow
    Write-Host ' Pour mettre à jour : MonIT.ps1 -Update' -ForegroundColor Yellow
}

Remove-OldReport -Directory $OutputDirectory -Prefix "${AppName}_$($env:COMPUTERNAME)_" -Keep $KeepReports

if (-not $NoOpen) { Invoke-Item -LiteralPath $htmlPath }
if ($PassThru) { [pscustomobject]$report }
