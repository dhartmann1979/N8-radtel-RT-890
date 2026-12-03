# Fremde Bestandteile und Lizenzen

N8-RT-890 steht unter der Apache License 2.0 ([LICENSE](LICENSE)) und baut auf folgenden Arbeiten auf:

| Bestandteil | Herkunft | Lizenz |
|---|---|---|
| Firmware-Basis (gesamte Funkgerät-Logik, Treiber, Menü) | [OEFW-community/RT-890-custom-firmware](https://github.com/OEFW-community/RT-890-custom-firmware), Copyright 2023 Dual Tachyon und Mitwirkende | Apache-2.0 |
| APRS-Empfangsverfahren über die BK4819-FSK-Einheit, HDLC-Empfänger, Positions-Parser, Entfernungsrechnung (angepasst in `app/aprs.c`) | [nsnw/uv-k5-aprs](https://github.com/nsnw/uv-k5-aprs) | Apache-2.0 |
| HDLC-Mustererkennung (Idee) | [Dire Wolf](https://github.com/wb2osz/direwolf) `hdlc_rec.c` | GPL-2.0 – nur als Vorbild, kein Code übernommen |
| Flash-Protokoll (in `tools/flasher/n8_flasher.py` nachgebaut) | [radtel-rt-890-flasher](https://github.com/OEFW-community/radtel-rt-890-flasher), Copyright 2023 Dual Tachyon | Apache-2.0 |
| AT32F421 SDK (`external/SDK`) | Artery Technology | siehe dortige Lizenz |
| printf (`external/printf`) | Marco Paland / eyalroz | MIT |
| Ersatz-Zeichensatz des Simulators (`tools/sim/simfont.h`) | aus DejaVu Sans Mono Bold erzeugt | Bitstream-Vera-/DejaVu-Lizenz (frei) |

Laufzeit des N8-Flashers: Python (PSF-Lizenz), pyserial (BSD-3-Clause), Tk/Tcl (BSD-artig),
certifi (MPL-2.0), gebündelt mit PyInstaller (GPL-2.0 mit Ausnahme für gebündelte Programme).
