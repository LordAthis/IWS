# ==============================================================================
# Fájlnév: IWS-Common.ps1
# Leírás: Közös segédfüggvények. A modulok dot-source módon töltik be.
# Szabály: a kódban (szövegekben is) csak ékezet nélküli karakter lehet,
#          ékezet kizárólag megjegyzésben szerepelhet. Így nem kell BOM.
# ==============================================================================

# A projekt gyökere (a scripts mappa szülője)
$script:IwsRoot = Split-Path -Path $PSScriptRoot -Parent

function Test-IwsAdmin {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    return ([Security.Principal.WindowsPrincipal]$identity).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

# Rendszergazdai jog nélkül a modul leáll
function Assert-IwsAdmin {
    if (-not (Test-IwsAdmin)) {
        Write-Host "[HIBA] A szkriptet rendszergazdakent kell futtatni!" -ForegroundColor Red
        Wait-IwsUser
        exit 1
    }
}

# Naplómappa: logs\<gépnév>\<futás>, hogy más gép naplói sose kerüljenek a küldésbe.
# A Launcher a környezeti változóban adja meg; önállóan a gép legutóbbi futása.
function Get-IwsLogDir {
    $dir = $env:IWS_LOG_DIR
    if (-not $dir) {
        $machine = Join-Path (Join-Path $script:IwsRoot "logs") ([Environment]::MachineName)
        $last = Get-ChildItem -Path $machine -Directory -ErrorAction SilentlyContinue |
                Sort-Object Name -Descending | Select-Object -First 1
        $dir = if ($last) { $last.FullName } else { Join-Path $machine (Get-Date -Format "yyyyMMdd-HHmmss") }
    }
    if (-not (Test-Path $dir)) {
        New-Item -Path $dir -ItemType Directory -Force -WhatIf:$false | Out-Null
    }
    return $dir
}

# Új, időbélyeges naplófájl fejléccel
function New-IwsLog {
    param([string]$Name, [string]$Title)
    $path = Join-Path (Get-IwsLogDir) ("{0}-Log_{1}.txt" -f $Name, (Get-Date -Format "yyyyMMdd-HHmmss"))
    @(
        "============================================================="
        "$Title - $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
        "============================================================="
    ) | Out-File -FilePath $path -Encoding UTF8
    return $path
}

function Add-IwsLog {
    param([string]$Path, [string]$Line)
    $Line | Out-File -FilePath $Path -Append -Encoding UTF8
}

# Várakozás Enterre; a Launcher alatt (IWS_NONINTERACTIVE) kimarad
function Wait-IwsUser {
    if (-not $env:IWS_NONINTERACTIVE) {
        Read-Host "Nyomj Entert a folytatashoz" | Out-Null
    }
}
