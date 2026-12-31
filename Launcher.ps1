# ==============================================================================
# Fájlnév: Launcher.ps1
# Leírás: IWS (Increase Windows Security) központi indító és vezérlő szkript.
# Használat: powershell -ExecutionPolicy Bypass -File .\Launcher.ps1
# ==============================================================================

param (
    [ValidateSet("Audit", "Block")]
    [string]$Mode = "Audit",        # ASR szabályok módja
    [switch]$SkipVBS,               # VBS kihagyása
    [switch]$EnableHVCI,            # Memóriaintegritás bekapcsolása (opcionális)
    [switch]$SkipUsbRestriction,    # USB tiltás kihagyása
    [switch]$SkipUsbToggle,         # USB gyorskapcsoló telepítésének kihagyása
    [switch]$SkipAutoruns,          # Autoruns ellenőrzés kihagyása
    [switch]$SkipLogSend,           # Naplók emailes küldésének kihagyása
    [switch]$IncludeInfoLogs,       # INFO szintű találatok megjelenítése
    [switch]$WhatIf                 # Csak szimuláció, nem módosít a rendszeren
)

. (Join-Path $PSScriptRoot "scripts\IWS-Common.ps1")

# 1. Jogosultság emelés (UAC), az összes paraméter továbbadásával
if (-not (Test-IwsAdmin)) {
    $argList = "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`""
    foreach ($item in $PSBoundParameters.GetEnumerator()) {
        if ($item.Value -is [switch]) {
            if ($item.Value) { $argList += " -$($item.Key)" }
        } else {
            $argList += " -$($item.Key) $($item.Value)"
        }
    }
    Start-Process powershell.exe -ArgumentList $argList -Verb RunAs
    exit
}

$ScriptsDir = Join-Path $PSScriptRoot "scripts"
$LogRoot    = Join-Path $PSScriptRoot "logs"
$LogDir     = Join-Path (Join-Path $LogRoot ([Environment]::MachineName)) (Get-Date -Format "yyyyMMdd-HHmmss")
$RulesFile  = Join-Path $PSScriptRoot "rules-db.json"

Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host "   IWS - INCREASE WINDOWS SECURITY LAUNCHER" -ForegroundColor Cyan
Write-Host "==========================================================" -ForegroundColor Cyan

# 2. Központi naplómappa és környezeti változók az al-szkripteknek
$env:IWS_LOG_DIR = $LogDir
$env:IWS_NONINTERACTIVE = "1"
Get-IwsLogDir | Out-Null

# 3. Egyetlen asztali parancsikon a naplómappára
if (-not $WhatIf) {
    try {
        $shell = New-Object -ComObject WScript.Shell
        $link = $shell.CreateShortcut((Join-Path ([Environment]::GetFolderPath("Desktop")) "IWS Logs.lnk"))
        $link.TargetPath = $LogRoot
        $link.Description = "IWS naplofajlok"
        $link.IconLocation = "$env:SystemRoot\System32\shell32.dll, 4"
        $link.Save()
    } catch {
        Write-Host "[FIGYELEM] Az asztali parancsikon nem keszult el: $($_.Exception.Message)" -ForegroundColor Yellow
    }
}

# A futás teljes konzolkimenete is naplóba kerül (hibakereséshez)
$transcript = Join-Path $LogDir ("Launcher-Transcript_{0}.log" -f (Get-Date -Format "yyyyMMdd-HHmmss"))
try { Start-Transcript -Path $transcript -WhatIf:$false | Out-Null } catch { $transcript = $null }

# Egy modul hibája nem állítja le a többit
function Invoke-IwsModule {
    param([string]$ScriptName, [hashtable]$Arguments = @{})
    $path = Join-Path $ScriptsDir $ScriptName
    if (-not (Test-Path $path)) {
        Write-Host "[FIGYELEM] Hianyzo modul, kihagyva: $path" -ForegroundColor Yellow
        return
    }
    Write-Host "`n>>> $ScriptName" -ForegroundColor Cyan
    try {
        & $path @Arguments
    } catch {
        Write-Host "[HIBA] $ScriptName : $($_.Exception.Message)" -ForegroundColor Red
    }
}

# 4. Modulok sorrendben
Invoke-IwsModule "harden-windows-core.ps1" @{ Mode = $Mode; EnableVBS = (-not $SkipVBS); EnableHVCI = [bool]$EnableHVCI; WhatIf = $WhatIf }
Invoke-IwsModule "set-quad9-doh.ps1" @{ WhatIf = $WhatIf }
if (-not $SkipUsbRestriction) {
    Invoke-IwsModule "usb-restriction.ps1" @{ WhatIf = $WhatIf }
}
if (-not $SkipUsbToggle -and -not $WhatIf) {
    Invoke-IwsModule "Install-UsbToggle.ps1"
}
Invoke-IwsModule "browser-hardening.ps1" @{ WhatIf = $WhatIf }
if (-not $SkipAutoruns) {
    Invoke-IwsModule "check-autoruns.ps1" @{ WhatIf = $WhatIf }
}

# 5. Log elemzés
$analyzerArgs = @{ LogDir = $LogDir; RulesPath = $RulesFile; ExportReport = $true }
if ($IncludeInfoLogs) { $analyzerArgs.IncludeInfo = $true }
Invoke-IwsModule "Analyze-IwsLogs.ps1" $analyzerArgs

# 6. Naplók küldése DiagMailerrel (a transcript lezárása után, hogy az is bekerüljön)
if ($transcript) { try { Stop-Transcript | Out-Null } catch { } }
if (-not $SkipLogSend -and -not $WhatIf) {
    Invoke-IwsModule "Send-IwsReport.ps1" @{ LogDir = $LogDir }
}

Remove-Item Env:\IWS_NONINTERACTIVE -ErrorAction SilentlyContinue -WhatIf:$false

Write-Host "`n==========================================================" -ForegroundColor Green
Write-Host "   IWS folyamat befejezodott. Naplok: $LogDir" -ForegroundColor Green
Write-Host "==========================================================" -ForegroundColor Green
Read-Host "Nyomj Entert a kilepeshez (ujrainditas javasolt)" | Out-Null
