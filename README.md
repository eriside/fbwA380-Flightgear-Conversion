# A380X (FlyByWire) für FlightGear 2024.1

**Einrichten:** Launcher → *Add-ons* → *Zusätzliche Flugzeugordner* → `<dein Ordner>\A380X-FBW` hinzufügen, dann „Airbus A380-842" wählen.

| Bedienung | |
|---|---|
| Entf | Umkehrschub (Triebwerke 2+3, nur am Boden) |
| `[` / `]` | Klappen 0, 1, 1+F, 2, 3, FULL |
| FCU-Knöpfe | Mausrad = Wert, Linksklick = drücken (managed), Mittelklick = ziehen (selected) |
| AP1/AP2, LOC, APPR, A/THR | Klick; APPR landet automatisch (ILS auf NAV1 einstellen) |
| EFIS-Range, Baro | Klick/Mausrad; Baro-Klick = STD |
| Fahrwerk, Klappen, Speedbrake, Parkbremse, ENG MASTER, Lichter | Klick |

**Anzeigen:** nach den Original-Instrumenten des FBW A380X gezeichnet (PFD, ND mit Vertical Display, E/WD, SD, MFD, ISIS, FCU, RMP, Uhr). Die SD-Seite wechselt automatisch oder per Taste am ECAM-Bedienfeld. Links und rechts außen sitzen die OITs, dazu die EFB-Tablets am Fenster (siehe unten).

Richtwerte bei 442 t: Start mit Klappen 1+F, Rotation 150 kt, Anflug FULL mit 140-150 kt.

**Nachbau:** `tools/tex.py` (Texturen), `conv.py` (Modelle), `click.py` (Klickflächen), `gen_fdm.py` (Flugmodell), `jsbtest.py` (Flugtests ohne FlightGear). `Systems/*.xml` und `Nasal/*.nas` direkt bearbeiten.

Lizenz und Herkunft: siehe `LICENSE-HINWEIS.md`.

## VATSIM, Funk und CPDLC

1. Menü **A380X > VATSIM / CPDLC**: eigenen Hoppie-Code und Flugnummer (= VATSIM-Rufzeichen) eintragen. Der Code liegt nur in `<FG_HOME>/Export/A380X-hoppie.xml`.
2. Menü **A380X > swift-Server**: starten, dann swift verbinden (ICAO-Typ A388).
3. **Funkpanel (RMP 1-3):** Ziffern tippen, LSK übernimmt in Standby, ADK tauscht. SQWK-Taste: Code eintippen, ADK3 = IDENT. STBY/AUTO: MFD > SURV > CONTROLS.
4. **CPDLC:** ATCCOM-Taste oder MFD > ATCCOM > CONNECT, Station eintragen, NOTIFY. Antworten mit WILCO / UNABLE / STBY in der Mailbox unten auf dem SD. Anfragen, Freigabe (REQUEST > DEPARTURE), Positionsmeldung, Notfall und D-ATIS (VATSIM) auf den ATCCOM-Seiten.

Felder im MFD: anklicken, tippen (PC-Tastatur oder KCCU), Enter. VHF3 ist nur im Cockpit vorhanden, swift kennt nur COM1 und COM2.

**Eigene Ergänzung:** CONNECT, REQUEST, REPORT, MSG RECORD, EMER und die Mailbox haben bei FlyByWire noch keine Funktion; sie wurde hier ergänzt.

## Lackierungen

Menü **A380X > Lackierung wählen**: FlyByWire, Lufthansa D-AIMK und D-AIMC (neue Farben), Lufthansa 100 Jahre (D-AIMH). Weitere MSFS-Lackierungen: Texturen in einen eigenen Ordner entpacken, dann `python -I tools/livery.py <Ordner> A380X/Models`.

## SimBrief und Flugplan

1. OFP auf simbrief.com erstellen. Benutzername oder Pilot-ID im Menü **A380X > VATSIM / CPDLC** eintragen.
2. MFD > FMS > INIT > **RECEIVE CPNY F-PLN**, danach **INSERT**.
3. Start- und Landebahn, SID/STAR und Anflug über F-PLN > Flughafen anklicken > DEPARTURE / ARRIVAL. Änderungen landen im TMPY-Plan und gelten erst nach **INSERT TMPY**.
4. PERF (T.O, CLB, CRZ, DES, APPR, GA), WIND und FUEL&LOAD ausfüllen. SID/STAR brauchen `<dein Ordner>/Navigraph-Procedures` als zusätzlichen Szenerieordner.

