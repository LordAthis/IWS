<#
.SYNOPSIS
    Böngésző megerősítés: Microsoft Edge, Brave és (ha telepítve van) Chrome.
.DESCRIPTION
    Házirend-kulcsokat állít be, bővítményt nem telepít. A végén teendőlistát ment.
.PARAMETER WhatIf
    Csak szimulál.
#>

param([switch]$WhatIf)

. (Join-Path $PSScriptRoot "IWS-Common.ps1")
Assert-IwsAdmin

$LogFile = New-IwsLog -Name "Browser-Hardening" -Title "Browser Hardening Script"

function Set-IwsPolicy {
    param([string]$Path, [string]$Name, $Value, [string]$Type)
    if ($WhatIf) {
        Write-Host "   [WhatIf] $Path\$Name = $Value" -ForegroundColor Gray
        return
    }
    try {
        if (-not (Test-Path $Path)) { New-Item -Path $Path -Force | Out-Null }
        Set-ItemProperty -Path $Path -Name $Name -Value $Value -Type $Type -Force -ErrorAction Stop
        Add-IwsLog $LogFile "POLICY: $Path\$Name = $Value"
    } catch {
        Write-Host "   [HIBA] $Name : $($_.Exception.Message)" -ForegroundColor Red
        Add-IwsLog $LogFile "BROWSER-HIBA: $Name - $($_.Exception.Message)"
    }
}

# --- Microsoft Edge ---
$edge = "HKLM:\SOFTWARE\Policies\Microsoft\Edge"
Set-IwsPolicy $edge "TrackingPrevention" 3 "DWord"          # 3 = szigorú
Set-IwsPolicy $edge "SmartScreenEnabled" 1 "DWord"
# Ez szöveges (REG_SZ) házirend, számértéket a böngésző nem vesz figyelembe
Set-IwsPolicy $edge "WebRtcLocalhostIpHandling" "default_public_interface_only" "String"

# --- Brave ---
$brave = "HKLM:\SOFTWARE\Policies\BraveSoftware\Brave"
Set-IwsPolicy $brave "BraveRewardsDisabled" 1 "DWord"
Set-IwsPolicy $brave "BraveWalletDisabled" 1 "DWord"

# --- Google Chrome, csak ha telepítve van ---
$chromeExe = @("$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
               "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe") |
             Where-Object { Test-Path $_ }
if ($chromeExe) {
    $chrome = "HKLM:\SOFTWARE\Policies\Google\Chrome"
    Set-IwsPolicy $chrome "SafeBrowsingProtectionLevel" 1 "DWord"
    Set-IwsPolicy $chrome "WebRtcIPHandling" "default_public_interface_only" "String"
}

# --- Teendőlista (kézi lépések) ---
$checklist = @(
    "Bongeszo teendok (kezi lepesek)"
    "[ ] uBlock Origin telepitese (Brave/Firefox; Chrome es Edge alatt uBlock Origin Lite)"
    "[ ] Brave: https://brave.com - Shields = Aggressive, Fingerprinting = Strict"
    "[ ] Jelszokezelo (pl. Bitwarden) es ketfaktoros azonositas"
    "[ ] Napi hasznalatra normal (nem rendszergazdai) felhasznaloi fiok"
)
$checklistPath = Join-Path (Get-IwsLogDir) "Browser-Checklist.txt"
if (-not $WhatIf) { $checklist | Out-File -FilePath $checklistPath -Encoding UTF8 }
$checklist | ForEach-Object { Write-Host "   $_" -ForegroundColor White }

Write-Host "Bongeszo hardening kesz. Naplo: $LogFile" -ForegroundColor Cyan
Wait-IwsUser
