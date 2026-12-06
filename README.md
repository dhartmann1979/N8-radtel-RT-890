<p align="center">
  <img src="assets/brand/banner.png" width="760" alt="N8 radtel RT-890 – Firmware, CPS und Flasher im N8-Design">
</p>

<p align="center">
  Firmware im N8-Design für das <b>Radtel RT-890</b> (PCB 2.0), dazu die N8-CPS als App für Windows, Linux und macOS
  mit Kanaleditor, SPI-Backup und Flasher.<br>
  Ein Projekt von <b>Die N8schicht</b>.
</p>

<p align="center">
  <a href="docs/handbuch/Handbuch.md">📖 Handbuch</a> ·
  <a href="https://github.com/dhartmann1979/N8-radtel-RT-890/releases/latest">⬇️ Download</a> ·
  <a href="CHANGELOG.md">📝 Änderungen</a> ·
  <a href="IMPRESSUM.md">⚖️ Impressum</a> ·
  <a href="DATENSCHUTZ.md">🔒 Datenschutz</a> ·
  <a href="THIRD_PARTY_NOTICES.md">🧩 Lizenzen</a>
</p>

> [!WARNING]
> **Vorschau: An echter Hardware ist noch nichts getestet.** Geprüft wurde alles am PC. Der APRS-Decoder lief gegen
> Testpakete, die Bildschirme liefen im Simulator mit dem echten Anzeige-Code, und Flasher und Kanaleditor liefen gegen
> ein simuliertes RT-890. Mach vor dem ersten Flashen **unbedingt das SPI-Backup** (die CPS kann das), denn darin liegt
> die Kalibrierung des Geräts. Der Bootloader des RT-890 überschreibt sich nie selbst. Bricht ein Flash ab, kannst du
> ihn deshalb jederzeit wiederholen.

<p align="center">
  <img src="docs/screenshots/start.png" width="300" alt="Startbild">
  <img src="docs/screenshots/hauptbild.png" width="300" alt="Hauptbild mit S-Meter">
  <img src="docs/screenshots/menue.png" width="300" alt="N8-Kachelmenü">
</p>
<p align="center">
  <img src="docs/screenshots/menue-kanal.png" width="300" alt="Menügruppe Kanal">
  <img src="docs/screenshots/einstellung.png" width="300" alt="Einstellung">
  <img src="docs/screenshots/ticker.png" width="300" alt="APRS-Laufschrift">
</p>

## Was drin ist

**Firmware** in zwei Varianten, beide für PCB 2.0:

| Datei | Inhalt |
|---|---|
| `N8-RT-890-Standard-PCB2.0.bin` | **Die Default-Firmware.** FM schmal/breit, AM, SSB-Empfang, Rauschsperre, CTCSS/DCS, Scanner, Spektrum, Frequenzdetektor, UKW-Radio, 999 Kanäle. |
| `N8-RT-890-APRS-PCB2.0.bin` | Alles aus Standard plus **APRS-Empfang** mit Laufschrift, Stationsliste, Entfernung und Richtung. Frequenzdetektor, Scanlisten-Anzeige und AM-Fix fehlen hier, weil der 59-KB-Flash sonst nicht reicht. |

- **N8-Design wie beim N8-GD-88:** Nachtschwarz, Weiß und N8-Blau `#5ac8fa`. In der Statuszeile sitzt das
  Mondsichel-Logo mit einer blauen Linie darunter. Das Startbild zeigt Mondsichel, Sterne, „N8“, Modell,
  Segmentbalken und Version.
- **N8-Menü:** Das Hauptmenü ist ein Kachelmenü mit eigenem Iconset und zehn Gruppen: Kanal, CTCSS/DCS,
  Rauschsperre, Senden, Suchlauf, Anzeige, Ton, Tasten, DTMF & ID und System. Mit den Ziffern 1–9 und 0 öffnest du
  eine Gruppe direkt. Jede Seite hat oben den N8-Banner mit Logo, die Auswahl ist N8-blau hinterlegt und unten stehen
  die Tasten. Alle Menüpunkte sind deutsch.
- **Butterweiches S-Meter:** 50 Messungen pro Sekunde und Balken in Subpixel-Schritten. Der Balken steigt schnell und
  klingt sanft ab. Der Spitzenwert bleibt kurz stehen und sinkt dann langsam. Die Skala ist dezent, über S9 wird der
  Balken weiß.
