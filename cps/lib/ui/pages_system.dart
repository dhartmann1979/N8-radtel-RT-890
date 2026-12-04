// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Die N8schicht
import 'package:material_ui/material_ui.dart';

import '../src/db.dart';
import '../src/state.dart';
import 'common.dart';
import 'theme.dart';

class SecurityPage extends StatefulWidget {
  final AppState state;
  const SecurityPage({super.key, required this.state});
  @override
  State<SecurityPage> createState() => _SecurityPageState();
}

class _SecurityPageState extends State<SecurityPage> {
  final pw1 = TextEditingController(), pw2 = TextEditingController();

  void _rekey() {
    final s = widget.state;
    if (pw1.text != pw2.text) return toast(context, 'Die Passwörter sind verschieden.', error: true);
    if (pw1.text.isNotEmpty && pw1.text.length < 6) return toast(context, 'Mindestens 6 Zeichen.', error: true);
    s.db.rekey(s.config, pw1.text);
    s.config.password = pw1.text.isNotEmpty;
    N8Db.saveConfig(s.dataDir, s.config);
    s.log(pw1.text.isEmpty ? 'Passwort entfernt' : 'Passwort geändert');
    pw1.clear();
    pw2.clear();
    toast(context, 'Schlüssel geändert.');
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final enc = N8Db.encryptedOnDisk(s.dataDir);
    return PageFrame(title: 'Datenbank & Sicherheit', children: [
      BlockRow(children: [
        N8Block(
          title: 'Verschlüsselung',
          icon: Icons.lock_outline,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            N8Note(enc ? 'Die Datenbank ist verschlüsselt (SQLite3MultipleCiphers, ChaCha20-Poly1305).' : 'Die Datei ist nicht verschlüsselt!',
                color: enc ? n8Good : n8Bad, icon: enc ? Icons.verified_user_outlined : Icons.warning_amber),
            const SizedBox(height: 8),
            Text('Ablage: ${N8Db.dbPath(s.dataDir)}', style: const TextStyle(color: n8Dim)),
            Text('Passwort: ${s.config.password ? 'gesetzt' : 'keins (Schlüssel aus dem Salz)'}', style: const TextStyle(color: n8Dim)),
          ]),
        ),
        N8Block(
          title: 'Passwort ändern',
          icon: Icons.key,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextField(controller: pw1, obscureText: true, decoration: const InputDecoration(labelText: 'Neues Passwort (leer = keins)')),
            const SizedBox(height: 8),
            TextField(controller: pw2, obscureText: true, decoration: const InputDecoration(labelText: 'Wiederholen')),
            const SizedBox(height: 12),
            Align(alignment: Alignment.centerLeft, child: FilledButton(onPressed: _rekey, child: const Text('Übernehmen'))),
          ]),
        ),
      ]),
    ]);
  }
}

class LogPage extends StatelessWidget {
  final AppState state;
  const LogPage({super.key, required this.state});
  @override
  Widget build(BuildContext context) => PageFrame(title: 'Protokoll', children: [
    N8Block(
      title: 'Letzte Einträge',
      icon: Icons.receipt_long_outlined,
      child: SelectableText(state.db.recentLog().join('\n'), style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
    ),
  ]);
}

class AboutPage extends StatelessWidget {
  final String version;
  const AboutPage({super.key, required this.version});
  @override
  Widget build(BuildContext context) => PageFrame(title: 'Über, Impressum & Datenschutz', children: [
    BlockRow(children: [
      N8Block(
        title: 'N8-radtel-RT-890 CPS',
        icon: Icons.info_outline,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Image.asset('assets/n8_logo.png', height: 48),
          const SizedBox(height: 12),
          Text('Version $version\nCPS, Kanaleditor und Flasher für das Radtel RT-890 mit N8-Firmware.\n'
              'Quellcode: github.com/dhartmann1979/N8-radtel-RT-890 (Apache-2.0)\n'
              'Firmware-Basis: OEFW-Community, DualTachyon; APRS-Verfahren nach nsnw/uv-k5-aprs.'),
        ]),
      ),
      const N8Block(
        title: 'Impressum',
        icon: Icons.gavel_outlined,
        child: Text('Angaben gemäß § 5 DDG\n\nDennis Prohl\nE-Mail: info(at)auf-der-nachtschicht.de\n\n'
            'Verantwortlich für den Inhalt: Dennis Prohl\n\nPrivates Freizeitprojekt, ohne Gewähr. Flashen auf eigene '
            'Verantwortung; Senden nur mit gültiger Genehmigung.'),
      ),
      const N8Block(
        title: 'Datenschutz',
        icon: Icons.privacy_tip_outlined,
        child: Text('Die App erhebt keine personenbezogenen Daten. Codeplugs, Einstellungen und das Protokoll bleiben '
            'verschlüsselt auf diesem Rechner. Eine Verbindung ins Internet gibt es nur, wenn du „Neueste von GitHub“ '
            'wählst: dann werden Release-Daten und die Firmware von GitHub geladen (es gelten die Datenschutzhinweise '
            'von GitHub).'),
      ),
    ]),
  ]);
}
