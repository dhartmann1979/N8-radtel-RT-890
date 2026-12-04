// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Die N8schicht
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../src/radio.dart';
import '../src/release.dart';
import '../src/state.dart';
import 'common.dart';
import 'theme.dart';

class FlashPage extends StatefulWidget {
  final AppState state;
  const FlashPage({super.key, required this.state});
  @override
  State<FlashPage> createState() => _FlashPageState();
}

class _FlashPageState extends State<FlashPage> {
  String variant = 'Standard';
  String source = 'bundled';
  Uint8List? fw;
  String? origin, error;
  FirmwareCheck? check;
  bool loading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _set(Uint8List? data, String from) async {
    if (data == null) {
      setState(() {
        fw = null;
        error = 'Keine Firmware gefunden.';
      });
      return;
    }
    try {
      final c = checkFirmware(data);
      setState(() {
        fw = data;
        origin = from;
        check = c;
        error = null;
      });
    } on RadioError catch (e) {
      setState(() {
        fw = null;
        error = e.message;
      });
    }
  }

  Future<void> _load() async {
    setState(() => loading = true);
    try {
      if (source == 'bundled') {
        await _set(await bundledFirmware(variant), 'Mitgeliefert: ${assetName(variant)}');
      } else if (source == 'github') {
        final d = await latestFirmware(variant);
        await _set(d.data, 'GitHub-Release ${d.tag}${d.verified ? ' (SHA-256 geprüft)' : ''}');
      } else {
        final f = await FilePicker.pickFile(dialogTitle: 'Firmware wählen (.bin)');
        if (f != null) await _set(Uint8List.fromList(await f.readAsBytes()), f.name);
      }
    } catch (e) {
      setState(() {
        fw = null;
        error = '$e';
      });
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _flash() async {
    final data = fw;
    if (data == null) return;
    Future<bool> ask(String t, String q) async =>
        await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: Text(t),
            content: Text(q),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Nein')),
              FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Ja')),
            ],
          ),
        ) ==
        true;
    if (!await ask('SPI-Backup', 'Hast du ein SPI-Backup deines Funkgeräts? Es enthält die Kalibrierung.')) return;
    if (!await ask('Platine', 'Die N8-Abbilder sind für PCB 2.0 gebaut. Hat dein Gerät PCB 2.0?')) return;
    if (!check!.n8 && !await ask('Fremde Firmware', 'Die Datei ist keine N8-RT-890-Firmware. Trotzdem flashen?')) return;
    if (!mounted) return;
    final r = await withRadio(context, widget.state, 'Firmware flashen', (link, progress, cancel) => flashFirmware(link, data, progress: progress, cancel: cancel));
    if (r == null) return;
    widget.state.log('Firmware geflasht: ${r.label}');
    if (mounted) toast(context, 'Fertig: ${r.label}. Das Funkgerät startet neu.');
  }

  @override
  Widget build(BuildContext context) {
    final sha = fw == null ? '' : sha256.convert(fw!).toString().substring(0, 16);
    return PageFrame(title: 'Firmware flashen', children: [
      const N8Note(
          'Vor dem ersten Flashen das SPI-Backup machen (Seite SPI-Backup). Der Bootloader des RT-890 überschreibt sich nie '
          'selbst: Ein abgebrochener Flash lässt sich jederzeit wiederholen.',
          color: n8Warn,
          icon: Icons.warning_amber),
      BlockRow(children: [
        N8Block(
          title: '1. Variante',
          icon: Icons.tune,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            RadioGroup<String>(
              groupValue: variant,
              onChanged: (x) {
                setState(() => variant = x!);
                if (source != 'file') _load();
              },
              child: Column(children: [
                for (final (v, t) in const [
                  ('Standard', 'FM schmal/breit, Rauschsperre, CTCSS/DCS, Frequenzdetektor, Spektrum'),
                  ('APRS', 'zusätzlich APRS-Empfang mit Laufschrift und Stationsliste; ohne Frequenzdetektor'),
                ])
                  RadioListTile<String>(
                    contentPadding: EdgeInsets.zero,
                    value: v,
                    title: Text(v),
                    subtitle: Text(t, style: const TextStyle(color: n8Dim)),
                  ),
              ]),
            ),
          ]),
        ),
        N8Block(
          title: '2. Quelle',
          icon: Icons.cloud_download_outlined,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final (s, l, i) in const [
                ('bundled', 'Mitgeliefert', Icons.inventory_2_outlined),
                ('github', 'Neueste von GitHub', Icons.cloud_download_outlined),
                ('file', 'Datei wählen …', Icons.file_open_outlined),
              ])
                ChoiceChip(
                  avatar: Icon(i, size: 16),
                  label: Text(l),
                  selected: source == s,
                  onSelected: (_) {
                    setState(() => source = s);
                    _load();
                  },
                ),
            ]),
            const SizedBox(height: 12),
            if (loading) const LinearProgressIndicator(color: n8Blue),
            if (error != null) N8Note(error!, color: n8Bad, icon: Icons.error_outline),
            if (fw != null && error == null)
              N8Note('${check!.label}\n${fw!.length} Byte · SHA-256 $sha…\n$origin',
                  color: check!.n8 ? n8Good : n8Warn, icon: check!.n8 ? Icons.verified_outlined : Icons.help_outline),
          ]),
        ),
        N8Block(
          title: '3. Flashen',
          icon: Icons.system_update_alt,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Funkgerät ausschalten, Seitentaste 1 und Seitentaste 2 gedrückt halten und einschalten. Die grüne '
                'LED leuchtet, das Display bleibt dunkel. Dann flashen – nach etwa 15 Sekunden startet das Gerät neu.'),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(onPressed: fw == null ? null : _flash, icon: const Icon(Icons.bolt), label: const Text('Firmware flashen')),
            ),
          ]),
        ),
      ]),
    ]);
  }
}