- **Funkmodus AFU / Freifunk** (Menü › System › Funkmodus): AFU sendet wie gewohnt. Freifunk sendet nur auf den 16
  PMR446- und 6 Freenet-Kanälen, nur FM schmal und mit begrenzter Leistung (Prozent des kalibrierten
  „Niedrig“-Bias, je Dienst einstellbar). Die Statuszeile zeigt dann „FF“. Nur analog: DMR kann das RT-890 nicht.
- **APRS-Empfang** (nur Variante APRS): Bell 202 direkt über den Funkchip BK4819. Erkannt werden Positionen, Mic-E,
  Objekte, Status und Nachrichten. Die Laufschrift läuft im zweiten VFO-Feld, die Liste zeigt die letzten 12 Stationen.

**N8 RT-890 CPS**, eine Flutter-App für Windows, Linux und macOS:

- **Kanaleditor** für 999 Kanäle: Name, RX/TX, Ablage mit einem Klick (2 m −600 kHz, 70 cm ±7,6 MHz), CTCSS/DCS mit
  Prüfung, Modulation, Bandbreite, Leistung, Belegt-Sperre, Scrambler und Scanlisten. Dazu Suche und Filter.
- **Codeplug lesen und schreiben** über das Programmierkabel. Unter Allgemein stellst du Begrüßungstext, eigene ID,
  Rauschsperre, Mikrofon und Design ein. Außerdem gibt es den APRS-Standort und **Freifunk-Kanäle** (PMR446, Freenet)
  mit einem Klick.
- **Firmware flashen:** Du wählst die Variante und die Quelle: die mitgelieferte Firmware, das neueste GitHub-Release
  (mit SHA-256-Prüfung) oder eine eigene Datei. Vor dem Schreiben prüft die CPS Größe, Stack-Zeiger und Startvektor.
- **Funkmodus und Grundeinstellungen:** AFU/Freifunk mit Leistungsgrenzen umschalten. Alle Einstellungen außer den
  Kanälen unter einem Namen sichern, auf andere Codeplugs übernehmen, als Datei austauschen und als Vorgabe für neue
  Codeplugs festlegen.
- **Bandplan, Frequenzpläne, RepeaterMap:** Bandplan nach IARU Region 1 eingebaut, eigene Pläne als CSV/JSON. Die
  Kanalliste zeigt das Segment jeder Sendefrequenz. Kanallisten als CSV oder CHIRP-CSV ein- und ausgeben. FM-Relais
  aus repeatermap.de im Umkreis deines Locators übernehmen, ohne Anmeldung über die öffentliche Suche, mit
  Subtönen aus den Detailseiten.
- **SPI-Backup** der 4 MB mit Prüfsummen-Datei.
- **Verschlüsselte Datenbank** (SQLite3MultipleCiphers, ChaCha20-Poly1305) für Projekte, Einstellungen und Protokoll.
  Das Salz legt ein Schritt-für-Schritt-Assistent an, ein Passwort ist optional.
- **N8-Design:** Kopfzeile wie beim ADN-FRN-Server, Menübaum links mit zugeklappten Gruppen, gleich hohe Blöcke, ganze
  Fensterbreite sowie Impressum und Datenschutz in der App. Unter Linux prüft die CPS den Zugriff auf das Kabel und
  korrigiert ihn auf Knopfdruck. Das Installationsskript prüft die Berechtigungen und korrigiert sie.

<p align="center">
  <img src="docs/screenshots/cps/channels.png" width="49%" alt="CPS: Kanäle">
  <img src="docs/screenshots/cps/flash.png" width="49%" alt="CPS: Firmware flashen">
</p>
<p align="center">
  <img src="docs/screenshots/cps/radiomode.png" width="49%" alt="CPS: Funkmodus AFU/Freifunk">
  <img src="docs/screenshots/cps/repeatermap.png" width="49%" alt="CPS: RepeaterMap-Import">
</p>
<p align="center">
  <img src="docs/screenshots/cps/presets.png" width="49%" alt="CPS: Grundeinstellungen">
  <img src="docs/screenshots/cps/bandplan.png" width="49%" alt="CPS: Bandplan">
</p>

## Download und Installation

