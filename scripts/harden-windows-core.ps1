<#
.SYNOPSIS
    Windows Hardening Core - ASR szabályok, VBS, Vulnerable Driver Blocklist.
.PARAMETER Mode
    Audit = csak naplóz (először ezt használd), Block = ténylegesen blokkol.
.PARAMETER EnableVBS
    Virtualization-Based Security bekapcsolása.
.PARAMETER EnableHVCI
    Memóriaintegritás bekapcsolása. Régi illesztőprogramok nem tölthetnek be tőle.
.PARAMETER WhatIf
    Csak szimulál.
#>

param(
    [ValidateSet("Audit", "Block")]
    [string]$Mode = "Audit",
    [bool]$EnableVBS = $true,
    [switch]$EnableHVCI,
    [switch]$WhatIf
)

. (Join-Path $PSScriptRoot "IWS-Common.ps1")
Assert-IwsAdmin

$LogFile = New-IwsLog -Name "Harden-Windows-Core" -Title "Windows Hardening Core Script"
Add-IwsLog $LogFile "Mode: $Mode | VBS: $EnableVBS | HVCI: $([bool]$EnableHVCI) | WhatIf: $([bool]$WhatIf)"

# Egy registry DWORD érték beállítása (szimulációban csak kiír)
function Set-IwsDword {
    param([string]$Path, [string]$Name, [int]$Value)
    if ($WhatIf) {
        Write-Host "   [WhatIf] $Path\$Name = $Value" -ForegroundColor Gray
        return
    }
    if (-not (Test-Path $Path)) { New-Item -Path $Path -Force | Out-Null }
    Set-ItemProperty -Path $Path -Name $Name -Value $Value -Type DWord -Force -ErrorAction Stop
    Add-IwsLog $LogFile "REG: $Path\$Name = $Value"
}

# --- ASR szabályok ---
$AsrRules = [ordered]@{
    "56a863a9-875e-4185-98a7-b882c64b5ce5" = "Sebezheto alairt driverek kihasznalasanak tiltasa"
    "9e6c4e1f-7d60-472f-ba1a-a39ef669e4b2" = "Jelszolopas tiltasa az lsass.exe folyamatbol"
    "be9ba2d9-53ea-4cdc-84e5-9b1eeee46550" = "Futtathato tartalom tiltasa emailbol"
    "5beb7efe-fd9a-4556-801d-275e5ffc04cc" = "Obfuszkalt szkriptek tiltasa"
    "d3e037e1-3eb8-44c8-a917-57927947596d" = "JS/VBS altal letoltott programok tiltasa"
    "3b576869-a4ec-4529-8536-b80a7769e899" = "Office nem hozhat letre futtathato tartalmat"
    "75668c1f-73b5-4cf0-bb93-3ecf5cb7cc84" = "Office nem injektalhat kodot mas folyamatba"
    "92e97fa1-2edf-4476-bdd6-9dd0b4dddc7b" = "Office makrok Win32 API hivasainak tiltasa"
    "b2b3f03d-6a65-4f7b-a9c7-1c7ef74a9ba4" = "Alairatlan folyamatok tiltasa USB-rol"
    "c1db55ab-c21a-4637-bb3f-a12568109d35" = "Fejlett zsarolovirus elleni vedelem"
}
$Action = if ($Mode -eq "Block") { "Enabled" } else { "AuditMode" }

Write-Host "ASR szabalyok beallitasa ($Mode mod)..." -ForegroundColor Green
foreach ($rule in $AsrRules.GetEnumerator()) {
    if ($WhatIf) {
        Write-Host "   [WhatIf] $($rule.Value) -> $Action" -ForegroundColor Gray
        continue
    }
    try {
        Add-MpPreference -AttackSurfaceReductionRules_Ids $rule.Key -AttackSurfaceReductionRules_Actions $Action -ErrorAction Stop
        Write-Host "   [OK] $($rule.Value)" -ForegroundColor Green
        Add-IwsLog $LogFile "ASR: $($rule.Key) = $Action"
    } catch {
        Write-Host "   [HIBA] $($rule.Value): $($_.Exception.Message)" -ForegroundColor Red
        Add-IwsLog $LogFile "ASR-HIBA: $($rule.Key) - $($_.Exception.Message)"
    }
}

# --- Vulnerable Driver Blocklist: elsődlegesen registry, mert minden Win10/11-en működik ---
try {
    Set-IwsDword "HKLM:\SYSTEM\CurrentControlSet\Control\CI\Config" "VulnerableDriverBlocklistEnable" 1
    if (-not $WhatIf) {
        Add-IwsLog $LogFile "BLOCKLIST: OK"
        Write-Host "   [OK] Vulnerable Driver Blocklist engedelyezve" -ForegroundColor Green
        # A Defender cmdlet csak akkor, ha ismeri a paramétert
        $cmd = Get-Command Set-MpPreference -ErrorAction SilentlyContinue
        if ($cmd -and $cmd.Parameters.ContainsKey('EnableVulnerableDriverBlocklist')) {
            Set-MpPreference -EnableVulnerableDriverBlocklist $true -ErrorAction SilentlyContinue
        }
    }
} catch {
    Write-Host "   [HIBA] Blocklist: $($_.Exception.Message)" -ForegroundColor Red
    Add-IwsLog $LogFile "BLOCKLIST-HIBA: $($_.Exception.Message)"
}

# --- VBS és memóriaintegritás ---
try {
    if ($EnableVBS -or $EnableHVCI) {
        $policy = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeviceGuard"
        Set-IwsDword $policy "EnableVirtualizationBasedSecurity" 1
        # 1 = Secure Boot szükséges (3 lenne a Secure Boot + DMA védelem)
        Set-IwsDword $policy "RequirePlatformSecurityFeatures" 1
    }
    if ($EnableHVCI) {
        $hvci = "HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity"
        Set-IwsDword $hvci "Enabled" 1
    }
} catch {
    Write-Host "   [HIBA] VBS: $($_.Exception.Message)" -ForegroundColor Red
    Add-IwsLog $LogFile "VBS-HIBA: $($_.Exception.Message)"
}

Write-Host "Core hardening kesz. Naplo: $LogFile" -ForegroundColor Cyan
Wait-IwsUser
