# Fejlesztési tervek és állapotuk

A korábbi tervezetek (v1.1, v2.0 és kiegészítések) összevonva.

## Elkészült

- Központi `Launcher.ps1`, `logs/` mappa, `IWS_LOG_DIR`, egy asztali parancsikon
- USB megerősítő ablak, telepíthető gyorskapcsoló, `-SkipUsbToggle`
- Vulnerable Driver Blocklist registry alapon
- DoH idempotencia
- `Analyze-IwsLogs.ps1` + `rules-db.json`; `-CsvPath`; JSON, CSV és `Security_Action_Plan` kimenet
- Árva `USO_UxBroker` bejegyzés INFO szinten
- Chrome házirendek, böngésző teendőlista
- Memóriaintegritás opcióként (`-EnableHVCI`)
- Naplók küldése DiagMailerrel
- BIOS lista, simplewall útmutató, kétnyelvű GUI és README

## Elvetve

- UTF-8 BOM kényszerítése: helyette a kód ékezet nélküli.

## Nyitott

- [ ] Valódi Windows 10 és 11 gépen végigtesztelni
- [ ] Debloat lépés: előbb egyeztetett lista kell az eltávolítandó elemekről
- [ ] Képernyőképek a dokumentációhoz (`images/`)
- [ ] Tétel-alapú visszaállítás (`Undo` szkript) a korábbi értékek mentésével
- [ ] Átadó szkript: külön repó