Alle Dateien stehen unter [Releases](https://github.com/dhartmann1979/N8-radtel-RT-890/releases/latest):

| System | Datei | Start |
|---|---|---|
| Windows 10/11 | `N8-RT-890-CPS-<Version>-windows-x64.zip` | Entpacken und `n8_rt890_cps.exe` starten. Der Treiber für das Programmierkabel (meist CH340) muss installiert sein. |
| macOS | `N8-RT-890-CPS-<Version>-macos.zip` | Entpacken und beim ersten Mal per **Rechtsklick › Öffnen** starten, weil die App nicht signiert ist. |
| Linux x64 | `N8-RT-890-CPS-<Version>-linux-x64.tar.gz` | Entpacken, dann `./install.sh` (nur für dich) oder `sudo ./install.sh` (für alle). Das Skript prüft die Rechte und den Kabelzugriff (Gruppe `dialout`/`uucp`). |
| Firmware einzeln | `N8-RT-890-Standard-PCB2.0.bin`, `N8-RT-890-APRS-PCB2.0.bin` | Mit der CPS oder mit `n8_flasher.py` flashen. |

Beide Firmware-Varianten sind schon in der CPS eingebaut.

## In fünf Schritten

1. **CPS starten.** Der Assistent legt die verschlüsselte Datenbank an. Danach unter *Gerät › Verbindung* das Kabel wählen.
2. **SPI-Backup machen:** Funkgerät normal einschalten und *Firmware › SPI-Backup* starten (dauert 6–8 Minuten). Die
   Datei gut aufheben.
3. **Flashen:** Funkgerät ausschalten, **Seitentaste 1 und 2 gedrückt halten** und wieder einschalten. Sobald die grüne
   LED leuchtet, unter *Firmware › Firmware flashen* die Variante wählen und flashen. Das Gerät startet danach neu.
4. **Codeplug lesen** und die Kanäle bearbeiten oder Freifunk-Kanäle eintragen.
5. **Codeplug schreiben.** Das Funkgerät startet neu und zeigt das N8-Startbild.

Alles Weitere steht im [Handbuch](docs/handbuch/Handbuch.md).

### Und DMR?

DMR geht auf dem RT-890 mit keiner Firmware. Im Gerät steckt nur der Analog-Funkchip BK4819. Für DMR bräuchte es
einen DMR-Basisband-Chip und den AMBE+2-Sprachcodec. DMR im N8-Design gibt es mit dem
[N8-GD-88](https://github.com/dhartmann1979/N8-GD-88) und dem [N8-HotSpot](https://github.com/dhartmann1979/N8-HotSpot).

## Selbst bauen

```bash
# Firmware (beide Varianten nach dist/)
sudo apt install gcc-arm-none-eabi libnewlib-arm-none-eabi
git submodule update --init --recursive --depth=1
make release

# Tests und Bilder
cc -I. -DAPRS_HOST_TEST -o t tests/aprs_host/test_aprs.c app/aprs.c && ./t   # APRS-Decoder
make -C tools/sim run                    # Bildschirme der Firmware (tools/sim/out)
python3 tools/n8assets/gen.py            # Iconset, Logo, Banner, App-Icons aus tools/n8assets

# CPS (Flutter 3.50)
cp dist/*.bin cps/assets/firmware/
cd cps && flutter pub get && flutter test && flutter build linux --release
```

Die Version steht in der Datei `VERSION`. Jeder Push auf `main` baut Firmware und CPS für alle drei Systeme. Ist die
Version neu, legt die CI das Release mit allen Dateien selbst an.

## Herkunft und Dank

- Firmware-Basis: [OEFW-community/RT-890-custom-firmware](https://github.com/OEFW-community/RT-890-custom-firmware).
  Sie ist aus DualTachyons Nachbau der Radtel-Firmware 1.34 entstanden ([Original-README](docs/OEFW-README.md)).
- Das APRS-Empfangsverfahren folgt [nsnw/uv-k5-aprs](https://github.com/nsnw/uv-k5-aprs).
- Das Flash-Protokoll folgt DualTachyons RT-890-Flasher, das Kabel-Protokoll dem CHIRP-Treiber in `tools/chirp`.
- Design, Datenbank und Bausteine der CPS stammen aus der [N8-GD-88](https://github.com/dhartmann1979/N8-GD-88)-CPS.

Lizenz: Apache 2.0 ([LICENSE](LICENSE)). Einige aus der N8-GD-88-CPS übernommene Dateien stehen unter MIT
([THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)). Senden ist nur mit gültiger Genehmigung und nur in den dafür
zugelassenen Bändern erlaubt.
