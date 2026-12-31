<div align="center">

**Nyelv / Language:** [🇭🇺 Magyar](#magyar) | [🇬🇧 English](#english)

</div>

---

<a name="magyar"></a>
# 🛡️ IWS – Increase Windows Security (Windows biztonság növelése)

Átlátható PowerShell eszközkészlet Windows 10/11 gépek megerősítéséhez, naplóelemzéssel és a naplók emailes elküldésével.

Alapul szolgál az **Altsito** videó: [Make your PC 95% HARDER to hack in 11 minutes](https://youtu.be/2RkIHWygEVM)

## Gyors indítás

1. Töltsd le (**Code → Download ZIP**) és csomagold ki, vagy: `git clone https://github.com/LordAthis/IWS.git`
2. Állítsd be a naplóküldést (lásd [lent](#naplok)).
3. A projekt mappájában:

```powershell
powershell -ExecutionPolicy Bypass -File .\Launcher.ps1
```

A szkript maga kéri a rendszergazdai jogot. Először **Audit** módban fut. Próbafuttatáshoz, módosítás nélkül: `-WhatIf`.

Ha a letöltött fájlokat a Windows blokkolja: `Get-ChildItem -Recurse | Unblock-File`

### A Launcher kapcsolói

| Kapcsoló | Hatás |
|---|---|
| `-Mode Audit` / `-Mode Block` | ASR szabályok módja (alapértelmezés: Audit) |
| `-SkipVBS` | VBS kihagyása |
| `-EnableHVCI` | Memóriaintegritás bekapcsolása (régi driverekkel gondot okozhat) |
| `-SkipUsbRestriction` | USB tiltás kihagyása |
| `-SkipUsbToggle` | USB gyorskapcsoló telepítésének kihagyása (céges gép) |
| `-SkipAutoruns` | Autoruns ellenőrzés kihagyása |
| `-SkipLogSend` | Naplók nem kerülnek elküldésre |
| `-IncludeInfoLogs` | INFO szintű találatok megjelenítése |
| `-WhatIf` | Csak szimuláció |

## Mit csinál?

1. **Core hardening:** 10 ASR szabály, Vulnerable Driver Blocklist, VBS, opcionálisan memóriaintegritás.
2. **Quad9 + DoH:** IPv4 és IPv6 DNS a fizikai adaptereken; a titkosítás (DoH) Windows 11-et igényel, Windows 10-en csak a DNS cím változik. Tartományi gépen kimarad.
3. **USB védelem:** megerősítő ablak után tiltja az USB háttértárakat (USBSTOR és UASP).
4. **USB gyorskapcsoló:** opcionális parancsikon a Start Menübe (`Eszkozok`) és/vagy az Asztalra.
5. **Böngésző:** Edge, Brave és telepített Chrome házirendek, kézi teendőlista.
6. **Autoruns:** aláírt Sysinternals Autorunsc, aláírás-ellenőrzéssel és VirusTotal hash-lekérdezéssel.
7. **Elemzés:** `rules-db.json` alapján, súlyosság szerint; JSON, CSV és teendőlista.
8. **Naplóküldés:** [DiagMailer](https://github.com/LordAthis/DiagMailer) segítségével.

<a name="naplok"></a>
## Naplók és emailes küldés

A naplók a `logs/<gépnév>/<futás>/` mappába kerülnek, és csak az adott futás mappája megy el emailben; az Asztalon egyetlen parancsikon mutat a `logs` mappára (`IWS Logs`). A gyorskapcsoló a `%ProgramData%\IWS_USB_Toggle.log` fájlba ír, küldéskor ez is bemásolódik. Ha a mentett jelszó elavult: `scripts\Send-IwsReport.ps1 -ForceCredential`.

```powershell
Copy-Item configs\iws.example.json configs\iws.local.json
notepad configs\iws.local.json
```

- Az `iws.local.json` nincs a Gitben, itt add meg a saját címeidet.
- A DiagMailer az első küldéskor töltődik le a `C:\Program Files\IWS\DiagMailer` mappába, a konfigurációban rögzített commit verzióval. Frissítéshez írd át a `diagMailer.commit` értéket.
- Az SMTP (app) jelszót a futás kéri be, és nem menti el. Ügyfélgépen ne is mentsd: használj külön, csak küldésre szolgáló fiókot.
- A küldött csomag gépnevet, felhasználóneveket és a telepített programok listáját tartalmazza. Ezt a munkalapon érdemes jelezni.
- 465-ös (implicit SSL) port nem használható, 587-es kell.

## Visszaállítás

| Beállítás | Visszavonás |
|---|---|
| USB tiltás | `scripts\usb-restriction.ps1 -Action Enable` vagy a gyorskapcsoló |
| DNS | `scripts\set-quad9-doh.ps1 -Restore` (automatikus DNS-re; a korábbi értékek a naplóban) |
| ASR | `Remove-MpPreference -AttackSurfaceReductionRules_Ids <GUID>` |
| Böngésző | a `HKLM:\SOFTWARE\Policies` alatti kulcsok törlése (a napló felsorolja) |
| Blocklist, VBS | a naplóban szereplő registry értékek törlése vagy 0-ra állítása |

## Mappaszerkezet

```
IWS/
├── Launcher.ps1            # központi indító
├── rules-db.json           # elemzési szabályok
├── rts-menu.json           # RTS menü integráció
├── rts-info/               # RTS menüpontok leírásai
├── scripts/                # modulok (lásd lent)
├── configs/                # .reg fájlok, iws.example.json, simplewall útmutató
├── installer/              # grafikus indító (Python)
├── docs/                   # BIOS lista, tervek, változások
└── logs/                   # futáskor jön létre, nincs a Gitben
```

| Szkript | Feladat |
|---|---|
| `harden-windows-core.ps1` | ASR, blocklist, VBS, HVCI |
| `set-quad9-doh.ps1` | Quad9 DNS + DoH (`-Restore`, `-Force`) |
| `usb-restriction.ps1` | USB tárolók tiltása/engedélyezése (`-Action`, `-Force`) |
| `Install-UsbToggle.ps1` | gyorskapcsoló telepítése |
| `Toggle-UsbStorage.ps1` | a telepített kapcsoló |
| `browser-hardening.ps1` | böngésző házirendek |
| `check-autoruns.ps1` | indítási elemek (`-NoVirusTotal`) |
| `Analyze-IwsLogs.ps1` | naplóelemzés (`-CsvPath`, `-IncludeInfo`, `-ExportReport`) |
| `Send-IwsReport.ps1` | naplóküldés |
| `install-hardening.ps1` | a Launcher meghívása (RTS, kompatibilitás) |
| `IWS-Common.ps1` | közös függvények |

Grafikus indító: `pip install customtkinter`, majd `python installer/hardening-gui.py`

## Ajánlott sorrend

1. BIOS/UEFI beállítások ([lista](docs/bios-checklist.md))
2. Biztonsági mentés vagy visszaállítási pont
3. `Launcher.ps1` Audit módban, újraindítás
4. 3–5 nap használat, majd `Launcher.ps1 -Mode Block`
5. Böngésző teendőlista, jelszókezelő, kétfaktoros azonosítás
6. 3-2-1 biztonsági mentés

## Kódolási szabály

A `.ps1`, `.py` és `.json` fájlok kódjában (a szövegekben is) csak ékezet nélküli karakter lehet; a megjegyzések ékezetesek. BOM nincs és nem is kell.

## Fontos

- A VBS és a memóriaintegritás régebbi gépen lassulást okozhat.
- Új USB eszköztípus telepítésekor a Windows visszaállíthatja az USBSTOR indítását; ellenőrizd a kapcsolóval.
- Licenc: [MIT](LICENSE). Hibajelzés és Pull Request szívesen látott.

---

<a name="english"></a>
# 🛡️ IWS – Increase Windows Security

A transparent PowerShell toolkit for hardening Windows 10/11, with log analysis and e-mail delivery of the logs. Inspired by Altsito's video linked above. Console messages are in Hungarian without accents.

## Quick start

1. Download the ZIP or `git clone https://github.com/LordAthis/IWS.git`
2. Copy `configs\iws.example.json` to `configs\iws.local.json` and set your addresses.
3. Run `powershell -ExecutionPolicy Bypass -File .\Launcher.ps1` (it asks for elevation). Add `-WhatIf` for a dry run.

If Windows blocks the downloaded files: `Get-ChildItem -Recurse | Unblock-File`

## Launcher switches

| Switch | Effect |
|---|---|
| `-Mode Audit` / `-Mode Block` | ASR rule mode (default: Audit) |
| `-SkipVBS` | Skip virtualization-based security |
| `-EnableHVCI` | Enable memory integrity (old drivers may stop loading) |
| `-SkipUsbRestriction` | Do not block USB storage |
| `-SkipUsbToggle` | Do not install the USB toggle shortcut |
| `-SkipAutoruns` | Skip the Autoruns check |
| `-SkipLogSend` | Do not e-mail the logs |
| `-IncludeInfoLogs` | Show INFO findings |
| `-WhatIf` | Simulation only |

## Features

Attack Surface Reduction rules, Vulnerable Driver Blocklist, VBS/HVCI; Quad9 DNS (DoH needs Windows 11; skipped on domain members); USB storage blocking (USBSTOR and UASP) with an optional toggle shortcut; Edge, Brave and Chrome policies; signature-verified Autorunsc with VirusTotal hash lookup; rule-based analysis with JSON, CSV and action-plan output.

## Logs and e-mail

Logs go to `logs/<computer>/<run>/` and only that folder is sent. On first use [DiagMailer](https://github.com/LordAthis/DiagMailer), pinned to a commit, is downloaded to `C:\Program Files\IWS\DiagMailer`. The SMTP app password is asked for and never stored by IWS. The reports contain computer and user names and the list of autostart programs. Use port 587 (implicit SSL on 465 is not supported).

## Undo

`usb-restriction.ps1 -Action Enable`, `set-quad9-doh.ps1 -Restore`, `Remove-MpPreference -AttackSurfaceReductionRules_Ids <GUID>`; browser and device guard changes are registry values listed in the logs.

## Scripts and layout

See the Hungarian table and tree above; file names are the same. GUI: `pip install customtkinter`, then `python installer/hardening-gui.py`.

## Coding rule

Code and string literals are pure ASCII; only comments carry accents. No BOM.

License: [MIT](LICENSE)
