// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Die N8schicht
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../src/codeplug.dart';
import '../src/link.dart';
import '../src/radio.dart';
import '../src/state.dart';
import 'common.dart';
import 'theme.dart';

class HomePage extends StatelessWidget {
  final AppState state;
  final void Function(String) go;
  const HomePage({super.key, required this.state, required this.go});
  @override
  Widget build(BuildContext context) {
    final cp = state.codeplug;
    return PageFrame(title: 'Übersicht', children: [
      BlockRow(children: [
        N8Block(
          title: 'Funkgerät',
          icon: Icons.usb,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(state.port == null ? 'Noch kein Anschluss gewählt.' : 'Anschluss: ${state.port}'),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              FilledButton.icon(onPressed: () => go('connect'), icon: const Icon(Icons.usb), label: const Text('Verbindung')),
              OutlinedButton.icon(onPressed: () => go('transfer'), icon: const Icon(Icons.sync_alt), label: const Text('Lesen & Schreiben')),
            ]),
          ]),
        ),
        N8Block(
          title: 'Codeplug',
          icon: Icons.list_alt,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (cp == null)
              const Text('Noch kein Codeplug geladen. Lies ihn aus dem Funkgerät, öffne ein Projekt oder fang leer an.')
            else
              Text('${state.projectName}\n${cp.usedChannels} von $channelCount Kanälen belegt\n'
                  'Eigene ID ${cp.deviceName.isEmpty ? '–' : cp.deviceName}'),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              OutlinedButton.icon(onPressed: () => go('projects'), icon: const Icon(Icons.folder_outlined), label: const Text('Projekte')),
              if (cp != null) OutlinedButton.icon(onPressed: () => go('channels'), icon: const Icon(Icons.radio), label: const Text('Kanäle')),
            ]),
          ]),
        ),
        N8Block(
          title: 'Firmware',
          icon: Icons.memory,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('N8-RT-890 (Standard oder APRS) über den Bootloader flashen. Vorher das SPI-Backup machen.'),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              FilledButton.icon(onPressed: () => go('flash'), icon: const Icon(Icons.system_update_alt), label: const Text('Firmware flashen')),
              OutlinedButton.icon(onPressed: () => go('backup'), icon: const Icon(Icons.save_alt), label: const Text('SPI-Backup')),
            ]),
          ]),
        ),
      ]),
      const N8Note(
          'Reihenfolge beim ersten Mal: 1. SPI-Backup (Gerät normal an). 2. Firmware flashen (Bootloader: Seitentaste 1 '
          'und 2 beim Einschalten halten). 3. Codeplug lesen. 4. Kanäle bearbeiten. 5. Codeplug schreiben – das Gerät '
          'startet danach neu. Freifunk-Kanäle (PMR446, Freenet) gibt es fertig unter Codeplug › Freifunk-Kanäle.'),
    ]);
  }
}

class ConnectPage extends StatefulWidget {
  final AppState state;
  const ConnectPage({super.key, required this.state});
  @override
  State<ConnectPage> createState() => _ConnectPageState();
}

class _ConnectPageState extends State<ConnectPage> {
  List<String> ports = [];
  String? result;
  PortAccess? access;

  @override
  void initState() {
    super.initState();
    _scan();
  }

  Future<void> _scan() async {
    try {
      setState(() => ports = SerialLink.ports().where((p) => !RegExp(r'/dev/ttyS\d+$').hasMatch(p)).toList());
    } catch (e) {
      setState(() => result = 'Ports nicht lesbar: $e');
    }
    await _checkAccess();
  }

  Future<void> _checkAccess() async {
    final p = widget.state.port;
    final a = p == null ? null : await checkPortAccess(p);
    if (mounted) setState(() => access = a);
  }

