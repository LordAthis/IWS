# harden-windows-core.ps1

ASR szabályok, Vulnerable Driver Blocklist, VBS és opcionálisan memóriaintegritás.

    .\harden-windows-core.ps1 -Mode Audit
    .\harden-windows-core.ps1 -Mode Block -EnableHVCI
    .\harden-windows-core.ps1 -Mode Block -EnableVBS $false
