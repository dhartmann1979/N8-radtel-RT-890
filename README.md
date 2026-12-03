<p align="center">
  <img src="assets/brand/n8-rt-890-banner.png" width="720" alt="N8-RT-890 – APRS-Empfang mit Laufschrift für das Radtel RT-890">
</p>

<h1 align="center">N8-RT-890</h1>
<p align="center"><b>Offene Firmware im N8-Design für das Radtel RT-890 – mit APRS-Empfang, Laufschrift und eigenem Flasher.</b><br>
Ein Projekt von <a href="https://github.com/dhartmann1979/n8schicht">Die N8schicht</a>.</p>

<p align="center">
  <a href="docs/handbuch/Handbuch.md">📖 Handbuch</a> ·
  <a href="#n8-flasher">⚡ Flasher</a> ·
  <a href="CHANGELOG.md">📝 Änderungen</a> ·
  <a href="IMPRESSUM.md">⚖️ Impressum</a> ·
  <a href="THIRD_PARTY_NOTICES.md">🧩 Lizenzen</a>
</p>

<p align="center">
  <img src="docs/screenshots/start.png" width="240" alt="Startbild">
  <img src="docs/screenshots/ticker.png" width="240" alt="Hauptbildschirm mit APRS-Laufschrift">
  <img src="docs/screenshots/liste.png" width="240" alt="Liste der gehörten APRS-Stationen">
</p>

> **⚠️ Erst lesen, dann flashen.** Die Abbilder sind für die Platine **PCB 2.0** gebaut.
> Vor dem ersten Flashen **unbedingt den SPI-Speicher sichern** (der N8-Flasher kann das): Darin liegt die
> Kalibrierung deines Geräts, die sich nicht neu erzeugen lässt. Die N8-Fassung ist am PC getestet
> (Decoder-Tests, Bildschirm-Simulator, Flash-Protokoll gegen ein simuliertes Gerät), aber **noch nicht an
> echter Hardware**. Rückmeldungen bitte als Issue. Der Bootloader des RT-890 kann sich nicht selbst
> überschreiben – ein missglückter Flash lässt sich jederzeit wiederholen.

## Zwei Varianten

| Datei | Für wen |
|---|---|
| `N8-RT-890-APRS-PCB2.0.bin` | **APRS-Empfang** auf der eingestellten Frequenz (z. B. 144,800 MHz) mit Laufschrift, Stationsliste, Entfernung und Richtung. Ohne Sprachansagen, NOAA und Spektrum-Voreinstellungen (Platz im 59-KB-Flash). |
| `N8-RT-890-Standard-PCB2.0.bin` | **Normale Firmware** ohne APRS: FM schmal/breit, Rauschsperre, CTCSS/DCS, flüssiges S-Meter, Sprachansagen und Spektrum-Voreinstellungen an Bord. |

Beide Varianten haben das **flüssige S-Meter** und das N8-Startbild.

## Was es kann

| | |
|---|---|
| 📡 **APRS-Empfang** | Bell 202, 1200 Bd, direkt mit dem Funkchip BK4819 – kein externes Modem, kein Handy. Dekodiert Positionen (unkomprimiert, komprimiert, Mic-E), Objekte, Status und Nachrichten. |
| 🎞️ **Laufschrift** | Im Bereich der zweiten VFO-Anzeige läuft ein Ticker mit den letzten Stationen: Rufzeichen (blau), Entfernung, Richtung, Kommentar. Kopfzeile mit Zahl der Stationen und Pakete, Fußzeile mit QTH und Alter des letzten Pakets. |
| 📋 **Stationsliste** | Die letzten 12 Stationen, neueste oben. Detailseite mit Position, Entfernung und Kurs in Grad, Alter, Paketzahl, direkt/über Digi und Kommentar. |
| 🧭 **Entfernung & Richtung** | Eigener Standort als Maidenhead-Locator (z. B. `JO42GG`) im Menü. |
| 🔔 **Signalton** | Kurzer Ton und Display an, wenn eine neue Station gehört wird (abschaltbar). |
| 📻 **Funkbetrieb** | Alles aus der OEFW-Community-Firmware: FM N/W, AM, SSB-Empfang, CTCSS/DCS, Scanner, Spektrum, Frequenzdetektor, UKW-Radio, Kanäle mit Namen, CHIRP-kompatibel. |
| 📶 **Flüssiges S-Meter** | 25 Messungen pro Sekunde, schneller Anstieg, sanftes Abklingen; dBm- und S-Wert ruhig 4× pro Sekunde. |
| ⚡ **N8-Flasher** | Ein Programm für Linux, Windows und macOS: SPI-Backup, Firmware flashen, Prüfungen, Berechtigungen. |

<p align="center">
  <img src="docs/screenshots/ticker-lauf.png" width="240" alt="Laufschrift">
  <img src="docs/screenshots/detail.png" width="240" alt="Detailseite einer Station">
  <img src="docs/screenshots/ticker-hell.png" width="240" alt="Helles Design">
</p>

### Und DMR?