  Future<void> _test() async {
    final r = await withRadio(context, widget.state, 'Verbindung prüfen', (link, progress, cancel) async {
      if (await isBootloader(link)) return 'Das Gerät ist im Bootloader – bereit zum Flashen.';
      final s = CpsSession(link);
      await s.hello();
      final info = await s.info();
      await s.end();
      if (info == null) return 'Funkgerät antwortet (Firmware ohne N8/OEFW-Information).';
      return 'Funkgerät antwortet: OEFW-Protokoll V${info.version}, Stand ${info.build}'
          '${info.extSettings ? ', erweiterte Einstellungen schreibbar' : ''}.';
    });
    if (r != null) {
      widget.state.log(r);
      setState(() => result = r);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    return PageFrame(title: 'Verbindung', children: [
      BlockRow(children: [
        N8Block(
          title: 'Programmierkabel',
          icon: Icons.usb,
          actions: [IconButton(tooltip: 'Neu suchen', onPressed: _scan, icon: const Icon(Icons.refresh))],
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (ports.isEmpty) const Text('Kein serieller Anschluss gefunden. Kabel einstecken und neu suchen.'),
            RadioGroup<String>(
              groupValue: s.port,
              onChanged: (v) async {
                s.setPort(v);
                await _checkAccess();
              },
              child: Column(children: [
                for (final p in ports) RadioListTile<String>(dense: true, value: p, title: Text(SerialLink.describe(p))),
              ]),
            ),
            if (access != null && access!.message.isNotEmpty) ...[
              const SizedBox(height: 8),
              N8Note(access!.message, color: access!.ok ? n8Good : n8Bad, icon: access!.ok ? Icons.check_circle_outline : Icons.lock_outline),
              if (!access!.ok && access!.group != null) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.icon(
                    icon: const Icon(Icons.admin_panel_settings_outlined),
                    label: const Text('Berechtigung korrigieren'),
                    onPressed: () async {
                      final m = await fixPortAccess(access!.group!);
                      s.log(m);
                      if (context.mounted) toast(context, m);
                      await _checkAccess();
                    },
                  ),
                ),
              ],
            ],
          ]),
        ),
        N8Block(
          title: 'Verbindung prüfen',
          icon: Icons.cable,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('115200 Baud, 8N1. Für Codeplug und SPI-Backup das Gerät normal einschalten, zum Flashen in den '
                'Bootloader (Seitentaste 1 und 2 beim Einschalten halten, grüne LED).'),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(onPressed: s.port == null ? null : _test, icon: const Icon(Icons.wifi_tethering), label: const Text('Prüfen')),
            ),
            if (result != null) ...[const SizedBox(height: 12), N8Note(result!)],
          ]),
        ),
      ]),
    ]);
  }
}

class TransferPage extends StatelessWidget {
  final AppState state;
  final void Function(String) go;
  const TransferPage({super.key, required this.state, required this.go});

  Future<void> _read(BuildContext context) async {
    final cp = await withRadio(context, state, 'Codeplug lesen', (link, progress, cancel) => readCodeplug(link, progress: progress));
    if (cp == null) return;
    state.setCodeplug(cp, name: 'Gelesen ${DateTime.now().toString().substring(0, 16)}');
    state.log('Codeplug gelesen: ${cp.usedChannels} Kanäle');
    if (context.mounted) {
      toast(context, 'Codeplug gelesen: ${cp.usedChannels} Kanäle');
      go('channels');
    }
  }

  Future<void> _write(BuildContext context) async {
    final cp = state.codeplug;
    if (cp == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Codeplug schreiben?'),
        content: const Text('Kanäle und Einstellungen im Funkgerät werden ersetzt. Das Gerät startet danach neu.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Schreiben')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final info = await withRadio(context, state, 'Codeplug schreiben', (link, progress, cancel) async {
      final i = await writeCodeplug(link, cp, progress: progress);
      return i ?? FirmwareInfo(0, 0, '');
    });
    if (info == null) return;
    state.log('Codeplug geschrieben (${cp.usedChannels} Kanäle)');
    if (context.mounted) {
      toast(context, info.extSettings
          ? 'Geschrieben. Das Funkgerät startet neu.'
          : 'Kanäle geschrieben. Diese Firmware nimmt die erweiterten Einstellungen (APRS, Design) nicht an.');
    }
  }

  @override
  Widget build(BuildContext context) => PageFrame(title: 'Lesen & Schreiben', children: [
    BlockRow(children: [
      N8Block(
        title: 'Aus dem Funkgerät lesen',
        icon: Icons.download,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Liest Kanäle, Einstellungen und die erweiterten N8-Einstellungen (44 KB, etwa 10 Sekunden).'),
          const SizedBox(height: 12),
          Align(alignment: Alignment.centerLeft, child: FilledButton.icon(onPressed: () => _read(context), icon: const Icon(Icons.download), label: const Text('Lesen'))),
        ]),
      ),
      N8Block(
        title: 'Ins Funkgerät schreiben',
        icon: Icons.upload,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(state.codeplug == null
              ? 'Erst einen Codeplug lesen oder ein Projekt öffnen.'
              : 'Schreibt „${state.projectName}“ (${state.codeplug!.usedChannels} Kanäle). Danach startet das Gerät neu.'),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(onPressed: state.codeplug == null ? null : () => _write(context), icon: const Icon(Icons.upload), label: const Text('Schreiben')),
          ),
        ]),
      ),
    ]),
    const N8Note('Das Gerät muss normal eingeschaltet sein, nicht im Bootloader. Während der Übertragung leuchtet die '
        'rote LED im Takt.'),
  ]);
}

