# ==============================================================================
# Fájlnév: Toggle-UsbStorage.ps1
# Leírás: USB háttértárak (pendrive, külső HDD/SSD) gyors ki- és bekapcsolása.
# Megjegyzés: A billentyűzet és az egér működését nem érinti.
# ==============================================================================

# Automatikus rendszergazdai jogosultság kérése (UAC), ha nem emelt módban fut
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`"" -Verb RunAs
    exit
}

$RegPath = "HKLM:\SYSTEM\CurrentControlSet\Services\USBSTOR"
# A modern külső SSD-k (UASP) külön illesztőprogramot használnak
$UaspPath = "HKLM:\SYSTEM\CurrentControlSet\Services\UASPStor"
$LogFile = "$env:ProgramData\IWS_USB_Toggle.log"

Write-Host "====================================================" -ForegroundColor Cyan
Write-Host "   USB TAROLOK ENGEDELYEZESE / TILTASA (IWS)        " -ForegroundColor Cyan
Write-Host "====================================================" -ForegroundColor Cyan
Write-Host ""

try {
    # Jelenlegi állapot lekérdezése a Registry-ből (3 = Engedélyezve, 4 = Tiltva)
    $CurrentStart = (Get-ItemProperty -Path $RegPath -Name "Start" -ErrorAction Stop).Start

    if ($CurrentStart -eq 4) {
        # Ha jelenleg tiltva van (4), akkor engedélyezzük (3)
        Set-ItemProperty -Path $RegPath -Name "Start" -Value 3 -Type DWord -Force
        if (Test-Path $UaspPath) { Set-ItemProperty -Path $UaspPath -Name "Start" -Value 3 -Type DWord -Force }
        $NewStateText = "ENGEDELYEZVE (3)"
        $Color = "Green"
        $Advice = "A pendrive-ok es kulso meghajtok ujra hasznalhatoak."
    } else {
        # Ha engedélyezve van (3 vagy más), akkor letiltjuk (4)
        Set-ItemProperty -Path $RegPath -Name "Start" -Value 4 -Type DWord -Force
        if (Test-Path $UaspPath) { Set-ItemProperty -Path $UaspPath -Name "Start" -Value 4 -Type DWord -Force }
        $NewStateText = "TILTVA (4)"
        $Color = "Yellow"
        $Advice = "A pendrive-ok es kulso meghajtok le vannak tiltva."
    }

    Write-Host "[SIKER] Az USB tarolok uj allapota: $NewStateText" -ForegroundColor $Color
    Write-Host "[INFO]  $Advice" -ForegroundColor White
    
    # Naplózás a közös ProgramData mappába
    "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') - Uj allapot: $NewStateText" | Out-File -FilePath $LogFile -Append -Encoding UTF8

} catch {
    Write-Host "[HIBA] Nem sikerult modositani az USBSTOR beallitast!" -ForegroundColor Red
    Write-Host "Reszletek: $($_.Exception.Message)" -ForegroundColor Red
}

Write-Host ""
Write-Host "Megjegyzes: Ha egy csatlakoztatott eszkoz nem jelenik meg azonnal," -ForegroundColor Gray
Write-Host "huzd ki es dugd vissza, vagy inditsd ujra a gepet." -ForegroundColor Gray
Write-Host ""
Read-Host "Nyomj Entert a bezarashoz..."
