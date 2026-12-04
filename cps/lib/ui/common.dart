// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Die N8schicht
//
// Gemeinsame Bausteine der Seiten: Seitenrahmen, gleich hohe Blöcke, Fortschritt, Portzugriff
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../src/link.dart';
import '../src/radio.dart';
import '../src/state.dart';
import 'theme.dart';

class PageFrame extends StatelessWidget {
  final String title;
  final List<Widget> children;
  final List<Widget> actions;
  const PageFrame({super.key, required this.title, required this.children, this.actions = const []});
  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      Row(children: [
        Expanded(child: Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700))),
        ...actions,
      ]),
      const SizedBox(height: 16),
      ...children.expand((w) => [w, const SizedBox(height: 16)]),
    ],
  );
}

/// Gleich hohe Blöcke nebeneinander (auf schmalen Fenstern untereinander)
class BlockRow extends StatelessWidget {
  final List<Widget> children;
  const BlockRow({super.key, required this.children});
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
    if (c.maxWidth < 800) {
      return Column(children: children.expand((w) => [w, const SizedBox(height: 16)]).toList()..removeLast());
    }
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(width: 16),
          Expanded(child: children[i]),
        ],
      ]),
    );
  });
}

/// Berechtigung für einen seriellen Port (nur Linux schränkt sie über Gruppen ein)
class PortAccess {
  final bool ok;
  final String message;
  final String? group;
  const PortAccess(this.ok, this.message, [this.group]);
}

Future<PortAccess> checkPortAccess(String port) async {
  if (!Platform.isLinux || !File(port).existsSync()) return const PortAccess(true, '');
  // Nicht per File.open prüfen: Dart springt beim Öffnen zum Schreiben ans Dateiende, das geht bei seriellen
  // Schnittstellen nie ("Illegal seek") – die Prüfung schlug dadurch bei jedem fehl, auch bei root. `test -r/-w`
  // fragt den Kernel (access), berücksichtigt root, Gruppen der laufenden Sitzung und ACLs (uaccess).
  bool ok = true;
  try {
    final r = await Process.run('sh', ['-c', r'test -r "$1" && test -w "$1"', 'sh', port]);
    ok = r.exitCode == 0;
  } catch (_) {
    ok = true; // ohne sh nicht prüfbar: das Öffnen selbst meldet dann den genauen Fehler
  }
  if (ok) {
    return PortAccess(true, 'Zugriff auf $port ist in Ordnung.');
  } else {
    var group = 'dialout';
    try {
      final r = await Process.run('stat', ['-c', '%G', port]);
      final g = '${r.stdout}'.trim();
      if (g.isNotEmpty && g != 'root') group = g;
    } catch (_) {}
    final user = Platform.environment['USER'] ?? 'dein Benutzer';
    // Schon in der Gruppe, aber die laufende Sitzung kennt sie noch nicht? Dann hilft nur neu anmelden.
    var inGroup = false, inSession = false;
    try {
      inGroup = '${(await Process.run('id', ['-nG', user])).stdout}'.split(RegExp(r'\s+')).contains(group);
      inSession = '${(await Process.run('id', ['-nG'])).stdout}'.split(RegExp(r'\s+')).contains(group);
    } catch (_) {}
    if (inGroup && !inSession) {
      return PortAccess(false, 'Du bist schon in der Gruppe „$group“, aber diese Sitzung kennt das noch nicht. '
          'Bitte einmal ab- und wieder anmelden (oder den Rechner neu starten).');
    }
    return PortAccess(false, 'Keine Berechtigung für $port. Der Benutzer „$user“ muss in der Gruppe „$group“ sein '
        '(danach einmal ab- und wieder anmelden).', group);
  }
}

/// Trägt den Benutzer über pkexec (grafische Passwortabfrage) in die Gruppe ein
Future<String> fixPortAccess(String group) async {
  final user = Platform.environment['USER'];
  if (user == null) return 'Benutzername unbekannt.';
  try {
    final r = await Process.run('pkexec', ['usermod', '-aG', group, user]);
    if (r.exitCode == 0) return 'Erledigt. Bitte einmal ab- und wieder anmelden, dann gilt die Gruppe „$group“.';
    return 'Abgebrochen oder fehlgeschlagen (${r.exitCode}). Von Hand: sudo usermod -aG $group $user';
  } catch (_) {
    return 'pkexec fehlt. Von Hand: sudo usermod -aG $group $user';
  }
}

/// Führt eine Aktion mit offenem Port und Fortschrittsanzeige aus. Gibt das Ergebnis zurück oder null bei Fehler.
Future<T?> withRadio<T>(BuildContext context, AppState state, String title,
    Future<T> Function(ByteLink link, Progress progress, bool Function() cancelled) job) async {
  final port = state.port;
  if (port == null) {
    toast(context, 'Bitte zuerst unter Gerät › Verbindung einen Anschluss wählen.', error: true);
    return null;
  }
  final access = await checkPortAccess(port);
  if (!access.ok) {
    if (context.mounted) toast(context, access.message, error: true);
    return null;
  }
  final progress = ValueNotifier<double?>(null);
  var cancel = false;
  state.setBusy(true);
  if (!context.mounted) return null;
  final dialog = showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: 420,
        child: ValueListenableBuilder<double?>(
          valueListenable: progress,
          builder: (c, v, _) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            LinearProgressIndicator(value: v, minHeight: 6, color: n8Blue, backgroundColor: n8Panel2),
            const SizedBox(height: 10),
            Text(v == null ? 'Verbinde …' : '${(v * 100).toStringAsFixed(0)} %', style: const TextStyle(color: n8Dim)),
          ]),
        ),
      ),
      actions: [TextButton(onPressed: () => cancel = true, child: const Text('Abbrechen'))],
    ),
  );
  ByteLink? link;
  try {
    link = SerialLink.open(port);
    final r = await job(link, (d, t) => progress.value = d / t, () => cancel);
    return r;
  } catch (e) {
    state.log('Fehler: $e');
    if (context.mounted) toast(context, '$e', error: true);
    return null;
  } finally {
    await link?.close();
    state.setBusy(false);
    if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
    await dialog;
  }
}