class ProjectsPage extends StatefulWidget {
  final AppState state;
  final void Function(String) go;
  const ProjectsPage({super.key, required this.state, required this.go});
  @override
  State<ProjectsPage> createState() => _ProjectsPageState();
}

class _ProjectsPageState extends State<ProjectsPage> {
  Future<void> _import() async {
    final f = await FilePicker.pickFile(dialogTitle: 'Codeplug-Datei öffnen (.n8rt oder CHIRP .img)');
    if (f == null) return;
    try {
      var b = Uint8List.fromList(await f.readAsBytes());
      // CHIRP hängt hinter das Abbild seine Metadaten an
      if (b.length > imageSize && String.fromCharCodes(b.sublist(imageSize, b.length.clamp(0, imageSize + 64))).contains('chirp')) {
        b = b.sublist(0, imageSize);
      }
      final cp = Codeplug.fromImage(b);
      widget.state.setCodeplug(cp, name: f.name);
      widget.go('channels');
    } catch (e) {
      if (mounted) toast(context, '$e', error: true);
    }
  }

  Future<void> _export() async {
    final cp = widget.state.codeplug;
    if (cp == null) return;
    cp.encode();
    final uri = await FilePicker.saveFile(
        dialogTitle: 'Codeplug speichern', fileName: '${widget.state.projectName}.n8rt', bytes: Uint8List.fromList(cp.image));
    if (uri == null) return;
    if (mounted) toast(context, 'Gespeichert: ${uri.toFilePath()}');
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final list = s.db.projects();
    return PageFrame(title: 'Projekte', actions: [
      OutlinedButton.icon(
        onPressed: () {
          s.setCodeplug(Codeplug.empty(), name: 'Neuer Codeplug');
          widget.go('channels');
        },
        icon: const Icon(Icons.add),
        label: const Text('Leer anfangen'),
      ),
      const SizedBox(width: 8),
      OutlinedButton.icon(onPressed: _import, icon: const Icon(Icons.file_open_outlined), label: const Text('Datei öffnen')),
      const SizedBox(width: 8),
      OutlinedButton.icon(onPressed: s.codeplug == null ? null : _export, icon: const Icon(Icons.save_alt), label: const Text('Als Datei')),
    ], children: [
      N8Block(
        title: 'In der Datenbank (verschlüsselt)',
        icon: Icons.folder_outlined,
        child: list.isEmpty
            ? const Text('Noch keine Projekte. Ein gelesener Codeplug wird mit Strg+S oder dem Diskettensymbol gespeichert.')
            : Column(children: [
                for (final p in list)
                  ListTile(
                    dense: true,
                    leading: Icon(Icons.description_outlined, color: p.id == s.projectId ? n8Blue : n8Dim),
                    title: Text(p.name),
                    subtitle: Text('geändert ${p.updated.toString().substring(0, 16)}', style: const TextStyle(color: n8Dim)),
                    onTap: () {
                      s.loadProject(p);
                      widget.go('channels');
                    },
                    trailing: IconButton(
                      tooltip: 'Löschen',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => setState(() => s.db.deleteProject(p.id)),
                    ),
                  ),
              ]),
      ),
      const N8Note('Dateien (.n8rt) haben dasselbe Format wie das Abbild des CHIRP-Treibers in tools/chirp '
          '(45 056 Byte) und lassen sich in beide Richtungen tauschen.'),
    ]);
  }
}