## Systeme

- **Cold & Dark:** Menü A380X > Cold & Dark. Reihenfolge: Batterien, EXT PWR, IR 1-3 auf NAV, APU MASTER + START, APU BLEED, ENG MODE auf IGN START, ENG MASTER 1-4, danach NORM.
- **ECAM:** Warnungen, Verfahren, Memos, Checklisten (C/L), STATUS und Limitations aus dem Original-FWS. Bedienung mit CLR, ✓, Pfeilen, RCL, STS, EMER CANC und T.O CONFIG.
- **Autobrake:** RTO-Taste oder Drehknopf (BTV, LO, 2, 3, HI). BTV: siehe unten. **Ground Spoiler ARM:** Speedbrake-Hebel in RET nochmals ziehen, oder Menü.
- **EFIS:** CSTR, WPT, VORD, NDB, ARPT, TERR, TRAF, LS, VV, ND-Modus und Bereich.
- **GPWS:** Modi 1, 3, 4, 5 wie im Original (Modus 2 ist auch dort abgeschaltet). Schalter auf MFD > SURV. **TCAS** ist eine eigene, einfache Logik.
- **Störungen:** EFB > Störungen (53 Ausfälle mit Wirkung auf Hydraulik, Ruder, Strom, Triebwerke) oder Menü A380X. Fällt die Hydraulik aus, werden Klappen langsamer oder bleiben stehen, das Fahrwerk geht nur noch per Schwerkraft.

## EFB im Browser

Menü **A380X > EFB im Browser öffnen** oder `http://localhost:8080/aircraft-dir/EFB/index.html` (geht auch auf dem zweiten Bildschirm, solange FlightGear läuft).

- **Flug, OFP, Boden:** SimBrief laden und in die FMS übernehmen, tanken, beladen, Pushback, Bodenstrom, Zustände von Cold & Dark bis startbereit.
- **Start, Landung:** V-Geschwindigkeiten, FLEX und Strecken; der Knopf *In die FMS* trägt die Startwerte ein. Eigene Rechnung passend zu diesem Flugmodell, keine Airbus-Daten.
- **Karten:** ChartFox, eigene PDF- und Bilddateien, *MSFS Planner* zeigt planner.flightsimulator.com im EFB: erst über *Im eigenen Tab anmelden* mit dem Xbox-Konto anmelden, dann *Hier neu laden*. Eine Schnittstelle zum Übernehmen der Karten gibt es nicht; Bildausschnitte (Win+Umschalt+S) lassen sich mit Strg+V einfügen. *An OIT* schickt die angezeigte Karte ins Cockpit.
- **ChartFox verbinden:** auf chartfox.org/developers eine Anwendung anlegen, als Redirect-URI `http://localhost:8080/aircraft-dir/EFB/index.html` eintragen, Client-ID in der App eingeben. Alternativ ein Token einfügen. Beides bleibt im Browser.
- **Route, VATSIM, Checklisten, Störungen.**

**Beladung (EFB):** 484 Sitze in 14 Stationen, 3 Frachträume, Gepäck, Boarding (sofort/schnell/realistisch) und Türen nach FlyByWire (`payload.rs`, `cabin.json5`), Logik in `Nasal/load.nas`. Der CG ist der des Flugmodells, also derselbe Wert wie auf PFD und FMS; die Loadsheet-Formel von FlyByWire weicht davon ab. `tools/gen_cabin.py` erzeugt `EFB/cabin.js`.

**Tablet:** FlightGear starten, dann `EFB-Tablet starten.cmd` doppelklicken und die angezeigte Adresse auf dem Tablet öffnen (selbes WLAN), beim ersten Mal die PIN eingeben. Alle Geräte abmelden: `%LOCALAPPDATA%\A380X-EFB\tablet.txt` löschen. Weitergegeben wird nur das EFB, nicht der ganze FlightGear-Server. ChartFox geht auf dem Tablet nur mit eingetragenem Token.

**Sicherheit:** Der Webserver von FlightGear ist auf diesen PC begrenzt (127.0.0.1). Solange der A380X läuft, kann aber jede im Browser geöffnete Webseite Simulatordaten lesen und FlightGear-Befehle auslösen. Hoppie-Code und ChartFox-Token sind davon ausgenommen. Wer das EFB nicht braucht, löscht die Zeile `<http>` in `A380X/A380X-set.xml`.

