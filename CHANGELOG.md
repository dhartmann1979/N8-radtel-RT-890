# Änderungen

Alle Versionen von N8-RT-890. Format nach [Keep a Changelog](https://keepachangelog.com/de/1.1.0/),
Versionen nach [SemVer](https://semver.org/lang/de/).

## [0.1.0] – 2026-12-03

Erste Fassung von N8-RT-890 auf Basis der OEFW-Community-Firmware (Stand `8970a84`).
**Am PC geprüft, an echter Hardware noch ungetestet** – bitte vor dem Flashen das SPI-Backup machen.

### Neu: APRS-Empfang (Variante „APRS“)

- **Empfang ohne Zusatzhardware.** Die FSK-Einheit des Funkchips BK4819 wird als Bit-Schieber für
  1200 Bd betrieben und auf das Synchronmuster gesetzt, das eine Folge von AX.25-Flags nach der
  NRZI-Kodierung ergibt (`0xFEFEFEFE`). Alles Weitere – NRZI-Dekodierung, Flag-Suche, Entfernen der
  Stopfbits, FCS-Prüfung (CRC-16/X.25) – läuft in Software, Bit für Bit, während die Daten aus dem
  FIFO des Chips kommen. Verfahren nach nsnw/uv-k5-aprs.
- **Abfrage statt Interrupt.** Die Firmware fragt das Interrupt-Register des BK4819 in jeder Runde der
  Hauptschleife ab und liest bei „FIFO fast voll“ vier Wörter (64 Bit). Auch während die Laufschrift
  gezeichnet wird, leert sie das FIFO alle 32 Spalten.
- **Selbstheilung.** Alle 500 ms prüft die Firmware die FSK-Register (0x58, 0x72, 0x3F) und richtet sie
  neu ein, falls Signaltöne, DTMF, Roger-FSK-ID oder ein Frequenzwechsel sie verstellt haben. Bleibt
  der Bytezähler des Chips nach einem Paket hängen, wird nach 700 ms geleert und neu gestartet.
- **Zusammenspiel mit der Basis-Firmware.** Solange APRS läuft, verändern die Funktionen für FSK-ID,
  DTMF-Empfang und Zweikanal-Überwachung (Dual Watch) die FSK-Einheit nicht und Sparmodus und
  Dual Watch ruhen. Beim Senden bleibt alles wie gewohnt; danach geht APRS von selbst wieder auf
  Empfang.
- **Formate:** Positionen unkomprimiert (auch mit Zeitstempel und Kurs/Geschwindigkeit),
  komprimiert (Base91) und Mic-E (auch Kenwood mit `]…=`), Objekte (`;`), Status (`>`) und
  Nachrichten (`:` → Anzeige `@EMPFÄNGER: Text`). Nicht lesbare Positionen werden als Rohtext gezeigt.
- **Stationstabelle** mit 12 Einträgen, neueste oben, mit Paketzahl, Alter und „direkt/über Digi“
  (H-Bit im Pfad). Ein Statuspaket übernimmt die zuletzt bekannte Position der Station.
- **Entfernung und Richtung** zum eigenen QTH-Locator (6 Stellen, Mitte des Kleinfelds) – rein
  ganzzahlig gerechnet, ohne Fließkomma und ohne 64-Bit-Division.

### Neu: Anzeige

- **Laufschrift** im Bereich der zweiten VFO-Anzeige: Rufzeichen in N8-Blau, Entfernung, Richtung
  (N, NO, O, …) und Kommentar der letzten vier Stationen, getrennt durch `+++`. 50 Pixel pro Sekunde,
  Glyphen direkt aus dem Zeichensatz im SPI-Speicher, ein Adressfenster pro Bild.
- **Kopfzeile** (nachtblau, „APRS“ in N8-Gelb) mit Stationen und Paketen, **Fußzeile** mit QTH und
  Alter des letzten Pakets.
- Vor dem ersten Paket: „N8-RT-890 APRS warte auf Pakete 144.800 MHz“.
- **Stationsliste** (Taste MENU lang): fünf Zeilen, Auswahl in N8-Blau, Titel in der Statuszeile.
  **Detailseite** (MENU): Position in Dezimalgrad, Entfernung und Kurs in Grad, Alter, Paketzahl,
  direkt/Digi, Kommentar auf zwei Zeilen. EXIT geht zurück.
- Das APRS-Feld wird nur neu gezeichnet, wenn sich etwas geändert hat (die Basis-Firmware ruft beim
  Empfang alle 2 ms das Zeichnen dieses Bereichs auf – das wird jetzt abgefangen).

### Neu: Menü und Tasten

- **APRS Empfang** (On/Off), **APRS Standort** (Locator per T9, `#` wechselt zu Buchstaben),
  **APRS Signalton** (On/Off: Ton und Display an bei neuer Station). Die Einträge stehen hinter
  „FM Standby“; die Nummern der folgenden Menüpunkte verschieben sich um drei.
- Neue Tastenaktion **„APRS Liste“**. Beim ersten Start wird sie auf **MENU lang** gelegt (vorher
  DTMF Decode); sie schaltet APRS bei Bedarf auch ein.
- Die Einstellungen liegen im erweiterten Einstellungsbereich (SPI ab `0x3D5014`), gekennzeichnet mit
  `0xA5` – ältere Einstellungen bleiben unverändert.

### Neu: Variante „Standard“

- Gleiche Firmware ohne APRS, dafür mit **Sprachansagen** und **Spektrum-Voreinstellungen**:
  FM schmal/breit, Rauschsperre, CTCSS/DCS wie gewohnt.

### Neu: flüssiges S-Meter (beide Varianten)

- RSSI alle **40 ms** statt alle 500 ms, geglättet: halber Weg zum neuen Wert beim Anstieg, ein Sechstel
  beim Abfallen. Der Balken bewegt sich 25× pro Sekunde, dBm- und S-Wert werden ruhig 4× pro Sekunde
  geschrieben. Schalter `ENABLE_SMOOTH_SMETER`.

### Neu: N8-Design

- **Startbild** „N8schicht · N8-RT-890 · APRS-Empfang/Standard · Version“ in N8-Blau (#0A84FF),
  N8-Gelb (#FFD60A) und Nachtblau, danach wie gewohnt Spannung und Begrüßungstext.
- Versionsanzeige im Menü: „N8-RT-890 V0.1.0“, Variante und Git-Stand.
- Vollständiges Icon-Set (`assets/brand`: SVG, PNG 16–512, `favicon.ico`, Apple-Touch-Icon, Banner).

### Neu: N8-Flasher für Linux, Windows und macOS

- Eine Oberfläche im N8-Design (Python/Tk), als fertiges Programm für alle drei Systeme gebaut.
- **Beide Firmware-Varianten eingebaut**, alternativ neuestes GitHub-Release (mit SHA-256-Prüfung)
  oder eigene Datei.
- **Prüfung vor dem Schreiben:** Größe (≤ 60 416 Byte), Stack-Zeiger im RAM, Startvektor im
  Programmbereich ab 0x08001400; Erkennung von N8-Version und Variante im Abbild.
- **SPI-Backup** (4 MB, mit `.sha256`-Datei und drei Leseversuchen je Block).
- **Berechtigungen:** Unter Linux prüft der Flasher den Zugriff auf den Anschluss, nennt die nötige
  Gruppe und trägt den Benutzer auf Knopfdruck ein (`pkexec`/`sudo usermod -aG`).
- Rückfragen vor dem Flashen (Backup vorhanden? PCB 2.0? Fremde Firmware?), Abbrechen jederzeit.
- Kommandozeile: `--list`, `--check`, `--backup`, `--flash DATEI|latest|bundled`, `--variant`,
  `--fix-permissions`.
- Bei vollständigem Abbild startet das Gerät nach dem letzten Block neu; eine fehlende Bestätigung
  dieses letzten Blocks gilt daher nicht als Fehler.

### Platz im Flash (APRS-Variante)

- NOAA-Wetterfunk (in Europa ohne Nutzen), Spektrum-Voreinstellungen und Sprachansagen sind aus,
  Link-Zeit-Optimierung (LTO) ist an. `strlen`, `strcmp` und `memmove` aus der C-Bibliothek sind durch
  kleine eigene Schleifen ersetzt (über 1 KB gespart). Frei bleiben rund 500 Byte.

### Tests und Werkzeuge

- `tests/aprs_host`: Decoder-Test am PC – AX.25-Rahmen werden HDLC/NRZI-kodiert, in FIFO-Wörter
  verpackt wie im Chip und durch den echten Decoder geschickt (Positionen aller Formate, Objekte,
  Nachrichten, Mic-E, Störung im Rahmen, Überlauf der Tabelle, Entfernung und Richtung).
- `tools/sim`: Bildschirm-Simulator, der den echten Anzeige-Code ausführt und die Bilder für die Doku
  erzeugt (Zeichensatz des Geräts durch DejaVu ersetzt).
- `tests/flasher`: simuliertes RT-890 an einem Pseudo-Terminal; prüft Flashen (bytegleich),
  SPI-Backup (4 MB) und die Ablehnung im falschen Modus.
- GitHub Actions: Tests, beide Firmware-Varianten, Flasher für drei Systeme, Release beim Tag `v*`.
  Die Arbeitsabläufe der Basis-Firmware wurden ersetzt.

### Bekannte Grenzen

- Nur Empfang, kein APRS-Senden.
- DMR ist mit dem BK4819 nicht möglich.
- Während APRS läuft, ist der DTMF-Empfang aus.
- Kurze Signaltöne (Tastenton, neue Station) können ein gleichzeitig laufendes Paket stören.
- Nur PCB 2.0 gebaut; PCB 2.1 (`PCB_VER_2_1=1`) ist ungetestet.
