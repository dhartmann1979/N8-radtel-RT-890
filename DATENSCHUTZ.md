# Datenschutzerklärung

Verantwortlich: Dennis Prohl, info(at)auf-der-nachtschicht.de (siehe [Impressum](IMPRESSUM.md))

## Firmware

Die Firmware N8-RT-890 erhebt und sendet keine personenbezogenen Daten. Gehörte APRS-Stationen (Rufzeichen, Position,
Kommentar) liegen nur im Arbeitsspeicher des Funkgeräts und sind nach dem Ausschalten weg. Deinen Locator und deine
Einstellungen speichert das Funkgerät in seinem eigenen Speicher.

## N8 RT-890 CPS

- **Lokale Daten:** Projekte (Codeplugs), Einstellungen und das Protokoll liegen in einer verschlüsselten
  SQLite-Datenbank auf deinem Rechner, im Datenordner `N8-radtel-RT-890`. Nichts davon verlässt deinen Rechner.
- **Internet:** Die CPS baut nur dann eine Verbindung auf, wenn du beim Flashen die Quelle *Neueste von GitHub*
  wählst. Dann ruft sie die Release-Daten über die GitHub-API ab und lädt die Firmware von GitHub. Dabei sieht GitHub
  deine IP-Adresse. Es gelten die [Datenschutzhinweise von GitHub](https://docs.github.com/de/site-policy/privacy-policies/github-general-privacy-statement).
- **RepeaterMap:** Nur wenn du unter *Pläne & Import › RepeaterMap* auf *Online laden* klickst, fragt die CPS
  repeatermap.de ab. Gesendet werden dein API-Token und, falls du einen Locator angibst, die daraus berechnete
  Position mit dem Umkreis. Dabei sieht repeatermap.de deine IP-Adresse. Der Token liegt verschlüsselt in der Datenbank.
- **Keine Telemetrie,** keine Werbung, keine Konten.

## Python-Flasher

`n8_flasher.py` verhält sich wie die CPS: Er verbindet sich nur bei `--flash latest` bzw. *Neueste von GitHub* mit
GitHub und speichert sonst nur die Dateien, die du selbst wählst (SPI-Backup).

## Diese Seite (GitHub)

Das Repository liegt auf GitHub. Für den Besuch der Seite und die Downloads gelten die Datenschutzhinweise von GitHub.

## Deine Rechte

Du hast das Recht auf Auskunft, Berichtigung, Löschung und Einschränkung der Verarbeitung sowie auf Beschwerde bei
einer Datenschutz-Aufsichtsbehörde. Da dieses Projekt selbst keine personenbezogenen Daten von dir verarbeitet,
genügt meist eine kurze Nachricht an die oben genannte Adresse.
