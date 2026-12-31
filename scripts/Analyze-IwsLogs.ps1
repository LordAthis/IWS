# ==============================================================================
# Fájlnév: Analyze-IwsLogs.ps1
# Leírás: Autoruns CSV és Hardening TXT logok elemzése a rules-db.json alapján.
# ==============================================================================

[CmdletBinding()]
param (
    [string]$LogDir,
    [string]$RulesPath,
    [string]$CsvPath,               # Konkrét Autoruns CSV (különben a legfrissebb)
    [switch]$IncludeInfo,
    [switch]$ExportReport
)

. (Join-Path $PSScriptRoot "IWS-Common.ps1")
if (-not $LogDir)    { $LogDir = Get-IwsLogDir }
if (-not $RulesPath) { $RulesPath = Join-Path $script:IwsRoot "rules-db.json" }

$ErrorActionPreference = "Stop"

# CSV beolvasása; az Autorunsc a fejléc előtt bannert is írhat
function Import-AutorunsCsv {
    param([string]$Path)
    $lines = @(Get-Content -Path $Path)
    for ($i = 0; $i -lt [Math]::Min($lines.Count, 20); $i++) {
        if ($lines[$i] -match "Entry Location" -and $lines[$i] -match "Image Path") {
            return ($lines[$i..($lines.Count - 1)] | ConvertFrom-Csv)
        }
    }
    Write-Host "[FIGYELEM] Nincs ervenyes Autoruns fejlec: $Path" -ForegroundColor Yellow
    return @()
}

function Test-RuleMatch {
    param($Record, $Rule)
    $results = @()
    foreach ($condition in $Rule.conditions) {
        $value = ""
        if ($Record.PSObject.Properties.Name -contains $condition.field) {
            $value = [string]$Record.($condition.field)
        }
        switch ($condition.operator) {
            "regex"    { $results += [bool]($value -match $condition.pattern) }
            "notregex" { $results += [bool]($value -notmatch $condition.pattern) }
            "equals"   { $results += [bool]($value -eq $condition.pattern) }
            "contains" { $results += [bool]($value -like "*$($condition.pattern)*") }
            default    { $results += $false }
        }
    }
    if ($results.Count -eq 0) { return $false }
    if ($Rule.match_logic -eq "OR") { return ($results -contains $true) }
    return ($results -notcontains $false)
}

function New-Finding {
    param($Rule, $Source, $Target, $Signer)
    [PSCustomObject]@{
        Severity       = $Rule.severity
        RuleId         = $Rule.id
        RuleName       = $Rule.name
        SourceFile     = $Source
        Target         = $Target
        Signer         = $Signer
        Recommendation = $Rule.recommendation
    }
}

if (-not (Test-Path $RulesPath -PathType Leaf)) {
    Write-Host "[HIBA] A szabalyfajl nem talalhato: $RulesPath" -ForegroundColor Red
    return
}
$db = Get-Content -Path $RulesPath -Raw -Encoding UTF8 | ConvertFrom-Json
$findings = @()

# 1. Autoruns CSV
if (-not $CsvPath) {
    $latest = Get-ChildItem -Path $LogDir -Filter "Autoruns_Report_*.csv" -ErrorAction SilentlyContinue |
              Sort-Object Name -Descending | Select-Object -First 1
    if ($latest) { $CsvPath = $latest.FullName }
}
if ($CsvPath -and (Test-Path $CsvPath)) {
    $csvName = Split-Path $CsvPath -Leaf
    Write-Host "[*] Autoruns CSV elemzese: $csvName" -ForegroundColor Cyan
    $rules = @($db.rules | Where-Object { $_.source_type -eq "Autoruns" } | Sort-Object id)
    foreach ($record in @(Import-AutorunsCsv -Path $CsvPath)) {
        if ([string]::IsNullOrWhiteSpace($record.Entry) -and [string]::IsNullOrWhiteSpace($record.'Image Path')) { continue }
        foreach ($rule in $rules) {
            if (Test-RuleMatch $record $rule) {
                $findings += New-Finding $rule $csvName "$($record.Entry) -> $($record.'Image Path')" $record.Signer
            }
        }
    }
} else {
    Write-Host "[INFO] Nincs Autoruns_Report_*.csv a mappaban." -ForegroundColor Gray
}

