# N8 RT-890 CPS

Flutter-App für Windows, Linux und macOS: Kanaleditor, Codeplug lesen und schreiben, SPI-Backup und Firmware-Flasher
für das Radtel RT-890 mit der Firmware N8-RT-890. Die Bedienung steht im [Handbuch](../docs/handbuch/Handbuch.md).

## Bauen

```bash
cp ../dist/*.bin assets/firmware/      # nach "make release" im Hauptordner (die Dateien liegen auch schon im Repo)
flutter pub get
flutter analyze && flutter test
flutter build linux --release          # bzw. windows / macos
```

Unter Linux braucht der Build `clang cmake ninja-build pkg-config libgtk-3-dev liblzma-dev`, unter macOS
`brew install automake libtool` für libserialport. Die Version steht in `../VERSION` und muss mit `pubspec.yaml` und
`appVersion` in `lib/main.dart` übereinstimmen (die CI prüft das).

## Aufbau

| Datei | Inhalt |
|---|---|
| `lib/main.dart` | Rahmen, Kopfzeile, Menübaum, Einrichtungs-Assistent (aus der N8-GD-88-CPS, MIT) |
| `lib/src/codeplug.dart` | Codeplug-Abbild (0xB000 Bytes), Kanäle, Töne, Einstellungen, APRS, Freifunk |
| `lib/src/radio.dart` | Kabel-Protokoll (Codeplug lesen/schreiben), Bootloader-Flash, SPI-Backup, Firmware-Prüfung |
| `lib/src/release.dart` | mitgelieferte Firmware und GitHub-Releases mit SHA-256-Prüfung |
| `lib/src/db.dart` | verschlüsselte Datenbank (SQLite3MultipleCiphers, PBKDF2) |
| `lib/ui/` | Seiten: Gerät, Codeplug, Firmware, System |
| `test/` | Tests gegen ein simuliertes RT-890 (`fake_radio.dart`) |

Bildschirmfotos für die Doku: `N8_SCREENSHOT=channels ./build/linux/x64/release/bundle/n8_rt890_cps` startet mit
Demo-Daten auf der genannten Seite (`wizard` zeigt den Assistenten).