**Cockpitbeleuchtung:** Regler wie bei FlyByWire, Mausrad oder Klick. Pedestal: INTEG LT (Beschriftung von Hauptpanel, Pedestal und Overhead), Flutlicht Hauptpanel, Flutlicht Pedestal, Umgebungslicht. Glareshield rechts neben der Mitte: Beschriftung der FCU. Overhead: STORM macht alles hell. Ohne Strom ist die Beschriftung nur schwach zu sehen.

**VOR und ADF:** Die beiden äußeren Tasten der unteren Reihe am EFIS-Panel schalten Zeiger 1 und 2 weiter: aus, VOR, ADF. Der Flieger stellt automatisch die nächsten Sender ein. Eigene Wahl im MFD unter POSITION/NAVAIDS (Kennung oder Frequenz), CLR schaltet zurück auf Automatik; ein „M“ auf dem ND zeigt die Handwahl. ILS hat einen eigenen Empfänger.

**Jetways:** EFB → Beladung → „Jetways andocken“ (Parkbremse gesetzt, Triebwerke aus). Stehen am Gate bewegliche FlightGear-Jetways in Reichweite, fahren diese an M1L/M2L; sonst stellt das Flugzeug zwei eigene Brücken auf und räumt sie nach dem Abdocken weg. Die Türen gehen danach von selbst auf und vor dem Abdocken zu. Bewegliche Jetways lassen sich auch direkt anklicken. Fest in die Szenerie gebaute Jetways (z. B. Frankfurt) können sich nicht bewegen. Dateien: `Nasal/jetway.nas`, Türpositionen in `A380X-set.xml`.

**Kabinengeräusche:** Stimmengewirr, Boarding, Aussteigen, Meldung „Boarding fertig“ und die Begrüßung 10 s später. Es sind die Originalaufnahmen des FlyByWire A32NX (der A380X hat keine eigenen), umgewandelt mit `tools/wem2ogg.py`. Zu hören im Cockpit, abschaltbar im EFB unter „Beladung“.

## OIT, FCU BKUP, BTV, Radar, FLEX

- **OIT:** PILOT anklicken. FLT OPS: FLT FOLDER, CHARTS, T.O PERF, LDG PERF, LOADSHEET, OPS LIBRARY, STATUS. NSS AVNCS: COMPANY COM, FLIGHT LOG, INBOX, A380X SYSTEMS. T.O PERF, LDG PERF, LOADSHEET und OPS LIBRARY sind bei FlyByWire leer und hier ergänzt.
- **FCU BKUP** (MFD, Auswahl oben links): AFS CP und EFIS CP. FlyByWire hat dort nur die Kopfzeile, der Inhalt ist eine eigene Ergänzung.
- **BTV:** ND-Bereich auf ZOOM drehen (unter 10), Landebahn und Abrollweg anklicken, dann Autobrake auf BTV. ROW/ROP warnt, wenn die Bahn nicht reicht. Nach der automatischen Landung hält ROLL OUT die Mittellinie.
- **Wetterradar:** WX am EFIS, Einstellungen auf MFD > SURV > CONTROLS. Mit *Advanced Weather* zeigt es die echten Wolkenzellen, mit einfachem Wetter werden Zellen aus dem METAR nachgebildet.
- **FLEX/Derated:** PERF > T.O (D01-D05 = je 4 % weniger Schub) und PERF > CLB (je 5 %), beides angenommene Werte.

**Noch nicht umgesetzt:** F-PLN INFO, Offset, TERRAIN AHEAD, einige ausgegraute MFD-Seiten.

## Danke an FlyByWire

Ein großes Dankeschön an **[FlyByWire Simulations](https://flybywiresim.com)** und alle, die dort mitarbeiten! 3D-Modell, Texturen, Anzeigen, Systemlogik und Kabinengeräusche stammen aus ihren Projekten [A380X und A32NX](https://github.com/flybywiresim/aircraft). Dieses Flugzeug ist eine Konvertierung ihrer Arbeit für FlightGear.

*Huge thanks to FlyByWire Simulations and all their contributors. This aircraft is a FlightGear conversion of their A380X, with cabin sounds from their A32NX.*

Dies ist ein inoffizielles Projekt. Fehler darin bitte hier melden, nicht bei FlyByWire.

## Lizenz

Code: [GPLv3](LICENSE). 3D-Modelle und Texturen: [CC BY-NC 4.0](LICENSE-ASSETS), nicht kommerziell. Einzelheiten und Herkunft: [LICENSE-HINWEIS.md](LICENSE-HINWEIS.md).
