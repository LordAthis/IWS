<#
.SYNOPSIS
    Indítási elemek (perzisztencia) ellenőrzése Sysinternals Autorunsc-vel.
.DESCRIPTION
    A programot csak rendszergazda által írható mappába tölti le, és futtatás
    előtt ellenőrzi a Microsoft digitális aláírást.
.PARAMETER NoVirusTotal
    Nem küld fájl-hash lekérdezést a VirusTotal felé.
.PARAMETER WhatIf
    Csak szimulál.
#>

param([switch]$NoVirusTotal, [switch]$WhatIf)

. (Join-Path $PSScriptRoot "IWS-Common.ps1")
Assert-IwsAdmin

$LogFile = New-IwsLog -Name "Autoruns-Check" -Title "Autoruns Check"
if ($WhatIf) {
    Write-Host "   [WhatIf] Autoruns letoltese es futtatasa" -ForegroundColor Gray
    return
}

$toolDir = Join-Path $env:ProgramFiles "IWS\Tools"
$exeName = if ([Environment]::Is64BitOperatingSystem) { "autorunsc64.exe" } else { "autorunsc.exe" }
$exe     = Join-Path $toolDir $exeName

try {
    if (-not (Test-Path $exe)) {
        Write-Host "Autorunsc letoltese..." -ForegroundColor Yellow
        New-Item -Path $toolDir -ItemType Directory -Force | Out-Null
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        Invoke-WebRequest -Uri "https://live.sysinternals.com/$exeName" -OutFile $exe -UseBasicParsing -ErrorAction Stop
    }
    $signature = Get-AuthenticodeSignature -FilePath $exe
    if ($signature.Status -ne 'Valid' -or $signature.SignerCertificate.Subject -notmatch 'O=Microsoft Corporation') {
        Remove-Item $exe -Force
        throw "Az Autorunsc alairasa ervenytelen, a fajl torolve."
    }

    $csv = Join-Path (Get-IwsLogDir) ("Autoruns_Report_{0}.csv" -f (Get-Date -Format "yyyyMMdd-HHmmss"))
    # -s nélkül nincs aláírás-ellenőrzés, a -v kéri le a VirusTotal eredményt
    $arguments = @("-accepteula", "-a", "*", "-c", "-h", "-s")
    if (-not $NoVirusTotal) { $arguments += @("-v", "-vt") }
    $arguments += "*"   # minden felhasználói profil
    Write-Host "Autoruns vizsgalat fut (ez tobb percig is tarthat)..." -ForegroundColor Cyan
    $process = Start-Process -FilePath $exe -ArgumentList $arguments -NoNewWindow -Wait -PassThru -RedirectStandardOutput $csv
    if ($process.ExitCode -ne 0 -or -not (Select-String -Path $csv -Pattern "Entry Location" -Quiet)) {
        throw "A vizsgalat nem futott le rendesen (kilepesi kod: $($process.ExitCode))."
    }

    # HTML riport, a tartalom HTML-kódolásával
    $html = [System.Net.WebUtility]::HtmlEncode((Get-Content $csv -Raw))
    "<meta charset=`"utf-8`"><h1>Autoruns Report</h1><pre>$html</pre>" |
        Out-File ([IO.Path]::ChangeExtension($csv, ".html")) -Encoding UTF8

    Write-Host "[OK] Jelentes: $csv" -ForegroundColor Green
    Add-IwsLog $LogFile "REPORT: $(Split-Path $csv -Leaf)"
} catch {
    Write-Host "[HIBA] Autoruns: $($_.Exception.Message)" -ForegroundColor Red
    Add-IwsLog $LogFile "AUTORUNS-HIBA: $($_.Exception.Message)"
}
Wait-IwsUser
