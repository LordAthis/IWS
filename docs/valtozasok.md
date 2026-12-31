# Változások – 2.0

## Javított hibák

| Hol | Hiba | Javítás |
|---|---|---|
| elemző szabály | a szkriptes perzisztencia (CRITICAL) a programútvonalat vizsgálta, ahol nincs paraméter, így sosem jelzett | a `Launch String` mezőt vizsgálja |
| check-autoruns | nem volt aláírás-ellenőrzés (`-s`) és VirusTotal lekérdezés (`-v`) | pótolva |
| check-autoruns | rendszergazdaként futtatott, felhasználó által írható mappából, ellenőrzés nélkül | Program Files, aláírás-ellenőrzés |
| elemző szabály | az aláíratlan minta nem illeszkedett a `(Not verified) Gyártó` alakra | javítva |
| set-quad9-doh | a meglévő (beépített) Quad9 bejegyzésnél nem kapcsolt be a DoH | `Set-DnsClientDohServerAddress` |
| set-quad9-doh | az IPv6 címekhez nem volt DoH sablon | mind a négy cím |
| browser-hardening, .reg | a WebRTC házirend számként került be, pedig szöveges | `default_public_interface_only` |
| usb-restriction | a UASP-os külső SSD-k nem voltak tiltva | UASPStor is |
| GUI | rendszergazdai jog nélkül indított, a szkriptek leálltak | UAC kérés |
| GUI | a nyelvváltó nem változtatott a feliratokon | valódi fordítás |
| install-hardening | a `-SkipVBS` nem csinált semmit | a Launcher kapja meg |
| modulok | Asztalra naplóztak | `logs/` |
| Launcher | UAC után a `-WhatIf` és társai elveszhettek volna az új kapcsolóknál | minden paraméter továbbadva |
| IWS-HIGH-003 | a keresett szöveg nem egyezett a naplóval | `BLOCKLIST: OK` jelölő |
| elemző | egy találatnál a `.Count` elhasalhatott PS 5.1 alatt | `@()` |
| brave .reg | sorvégi megjegyzés érték után | külön sorba |

## Ellenőrzés

Linuxon, PowerShell 7.4-gyel: szintaxis (UTF-8 és cp1250 olvasással), ékezetmentes kód, az elemző mintaadatokkal.
**Windowson még nem futott.**
