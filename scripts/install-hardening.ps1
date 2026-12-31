<#
.SYNOPSIS
    Kompatibilitási belépési pont (RTS menü, GUI): a központi Launcher-t hívja.
#>

param(
    [ValidateSet("Audit", "Block")]
    [string]$Mode = "Audit",
    [switch]$SkipVBS,
    [switch]$WhatIf
)

& (Join-Path (Split-Path $PSScriptRoot -Parent) "Launcher.ps1") -Mode $Mode -SkipVBS:$SkipVBS -WhatIf:$WhatIf
