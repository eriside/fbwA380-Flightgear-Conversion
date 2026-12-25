# A380X für FlightGear – Herkunft und Lizenz

**Danke an FlyByWire Simulations!** Ohne ihren A380X und A32NX gäbe es dieses Flugzeug nicht. Quelle: https://github.com/flybywiresim/aircraft und https://github.com/flybywiresim/aircraft-large-files, Webseite: https://flybywiresim.com

- **Code und Daten:** GPLv3, voller Text in `LICENSE`.
- **3D-Modelle und Texturen:** CC BY-NC 4.0, voller Text in `LICENSE-ASSETS`. Nennung von FlyByWire Simulations, keine kommerzielle Nutzung.
- FlyByWire hat auf Anfrage des Projektinhabers mitgeteilt, dass die Nutzung der Inhalte in diesem Projekt in Ordnung ist.

Microsoft Flight Simulator © Microsoft Corporation. Dieses Projekt ist nicht mit Microsoft verbunden und wird nicht von Microsoft unterstützt.

## Im Einzelnen

- 3D-Modelle und Texturen: FlyByWire Simulations (github.com/flybywiresim), **CC BY-NC 4.0**. Geändert: Format, Auflösung, Aufteilung in starre Teile.
- Flugmodell-Daten: abgeleitet aus FlyByWire A380X, **GPLv3**.
- Anzeigen (`Nasal/displays.nas`): Geometrie, Farben und Texte aus den FlyByWire-Instrumenten übernommen, **GPLv3**. Schriften (`Fonts/`) und Bilder (`Models/du/`) stammen unverändert bzw. verkleinert aus dem FlyByWire-Projekt.
- Nicht kommerziell verwenden. Inoffiziell, nicht von FlyByWire unterstützt. Keine Microsoft-/Asobo-Dateien enthalten.

- Warnsystem, FMS-Seiten, SD-Seiten, GPWS (`Nasal/fws.nas`, `sdpages.nas`, `taws.nas` u. a.): aus FlyByWire-Quelltext übertragen, **GPLv3**.
- Lackierungen in `Models/Liveries`: von flightsim.to (FBW A380 DLH New Colors 2024; steffieth, Lufthansa 100Y). Rechte bei den Erstellern, nur privat nutzen. Sie sind nicht im GitHub-Repo enthalten (`.gitignore`).
- `Data/exits` (Abrollwege): berechnet aus den Flughafendaten (apt.dat) der installierten FlightGear-Szenerie, **GPL**.
- OIT-Seiten nach dem FlyByWire-Quelltext, **GPLv3**; EFB-App (`EFB/`), FCU BKUP, Leistungsrechnung und Radar: eigene Ergänzung, **GPLv3**. PDF-Anzeige über pdf.js (Apache 2.0), wird aus dem Internet geladen.
- Karten von ChartFox gehören den jeweiligen Herausgebern, nur für den Simulator.
- Kabinengeräusche (`Sounds/{cabin,boarding,deboarding,boarded,welcome}.wav`): aus dem Klangpaket des FlyByWire A32NX (flybywiresim/aircraft-large-files), umgewandelt, in mono, Lautstärke angepasst. Nutzung laut FlyByWire in Ordnung, nicht kommerziell.
