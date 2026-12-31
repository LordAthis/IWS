<#
.SYNOPSIS
    Quad9 DNS és DNS over HTTPS (DoH) beállítása a fizikai adaptereken.
.PARAMETER WhatIf
    Csak szimulál.
.PARAMETER Restore
    Visszaállítja az adaptereket automatikus (DHCP) DNS-re.
.PARAMETER Force
    Tartományba léptetett gépen is végrehajtja.
#>

param([switch]$WhatIf, [switch]$Restore, [switch]$Force)

. (Join-Path $PSScriptRoot "IWS-Common.ps1")
Assert-IwsAdmin

$LogFile = New-IwsLog -Name "Set-Quad9-DoH" -Title "Quad9 DoH Setup Script"
$Servers  = @("9.9.9.9", "149.112.112.112", "2620:fe::fe", "2620:fe::9")
$Template = "https://dns.quad9.net/dns-query"
$adapters = Get-NetAdapter -Physical | Where-Object { $_.Status -eq 'Up' -or $_.Status -eq 'Disconnected' }

if ($Restore) {
    foreach ($a in $adapters) {
        Set-DnsClientServerAddress -InterfaceIndex $a.ifIndex -ResetServerAddresses -WhatIf:$WhatIf
        Add-IwsLog $LogFile "RESTORE: $($a.Name)"
    }
    Write-Host "[OK] DNS visszaallitva automatikusra." -ForegroundColor Green
    Wait-IwsUser
    return
}

# Céges gépen a belső DNS lecserélése elvágná a tartományi elérést
if ((Get-CimInstance Win32_ComputerSystem).PartOfDomain -and -not $Force) {
    Write-Host "[INFO] Tartomanyi gep: a DNS nem modosul (-Force kapcsoloval felulirhato)." -ForegroundColor Yellow
    Add-IwsLog $LogFile "SKIPPED: domain joined"
    Wait-IwsUser
    return
}

# DoH sablonok. A Quad9 címek a Windows 11-ben előre rögzítettek (AutoUpgrade nélkül),
# ezért a meglévő bejegyzést módosítani kell, nem hozzáadni.
if (Get-Command Add-DnsClientDohServerAddress -ErrorAction SilentlyContinue) {
    foreach ($ip in $Servers) {
        try {
            if ($WhatIf) {
                Write-Host "   [WhatIf] DoH sablon: $ip" -ForegroundColor Gray
            } elseif (Get-DnsClientDohServerAddress -ServerAddress $ip -ErrorAction SilentlyContinue) {
                Set-DnsClientDohServerAddress -ServerAddress $ip -DohTemplate $Template -AutoUpgrade $true -AllowFallbackToUdp $false -ErrorAction Stop
                Add-IwsLog $LogFile "DOH: $ip frissitve"
            } else {
                Add-DnsClientDohServerAddress -ServerAddress $ip -DohTemplate $Template -AutoUpgrade $true -AllowFallbackToUdp $false -ErrorAction Stop
                Add-IwsLog $LogFile "DOH: $ip hozzaadva"
            }
        } catch {
            Write-Host "   [HIBA] DoH $ip : $($_.Exception.Message)" -ForegroundColor Red
            Add-IwsLog $LogFile "DOH-HIBA: $ip - $($_.Exception.Message)"
        }
    }
} else {
    Write-Host "[FIGYELEM] Ezen a Windows verzion nincs beepitett DoH; csak a DNS cimek allnak be." -ForegroundColor Yellow
    Add-IwsLog $LogFile "DOH-SKIPPED: nem tamogatott Windows verzio"
}

foreach ($a in $adapters) {
    try {
        # A korábbi értékek naplózása a visszaállításhoz
        $old = (Get-DnsClientServerAddress -InterfaceIndex $a.ifIndex).ServerAddresses -join ", "
        Add-IwsLog $LogFile "OLD-DNS: $($a.Name) = $old"
        if ($WhatIf) {
            Write-Host "   [WhatIf] $($a.Name) -> Quad9" -ForegroundColor Gray
        } else {
            Set-DnsClientServerAddress -InterfaceIndex $a.ifIndex -ServerAddresses $Servers -ErrorAction Stop
            Write-Host "   [OK] $($a.Name) -> Quad9" -ForegroundColor Green
            Add-IwsLog $LogFile "Adapter: $($a.Name) (Index: $($a.ifIndex)) -> Quad9"
        }
    } catch {
        Write-Host "   [HIBA] $($a.Name): $($_.Exception.Message)" -ForegroundColor Red
        Add-IwsLog $LogFile "DNS-HIBA: $($a.Name) - $($_.Exception.Message)"
    }
}

Write-Host "Kesz. Ellenorizd: Beallitasok > Halozat es internet > DNS (titkositas). Naplo: $LogFile" -ForegroundColor Cyan
Wait-IwsUser