Geht auf dem RT-890 nicht – mit keiner Firmware. Im Gerät steckt nur der Analog-Funkchip BK4819 (FM/AM).
Für DMR fehlen ein DMR-Basisband-Chip und der AMBE+2-Sprachcodec; beides lässt sich nicht per Software
nachrüsten. Für DMR passt ein Handfunkgerät mit OpenGD77/OpenRTX oder ein Hotspot wie der
[N8-HotSpot](https://github.com/dhartmann1979/N8-HotSpot).

## N8-Flasher

<p align="center"><img src="docs/screenshots/flasher.png" width="520" alt="N8-RT-890 Flasher"></p>

Fertige Programme liegen unter [Releases](https://github.com/dhartmann1979/N8-RT-890/releases):

| System | Datei | Start |
|---|---|---|
| Windows 10/11 | `N8-RT-890-Flasher-Windows.exe` | Doppelklick. Treiber für das Programmierkabel (meist CH340) muss installiert sein. |
| macOS | `N8-RT-890-Flasher-macOS.zip` | Entpacken, beim ersten Mal **Rechtsklick → Öffnen** (nicht signiert). Anschluss heißt `/dev/cu.usbserial-…`. |
| Linux x86_64 | `N8-RT-890-Flasher-Linux-x86_64` | `chmod +x` und starten. Fehlt die Berechtigung für `/dev/ttyUSB0`, zeigt der Flasher das an und korrigiert es auf Knopfdruck (Gruppe `dialout`/`uucp`, danach neu anmelden). |

Beide Firmware-Varianten sind im Flasher eingebaut; wahlweise lädt er das **neueste Release von GitHub**
(mit SHA-256-Prüfung) oder nimmt eine eigene `.bin`-Datei. Vor dem Schreiben prüft er Größe, Stack-Zeiger und
Startvektor – Dateien für andere Geräte werden abgelehnt.

**So geht's:**
1. **SPI-Backup** – Funkgerät normal einschalten, Kabel fest einstecken, *SPI-Backup erstellen* (4 MB, dauert 6–8 Minuten). Datei gut aufheben.
2. **Bootloader** – Funkgerät aus, **Seitentaste 1 und 2 gedrückt halten** und einschalten. Die grüne LED leuchtet, das Display bleibt dunkel.
3. Variante wählen, *Firmware flashen*. Das Gerät startet danach von selbst neu.

Ohne Oberfläche (alle Systeme, Python 3 mit `pyserial`):

```bash
python3 tools/flasher/n8_flasher.py --list
python3 tools/flasher/n8_flasher.py --port /dev/ttyUSB0 --backup rt890-spi.bin
python3 tools/flasher/n8_flasher.py --port /dev/ttyUSB0 --flash latest --variant APRS
python3 tools/flasher/n8_flasher.py --port COM3 --flash dist/N8-RT-890-Standard-PCB2.0.bin
```

## APRS in 30 Sekunden

1. Flashen (Variante **APRS**), Frequenz **144,800 MHz** einstellen, Schmalband `N`.
2. **Menü → „APRS Empfang“ → On.** Alternativ **MENU lang drücken** – das schaltet APRS ein und öffnet die Liste.
3. **Menü → „APRS Standort“** – eigenen Locator eintippen (`#` schaltet auf Buchstaben), dann gibt es Entfernung und Richtung.

Alles Weitere im [Handbuch](docs/handbuch/Handbuch.md).

## Selbst bauen

```bash
sudo apt install gcc-arm-none-eabi libnewlib-arm-none-eabi
git submodule update --init --recursive --depth=1
make release                        # dist/N8-RT-890-APRS-PCB2.0.bin und …-Standard-PCB2.0.bin
make ENABLE_APRS=0                  # nur Standard
cc -I. -DAPRS_HOST_TEST -o t tests/aprs_host/test_aprs.c app/aprs.c && ./t   # Decoder-Test
make -C tools/sim run               # Bildschirmfotos aus dem Simulator
sh tests/flasher/test_flasher.sh    # Flasher gegen simuliertes RT-890
```

Wichtige Schalter im `Makefile`: `ENABLE_APRS`, `ENABLE_SMOOTH_SMETER`, `PCB_VER_2_1` (Platine 2.1, ungetestet).
Ein Tag `v*` baut über GitHub Actions Firmware und Flasher für alle drei Systeme und legt das Release an.

## Herkunft und Dank

- Basis: [OEFW-community/RT-890-custom-firmware](https://github.com/OEFW-community/RT-890-custom-firmware), entstanden aus DualTachyons Nachbau der Radtel-Firmware 1.34 ([Original-README](docs/OEFW-README.md)).
- APRS-Empfangsverfahren (FSK-Einheit des BK4819 als Bit-Schieber) und Positions-Parser nach [nsnw/uv-k5-aprs](https://github.com/nsnw/uv-k5-aprs), HDLC-Ansatz nach Dire Wolf.
- Flash-Protokoll nach DualTachyons [RT-890-Flasher](https://github.com/OEFW-community/radtel-rt-890-flasher).

Lizenz: Apache 2.0 (siehe [LICENSE](LICENSE) und [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)).
Senden nur mit gültiger Amateurfunk-Genehmigung und nur in den dafür zugelassenen Bändern.
