# Fremde Bestandteile und Lizenzen

N8-radtel-RT-890 steht unter der Apache License 2.0 ([LICENSE](LICENSE)). Dateien mit einer eigenen
`SPDX-License-Identifier`-Zeile stehen unter der dort genannten Lizenz. Das Projekt baut auf folgenden Arbeiten auf.

## Firmware

| Bestandteil | Herkunft | Lizenz |
|---|---|---|
| Firmware-Basis (gesamte Funkgerät-Logik, Treiber, Menü) | [OEFW-community/RT-890-custom-firmware](https://github.com/OEFW-community/RT-890-custom-firmware), Copyright 2023 Dual Tachyon und Mitwirkende | Apache-2.0 |
| APRS-Empfangsverfahren über die BK4819-FSK-Einheit, HDLC-Empfänger, Positions-Parser, Entfernungsrechnung (angepasst in `app/aprs.c`) | [nsnw/uv-k5-aprs](https://github.com/nsnw/uv-k5-aprs) | Apache-2.0 |
| HDLC-Mustererkennung (Idee) | [Dire Wolf](https://github.com/wb2osz/direwolf) `hdlc_rec.c` | GPL-2.0, nur als Vorbild, kein Code übernommen |
| N8-Design: Farben, Mondsichel-Logo, Kachelmenü (Gestaltung) | [N8-GD-88](https://github.com/dhartmann1979/N8-GD-88), Die N8schicht | MIT; für das RT-890 neu geschrieben (`ui/n8.c`) |
| AT32F421 SDK (`external/SDK`) | Artery Technology | siehe dortige Lizenz |
| printf (`external/printf`) | Marco Paland / eyalroz | MIT |
| Menü-Icons (`tools/n8assets/material-symbols-rounded-n8.ttf`, daraus `ui/n8_bitmaps.h`) | [Material Symbols](https://github.com/google/material-design-icons) Rounded, Google, über das npm-Paket `material-symbols` | Apache-2.0 |
| Ersatz-Zeichensatz des Simulators (`tools/sim/simfont.h`) | aus DejaVu Sans Mono Bold erzeugt | Bitstream-Vera-/DejaVu-Lizenz (frei) |

## N8 RT-890 CPS (`cps/`)

| Bestandteil | Herkunft | Lizenz |
|---|---|---|
| `lib/main.dart` (Rahmen, Menübaum, Assistent), `lib/src/db.dart`, `lib/src/link.dart`, `lib/ui/theme.dart`, `packaging/linux/install.sh` | aus der CPS des [N8-GD-88](https://github.com/dhartmann1979/N8-GD-88), Copyright 2026 Die N8schicht | MIT (SPDX-Zeile und Copyright bleiben erhalten) |
| Codeplug-Aufbau und Kabel-Protokoll (`lib/src/codeplug.dart`, `lib/src/radio.dart`) | nach dem CHIRP-Treiber `tools/chirp/radtel_rt890_oefw.py` | Apache-2.0 (eigener Code; CHIRP selbst GPL-3.0, nur als Beschreibung genutzt) |
| Flash-Protokoll (`lib/src/radio.dart`, `tools/flasher/n8_flasher.py`) | nach [radtel-rt-890-flasher](https://github.com/OEFW-community/radtel-rt-890-flasher), Copyright 2023 Dual Tachyon | Apache-2.0 |
| Flutter, Dart SDK | Google und Mitwirkende | BSD-3-Clause |
| flutter_libserialport / libserialport | jpnurmi / sigrok | MIT / LGPL-3.0 (dynamisch gebunden) |
| sqlite3 (Dart) und SQLite3MultipleCiphers | Simon Binder / Ulrich Telle | MIT / MIT; SQLite selbst gemeinfrei |
| crypto, http, path_provider | Dart- und Flutter-Team | BSD-3-Clause |
| file_picker | Miguel Ruivo | MIT |

## Daten

| Daten | Herkunft | Hinweis |
|---|---|---|
| Relaisliste (nur wenn du sie lädst) | [repeatermap.de](https://repeatermap.de) | Nutzung nach den Bedingungen von RepeaterMap; API-Token beim Betreiber |
| Eingebauter Bandplan (`cps/lib/src/plans.dart`) | vereinfacht nach dem IARU-Region-1-Bandplan | ohne Gewähr; eigener Plan importierbar |

## Python-Flasher

Python (PSF-Lizenz), pyserial (BSD-3-Clause), Tk/Tcl (BSD-artig).