class BackupPage extends StatelessWidget {
  final AppState state;
  const BackupPage({super.key, required this.state});

  Future<void> _backup(BuildContext context) async {
    final data = await withRadio(context, state, 'SPI-Backup (4 MB)', (link, progress, cancel) => backupSpi(link, progress: progress, cancel: cancel));
    if (data == null) return;
    final sum = sha256.convert(data).toString();
    final name = 'RT-890-SPI-Backup-${DateTime.now().toString().substring(0, 10)}.bin';
    final uri = await FilePicker.saveFile(dialogTitle: 'SPI-Backup speichern', fileName: name, bytes: data);
    if (uri == null) {
      if (context.mounted) toast(context, 'Nicht gespeichert – das Backup wurde verworfen.', error: true);
      return;
    }
    final path = uri.toFilePath();
    try {
      await File('$path.sha256').writeAsString('$sum  ${path.split(Platform.pathSeparator).last}\n');
    } catch (_) {}
    state.log('SPI-Backup gespeichert: $path');
    if (context.mounted) toast(context, 'Backup gespeichert (SHA-256 ${sum.substring(0, 16)}…)');
  }

  @override
  Widget build(BuildContext context) => PageFrame(title: 'SPI-Backup', children: [
    BlockRow(children: [
      N8Block(
        title: '4 MB SPI-Speicher sichern',
        icon: Icons.save_alt,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Darin liegen Kalibrierung, Kanäle, Einstellungen, Zeichensatz und Startlogo. Funkgerät normal '
              'einschalten (nicht im Bootloader), Kabel fest einstecken. Dauert 6–8 Minuten.'),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(onPressed: () => _backup(context), icon: const Icon(Icons.save_alt), label: const Text('Backup erstellen')),
          ),
        ]),
      ),
      const N8Block(
        title: 'Aufheben',
        icon: Icons.inventory_2_outlined,
        child: Text('Die Datei und ihre .sha256-Prüfsumme an zwei Orten aufheben. Die Kalibrierung ist für jedes Gerät '
            'einzeln und lässt sich nicht neu erzeugen. N8-RT-890 selbst verändert nur den Bereich der erweiterten '
            'Einstellungen.'),
      ),
    ]),
  ]);
}
