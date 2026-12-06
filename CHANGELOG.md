# Änderungen

Alle Versionen von N8-radtel-RT-890 (Firmware N8-RT-890 und N8 RT-890 CPS). Format nach [Keep a Changelog](https://keepachangelog.com/de/1.1.0/),
Versionen nach [SemVer](https://semver.org/lang/de/).

## [0.3.1] – 2026-12-06

RepeaterMap ohne Token: Die CPS nutzt jetzt die öffentliche Suche von repeatermap.de. Die Firmware ist unverändert und
trägt nur die neue Versionsnummer.

### CPS: RepeaterMap-Import

- **Suche ohne Anmeldung und ohne Token:** Ein 6-stelliger Locator (z. B. `JO41OR`) liefert alle Relais im Umkreis
  von 50 km, mit Entfernung. Ebenso gehen Rufzeichen, QTH, Ortsname oder eine Frequenz. Die CPS liest dazu die
  öffentliche Suchseite `https://repeatermap.de/search.php?q=…`. Vorbelegt ist der APRS-Standort, die letzte Suche
  bleibt gespeichert.
- **Richtige Richtung:** RepeaterMap nennt die Frequenzen aus Sicht des Relais. „TX“ ist die Ausgabe und wird zur
  Empfangsfrequenz des Kanals, „RX“ ist die Eingabe und wird zur Sendefrequenz. Die Ablage ergibt sich daraus.
- **Subtöne von den Detailseiten:** Die Suchliste enthält keine Subtöne. Beim Übernehmen liest die CPS auf Wunsch für
  jedes gewählte Rufzeichen dessen Detailseite und sucht in Modus-Details und Bemerkungen nach dem Subton, z. B.
  „CTCSS 67Hz“, „ctcss:88,5“, „Subton 71,9“ oder „PL 94.8“, passend zur Ausgabefrequenz. Ein Rufton von 1750 Hz zählt
  nicht als Subton, und Töne außerhalb der CTCSS-Liste werden verworfen statt falsch eingetragen.
- **Nur FM:** DMR, C4FM, TETRA und andere Digitalarten sowie Bänder außer 2 m und 70 cm (z. B. 23 cm) werden
  ausgeblendet. Der Entfernungsfilter lässt sich von 5 bis 300 km einstellen.
- **Datei öffnen** nimmt jetzt auch eine im Browser gespeicherte Suchseite (`.html`). Die Schnittstelle mit API-Token
  bleibt als Option erhalten.
- **Tests** mit dem Aufbau der echten Such- und Detailseiten. Gegen eine echte Suche nach `JO41OR` geprüft: 42
  Einträge, 22 davon FM, Subton von DB0UG (67 Hz) erkannt.

### Doku

- Handbuch-Abschnitt RepeaterMap und Fehlersuche, README und Datenschutz angepasst, neues Bildschirmfoto.

## [0.3.0] – 2026-12-06

Funkmodus AFU/Freifunk in Firmware und CPS, dazu Grundeinstellungen, Bandplan, Frequenzpläne und RepeaterMap-Import
in der CPS. Umgesetzt ist nur, was die Hardware kann: Das RT-890 sendet nur analog (Funkchip BK4819). DMR gibt es auf
diesem Gerät in keinem Modus, und die Ausgangsleistung lässt sich nur über den Bias der Endstufe begrenzen, nicht in
Milliwatt messen.

### Firmware: Funkmodus AFU / Freifunk

- **Neuer Menüpunkt** *Menü › 0 System › Funkmodus*: **AFU** oder **Freifunk**. Er steht als erster Eintrag in der
  Gruppe System bzw. System+APRS.
- **AFU** (Amateurfunk): Senden wie bisher. Es gibt keine zusätzliche Sperre, die Leistung ist Hoch oder Niedrig.
- **Freifunk:** Senden nur auf den 16 PMR446-Kanälen (446,00625 MHz + n × 12,5 kHz) und den 6 Freenet-Kanälen
  (149,0250 / 149,0375 / 149,0500 / 149,0875 / 149,1000 / 149,1125 MHz), nur FM schmal. Geprüft wird die Frequenz,
  die wirklich gesendet würde, also auch mit Relaisablage und Relaismodus. Alles andere bleibt Empfang. Die Prüfung
  sitzt an der einzigen Stelle, über die jede Aussendung läuft (PTT, VOX, Töne, Alarm).
- **Leistungsgrenze:** Im Freifunk startet die Endstufe immer vom kalibrierten „Niedrig“-Bias und wird je Dienst in
  Prozent davon begrenzt. Vorgabe ist PMR446 50 %, Freenet 100 %, einstellbar in der CPS (1–100 %). Das RT-890 misst
  seine Ausgangsleistung nicht. Die passenden Prozentwerte für ≤ 500 mW (PMR446) bzw. ≤ 1 W (Freenet) ermittelst du
  einmal mit einem Leistungsmesser.
- **Anzeige:** Die Statuszeile zeigt „FF“, am VFO steht ein blaues **F** statt H/L. Wird eine Aussendung verweigert,
  wird das F rot.
- **Speicherung:** im erweiterten Einstellungsbereich (0x1C–0x1F) mit eigener Kennung. Ein Gerät ohne diese Felder
  oder mit leerem Flash startet immer im AFU-Modus, nie gesperrt.
- **Test am PC** (`tests/freifunk_host`): alle Kanäle, Nachbarfrequenzen, Amateurfunk-Frequenzen, Leistungsgrenzen
  und ungültige Werte. Läuft in der CI mit.
- **APRS-Variante ohne AM-Fix:** Damit der Funkmodus in den 59-KB-Flash passt, fehlt der APRS-Variante jetzt die
  AM-Regelung für starke Signale (Flugfunk). Die Standard-Variante hat sie weiter.

### CPS: Funkmodus und Grundeinstellungen

- **Codeplug › Funkmodus AFU/Freifunk:** Umschalten, Leistungsgrenzen je Dienst als Schieberegler, Übersicht, wie
  viele Kanäle im Freifunk senden dürfen, und rechtliche Hinweise.
- **Kanalliste:** Im Freifunk steht bei jedem Kanal, auf dem die Firmware nicht senden lässt, „nur RX (Freifunk)“.
- **Codeplug › Grundeinstellungen:** alle Einstellungen außer den Kanälen unter einem Namen sichern (verschlüsselt in
  der Datenbank). Übernehmen in den geladenen Codeplug lässt die Kanäle unberührt. Export und Import als
  `.n8preset`-Datei. Eine Voreinstellung lässt sich per Stern zur Vorgabe für jeden neuen Codeplug machen.

### CPS: Bandplan, Frequenzpläne, RepeaterMap (neue Gruppe „Pläne & Import“)

- **Bandplan:** vereinfachter Bandplan nach IARU Region 1 für 2 m und 70 cm eingebaut, dazu PMR446 und Freenet. Die
  Kanalliste hat eine neue Spalte „Bandplan (TX)“ mit dem Segment jeder Sendefrequenz. 2-m- und 70-cm-Frequenzen
  außerhalb eines Segments werden gelb markiert. Ein eigener Plan lässt sich als CSV (`von_mhz;bis_mhz;nutzung;hinweis`)
  oder JSON importieren, wird gespeichert und als CSV exportiert.
- **Frequenzpläne (CSV):** Kanallisten importieren, im eigenen CSV-Format oder als CHIRP-CSV (Ablage, Tone/TSQL, DTCS
  mit Polarität, NFM = schmal). Digitale Einträge (DMR, D-STAR, C4FM) werden übersprungen und mit Zeilennummer
  aufgelistet, ebenso fehlerhafte Zeilen. Doppelte Frequenzen werden nicht noch einmal eingetragen. Optional werden
  die Kanäle vorher geleert. Export aller Kanäle als CSV.
- **RepeaterMap:** Relais von repeatermap.de online laden (mit API-Token, den der Betreiber auf Anfrage vergibt; er
  wird verschlüsselt gespeichert) oder aus einer JSON-Datei. Filter: eigener Locator (aus dem APRS-Standort
  vorbelegt), Umkreis 10–300 km, 2 m / 70 cm. Angezeigt werden nur FM-Relais, sortiert nach Entfernung. Angehakte
  Relais werden zu Kanälen: Rufzeichen als Name, Ablage, Subton beim Senden, wahlweise schmal.

### Behoben

- **Freenet-Frequenzen in der CPS:** *Freifunk-Kanäle* legte Freenet im 6,25-kHz-Raster an (149,025–149,05625 MHz)
  statt auf den echten Kanälen 149,0250 / 149,0375 / 149,0500 / 149,0875 / 149,1000 / 149,1125 MHz. Ein Test prüft
  jetzt, dass CPS und Firmware dieselbe Liste verwenden.

### Doku

- Handbuch: neue Kapitel 10 (Funkmodus AFU/Freifunk) und 11 (Grundeinstellungen, Bandplan, Frequenzpläne,
  RepeaterMap), Fehlersuche ergänzt. README, Datenschutz (RepeaterMap) und Lizenzhinweise sind aktualisiert. Neue
  Bildschirmfotos: Funkmodus am Gerät, Gruppe System und fünf neue CPS-Seiten.

## [0.2.2] – 2026-12-04

Erste Rückmeldung vom echten RT-890: Iconset neu, Startlogo, und das Menü wird nicht mehr übermalt.

### Firmware

- **Neues Iconset im Kachelmenü:** elf Symbole aus Material Symbols Rounded (gefüllt), jetzt 20 × 20 statt 16 × 16
  Pixel und mit geglätteten Kanten. Jedes Pixel hat 4 Stufen zwischen Kachel- und Symbolfarbe, das wirkt auf dem
  kleinen Display deutlich ruhiger. Kanal = Liste, CTCSS/DCS = Tonwelle, Rauschsperre = Lautsprecher stumm,
  Senden = Funkturm, Suchlauf = Radar, Anzeige = Bildschirm, Ton = Note, Tasten = Tastenfeld, DTMF & ID = #,
  System = Zahnrad, APRS = Standort. Die Symbole sitzen jetzt mittig in der Kachel.
- **Startlogo:** Das N8-Startbild ist jetzt das Startlogo und ersetzt das Radtel-Bild aus dem SPI-Speicher.
  Es wird gezeichnet, bevor die Beleuchtung angeht, also ohne Flackern. Mit „Startlogo Ein“ steht es 1,5 Sekunden,
  mit „Aus“ nur kurz.
- **Menü wird nicht mehr übermalt:** Die Akkuanzeige (alle paar Sekunden), die Statussymbole, Roger-Ton,
  Relais-Anzeige und VFO-Neuzeichnungen schrieben auch bei offenem Menü ins Display. Auf dem Gerät standen dadurch
  Spannung und Akku im Menü-Banner. Diese Funktionen zeichnen jetzt nur noch im Hauptbild.
- **Sauberer Rückweg:** PTT aus dem Menü zeichnet das Hauptbild jetzt komplett neu, samt Statuszeile. Vorher blieb
  der Menü-Banner oben stehen.
- **Mehr Platz im Flash:** Zwei 64-Bit-Divisionen (Taktberechnung und Baudrate) rechnen jetzt exakt mit 32 Bit.
  Das spart rund 700 Byte, die das neue Iconset braucht.

### CPS

- Enthält die neue Firmware 0.2.2.

## [0.2.1] – 2026-12-04

Fehlerbehebung für die CPS unter Linux. Die Firmware ist unverändert, sie trägt nur die neue Versionsnummer.

### Behoben

- **„Keine Berechtigung“ am Programmierkabel, obwohl die Rechte stimmen.** Die CPS 0.2.0 prüfte den Zugriff, indem
  sie die Schnittstelle zum Anhängen öffnete. Dabei springt Dart ans Dateiende, und das geht bei seriellen
  Schnittstellen nie („Illegal seek“). Die Prüfung schlug deshalb bei jedem fehl, auch mit Gruppe `uucp` bzw.
  `dialout` und sogar als root. Lesen, Schreiben, Flashen und Backup wurden dadurch blockiert. Jetzt fragt die CPS
  den Kernel direkt (`test -r`/`-w`). Das berücksichtigt root, die Gruppen der laufenden Sitzung und
  Zugriffsrechte, die der Desktop beim Einstecken vergibt.
- **Klarere Meldung:** Bist du schon in der richtigen Gruppe, aber die laufende Sitzung kennt sie noch nicht, sagt die
  CPS das jetzt und bittet ums Ab- und Anmelden, statt dich erneut eintragen zu wollen.

### Tests

- Neuer Test prüft den Zugriff an einer echten Pseudo-TTY. Er schlägt mit der alten Prüfung fehl und läuft mit der
  neuen durch.

## [0.2.0] – 2026-12-04

Das Projekt heißt jetzt **N8-radtel-RT-890** und hat ein eigenes Repository. Die Firmware bekommt das N8-Design des
N8-GD-88 mit Kachelmenü, Iconset und Banner, dazu ein butterweiches S-Meter. Neu ist die **N8 RT-890 CPS**, eine
Flutter-App für Windows, Linux und macOS mit Kanaleditor, Codeplug, SPI-Backup und Flasher.
**Weiter gilt: am PC geprüft, an echter Hardware noch ungetestet.** Bitte vor dem Flashen das SPI-Backup machen.

### Firmware: Standard ist jetzt die Default-Firmware

- Ohne weitere Angaben baut `make` die Variante **Standard** (`ENABLE_APRS ?= 0`). `make release` baut beide
  Varianten nach `dist/`, jeweils mit `.sha256`.
- Standard: FM schmal/breit, AM, SSB-Empfang, Rauschsperre, CTCSS/DCS, Scanner, Spektrum mit Voreinstellungen,
  Frequenzdetektor, Scanlisten-Anzeige und UKW-Radio. 4,3 KB Flash bleiben frei.
- APRS: wie bisher mit Laufschrift, Liste und Detailseite. Damit N8-Design und Menü in die 59 KB passen, fehlen
  Frequenzdetektor, Scanlisten-Anzeige und Spektrum-Voreinstellungen.
- Sprachansagen und NOAA sind in beiden Varianten aus. Link-Time-Optimierung (LTO) ist an.
- Kleinere Firmware: eigene Ersatzfunktionen für `strlen`, `strcmp` und `memmove` im APRS-Teil sparen 1,2 KB.
- Die Version steht in der neuen Datei `VERSION`. Makefile, Simulator, CPS und CI lesen sie von dort.

### Firmware: N8-Design wie beim N8-GD-88

- **Neue Farben:** Nachtschwarz `#0a0e16`, Weiß, N8-Blau `#5ac8fa` und Grau `#8a9bb0`, im hellen Design ein
  dunkleres Blau. Das alte Gelb und Blau von 0.1.0 sind ersetzt, Rot und Grün für TX und RX sind abgestimmt.
- **Neues Logo:** Mondsichel mit drei Sternen und „N8“, wie im N8-GD-88. Die Mondsichel zeichnet die Firmware selbst,
  sie ist pixelgenau und braucht kein Bild im Flash.
- **Startbild:** große Mondsichel mit Sternen, „N8“, Modell („radtel RT-890“ oder „RT-890 APRS“), ein
  N8-Segmentbalken und die Version. Danach wie gewohnt Spannung und Begrüßungstext.
- **Statuszeile:** kleines N8-Logo, darunter eine blaue Trennlinie. Im hellen Design bleibt das Logo lesbar.
- **Banner:** Jede Menüseite trägt oben einen 16 Pixel hohen N8-Banner mit Mondsichel, „N8“ und dem Seitentitel.
- **Versionsanzeige:** „N8-RT-890 V0.2.0 Standard“ bzw. „… APRS“.

### Firmware: Menü wie beim N8-GD-88

- **Kachelmenü:** MENU öffnet ein Raster aus 5 × 2 Kacheln mit Ziffer und 16 × 16-Symbol. Die gewählte Kachel ist
  N8-blau, unten stehen der Gruppenname und die Tastenhilfe.
- **Zehn Gruppen** statt einer langen Liste: 1 Kanal, 2 CTCSS/DCS, 3 Rauschsperre, 4 Senden, 5 Suchlauf, 6 Anzeige,
  7 Ton, 8 Tasten, 9 DTMF & ID und 0 System (in der APRS-Variante „System+APRS“).
- **Ziffern-Direktwahl:** Im Kachelmenü öffnen 1–9 und 0 die Gruppe direkt, in einer Gruppe springen sie zum
  Eintrag 1–10.
- **Listen** mit vier Zeilen, die Auswahl blau hinterlegt, unten die Position (`3/8`) und die Tasten. EXIT geht von der
  Einstellung zur Gruppe, von dort zum Kachelmenü und dann zum Hauptbild.
- **Alle Menüpunkte deutsch**, z. B. „Schrittweite“, „Squelch-Stufe“, „Belegt-Sperre“, „Scanliste 1“, „Zwei VFOs“,
  „N8-Design“, „Werksreset“. Werte heißen „Aus“/„Ein“, Speichern „Mit [#] sichern“. Umlaute stehen als ae/oe/ue,
  weil der kleine Gerätezeichensatz keine kennt.
- Die Reihenfolge der Menüpunkte im Speicher ist neu sortiert, die gespeicherten Einstellungen bleiben dabei gültig.

### Firmware: Iconset und Bannerlogo

- **Eigenes Iconset** mit elf Symbolen (Kanal, Codes, Rauschsperre, Senden, Suchlauf, Anzeige, Ton, Tasten, DTMF,
  System, APRS) als 1-Bit-Bitmaps. Quelle ist `tools/n8assets/icons.txt`, `gen.py` erzeugt daraus den C-Header und
  PNG-Vorschauen (`assets/icons`).
- **Vollständiges Icon-Set** für Repo, CPS und Web: Logo, Icons 16–1024 px, `favicon.ico`, Apple-Touch-Icon,
  `site.webmanifest` und das neue Bannerlogo (`assets/brand/banner.png`, 1280 × 320). Die alten Markendateien von
  0.1.0 sind entfernt.

### Firmware: butterweiches S-Meter

- **50 Messungen pro Sekunde** statt 25 (20-ms-Takt, vorher 40 ms).
- **Feinere Glättung** in 1/16-Schritten: Anstieg um ein Drittel, Abfall um ein Zwölftel des Abstands pro Messung. So
  reagiert der Balken schnell und klingt trotzdem weich ab.
- **Subpixel-Balken:** RSSI 72–330 wird auf 0–80 Pixel in Sechzehntel-Pixeln umgerechnet. Die Spalte am Ende wird
  abgestuft zwischen Balken- und Hintergrundfarbe gezeichnet.
- **Schnell gezeichnet:** Nur Spalten, die sich ändern, werden neu geschrieben. Ein volles Neuzeichnen gibt es jede
  Sekunde und nach Pausen ab 300 ms.
- **Spitzenwert-Marke:** hält 0,7 Sekunden, sinkt dann um ein halbes Pixel pro Bild.
- **Skala:** feine Striche alle 8 Pixel. Bis S9 ist der Balken N8-blau, darüber weiß.
- dBm- und S-Wert werden 5-mal pro Sekunde geschrieben.

### Neu: N8 RT-890 CPS (Windows, Linux, macOS)

- **Flutter-App im N8-Design:** Kopfzeile wie beim ADN-FRN-Server, Menübaum links mit zugeklappten Gruppen (Übersicht,
  Gerät, Codeplug, Firmware, System), gleich hohe Blöcke, ganze Fensterbreite. Design, Datenbank und Bausteine
  stammen aus der N8-GD-88-CPS.
- **Kanaleditor** für 999 Kanäle: Tabelle mit Suche und „Leere zeigen“. Im Dialog stehen Name, RX/TX, Ablage per
  Klick (Simplex, 2 m −600 kHz, 70 cm ±7,6 MHz), RX-/TX-Ton (CTCSS `88.5`, DCS `D023N`/`D023I` mit Prüfung),
  Modulation, Bandbreite, Leistung, Belegt-Sperre, Scrambler und Scanlisten 1–8.
- **Codeplug lesen und schreiben** über das Programmierkabel (44 KB, etwa 10 Sekunden). Das Protokoll entspricht dem
  CHIRP-Treiber. Die erweiterten N8-Einstellungen werden nur geschrieben, wenn die Firmware sie kennt.
- **Allgemein:** Begrüßungstext, Gerätename, eigene ID, Rauschsperre, Mikrofonverstärkung, dunkles oder helles Design.
- **APRS-Empfang:** ein/aus, Signalton und Locator mit Prüfung. MENU lang wird auf „APRS Liste“ gelegt.
- **Freifunk-Kanäle:** 16 × PMR446 und 6 × Freenet mit einem Klick in freie Speicherplätze, schmal und mit niedriger
  Leistung, mit Hinweis zur Zulassung.
- **Projekte** in der Datenbank speichern und öffnen, als Datei exportieren und importieren (auch CHIRP-`.img`).
- **Firmware flashen** über den Bootloader. Variante Standard oder APRS, Quelle mitgeliefert, neuestes GitHub-Release
  (mit SHA-256-Prüfung) oder eigene Datei. Vorher prüft die CPS Größe, Stack-Zeiger, Startvektor und Variante.
- **SPI-Backup** der 4 MB mit `.sha256`-Datei.
- **Verschlüsselte Datenbank** (SQLite3MultipleCiphers, ChaCha20-Poly1305, Schlüssel über PBKDF2-SHA256) mit
  Einrichtungs-Assistent in drei Schritten. Das Salz wird zufällig erzeugt, ein Passwort ist optional und lässt sich
  später ändern.
- **Berechtigungen:** Unter Linux prüft die CPS, ob du auf das Kabel zugreifen darfst, und trägt dich auf Knopfdruck in
  die Gruppe `dialout`/`uucp` ein.
- **Linux-Installer** `install.sh`: installiert für dich oder systemweit, setzt Datei- und Ausführungsrechte, legt
  Menüeintrag und Startbefehl an und prüft bzw. korrigiert den Kabelzugriff. `--uninstall` entfernt alles.
- **Protokoll**, **Über, Impressum & Datenschutz** in der App.
- **Tests:** Codeplug-Kodierung, Kabel-Protokoll, Flashen (byte-genau) und SPI-Backup gegen ein simuliertes RT-890.

### Python-Flasher

- Bleibt als Kommandozeilen- und Notfall-Werkzeug `n8_flasher.py` im Release, mit neuen N8-Farben, neuem Repo und
  Standard als Vorgabe. Die fertig gebauten Python-Programme entfallen, ihre Aufgabe übernimmt die CPS.

### Bau und Release

- **Neue CI:** `firmware.yml` (APRS-Decoder-Test, beide Varianten, Simulator, Flasher-Test), `cps.yml` (Analyse,
  Tests, Builds für Linux, Windows und macOS mit eingebauter frischer Firmware) und `release.yml`. Jeder Push auf
  `main` baut alles. Steht in `VERSION` eine neue Version, legt die CI das GitHub-Release mit Firmware,
  Prüfsummen, CPS-Paketen und diesem Changelog an.
- **Simulator** (`tools/sim`) baut jetzt beide Varianten und erzeugt 17 Bildschirmfotos: Startbilder, Hauptbild
  dunkel und hell, Kachelmenü, Gruppen, Einstellung und die APRS-Seiten.

### Doku

- README, Handbuch (jetzt mit CPS, Menügruppen und S-Meter), Datenschutzerklärung, Impressum und Lizenzhinweise
  überarbeitet. Alle Bildschirmfotos sind neu: Firmware aus dem Simulator, CPS aus der laufenden App.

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