# 2. Hardening logok: minden típusból a legfrissebb
$txtLogs = @(Get-ChildItem -Path $LogDir -Filter "*-Log_*.txt" -ErrorAction SilentlyContinue |
    Group-Object { $_.Name -replace '-Log_.*$', '' } |
    ForEach-Object { $_.Group | Sort-Object Name -Descending | Select-Object -First 1 })
$rules = @($db.rules | Where-Object { $_.source_type -eq "HardeningLog" })
foreach ($file in $txtLogs) {
    $record = [PSCustomObject]@{ RawText = (Get-Content -Path $file.FullName -Raw -Encoding UTF8) }
    foreach ($rule in $rules) {
        if (Test-RuleMatch $record $rule) {
            $findings += New-Finding $rule $file.Name "Konfiguracios log bejegyzes" "N/A"
        }
    }
}

# --- Összesítés ---
$order  = @{ "CRITICAL" = 1; "HIGH" = 2; "MEDIUM" = 3; "LOW" = 4; "INFO" = 5 }
$colors = @{ "CRITICAL" = "Red"; "HIGH" = "DarkYellow"; "MEDIUM" = "Yellow"; "LOW" = "White"; "INFO" = "Gray" }
$sorted = @($findings | Sort-Object { $order[$_.Severity] }, RuleId)

Write-Host "`n================ IWS ELEMZESI OSSZEFOGLALO ================" -ForegroundColor White
foreach ($level in @("CRITICAL", "HIGH", "MEDIUM", "INFO")) {
    # A @() kell: PowerShell 5.1-ben egyetlen objektumnak nincs Count tulajdonsága
    $count = @($sorted | Where-Object { $_.Severity -eq $level }).Count
    Write-Host ("  {0,-8} : {1}" -f $level, $count) -ForegroundColor $colors[$level]
}

foreach ($item in $sorted) {
    if ($item.Severity -eq "INFO" -and -not $IncludeInfo) { continue }
    Write-Host "`n[$($item.Severity)] $($item.RuleId) - $($item.RuleName)" -ForegroundColor $colors[$item.Severity]
    Write-Host "  Forras   : $($item.SourceFile)"
    Write-Host "  Erintett : $($item.Target)"
    if ($item.Signer -ne "N/A") { Write-Host "  Alairo   : $($item.Signer)" }
    Write-Host "  Javaslat : $($item.Recommendation)" -ForegroundColor DarkGray
}

# --- Riportok: JSON, CSV és teendőlista ---
if ($ExportReport) {
    $stamp = Get-Date -Format "yyyyMMdd-HHmmss"
    $base  = Join-Path $LogDir "IWS-Analysis-Report-$stamp"
    ConvertTo-Json -InputObject $sorted -Depth 4 | Out-File "$base.json" -Encoding UTF8
    $sorted | Export-Csv "$base.csv" -NoTypeInformation -Encoding UTF8

    $plan = @("IWS teendolista - $stamp", "")
    $todo = @($sorted | Where-Object { $_.Severity -ne "INFO" })
    if ($todo.Count -eq 0) { $plan += "Nincs surgos teendo." }
    foreach ($item in $todo) {
        $plan += "[ ] [$($item.Severity)] $($item.RuleName): $($item.Target)"
        $plan += "    -> $($item.Recommendation)"
    }
    $plan | Out-File (Join-Path $LogDir "Security_Action_Plan_$stamp.txt") -Encoding UTF8
    Write-Host "`n[OK] Riportok mentve ide: $LogDir" -ForegroundColor Green
}
