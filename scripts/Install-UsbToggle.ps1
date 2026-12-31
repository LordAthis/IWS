# ==============================================================================
# Fájlnév: Install-UsbToggle.ps1
# Leírás: Telepíti az USB kapcsoló szkriptet és létrehozza a parancsikonokat.
# Paraméter: -SkipUsbToggle (Céges gépeken mellőzi a telepítést)
# ==============================================================================

param (
    [switch]$SkipUsbToggle
)

# Ha céges környezetben mellőzni kell a telepítést
if ($SkipUsbToggle) {
    Write-Host "[INFO] USB kapcsolo telepitese mellozve (-SkipUsbToggle aktiv)." -ForegroundColor Yellow
    exit 0
}

# Rendszergazdai jogosultság ellenőrzése
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host "[HIBA] A telepiteshez rendszergazdai jogosultsag szukseges!" -ForegroundColor Red
    exit 1
}

Write-Host ""
Write-Host "--- USB Tarolo Kapcsolo Segedeszkoz Telepitese ---" -ForegroundColor Cyan
$InstallChoice = Read-Host "Szeretned telepiteni az USB tarolok gyors ki/bekapcsolasara szolgalo ikont? [I/n] (Alapertelmezett: Igen - Ceges gepen valassz 'n'-t)"

# Alapértelmezetten 'I' (Igen), ha csak Entert nyom a felhasználó
if ($InstallChoice -match '^[nN]') {
    Write-Host "[INFO] Telepites kihagyva a felhasznalo kerese alapjan." -ForegroundColor Yellow
    exit 0
}

# Célmappa és forrásfájl útvonalak beállítása
$TargetDir = "$env:ProgramFiles\IWS\Scripts"
$SourceScript = Join-Path $PSScriptRoot "Toggle-UsbStorage.ps1"
$TargetScript = Join-Path $TargetDir "Toggle-UsbStorage.ps1"

if (-not (Test-Path $SourceScript)) {
    Write-Host "[HIBA] A forrasfajl nem talalhato itt: $SourceScript" -ForegroundColor Red
    exit 1
}

# Mappa létrehozása és szkript másolása
if (-not (Test-Path $TargetDir)) {
    New-Item -Path $TargetDir -ItemType Directory -Force | Out-Null
}
Copy-Item -Path $SourceScript -Destination $TargetScript -Force
Write-Host "[OK] Szkript telepitve: $TargetScript" -ForegroundColor Green

# Parancsikon helyének kiválasztása
Write-Host ""
Write-Host "Hova keruljon az 'USB tarolok Engedelyezese/Tiltasa' parancsikon?" -ForegroundColor White
Write-Host "  [1] Csak Start Menu (/Eszkozok/ mappa) - Alapertelmezett"
Write-Host "  [2] Csak Asztal"
Write-Host "  [3] Mindketto (Start Menu es Asztal)"
$ShortcutChoice = Read-Host "Valassz opciot [1/2/3] (Enter = 1)"

if ([string]::IsNullOrWhiteSpace($ShortcutChoice)) {
    $ShortcutChoice = "1"
}

# Segédfüggvény parancsikon (.lnk) létrehozásához
function New-IwsShortcut {
    param (
        [string]$ShortcutPath,
        [string]$ScriptFile
    )
    $ParentDir = Split-Path -Path $ShortcutPath -Parent
    if (-not (Test-Path $ParentDir)) {
        New-Item -Path $ParentDir -ItemType Directory -Force | Out-Null
    }

    $WshShell = New-Object -ComObject WScript.Shell
    $Shortcut = $WshShell.CreateShortcut($ShortcutPath)
    $Shortcut.TargetPath = "powershell.exe"
    $Shortcut.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$ScriptFile`""
    $Shortcut.WorkingDirectory = Split-Path -Path $ScriptFile -Parent
    $Shortcut.Description = "USB hattertarak gyors engedelyezese vagy tiltasa"
    # Rendszer ikon beállítása (USB / Hardver ikon a shell32.dll-ből)
    $Shortcut.IconLocation = "$env:SystemRoot\System32\shell32.dll, 7"
    $Shortcut.Save()
    Write-Host "[OK] Parancsikon letrehozva: $ShortcutPath" -ForegroundColor Green
}

$ShortcutName = "USB tarolok Engedelyezese-Tiltasa.lnk"
$StartMenuPath = "$env:ProgramData\Microsoft\Windows\Start Menu\Programs\Eszkozok\$ShortcutName"
$DesktopPath = "$env:Public\Desktop\$ShortcutName"

switch ($ShortcutChoice) {
    "1" { New-IwsShortcut -ShortcutPath $StartMenuPath -ScriptFile $TargetScript }
    "2" { New-IwsShortcut -ShortcutPath $DesktopPath -ScriptFile $TargetScript }
    "3" {
        New-IwsShortcut -ShortcutPath $StartMenuPath -ScriptFile $TargetScript
        New-IwsShortcut -ShortcutPath $DesktopPath -ScriptFile $TargetScript
    }
    Default {
        Write-Host "[INFO] Ervenytelen valasztas, alapertelmezett (Start Menu) hasznalata." -ForegroundColor Yellow
        New-IwsShortcut -ShortcutPath $StartMenuPath -ScriptFile $TargetScript
    }
}

Write-Host "[KESZ] Az USB kapcsolo telepitese befejezodott." -ForegroundColor Cyan
