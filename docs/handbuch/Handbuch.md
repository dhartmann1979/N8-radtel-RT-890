# N8-RT-890 – Handbuch

<p align="center"><img src="../../assets/brand/n8-rt-890-256.png" width="128" alt="N8-RT-890"></p>

Firmware-Version 0.1.0 · Platine PCB 2.0 · Varianten **APRS** und **Standard**

> Die Bildschirmfotos stammen aus dem Simulator (`tools/sim`), der den echten Anzeige-Code der Firmware
> ausführt. Auf dem Gerät sieht die Schrift etwas anders aus, weil das Funkgerät seinen eigenen
> Zeichensatz im SPI-Speicher hat. Der obere VFO-Bereich ist im Simulator nur angedeutet.

## Inhalt

1. [Vorbereitung und Backup](#1-vorbereitung-und-backup)
2. [Flashen mit dem N8-Flasher](#2-flashen-mit-dem-n8-flasher)
3. [Startbild](#3-startbild)
4. [APRS einschalten](#4-aprs-einschalten)
5. [Die Laufschrift](#5-die-laufschrift)
6. [Stationsliste und Detailseite](#6-stationsliste-und-detailseite)
7. [Menüpunkte](#7-menüpunkte)
8. [Flüssiges S-Meter](#8-flüssiges-s-meter)
9. [Was ändert sich gegenüber der Basis-Firmware?](#9-was-ändert-sich-gegenüber-der-basis-firmware)
10. [Fehlersuche](#10-fehlersuche)
11. [Zurück zur Werks-Firmware](#11-zurück-zur-werks-firmware)

---

## 1. Vorbereitung und Backup

Du brauchst:

- ein Radtel RT-890 mit **PCB 2.0**,
- das USB-Programmierkabel (Kenwood-Stecker; meist mit CH340-Chip),
- den N8-Flasher (siehe [Releases](https://github.com/dhartmann1979/N8-RT-890/releases)).

**Zuerst das SPI-Backup.** Im 4-MB-SPI-Speicher liegen Kanäle, Einstellungen, Zeichensatz,
Sprachansagen und vor allem die **Kalibrierung** deines Geräts. Ohne Backup lässt sie sich nicht
wiederherstellen.

1. Funkgerät **ganz normal** einschalten.
2. Kabel einstecken – fest, bis es spürbar einrastet. Ein halb steckender Stecker ist die häufigste
   Fehlerquelle.
3. Im Flasher den Anschluss wählen, **SPI-Backup erstellen** und einen Speicherort wählen.
4. Nach 6–8 Minuten liegt die Datei mit einer `.sha256`-Prüfsumme daneben. An zwei Orten aufheben.

## 2. Flashen mit dem N8-Flasher

<p align="center"><img src="../screenshots/flasher.png" width="520" alt="N8-RT-890 Flasher"></p>

1. **Anschluss** wählen. Unter Linux meldet der Flasher grün „Zugriff in Ordnung“ oder rot, welche
   Gruppe fehlt. *Berechtigung korrigieren* trägt dich ein (Passwortabfrage), danach einmal ab- und
   wieder anmelden.
2. **Variante** wählen: *APRS* oder *Standard*. Als Quelle reicht *Mitgelieferte Firmware*;
   *Neueste von GitHub* holt das aktuelle Release, *Datei wählen …* nimmt eine eigene `.bin`.
   Der Flasher zeigt Version, Variante, Größe und Prüfsumme an.
3. Funkgerät **in den Bootloader** bringen: ausschalten, **Seitentaste 1 und Seitentaste 2 gedrückt
   halten**, einschalten. Die **grüne LED** leuchtet, das Display bleibt dunkel.
4. **Firmware flashen** und die Rückfragen bestätigen. Nach etwa 15 Sekunden startet das Gerät neu.

Geht etwas schief (Kabel gezogen, Abbruch), einfach wieder in den Bootloader und erneut flashen – der
Bootloader selbst wird nie überschrieben.

**Kommandozeile** (alle Systeme):

```bash
python3 tools/flasher/n8_flasher.py --list
python3 tools/flasher/n8_flasher.py --port /dev/ttyUSB0 --backup rt890-spi.bin
python3 tools/flasher/n8_flasher.py --port /dev/ttyUSB0 --flash bundled --variant APRS
python3 tools/flasher/n8_flasher.py --port COM3 --flash latest --variant Standard
python3 tools/flasher/n8_flasher.py --port /dev/ttyUSB0 --fix-permissions
```

## 3. Startbild

<p align="center"><img src="../screenshots/start.png" width="320" alt="Startbild"></p>

Nach dem Logo (falls eingeschaltet) erscheint knapp eine Sekunde lang das N8-Startbild mit Variante und
Version. Ist „Startup Volt.“ an, steht die Akkuspannung darunter; ist „Startup Text“ an, folgt danach
dein Begrüßungstext.

## 4. APRS einschalten

*Nur Variante APRS.*

1. Den **oberen VFO** (den aktiven) auf **144,800 MHz** stellen, Bandbreite **N**, Rauschsperre wie
   gewohnt. APRS wird immer auf der Frequenz des aktiven VFO empfangen.
2. **Menü → APRS Empfang → On** – oder einfach **MENU lang drücken**: Das schaltet APRS ein und
   öffnet gleich die Stationsliste.
3. Für Entfernung und Richtung: **Menü → APRS Standort** und den eigenen Maidenhead-Locator eingeben.

Solange APRS läuft:

- Der Bereich des zweiten VFO zeigt das APRS-Feld. Dual Watch (Zweikanal-Überwachung) und der
  Stromsparmodus ruhen, damit der Empfänger auf der APRS-Frequenz bleibt.
- Du hörst die Pakete im Lautsprecher, wenn die Rauschsperre öffnet. Der Decoder arbeitet unabhängig
  von der Rauschsperre.
- Senden mit PTT geht wie immer. Danach nimmt APRS den Empfang von selbst wieder auf.
- Der DTMF-Empfang ist aus.

## 5. Die Laufschrift

<p align="center">
  <img src="../screenshots/warten.png" width="300" alt="Vor dem ersten Paket">
  <img src="../screenshots/ticker.png" width="300" alt="Laufschrift">
</p>

| Zeile | Inhalt |
|---|---|
| Kopfzeile (nachtblau) | **APRS**, Zahl der gehörten **Stationen** (STN) und **Pakete** (PKT) seit dem Einschalten |
| Laufschrift | die letzten vier Stationen: **Rufzeichen** (blau), Entfernung, Richtung, Kommentar – getrennt durch `+++` |
| Fußzeile (grau) | dein **QTH**-Locator und das Alter des letzten Pakets (**VOR 12S**, **VOR 5M** …) |

Ohne Locator steht statt Entfernung und Richtung die Position in Dezimalgrad (`52.298N 8.912E`).
Die Richtung ist eine Kompassrose mit acht Stufen (N, NO, O, SO, S, SW, W, NW).

<p align="center"><img src="../screenshots/ticker-hell.png" width="300" alt="Helles Design"></p>

Im hellen Design (*Dark Theme: Off*) bleibt die Kopfzeile nachtblau, der Rest folgt dem Design.

Die Laufschrift pausiert, solange ein Hinweisfenster offen ist, das Display aus ist, das UKW-Radio läuft
oder ein Menü offen ist.

## 6. Stationsliste und Detailseite

<p align="center">
  <img src="../screenshots/liste.png" width="300" alt="Stationsliste">
  <img src="../screenshots/detail.png" width="300" alt="Detailseite">
</p>

**MENU lang** öffnet die Liste (die Tastenaktion „APRS Liste“ kannst du unter *Key … Long* auch auf eine
andere Taste legen).

| Taste | Liste | Detailseite |
|---|---|---|
| ▲ / ▼ | Station wählen | – |
| MENU | Detailseite öffnen | zurück zur Liste |
| EXIT | zurück zum Hauptbildschirm | zurück zur Liste |

Die Liste hält die **12 zuletzt gehörten Stationen**, die neueste steht oben. Kommt ein neues Paket,
springt die Auswahl nach oben. Die Detailseite zeigt:

1. Position in Dezimalgrad,
2. Entfernung, Kurs in Grad und Richtung (mit QTH),
3. Alter des letzten Pakets, Zahl der Pakete, **dir** = direkt gehört, **dig** = über einen Digipeater,
4. Kommentar auf zwei Zeilen (Objekte als `NAME: Text`, Nachrichten als `@EMPFÄNGER: Text`).

Die Liste lebt im Arbeitsspeicher und ist nach dem Ausschalten leer.

## 7. Menüpunkte

Die drei neuen Einträge stehen hinter **FM Standby**.

| Menüpunkt | Werte | Bedeutung |
|---|---|---|
| **APRS Empfang** | Off / On | APRS-Decoder und Laufschrift an |
| **APRS Standort** | 6 Zeichen | Maidenhead-Locator, z. B. `JO42GG`. Ziffern direkt, `#` schaltet auf Buchstaben (T9 wie beim Kanalnamen), `*` löscht. Mit 4 Zeichen (`JO42`) wird die Feldmitte genommen. |
| **APRS Signalton** | Off / On | kurzer Ton und Display an, wenn eine **neue** Station gehört wird |

Den Locator findest du z. B. über die Locator-Karte im Netz oder in den Einstellungen deiner APRS-App.

## 8. Flüssiges S-Meter

Beide Varianten messen die Signalstärke 25× pro Sekunde statt 2×. Der Balken steigt schnell
(halber Weg pro Messung) und fällt sanft (ein Sechstel pro Messung). dBm- und S-Wert werden 4× pro
Sekunde geschrieben, damit sie lesbar bleiben.

## 9. Was ändert sich gegenüber der Basis-Firmware?

| | APRS | Standard |
|---|---|---|
| APRS-Empfang, Laufschrift, Liste | ✔ | – |
| Flüssiges S-Meter | ✔ | ✔ |
| N8-Startbild | ✔ | ✔ |
| Sprachansagen | – | ✔ |
| Spektrum-Voreinstellungen | – | ✔ |
| NOAA-Wetterfunk | – | – |
| Menüpunkte nach „FM Standby“ | um 3 verschoben | unverändert |
| MENU lang (Werkseinstellung der Tasten) | APRS Liste | DTMF Decode |

Alle anderen Funktionen (Scanner, Spektrum, Frequenzdetektor, UKW-Radio, AM-Fix, CHIRP …) sind wie in der
OEFW-Community-Firmware.

## 10. Fehlersuche

| Problem | Lösung |
|---|---|
| Flasher: „antwortet nicht“ | Kabel fester einstecken, richtigen Anschluss wählen, Treiber (CH340) installieren. |
| „nicht im Bootloader“ | Aus, **beide** Seitentasten halten, ein – grüne LED muss leuchten. |
| „ist im Bootloader“ beim Backup | Für das Backup das Gerät normal einschalten. |
| Linux: keine Berechtigung | *Berechtigung korrigieren* oder `--fix-permissions`, danach ab- und anmelden. |
| macOS: „kann nicht geöffnet werden“ | Rechtsklick → Öffnen (das Programm ist nicht signiert). |
| Keine APRS-Pakete | Frequenz 144,800 MHz im **aktiven** VFO? „APRS Empfang“ an? Pakete hörbar? Schmalband `N` probieren, Antenne prüfen. |
| Keine Entfernung | „APRS Standort“ setzen (Locator mit Buchstaben). |
| Einzelne Pakete fehlen | Bei schwachen Signalen normal; auch Tastentöne während eines Pakets können stören. |

## 11. Zurück zur Werks-Firmware

1. eine Werks-Firmware von Radtel bzw. der [OEFW-Community](https://github.com/OEFW-community/RT-890-custom-firmware)
   mit dem N8-Flasher (*Datei wählen …*) in den Bootloader schreiben,
2. nur falls Einstellungen oder Kalibrierung verloren sind: das SPI-Backup zurückspielen – wie das geht,
   beschreibt die [SPI-Seite im OEFW-Wiki](https://github.com/OEFW-community/RT-890-custom-firmware/wiki/SPI).
   N8-RT-890 selbst verändert nur den erweiterten Einstellungsbereich und lässt Kalibrierung, Kanäle und
   Zeichensatz unangetastet.

---

Impressum: [IMPRESSUM.md](../../IMPRESSUM.md) · Lizenzen: [THIRD_PARTY_NOTICES.md](../../THIRD_PARTY_NOTICES.md)
