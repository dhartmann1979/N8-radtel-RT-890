# N8-radtel-RT-890 – Handbuch

<p align="center"><img src="../../assets/brand/banner.png" width="640" alt="N8 radtel RT-890"></p>

Version 0.3.1 · Platine PCB 2.0 · Firmware-Varianten **Standard** (Default) und **APRS** · N8 RT-890 CPS für Windows,
Linux und macOS

> [!WARNING]
> Alles ist am PC geprüft, an echter Hardware aber noch nicht getestet. Mach vor dem ersten Flashen das SPI-Backup
> (Kapitel 3).

> Die Bilder vom Funkgerät stammen aus dem Simulator (`tools/sim`), der den echten Anzeige-Code der Firmware ausführt.
> Auf dem Gerät sieht die Schrift etwas anders aus, weil das RT-890 seinen eigenen Zeichensatz im SPI-Speicher hat.
> Der obere VFO-Bereich ist im Simulator nur angedeutet.

## Inhalt

1. [Was du brauchst](#1-was-du-brauchst)
2. [Die CPS installieren und einrichten](#2-die-cps-installieren-und-einrichten)
3. [SPI-Backup](#3-spi-backup)
4. [Firmware flashen](#4-firmware-flashen)
5. [Kanäle bearbeiten (Codeplug)](#5-kanäle-bearbeiten-codeplug)
6. [Am Funkgerät: Startbild und Hauptbild](#6-am-funkgerät-startbild-und-hauptbild)
7. [Das N8-Menü](#7-das-n8-menü)
8. [Das S-Meter](#8-das-s-meter)
9. [APRS-Empfang (Variante APRS)](#9-aprs-empfang-variante-aprs)
10. [Funkmodus AFU / Freifunk](#10-funkmodus-afu--freifunk)
11. [Grundeinstellungen, Bandplan, Frequenzpläne, RepeaterMap](#11-grundeinstellungen-bandplan-frequenzpläne-repeatermap)
12. [Kommandozeilen-Flasher](#12-kommandozeilen-flasher)
13. [Fehlersuche](#13-fehlersuche)
14. [Zurück zur Werks-Firmware](#14-zurück-zur-werks-firmware)

---

## 1. Was du brauchst

- ein Radtel RT-890 mit **PCB 2.0**,
- das USB-Programmierkabel mit Kenwood-Stecker (meist mit CH340-Chip),
- die **N8 RT-890 CPS** aus den [Releases](https://github.com/dhartmann1979/N8-radtel-RT-890/releases/latest).
  Beide Firmware-Varianten sind darin schon eingebaut.

Welche Variante passt zu dir?

| | Standard (Default) | APRS |
|---|---|---|
| N8-Design, Kachelmenü, Iconset, deutsches Menü | ✔ | ✔ |
| Butterweiches S-Meter | ✔ | ✔ |
| FM N/W, AM, SSB-Empfang, Rauschsperre, CTCSS/DCS, Scanner, Spektrum, UKW-Radio | ✔ | ✔ |
| Funkmodus AFU / Freifunk (PMR446, Freenet) | ✔ | ✔ |
| Frequenzdetektor | ✔ | – |
| Spektrum-Voreinstellungen, Scanlisten-Anzeige | ✔ | – |
| AM-Fix (bessere AM-Regelung bei starken Signalen, Flugfunk) | ✔ | – |
| APRS-Empfang mit Laufschrift, Stationsliste, Detailseite | – | ✔ |

Sprachansagen und NOAA-Wetterfunk sind in beiden Varianten aus, damit alles in den 59 KB Flash passt.

## 2. Die CPS installieren und einrichten

| System | So geht's |
|---|---|
| Windows | ZIP entpacken und `n8_rt890_cps.exe` starten. Den Kabeltreiber (CH340) vorher installieren. |
| macOS | ZIP entpacken, `N8-RT-890-CPS.app` per **Rechtsklick › Öffnen** starten (nur beim ersten Mal nötig, die App ist nicht signiert). |
| Linux | Archiv entpacken, im Ordner `./install.sh` (nur für dich) oder `sudo ./install.sh` (für alle) ausführen. Das Skript setzt die Dateirechte richtig, legt den Menüeintrag an und prüft, ob du in der Gruppe `dialout` (bzw. `uucp`) bist. Mit `sudo` trägt es dich selbst ein. |

<p align="center"><img src="../screenshots/cps/wizard.png" width="720" alt="Einrichtungs-Assistent"></p>

Beim ersten Start führt ein **Assistent** in drei Schritten durch die Einrichtung der Datenbank. Die Datenbank ist
verschlüsselt (SQLite3MultipleCiphers, ChaCha20-Poly1305). Der Assistent erzeugt ein zufälliges Salz. Ein Passwort ist
freiwillig: Ohne Passwort ist die Datei trotzdem verschlüsselt, der Schlüssel hängt dann am Salz. Mit Passwort fragt
die CPS bei jedem Start danach. Unter *System › Datenbank & Sicherheit* kannst du das später ändern.

<p align="center"><img src="../screenshots/cps/home.png" width="720" alt="Übersicht"></p>

Links steht der Menübaum mit den Gruppen **Gerät**, **Codeplug**, **Firmware** und **System**. Die Gruppen sind
zugeklappt und öffnen sich per Klick. Die Übersicht zeigt Verbindung, geladenen Codeplug und Firmware auf einen Blick.

<p align="center"><img src="../screenshots/cps/connect.png" width="720" alt="Verbindung"></p>

Unter **Gerät › Verbindung** wählst du den Anschluss (Windows `COM…`, Linux `/dev/ttyUSB…`, macOS
`/dev/cu.usbserial…`). *Prüfen* fragt das Funkgerät nach seiner Firmware. Fehlt unter Linux der Zugriff,
zeigt die Seite einen roten Hinweis. Der Knopf *Berechtigung korrigieren* trägt dich mit Passwortabfrage in die richtige
Gruppe ein. Danach einmal ab- und wieder anmelden.

## 3. SPI-Backup

Im 4-MB-SPI-Speicher liegen Kanäle, Einstellungen, Zeichensatz, Sprachansagen und vor allem die **Kalibrierung**
deines Geräts. Ohne Backup lässt sie sich nicht wiederherstellen.

<p align="center"><img src="../screenshots/cps/backup.png" width="720" alt="SPI-Backup"></p>

1. Funkgerät **ganz normal** einschalten.
2. Kabel einstecken, und zwar fest, bis es spürbar einrastet. Ein halb steckender Stecker ist die häufigste Fehlerquelle.
3. **Firmware › SPI-Backup** öffnen, Speicherort wählen und starten.
4. Nach 6–8 Minuten liegt die Datei mit einer `.sha256`-Prüfsumme daneben. Bewahre sie an zwei Orten auf.

## 4. Firmware flashen

<p align="center"><img src="../screenshots/cps/flash.png" width="720" alt="Firmware flashen"></p>

1. **Variante** wählen: *Standard* oder *APRS*.
2. **Quelle** wählen:
   - *Mitgeliefert*: die Firmware, die in dieser CPS-Version steckt (empfohlen).
   - *Neueste von GitHub*: lädt das aktuelle Release und prüft die SHA-256-Summe.
   - *Datei*: eine eigene `.bin`, etwa eine Werks-Firmware.

   Vor dem Schreiben prüft die CPS Größe, Stack-Zeiger und Startvektor und zeigt Version und Variante an.
3. Funkgerät **in den Bootloader** bringen: ausschalten, **Seitentaste 1 und Seitentaste 2 gedrückt halten** und
   einschalten. Die **grüne LED** leuchtet, das Display bleibt dunkel.
4. **Flashen** und die Rückfragen bestätigen. Nach etwa 15 Sekunden startet das Gerät neu und zeigt das N8-Startbild.

Geht etwas schief (Kabel gezogen, Abbruch), bring das Gerät einfach wieder in den Bootloader und flashe erneut. Der
Bootloader selbst wird nie überschrieben.

## 5. Kanäle bearbeiten (Codeplug)

Der **Codeplug** ist alles, was du sonst am Gerät einstellst: Kanäle, Begrüßungstext, Rauschsperre, Tasten und
APRS-Standort.

**Gerät › Lesen & Schreiben**: *Lesen* holt den Codeplug (Gerät normal eingeschaltet, nicht im Bootloader).
*Schreiben* spielt ihn zurück, danach startet das Gerät neu. Unter **Gerät › Projekte** speicherst du
Codeplugs in der Datenbank, öffnest sie wieder oder tauschst sie als Datei aus. CHIRP-Abbilder (`.img`) kann die CPS
auch importieren.

<p align="center"><img src="../screenshots/cps/channels.png" width="720" alt="Kanäle"></p>

**Codeplug › Kanäle** zeigt alle 999 Kanäle als Tabelle. Leere Kanäle blendest du mit *Leere zeigen* ein oder aus, das
Suchfeld filtert nach Name und Frequenz. Ein Klick öffnet den Kanal:

| Feld | Bedeutung |
|---|---|
| Name | bis 10 Zeichen, ohne Umlaute |
| RX / TX | Frequenz in MHz. Die Chips **Simplex**, **2 m −600 kHz**, **70 cm −7,6 MHz** und **70 cm +7,6 MHz** setzen die Sendefrequenz mit einem Klick. |
| RX- / TX-Ton | leer = aus, CTCSS als Zahl (z. B. `88.5`) oder DCS normal/invertiert (`D023N`, `D023I`). Ungültige Codes meldet die CPS beim Übernehmen. |
| Modulation | FM, AM, LSB, USB |
| Bandbreite | Schmal (12,5 kHz) oder Breit (25 kHz) |
| Leistung | Hoch oder Niedrig |
| Belegt-Sperre | Aus, Träger, CTCSS/DCS |
| Scrambler, Scanlisten | Scrambler 1–8 oder Aus, Kanal in Scanliste 1–8 |

<p align="center"><img src="../screenshots/cps/general.png" width="720" alt="Allgemein"></p>

**Codeplug › Allgemein**: Begrüßungstext, eigene ID, Rauschsperre, Mikrofonverstärkung und N8-Design (dunkel oder hell).

<p align="center">
  <img src="../screenshots/cps/aprs.png" width="49%" alt="APRS">
  <img src="../screenshots/cps/freifunk.png" width="49%" alt="Freifunk">
</p>

**Codeplug › APRS-Empfang**: APRS-Empfang ein, Signalton für neue Stationen und dein Maidenhead-Locator für Entfernung und
Richtung. Die Taste **MENU lang** wird dabei auf „APRS Liste“ gelegt.

**Codeplug › Freifunk-Kanäle**: trägt die 16 PMR446-Kanäle und die 6 Freenet-Kanäle (schmal, niedrige Leistung) in freie Speicherplätze ein. Wichtig: Das
RT-890 ist für diese Bänder nicht zugelassen. Senden ist dort nur mit einem zugelassenen Gerät erlaubt, Empfangen
geht immer.

## 6. Am Funkgerät: Startbild und Hauptbild

<p align="center">
  <img src="../screenshots/start.png" width="300" alt="Startbild">
  <img src="../screenshots/hauptbild.png" width="300" alt="Hauptbild">
  <img src="../screenshots/hauptbild-hell.png" width="300" alt="Hauptbild hell">
</p>

Das **Startbild** ist das Startlogo der N8-Firmware. Es zeigt die N8-Mondsichel mit Sternen, „N8“, Modell, einen
Segmentbalken und die Version. Es ersetzt das Radtel-Logo aus dem SPI-Speicher. Mit „Startlogo Ein“ (Gruppe Anzeige)
steht es 1,5 Sekunden, mit „Aus“ nur kurz. Ist „Start-Spannung“ an, steht die Akkuspannung darunter. Ist
„Starttext“ an, folgt danach dein Begrüßungstext.

Im **Hauptbild** trägt die Statuszeile das N8-Logo mit einer blauen Linie darunter. Mit *N8-Design* (Gruppe
Anzeige) schaltest du zwischen dunkel (Nachtschwarz/Blau) und hell um.

## 7. Das N8-Menü

<p align="center">
  <img src="../screenshots/menue.png" width="300" alt="Kachelmenü">
  <img src="../screenshots/menue-auswahl.png" width="300" alt="Kachel gewählt">
</p>

**MENU** öffnet das Kachelmenü mit zehn Gruppen. Jede Kachel zeigt ihre Ziffer und ein Symbol (Material Symbols,
20 × 20 Pixel mit geglätteten Kanten). Unten steht der Name der gewählten Gruppe. Solange das Menü offen ist, zeichnet
das Hauptbild nichts hinein: Akkuanzeige und Statussymbole erscheinen erst wieder im Hauptbild.

| Taste | Kachelmenü | Gruppe (Liste) | Einstellung |
|---|---|---|---|
| ▲ / ▼ | Kachel wählen | Eintrag wählen | Wert ändern |
| 1–9, 0 | Gruppe direkt öffnen | Eintrag 1–10 direkt anspringen | Ziffern eingeben (wo sinnvoll) |
| MENU | Gruppe öffnen | Einstellung öffnen | übernehmen |
| EXIT | zurück zum Hauptbild | zurück zum Kachelmenü | abbrechen |

<p align="center">
  <img src="../screenshots/menue-kanal.png" width="300" alt="Gruppe Kanal">
  <img src="../screenshots/menue-suchlauf.png" width="300" alt="Gruppe Suchlauf">
  <img src="../screenshots/einstellung.png" width="300" alt="Einstellung">
</p>

Jede Seite hat oben den N8-Banner mit Logo und Titel. In Listen ist der gewählte Eintrag blau hinterlegt, unten steht
die Position (z. B. `3/8`).

| Kachel | Gruppe | Einträge |
|---|---|---|
| 1 | **Kanal** | Schrittweite, Modulation, Bandbreite, Sendeleistung, Relais-Modus, Kanalname, Kanal sichern, Kanal löschen |
| 2 | **CTCSS/DCS** | CTCSS/DCS, RX CTCSS/DCS, TX CTCSS/DCS, DCS-Mutecode, DCS-Verschlüsselung, Scrambler, Tail-Ton |
| 3 | **Rauschsperre** | Squelch-Stufe, Squelch-Modus, Squelch RSSI, Squelch Rauschen, Squelch Glitch |
| 4 | **Senden** | TX-Vorrang, Mikrofon, Roger-Ton, Sendezeit max, Belegt-Sperre, VOX-Pegel, VOX-Verzögerung |
| 5 | **Suchlauf** | Richtung, Verweilzeit, Fortsetzen, Blinken, Scanliste 1–8, Aktive Liste |
| 6 | **Anzeige** | Zwei VFOs, N8-Design, Licht-Timer, Startlogo, Start-Spannung, Starttext |
| 7 | **Ton** | Tastenton, Startton |
| 8 | **Tasten** | Sperr-Timer, Seitentasten kurz/lang, Tasten 0–9/*/# lang, MENU lang, EXIT lang, Tasten zurücksetzen |
| 9 | **DTMF & ID** | DTMF-Verzögerung, DTMF-Abstand, DTMF-Modus, DTMF-Auswahl, DTMF-Anzeige, Eigene ID |
| 0 | **System** bzw. **System+APRS** | Funkmodus, (APRS Empfang, APRS Standort, APRS Signalton), Stromsparen, UKW-Standby, Werksreset, Version |

Umlaute stehen am Gerät als ae/oe/ue, weil der kleine Zeichensatz des RT-890 keine Umlaute kennt.

## 8. Das S-Meter

Beide Varianten messen die Signalstärke **50-mal pro Sekunde** (vorher 2-mal):

- **Weich:** Jeder Wert wird geglättet. Der Balken steigt schnell (ein Drittel des Wegs pro Messung) und klingt sanft
  ab (ein Zwölftel pro Messung).
- **Fein:** Der Balken bewegt sich in Sechzehntel-Pixeln. Die Spalte am Ende wird abgestuft gezeichnet, so wirkt die
  Bewegung stufenlos.
- **Schnell:** Neu gezeichnet werden nur die Spalten, die sich ändern. Das Display bleibt dadurch flüssig, auch während
  der Scanner läuft.
- **Spitzenwert:** Eine Marke hält das Maximum 0,7 Sekunden und sinkt dann langsam ab.
- **Skala:** Feine Striche alle 8 Pixel. Bis S9 ist der Balken N8-blau, darüber weiß.

Die dBm- und S-Werte als Zahl werden 5-mal pro Sekunde geschrieben, damit sie lesbar bleiben.

## 9. APRS-Empfang (Variante APRS)

<p align="center">
  <img src="../screenshots/start-aprs.png" width="300" alt="Startbild APRS">
  <img src="../screenshots/menue-system-aprs.png" width="300" alt="Gruppe System+APRS">
  <img src="../screenshots/menue-aprs.png" width="300" alt="Kachelmenü APRS">
</p>

### Einschalten

1. Den **oberen VFO** (den aktiven) auf **144,800 MHz** stellen, Bandbreite **Schmal**, Rauschsperre wie gewohnt.
   APRS wird immer auf der Frequenz des aktiven VFO empfangen.
2. **Menü › 0 System+APRS › APRS Empfang › Ein**. Schneller geht es mit **MENU lang**: Das schaltet APRS ein und
   öffnet gleich die Stationsliste.
3. Für Entfernung und Richtung unter **APRS Standort** den eigenen Maidenhead-Locator eingeben, z. B. `JO42GG`.
   Ziffern gibst du direkt ein, `#` schaltet auf Buchstaben (T9 wie beim Kanalnamen), `*` löscht. Mit 4 Zeichen
   (`JO42`) wird die Feldmitte genommen. Das geht auch bequem in der CPS.
4. **APRS Signalton** gibt einen kurzen Ton und schaltet das Display an, wenn eine **neue** Station gehört wird.

Solange APRS läuft:

- Der Bereich des zweiten VFO zeigt das APRS-Feld. Dual Watch und Stromsparen ruhen, damit der Empfänger auf der
  APRS-Frequenz bleibt.
- Du hörst die Pakete im Lautsprecher, wenn die Rauschsperre öffnet. Der Decoder arbeitet unabhängig von der
  Rauschsperre.
- Senden mit PTT geht wie immer, danach nimmt APRS den Empfang von selbst wieder auf.
- Der DTMF-Empfang ist aus.

### Die Laufschrift

<p align="center">
  <img src="../screenshots/warten.png" width="300" alt="Vor dem ersten Paket">
  <img src="../screenshots/ticker.png" width="300" alt="Laufschrift">
  <img src="../screenshots/ticker-lauf.png" width="300" alt="Laufschrift in Bewegung">
</p>

| Zeile | Inhalt |
|---|---|
| Kopfzeile | **APRS**, Zahl der gehörten **Stationen** (STN) und **Pakete** (PKT) seit dem Einschalten |
| Laufschrift | die letzten vier Stationen mit **Rufzeichen** (blau), Entfernung, Richtung und Kommentar, getrennt durch `+++` |
| Fußzeile | dein **QTH**-Locator und das Alter des letzten Pakets (**VOR 12S**, **VOR 5M** …) |

Ohne Locator steht statt Entfernung und Richtung die Position in Dezimalgrad (`52.298N 8.912E`). Die Richtung zeigt
eine Kompassrose mit acht Stufen (N, NO, O, SO, S, SW, W, NW). Die Laufschrift pausiert, solange ein Hinweisfenster
offen ist, das Display aus ist, das UKW-Radio läuft oder ein Menü offen ist.

### Stationsliste und Detailseite

<p align="center">
  <img src="../screenshots/liste.png" width="300" alt="Stationsliste">
  <img src="../screenshots/liste-auswahl.png" width="300" alt="Station gewählt">
  <img src="../screenshots/detail.png" width="300" alt="Detailseite">
</p>

| Taste | Liste | Detailseite |
|---|---|---|
| ▲ / ▼ | Station wählen | – |
| MENU | Detailseite öffnen | zurück zur Liste |
| EXIT | zurück zum Hauptbild | zurück zur Liste |

Die Liste hält die **12 zuletzt gehörten Stationen**, die neueste steht oben. Die Detailseite zeigt Position,
Entfernung, Kurs, Richtung, Alter, Zahl der Pakete, **dir** (direkt gehört) oder **dig** (über Digipeater) und den
Kommentar. Objekte erscheinen als `NAME: Text`, Nachrichten als `@EMPFÄNGER: Text`. Die Liste liegt im
Arbeitsspeicher und ist nach dem Ausschalten leer. Die Tastenaktion „APRS Liste“ kannst du in der Gruppe **Tasten**
auch auf eine andere Taste legen.

## 10. Funkmodus AFU / Freifunk

<p align="center">
  <img src="../screenshots/menue-system.png" width="300" alt="Gruppe System">
  <img src="../screenshots/funkmodus.png" width="300" alt="Funkmodus wählen">
</p>

Unter **Menü › 0 System › Funkmodus** (oder in der CPS unter *Codeplug › Funkmodus AFU/Freifunk*) wählst du:

| Modus | Senden | Leistung |
|---|---|---|
| **AFU** (Amateurfunk) | wie gewohnt in den Bändern des Geräts, keine zusätzliche Sperre | Hoch oder Niedrig wie eingestellt |
| **Freifunk** | nur auf den 16 **PMR446**-Kanälen (446,00625–446,19375 MHz) und den 6 **Freenet**-Kanälen (149,0250 / 149,0375 / 149,0500 / 149,0875 / 149,1000 / 149,1125 MHz), nur **FM schmal** | immer vom kalibrierten „Niedrig“ aus, zusätzlich je Dienst begrenzt |

Im Freifunk zeigt die Statuszeile **FF**, und statt H/L steht ein blaues **F** am VFO. Drückst du die PTT auf einer
anderen Frequenz, in AM/SSB oder mit 25 kHz Bandbreite, sendet das Gerät nicht, und das F wird rot. Geprüft wird die
Frequenz, die wirklich gesendet würde, also auch mit Relaisablage oder Relaismodus. Empfangen kannst du weiter überall.

**Was die Hardware kann:** Das RT-890 hat nur den analogen Funkchip BK4819. DMR gibt es auf diesem Gerät in keinem
Modus, Freifunk ist deshalb nur analog. Die Ausgangsleistung misst das Gerät nicht. Die Firmware begrenzt den Bias der
Endstufe in Prozent des kalibrierten „Niedrig“-Werts. Vorgabe ist PMR446 50 %, Freenet 100 %. Wie viele Milliwatt
herauskommen, hängt vom Gerät und der Frequenz ab. Miss einmal mit einem Leistungsmesser an 50 Ω nach und stell die
Prozentwerte in der CPS so ein, dass PMR446 unter 500 mW und Freenet unter 1 W bleibt.

<p align="center"><img src="../screenshots/cps/radiomode.png" width="720" alt="CPS: Funkmodus"></p>

> [!WARNING]
> Rechtlich erlaubt PMR446 500 mW ERP nur mit fest angebauter Antenne, Freenet 500 mW ERP – jeweils nur mit dafür
> zugelassenen Geräten. Das RT-890 ist für keinen der beiden Dienste zugelassen. Der Freifunk-Modus schützt vor
> Fehlbedienung, er ersetzt keine Zulassung.

In der Kanalliste der CPS steht bei eingeschaltetem Freifunk an jedem Kanal, der nicht senden darf, **„nur RX
(Freifunk)“**.

## 11. Grundeinstellungen, Bandplan, Frequenzpläne, RepeaterMap

### Grundeinstellungen

<p align="center"><img src="../screenshots/cps/presets.png" width="720" alt="CPS: Grundeinstellungen"></p>

Unter **Codeplug › Grundeinstellungen** sicherst du alles außer den Kanälen unter einem Namen: Begrüßungstext,
Rauschsperre, Tasten, Anzeige, DTMF, Funkmodus, APRS-Standort und die übrigen Menüeinstellungen. Die Einstellungen
liegen verschlüsselt in der Datenbank.

- **Übernehmen** schreibt die gesicherten Einstellungen in den geladenen Codeplug. Die Kanäle bleiben dabei erhalten.
  Danach mit *Gerät › Lesen & Schreiben › Schreiben* ans Funkgerät.
- Der **Stern** macht eine Voreinstellung zur Vorgabe. Jeder *Neue Codeplug* (Gerät › Projekte) startet dann damit
  statt mit den Werkseinstellungen.
- **Exportieren / Importieren** als `.n8preset`-Datei, z. B. für ein zweites Gerät oder einen zweiten Rechner.

### Bandplan

<p align="center"><img src="../screenshots/cps/bandplan.png" width="720" alt="CPS: Bandplan"></p>

Eingebaut ist ein vereinfachter Bandplan nach IARU Region 1 für 2 m und 70 cm. Die Kanalliste zeigt zu jeder
Sendefrequenz das Segment, z. B. „FM Simplex“ oder „FM-Relaiseingaben“. Sendefrequenzen in 2 m oder 70 cm außerhalb
eines Segments markiert sie gelb. Einen eigenen oder aktuelleren Plan, z. B. vom DARC, importierst du als CSV
(`von_mhz;bis_mhz;nutzung;hinweis`) oder JSON. Er bleibt in der Datenbank gespeichert. Mit *Eingebauten Plan nehmen*
kehrst du zurück.

### Frequenzpläne (CSV)

<p align="center"><img src="../screenshots/cps/freqplans.png" width="720" alt="CPS: Frequenzpläne"></p>

Kanallisten importierst du als CSV, entweder im Format der N8-CPS
(`name;rx_mhz;tx_mhz;rx_ton;tx_ton;schmal;leistung;modulation`) oder als **CHIRP-CSV**. CHIRP-Dateien mit Ablage,
Subton (Tone/TSQL) und DCS (DTCS mit Polarität) werden richtig übersetzt. Digitale Einträge wie DMR, D-STAR oder C4FM
werden übersprungen und aufgelistet. Frequenzen, die schon als Kanal vorhanden sind, trägt die CPS nicht doppelt ein.
Mit *CSV speichern* exportierst du alle Kanäle.

### RepeaterMap

<p align="center"><img src="../screenshots/cps/repeatermap.png" width="720" alt="CPS: RepeaterMap"></p>

**Pläne & Import › RepeaterMap** holt Relais von [repeatermap.de](https://repeatermap.de):

1. **Suchen – ohne Anmeldung und ohne Token:** Gib einen **6-stelligen Locator** ein, z. B. `JO41OR`. RepeaterMap
   liefert dann alle Relais im Umkreis von 50 km um die Mitte des Feldes, mit Entfernung. Ebenso gehen Rufzeichen,
   QTH, Ortsname oder eine Frequenz in MHz. Die CPS fragt dafür die öffentliche Suchseite
   `https://repeatermap.de/search.php?q=…` ab. Vorbelegt ist der APRS-Standort, die letzte Suche bleibt gespeichert.
2. **Filter:** höchstens x km, 2 m und/oder 70 cm. Es erscheinen nur **FM-Relais**, denn DMR, C4FM, TETRA und andere
   Digitalarten kann das RT-890 nicht.
3. **Subtöne:** Die Suchliste enthält keine Subtöne. Ist *Subtöne von den Detailseiten holen* an, liest die CPS beim
   Übernehmen für jedes gewählte Rufzeichen dessen Detailseite und sucht in Modus-Details und Bemerkungen nach Angaben
   wie „CTCSS 67Hz“, „ctcss:88,5“, „Subton 71,9“ oder „PL 94.8“. Ein Rufton von 1750 Hz zählt nicht als Subton. Wer
   keinen Subton angibt, bekommt einen Kanal ohne Ton.
4. Relais anhaken und **als Kanäle eintragen**. Name = Rufzeichen, Empfang auf der Ausgabe, Senden auf der Eingabe des
   Relais (RepeaterMap nennt diese Werte aus Sicht des Relais „TX“ und „RX“). *Als schmal* legt die Kanäle mit
   12,5 kHz an.

Wer einen API-Token von RepeaterMap hat, kann unter *Mit API-Token (optional)* auch die Schnittstelle nutzen. Ohne
Internet geht *Datei öffnen*: Das kann eine gespeicherte Suchseite (`.html`) oder eine JSON-Datei sein.

Bitte Subton und Ablage vor dem ersten Senden prüfen: Nicht jeder Eintrag ist aktuell.

## 12. Kommandozeilen-Flasher

Für Skripte und alte Rechner gibt es `n8_flasher.py` (Python 3 mit `pyserial`). Er liegt im Release und unter
`tools/flasher`:

```bash
python3 n8_flasher.py --list
python3 n8_flasher.py --port /dev/ttyUSB0 --backup rt890-spi.bin
python3 n8_flasher.py --port /dev/ttyUSB0 --flash bundled --variant Standard
python3 n8_flasher.py --port COM3 --flash latest --variant APRS
python3 n8_flasher.py --port /dev/ttyUSB0 --flash N8-RT-890-Standard-PCB2.0.bin
python3 n8_flasher.py --port /dev/ttyUSB0 --fix-permissions
```

Ohne Argumente öffnet er eine kleine Oberfläche im N8-Design.

## 13. Fehlersuche

| Problem | Lösung |
|---|---|
| „Funkgerät antwortet nicht“ | Kabel fester einstecken, richtigen Anschluss wählen, Treiber (CH340) installieren. |
| „nicht im Bootloader“ beim Flashen | Gerät aus, **beide** Seitentasten halten, wieder ein. Die grüne LED muss leuchten. |
| „ist im Bootloader“ beim Lesen oder Backup | Für Codeplug und Backup das Gerät normal einschalten. |
| Linux: „Keine Berechtigung“ mit CPS 0.2.0 | Fehler der Version 0.2.0: Die Prüfung schlug bei jedem fehl, auch als root. Auf 0.2.1 aktualisieren. |
| Linux: keine Berechtigung | *Berechtigung korrigieren* in der CPS oder `sudo ./install.sh`, danach ab- und anmelden. |
| macOS: „kann nicht geöffnet werden“ | Rechtsklick › Öffnen (die App ist nicht signiert). |
| Passwort der Datenbank vergessen | Die Datenbank lässt sich nicht öffnen. Lösche sie im Datenordner `N8-radtel-RT-890` und richte sie neu ein. Codeplug-Dateien und Backups liegen getrennt und bleiben erhalten. |
| Keine APRS-Pakete | Steht 144,800 MHz im **aktiven** VFO? Ist „APRS Empfang“ an? Sind Pakete hörbar? Bandbreite Schmal probieren, Antenne prüfen. |
| Keine Entfernung bei APRS | „APRS Standort“ setzen (Locator mit Buchstaben). |
| Freifunk: PTT tut nichts, rotes F | Kein PMR446-/Freenet-Kanal, nicht FM schmal oder Relaisablage aktiv. Im Freifunk sendet das Gerät nur dort. |
| RepeaterMap: „Keine Relais gefunden“ | Locator 6-stellig eingeben (z. B. JO41OR), 4-stellige Locatoren kennt die Suche nicht. |
| RepeaterMap: „nicht erreichbar“ | Internetverbindung prüfen oder die Suchseite im Browser speichern und mit *Datei öffnen* laden. |
| S-Meter zuckt bei Scannen | Normal: Beim Kanalwechsel fängt die Glättung neu an. |

## 14. Zurück zur Werks-Firmware

1. Eine Werks-Firmware von Radtel oder der [OEFW-Community](https://github.com/OEFW-community/RT-890-custom-firmware)
   in der CPS unter *Firmware flashen › Quelle: Datei* in den Bootloader schreiben.
2. Nur falls Einstellungen oder Kalibrierung verloren sind, das SPI-Backup zurückspielen. Wie das geht, beschreibt die
   [SPI-Seite im OEFW-Wiki](https://github.com/OEFW-community/RT-890-custom-firmware/wiki/SPI). N8-RT-890 verändert
   selbst nur den erweiterten Einstellungsbereich und lässt Kalibrierung und Zeichensatz unangetastet.

---

Impressum: [IMPRESSUM.md](../../IMPRESSUM.md) · Datenschutz: [DATENSCHUTZ.md](../../DATENSCHUTZ.md) ·
Lizenzen: [THIRD_PARTY_NOTICES.md](../../THIRD_PARTY_NOTICES.md)
