<#
.SYNOPSIS
    USB háttértárak (USBSTOR és UASPStor) tiltása vagy engedélyezése.
.DESCRIPTION
    A billentyűzet és az egér továbbra is működik. A modern külső SSD-k a
    UASPStor illesztőprogramot használják, ezért azt is kezelni kell.
.PARAMETER Action
    Disable (alapértelmezett) vagy Enable.
.PARAMETER Force
    Megerősítő ablak nélkül futtatja.
.PARAMETER WhatIf
    Csak szimulál.
#>

param (
    [ValidateSet("Disable", "Enable")]
    [string]$Action = "Disable",
    [switch]$Force,
    [switch]$WhatIf
)

. (Join-Path $PSScriptRoot "IWS-Common.ps1")
Assert-IwsAdmin

$LogFile = New-IwsLog -Name "USB-Restriction" -Title "USB Restriction Script - Action: $Action"

# Ha a rendszer USB lemezről fut, a tiltás indíthatatlanná tenné a gépet
if ($Action -eq "Disable" -and (Get-Disk | Where-Object { ($_.IsBoot -or $_.IsSystem) -and $_.BusType -eq 'USB' })) {
    Write-Host "[HIBA] A Windows USB meghajtorol fut, a tiltas nem vegezheto el." -ForegroundColor Red
    Add-IwsLog $LogFile "SKIPPED: system disk on USB"
    Wait-IwsUser
    return
}

if ($Action -eq "Disable" -and -not $Force -and -not $WhatIf) {
    Add-Type -AssemblyName System.Windows.Forms
    $message = "FIGYELEM! Biztonsagi megerosites szukseges:`n`n" +
               "Az USB adattarolok (pendrive, kulso merevlemez) letiltasa magas biztonsagot ad a fizikai tamadasok es a kartevok ellen.`n`n" +
               "KOCKAZAT: amig a tiltas aktiv, a csatlakoztatott USB tarolok NEM FOGNAK MUKODNI (a billentyuzet es az eger igen).`n`n" +
               "Szeretned most letiltani az USB tarolokat?"
    $result = [System.Windows.Forms.MessageBox]::Show($message, "IWS - USB tarolok tiltasa",
        [System.Windows.Forms.MessageBoxButtons]::YesNo,
        [System.Windows.Forms.MessageBoxIcon]::Warning,
        [System.Windows.Forms.MessageBoxDefaultButton]::Button2,
        [System.Windows.Forms.MessageBoxOptions]::DefaultDesktopOnly)
    if ($result -ne [System.Windows.Forms.DialogResult]::Yes) {
        Write-Host "[INFO] A tiltas kihagyva, az USB tarolok engedelyezve maradtak." -ForegroundColor Yellow
        Add-IwsLog $LogFile "Skipped by User"
        return
    }
}

$value = if ($Action -eq "Disable") { 4 } else { 3 }   # 4 = tiltva, 3 = kézi indítás
foreach ($service in @("USBSTOR", "UASPStor")) {
    $path = "HKLM:\SYSTEM\CurrentControlSet\Services\$service"
    if (-not (Test-Path $path)) { continue }
    if ($WhatIf) {
        Write-Host "   [WhatIf] $service Start = $value" -ForegroundColor Gray
        continue
    }
    try {
        Set-ItemProperty -Path $path -Name "Start" -Value $value -Type DWord -Force -ErrorAction Stop
        Write-Host "[OK] $service Start = $value ($Action)" -ForegroundColor Green
        Add-IwsLog $LogFile "$service Start = $value ($Action)"
    } catch {
        Write-Host "[HIBA] $service : $($_.Exception.Message)" -ForegroundColor Red
        Add-IwsLog $LogFile "USB-HIBA: $service - $($_.Exception.Message)"
    }
}

Write-Host "Naplo: $LogFile (ujrainditas javasolt)" -ForegroundColor Cyan
Wait-IwsUser
