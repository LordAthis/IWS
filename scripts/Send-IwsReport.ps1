<#
.SYNOPSIS
    Az IWS naplók elküldése emailben a DiagMailer segítségével.
.DESCRIPTION
    Első futáskor letölti a DiagMailert egy rögzített verzióra (commit) a
    rendszergazda által írható Program Files mappába. Az email beállításokat a
    configs\iws.local.json adja (ez nem kerül a Git repóba).
    Az SMTP jelszó nem kerül fájlba: csak a futás idejére marad a memóriában.
#>

param(
    [string]$LogDir,
    [switch]$ForceCredential   # a mentett jelszó helyett újat kér
)

. (Join-Path $PSScriptRoot "IWS-Common.ps1")
Assert-IwsAdmin
if (-not $LogDir) { $LogDir = Get-IwsLogDir }

$localConfig = Join-Path $script:IwsRoot "configs\iws.local.json"
$example     = Join-Path $script:IwsRoot "configs\iws.example.json"

# Hiányzó helyi beállítás esetén a sablonból készül, a címek bekérésével
if (-not (Test-Path $localConfig)) {
    Write-Host "Nincs meg a configs\iws.local.json, most letrehozzuk." -ForegroundColor Yellow
    $to = Read-Host "Cel email cim a naplokhoz (ures = kuldes kihagyasa)"
    if ([string]::IsNullOrWhiteSpace($to)) { return }
    $cfg = Get-Content $example -Raw -Encoding UTF8 | ConvertFrom-Json
    $cfg.mail.reportEmail = $to
    $from = Read-Host "Kuldo email cim (Enter = $to)"
    $cfg.mail.fromEmail = if ($from) { $from } else { $to }
    $server = Read-Host "SMTP szerver (Enter = $($cfg.mail.smtpServer))"
    if ($server) { $cfg.mail.smtpServer = $server }
    ConvertTo-Json -InputObject $cfg -Depth 5 | Set-Content $localConfig -Encoding UTF8
}

try {
    $cfg = Get-Content $localConfig -Raw -Encoding UTF8 | ConvertFrom-Json
    $installDir = Join-Path $env:ProgramFiles "IWS\DiagMailer"
    $sendScript = Join-Path $installDir "SendReport.ps1"
    $marker     = Join-Path $installDir ".iws-commit"
    $commit     = $cfg.diagMailer.commit

    # Telepítés vagy frissítés, ha a rögzített verzió még nincs fent
    if (-not (Test-Path $sendScript) -or (Get-Content $marker -ErrorAction SilentlyContinue) -ne $commit) {
        Write-Host "DiagMailer telepitese..." -ForegroundColor Cyan
        if ($commit -notmatch '^[0-9a-f]{40}$') { throw "A diagMailer.commit nem ervenyes commit azonosito." }
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        New-Item -Path $installDir -ItemType Directory -Force | Out-Null
        $zip = Join-Path $installDir "download.zip"
        $tmp = Join-Path $installDir "_tmp"
        Invoke-WebRequest -Uri "$($cfg.diagMailer.repoUrl)/archive/$commit.zip" -OutFile $zip -UseBasicParsing -ErrorAction Stop
        if (Test-Path $tmp) { Remove-Item $tmp -Recurse -Force }
        Expand-Archive -Path $zip -DestinationPath $tmp -Force
        $inner = Get-ChildItem $tmp -Directory | Select-Object -First 1
        Copy-Item -Path (Join-Path $inner.FullName "*") -Destination $installDir -Recurse -Force
        Remove-Item $zip, $tmp -Recurse -Force
        Set-Content -Path $marker -Value $commit
    }

    # A DiagMailer saját config.json fájlja a helyi beállításokból
    $mailConfig = [ordered]@{
        reportEmail = $cfg.mail.reportEmail
        fromEmail   = $cfg.mail.fromEmail
        fromName    = "IWS"
        subject     = "IWS naplok"
        smtpServer  = $cfg.mail.smtpServer
        smtpPort    = [int]$cfg.mail.smtpPort
        useSSL      = $true
        logFolder   = $LogDir
    }
    $mailConfigPath = Join-Path $installDir "config.json"
    ConvertTo-Json -InputObject $mailConfig | Set-Content $mailConfigPath -Encoding UTF8

    # Jelszó csak memóriában, hogy ne maradjon az ügyfél gépén
    $stored = Join-Path $env:LOCALAPPDATA "DiagMailer\credential.xml"
    $askedHere = $false
    $known = $Global:DiagMailerCred
    if (-not $known -and (Test-Path $stored)) { $known = Import-Clixml $stored -ErrorAction SilentlyContinue }
    if ($ForceCredential -or -not $known -or $known.UserName -ne $cfg.mail.fromEmail) {
        $Global:DiagMailerCred = Get-Credential -UserName $cfg.mail.fromEmail -Message "SMTP (app) jelszo a naplok kuldesehez"
        if (-not $Global:DiagMailerCred) { Write-Host "[INFO] Kuldes kihagyva." -ForegroundColor Yellow; return }
        $askedHere = $true
    }

    $toggleLog = Join-Path $env:ProgramData "IWS_USB_Toggle.log"
    if (Test-Path $toggleLog) { Copy-Item $toggleLog $LogDir -Force }

    $global:LASTEXITCODE = 0
    & $sendScript -ConfigPath $mailConfigPath -LogFolder $LogDir
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[HIBA] A naplok NEM lettek elkuldve. Ujraprobalhato: scripts\Send-IwsReport.ps1" -ForegroundColor Red
    }
} catch {
    Write-Host "[HIBA] Naplokuldes: $($_.Exception.Message)" -ForegroundColor Red
} finally {
    if ($askedHere) { $Global:DiagMailerCred = $null }
}
