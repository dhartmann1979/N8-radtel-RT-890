// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Die N8schicht
//
// Funkmodus (AFU / Freifunk), Grundeinstellungen, Bandplan, Frequenzpläne und RepeaterMap
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../src/codeplug.dart';
import '../src/plans.dart';
import '../src/state.dart';
import 'common.dart';
import 'theme.dart';

Widget _noCodeplug(void Function(String) go) => PageFrame(title: 'Codeplug', children: [
      N8Block(
        title: 'Kein Codeplug geladen',
        icon: Icons.info_outline,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Lies zuerst den Codeplug vom Funkgerät, öffne ein Projekt oder lege einen neuen an.'),
          const SizedBox(height: 12),
          FilledButton.icon(onPressed: () => go('transfer'), icon: const Icon(Icons.sync_alt), label: const Text('Lesen & Schreiben')),
        ]),
      ),
    ]);

const _dim = TextStyle(color: n8Dim);

Future<String?> _pickText(String title) async {
  final f = await FilePicker.pickFile(dialogTitle: title);
  if (f == null) return null;
  return utf8.decode(await f.readAsBytes(), allowMalformed: true);
}

Future<String?> _saveText(String title, String name, String text) async {
  final uri = await FilePicker.saveFile(dialogTitle: title, fileName: name, bytes: Uint8List.fromList(utf8.encode(text)));
  return uri?.toFilePath();
}

// ---------------------------------------------------------------- Funkmodus

class RadioModePage extends StatefulWidget {
  final AppState state;
  final void Function(String) go;
  const RadioModePage({super.key, required this.state, required this.go});
  @override
  State<RadioModePage> createState() => _RadioModePageState();
}

class _RadioModePageState extends State<RadioModePage> {
  @override
  Widget build(BuildContext context) {
    final cp = widget.state.codeplug;
    if (cp == null) return _noCodeplug(widget.go);
    void set(void Function() f) {
      setState(f);
      widget.state.changed();
    }

    final used = cp.channels.whereType<Channel>().toList();
    final txOk = used.where(ffTxAllowed).length;

    Widget slider(String label, int value, void Function(int) on) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [Expanded(child: Text(label)), Text('$value %', style: const TextStyle(color: n8Blue, fontWeight: FontWeight.w700))]),
          Slider(value: value.toDouble(), min: 1, max: 100, divisions: 99, onChanged: (v) => set(() => on(v.round()))),
        ]);

    return PageFrame(title: 'Funkmodus', children: [
      BlockRow(children: [
        N8Block(
          title: 'Modus',
          icon: Icons.swap_horiz,
          child: RadioGroup<bool>(
            groupValue: cp.freifunk,
            onChanged: (v) => set(() => cp.freifunk = v!),
            child: const Column(children: [
              RadioListTile<bool>(
                contentPadding: EdgeInsets.zero,
                value: false,
                title: Text('AFU – Amateurfunk'),
                subtitle: Text('Keine zusätzliche Sperre: Senden wie gewohnt in den Bändern des Geräts, Leistung Hoch oder Niedrig.', style: _dim),
              ),
              RadioListTile<bool>(
                contentPadding: EdgeInsets.zero,
                value: true,
                title: Text('Freifunk – PMR446 und Freenet'),
                subtitle: Text('Senden nur auf den 16 PMR446- und 6 Freenet-Kanälen, nur FM schmal, Leistung begrenzt. '
                    'Alles andere bleibt Empfang.', style: _dim),
              ),
            ]),
          ),
        ),
        N8Block(
          title: 'Leistungsgrenze im Freifunk',
          icon: Icons.bolt,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            slider('PMR446 (Ziel ≤ 500 mW)', cp.ffPmrPercent, (v) => cp.ffPmrPercent = v),
            slider('Freenet (Ziel ≤ 1 W)', cp.ffFreenetPercent, (v) => cp.ffFreenetPercent = v),
            const Text(
                'Prozent des kalibrierten „Niedrig“-Bias der Endstufe. Das RT-890 misst seine Ausgangsleistung nicht: '
                'Wie viele Milliwatt herauskommen, hängt von Gerät und Frequenz ab. Einmal mit einem Leistungsmesser '
                'an 50 Ω nachmessen und den Wert so einstellen, dass die Grenze sicher eingehalten wird.',
                style: _dim),
          ]),
        ),
      ]),
      N8Block(
        title: 'Kanäle im Freifunk',
        icon: Icons.fact_check_outlined,
        child: Text(
          cp.freifunk
              ? '$txOk von ${used.length} Kanälen dürfen im Freifunk senden. Die übrigen sind am Gerät nur Empfang '
                  '(rotes F statt H/L beim Drücken der PTT). In der Kanalliste stehen sie mit „nur RX“.'
              : 'Im AFU-Modus gibt es keine zusätzliche Sperre. $txOk Kanäle wären auch im Freifunk sendefähig.',
        ),
      ),
      const N8Note(
          'Das RT-890 kann nur analog senden (Funkchip BK4819). DMR gibt es auf diesem Gerät in keinem Modus. '
          'Am Funkgerät stellst du den Modus unter Menü › 0 System › Funkmodus um; die Statuszeile zeigt dann „FF“. '
          'Rechtlich: PMR446 erlaubt 500 mW ERP mit fest angebauter Antenne, Freenet 500 mW ERP – das RT-890 ist für '
          'beide nicht zugelassen. Die Sperre hilft gegen Fehlbedienung, ersetzt aber keine Zulassung.',
          color: n8Warn,
          icon: Icons.warning_amber),
    ]);
  }
}

// ---------------------------------------------------------------- Grundeinstellungen

class PresetsPage extends StatefulWidget {
  final AppState state;
  final void Function(String) go;
  const PresetsPage({super.key, required this.state, required this.go});
  @override
  State<PresetsPage> createState() => _PresetsPageState();
}

class _PresetsPageState extends State<PresetsPage> {
  final name = TextEditingController();

  static const _fileMagic = 'N8-RT-890-Grundeinstellungen';

  void _save() {
    final cp = widget.state.codeplug!;
    final n = name.text.trim();
    if (n.isEmpty) return;
    widget.state.db.savePreset(n, cp.settingsSnapshot());
    widget.state.log('Grundeinstellungen „$n“ gesichert');
    setState(() => name.clear());
    toast(context, 'Grundeinstellungen „$n“ gesichert (ohne Kanäle).');
  }

  void _apply(String n) {
    final data = widget.state.db.preset(n);
    final cp = widget.state.codeplug;
    if (data == null || cp == null) return;
    cp.applySettings(data);
    widget.state.changed();
    widget.state.log('Grundeinstellungen „$n“ übernommen');
    toast(context, '„$n“ übernommen. Kanäle bleiben, alles andere kommt aus der Voreinstellung.');
    setState(() {});
  }

  Future<void> _export(String n) async {
    final data = widget.state.db.preset(n);
    if (data == null) return;
    final text = const JsonEncoder.withIndent('  ').convert({'format': _fileMagic, 'version': 1, 'name': n, 'data': base64Encode(data)});
    final path = await _saveText('Grundeinstellungen exportieren', '$n.n8preset', text);
    if (path != null && mounted) toast(context, 'Gespeichert: $path');
  }

  Future<void> _import() async {
    try {
      final t = await _pickText('Grundeinstellungen importieren (.n8preset)');
      if (t == null) return;
      final j = jsonDecode(t) as Map<String, dynamic>;
      if (j['format'] != _fileMagic) throw const FormatException('Keine Datei mit Grundeinstellungen der N8 RT-890 CPS');
      final data = base64Decode(j['data'] as String);
      if (data.length != imageSize) throw const FormatException('Die Datei ist beschädigt');
      final n = '${j['name'] ?? 'Import'}';
      widget.state.db.savePreset(n, data);
      setState(() {});
      if (mounted) toast(context, '„$n“ importiert.');
    } catch (e) {
      if (mounted) toast(context, '$e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final cp = s.codeplug;
    final list = s.db.presets();
    final def = s.db.setting('presetDefault');
    return PageFrame(
      title: 'Grundeinstellungen',
      actions: [OutlinedButton.icon(onPressed: _import, icon: const Icon(Icons.file_open_outlined), label: const Text('Importieren'))],
      children: [
        BlockRow(children: [
          N8Block(
            title: 'Aktuelle Einstellungen sichern',
            icon: Icons.save_outlined,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text(
                  'Sichert alles außer den Kanälen: Begrüßungstext, Rauschsperre, Tasten, Anzeige, DTMF, Funkmodus, '
                  'APRS-Standort und die übrigen Menüeinstellungen.',
                  style: _dim),
              const SizedBox(height: 12),
              TextField(controller: name, decoration: const InputDecoration(labelText: 'Name, z. B. „Mobil“ oder „Freifunk Familie“')),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.icon(onPressed: cp == null ? null : _save, icon: const Icon(Icons.save), label: const Text('Sichern')),
              ),
            ]),
          ),
          N8Block(
            title: 'Voreinstellung für neue Codeplugs',
            icon: Icons.star_outline,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(def == null ? 'Keine – neue Codeplugs beginnen wie nach dem Werksreset.' : 'Neue Codeplugs bekommen „$def“.'),
              const SizedBox(height: 8),
              const Text('Gilt für „Neuer Codeplug“ unter Gerät › Projekte. Mit dem Stern in der Liste festlegen.', style: _dim),
            ]),
          ),
        ]),
        N8Block(
          title: 'Gesicherte Grundeinstellungen',
          icon: Icons.tune,
          child: list.isEmpty
              ? const Text('Noch keine. Oben sichern oder eine .n8preset-Datei importieren.', style: _dim)
              : Column(children: [
                  for (final (n, at) in list)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: IconButton(
                        tooltip: def == n ? 'Voreinstellung für neue Codeplugs' : 'Als Voreinstellung für neue Codeplugs',
                        icon: Icon(def == n ? Icons.star : Icons.star_outline, color: def == n ? n8Blue : n8Dim),
                        onPressed: () => setState(() => s.db.setSetting('presetDefault', n)),
                      ),
                      title: Text(n),
                      subtitle: Text('gesichert ${at.toLocal().toString().substring(0, 16)}', style: _dim),
                      trailing: Wrap(spacing: 4, children: [
                        FilledButton.tonal(onPressed: cp == null ? null : () => _apply(n), child: const Text('Übernehmen')),
                        IconButton(tooltip: 'Exportieren', icon: const Icon(Icons.upload_file), onPressed: () => _export(n)),
                        IconButton(
                          tooltip: 'Löschen',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => setState(() => s.db.deletePreset(n)),
                        ),
                      ]),
                    ),
                ]),
        ),
        const N8Note('Übernehmen ändert nur den geladenen Codeplug. Ans Funkgerät geht es erst mit Gerät › Lesen & Schreiben › Schreiben.'),
      ],
    );
  }
}

// ---------------------------------------------------------------- Bandplan

class BandplanPage extends StatefulWidget {
  final AppState state;
  final void Function(String) go;
  const BandplanPage({super.key, required this.state, required this.go});
  @override
  State<BandplanPage> createState() => _BandplanPageState();
}

class _BandplanPageState extends State<BandplanPage> {
  Future<void> _import() async {
    try {
      final t = await _pickText('Bandplan importieren (.csv oder .json)');
      if (t == null) return;
      final p = BandPlan.parse(t);
      widget.state.setBandPlan(p);
      if (mounted) toast(context, '${p.segments.length} Bandsegmente übernommen.');
    } catch (e) {
      if (mounted) toast(context, '$e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final plan = s.bandPlan;
    final cp = s.codeplug;
    final outside = cp == null
        ? 0
        : cp.channels.where((c) => c != null && (c.txHz >= 144000000 && c.txHz < 146000000 || c.txHz >= 430000000 && c.txHz < 440000000) && plan.segmentOf(c.txHz) == null).length;
    Widget seg(BandSegment g) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            SizedBox(width: 200, child: Text('${formatMHz(g.fromHz)} – ${formatMHz(g.toHz)}')),
            Expanded(child: Text(g.usage)),
            SizedBox(width: 220, child: Text(g.note, style: _dim)),
          ]),
        );
    return PageFrame(
      title: 'Bandplan',
      actions: [
        OutlinedButton.icon(onPressed: _import, icon: const Icon(Icons.file_open_outlined), label: const Text('Importieren')),
        const SizedBox(width: 8),
        OutlinedButton.icon(
          onPressed: () async {
            final p = await _saveText('Bandplan exportieren', 'bandplan.csv', plan.toCsv());
            if (p != null && context.mounted) toast(context, 'Gespeichert: $p');
          },
          icon: const Icon(Icons.upload_file),
          label: const Text('Exportieren'),
        ),
        if (s.bandPlanCustom) ...[
          const SizedBox(width: 8),
          TextButton(onPressed: () => s.setBandPlan(null), child: const Text('Eingebauten Plan nehmen')),
        ],
      ],
      children: [
        BlockRow(children: [
          N8Block(
            title: plan.name,
            icon: Icons.straighten,
            child: Text(
                '${plan.segments.length} Segmente. Die Kanalliste zeigt zu jeder Sendefrequenz das Segment und markiert '
                'Frequenzen in 2 m / 70 cm außerhalb des Plans.${cp == null ? '' : '\n$outside Kanäle in 2 m / 70 cm senden außerhalb eines Segments.'}'),
          ),
          const N8Block(
            title: 'Eigenen Plan importieren',
            icon: Icons.upload_file,
            child: Text('CSV mit „von_mhz;bis_mhz;nutzung;hinweis“ (auch mit Komma getrennt) oder JSON '
                '{"name", "segments": [{"from", "to", "usage", "note"}]}. Der Plan bleibt in der Datenbank gespeichert.', style: _dim),
          ),
        ]),
        N8Block(
          title: 'Segmente',
          icon: Icons.view_list,
          child: Column(children: [for (final g in plan.segments) seg(g)]),
        ),
        N8Block(
          title: freifunkPlan.name,
          icon: Icons.wifi_tethering,
          child: Column(children: [for (final g in freifunkPlan.segments) seg(g)]),
        ),
        const N8Note('Der eingebaute Plan ist eine vereinfachte Übersicht nach IARU Region 1 ohne Gewähr. Maßgeblich ist der '
            'aktuelle Bandplan des DARC – den kannst du als CSV importieren.'),
      ],
    );
  }
}

// ---------------------------------------------------------------- Frequenzpläne (CSV)

class FreqPlanPage extends StatefulWidget {
  final AppState state;
  final void Function(String) go;
  const FreqPlanPage({super.key, required this.state, required this.go});
  @override
  State<FreqPlanPage> createState() => _FreqPlanPageState();
}

class _FreqPlanPageState extends State<FreqPlanPage> {
  ImportResult? last;
  bool replace = false;

  Future<void> _import() async {
    final cp = widget.state.codeplug!;
    try {
      final t = await _pickText('Frequenzplan importieren (.csv, auch CHIRP)');
      if (t == null) return;
      final r = parseChannelCsv(t);
      if (replace) {
        for (var i = 0; i < channelCount; i++) {
          cp.channels[i] = null;
        }
      }
      final n = addChannels(cp, r.channels);
      widget.state.changed();
      widget.state.log('Frequenzplan importiert: $n Kanäle');
      setState(() => last = r);
      if (mounted) toast(context, '$n Kanäle eingetragen${r.skipped.isEmpty ? '' : ', ${r.skipped.length} Zeilen übersprungen'}.');
    } catch (e) {
      if (mounted) toast(context, '$e', error: true);
    }
  }

  Future<void> _export() async {
    final cp = widget.state.codeplug!;
    final p = await _saveText('Kanäle als CSV exportieren', '${widget.state.projectName}.csv', channelsToCsv(cp.channels.whereType<Channel>()));
    if (p != null && mounted) toast(context, 'Gespeichert: $p');
  }

  @override
  Widget build(BuildContext context) {
    final cp = widget.state.codeplug;
    if (cp == null) return _noCodeplug(widget.go);
    return PageFrame(title: 'Frequenzpläne', children: [
      BlockRow(children: [
        N8Block(
          title: 'Importieren',
          icon: Icons.file_download_outlined,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('CSV im Format der N8-CPS (name;rx_mhz;tx_mhz;rx_ton;tx_ton;schmal;leistung;modulation) oder eine '
                'CHIRP-CSV-Datei. Digitale Einträge (DMR, D-STAR, C4FM) werden übersprungen.', style: _dim),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: replace,
              onChanged: (v) => setState(() => replace = v ?? false),
              title: const Text('Vorhandene Kanäle vorher löschen'),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(onPressed: _import, icon: const Icon(Icons.file_open), label: const Text('CSV wählen')),
            ),
          ]),
        ),
        N8Block(
          title: 'Exportieren',
          icon: Icons.file_upload_outlined,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('${cp.usedChannels} Kanäle als CSV, z. B. zum Bearbeiten in einer Tabellenkalkulation oder für ein anderes Gerät.', style: _dim),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(onPressed: _export, icon: const Icon(Icons.save_alt), label: const Text('CSV speichern')),
            ),
          ]),
        ),
      ]),
      if (last != null && last!.skipped.isNotEmpty)
        N8Block(
          title: 'Übersprungen (${last!.skipped.length})',
          icon: Icons.warning_amber,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final s in last!.skipped.take(50)) Text(s, style: _dim),
          ]),
        ),
    ]);
  }
}

// ---------------------------------------------------------------- RepeaterMap

class RepeaterMapPage extends StatefulWidget {
  final AppState state;
  final void Function(String) go;
  const RepeaterMapPage({super.key, required this.state, required this.go});
  @override
  State<RepeaterMapPage> createState() => _RepeaterMapPageState();
}

class _RepeaterMapPageState extends State<RepeaterMapPage> {
  late final token = TextEditingController(text: widget.state.db.setting('repeatermapToken') ?? '');
  late final loc = TextEditingController(text: widget.state.codeplug?.aprsLocator ?? widget.state.db.setting('locator') ?? '');
  int radius = 50;
  bool vhf = true, uhf = true, narrow = false;
  bool loading = false;
  List<Repeater> all = [];
  final Set<int> picked = {};
  String? error;

  @override
  void initState() {
    super.initState();
    if (Platform.environment['N8_SCREENSHOT'] == 'repeatermap') {
      loc.text = 'JO42KG';
      all = demoRepeaters();
      picked.addAll([0, 1, 2, 3]);
    }
  }

  (double, double)? get _pos {
    try {
      return locatorToLatLon(loc.text);
    } catch (_) {
      return null;
    }
  }

  List<Repeater> get shown {
    final p = _pos;
    final list = <Repeater>[];
    for (final r in all) {
      if (!r.analog) continue; // nur FM: das RT-890 kann kein DMR
      final band2 = r.rxHz >= 144000000 && r.rxHz < 146000000, band70 = r.rxHz >= 430000000 && r.rxHz < 440000000;
      if (!(vhf && band2 || uhf && band70)) continue;
      if (p != null && r.lat != null && r.lon != null && (r.lat != 0 || r.lon != 0)) {
        r.distance = distanceKm(p.$1, p.$2, r.lat!, r.lon!);
        if (r.distance! > radius) continue;
      } else {
        r.distance = null;
      }
      list.add(r);
    }
    list.sort((a, b) => (a.distance ?? 1e9).compareTo(b.distance ?? 1e9));
    return list;
  }

  void _loaded(List<Repeater> l, String from) {
    setState(() {
      all = l;
      picked.clear();
      for (final (i, _) in shown.indexed) {
        if (i < 30) picked.add(i);
      }
      error = null;
    });
    widget.state.log('RepeaterMap: ${l.length} Relais aus $from');
  }

  Future<void> _online() async {
    final p = _pos;
    widget.state.db.setSetting('repeatermapToken', token.text.trim());
    if (loc.text.trim().isNotEmpty) widget.state.db.setSetting('locator', loc.text.trim().toUpperCase());
    setState(() => loading = true);
    try {
      _loaded(await fetchRepeaterMap(token.text, lat: p?.$1, lon: p?.$2, radiusKm: p == null ? null : radius), 'repeatermap.de');
    } catch (e) {
      setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _file() async {
    try {
      final t = await _pickText('RepeaterMap-Datei öffnen (.json)');
      if (t == null) return;
      _loaded(parseRepeaterMap(t), 'Datei');
    } catch (e) {
      setState(() => error = '$e');
    }
  }

  void _add() {
    final cp = widget.state.codeplug!;
    final list = shown;
    final n = addChannels(cp, [for (final i in picked) if (i < list.length) list[i].toChannel(narrow: narrow)]);
    widget.state.changed();
    widget.state.log('RepeaterMap: $n Relais als Kanäle eingetragen');
    toast(context, '$n Relais als Kanäle eingetragen (vorhandene übersprungen).');
    widget.go('channels');
  }

  @override
  Widget build(BuildContext context) {
    if (widget.state.codeplug == null) return _noCodeplug(widget.go);
    final list = shown;
    return PageFrame(title: 'RepeaterMap-Import', children: [
      BlockRow(children: [
        N8Block(
          title: 'Quelle',
          icon: Icons.cell_tower,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextField(
              controller: token,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'API-Token von repeatermap.de'),
            ),
            const SizedBox(height: 4),
            const Text('Den Token vergibt der Betreiber auf Anfrage (repeatermap.de › Impressum/Kontakt). Er wird verschlüsselt in '
                'der Datenbank gespeichert. Ohne Token: eine JSON-Datei von RepeaterMap öffnen.', style: _dim),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              FilledButton.icon(
                onPressed: loading || token.text.trim().isEmpty ? null : _online,
                icon: loading ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.cloud_download_outlined),
                label: const Text('Online laden'),
              ),
              OutlinedButton.icon(onPressed: _file, icon: const Icon(Icons.file_open_outlined), label: const Text('Datei öffnen')),
            ]),
            if (error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(error!, style: const TextStyle(color: n8Bad))),
          ]),
        ),
        N8Block(
          title: 'Filter',
          icon: Icons.filter_alt_outlined,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextField(
              controller: loc,
              decoration: const InputDecoration(labelText: 'Eigener Locator (z. B. JO42GG)'),
              onChanged: (_) => setState(() {}),
            ),
            Row(children: [
              const Text('Umkreis'),
              Expanded(
                child: Slider(value: radius.toDouble(), min: 10, max: 300, divisions: 29, onChanged: (v) => setState(() => radius = v.round())),
              ),
              Text('$radius km'),
            ]),
            Wrap(spacing: 8, children: [
              FilterChip(label: const Text('2 m'), selected: vhf, onSelected: (v) => setState(() => vhf = v)),
              FilterChip(label: const Text('70 cm'), selected: uhf, onSelected: (v) => setState(() => uhf = v)),
              FilterChip(label: const Text('als schmal (12,5 kHz)'), selected: narrow, onSelected: (v) => setState(() => narrow = v)),
            ]),
          ]),
        ),
      ]),
      N8Block(
        title: all.isEmpty ? 'Relais' : 'Relais: ${list.length} FM-Relais (von ${all.length}, ohne DMR)',
        icon: Icons.list,
        child: all.isEmpty
            ? const Text('Noch nichts geladen.', style: _dim)
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  TextButton(onPressed: () => setState(() => picked..clear()..addAll(List.generate(list.length, (i) => i))), child: const Text('Alle')),
                  TextButton(onPressed: () => setState(picked.clear), child: const Text('Keine')),
                  const Spacer(),
                  FilledButton.icon(
                    onPressed: picked.isEmpty ? null : _add,
                    icon: const Icon(Icons.playlist_add),
                    label: Text('${picked.where((i) => i < list.length).length} als Kanäle eintragen'),
                  ),
                ]),
                for (final (i, r) in list.take(300).indexed)
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: picked.contains(i),
                    onChanged: (v) => setState(() => v == true ? picked.add(i) : picked.remove(i)),
                    title: Text('${r.call}   ${formatMHz(r.rxHz)} MHz   Ablage ${((r.txHz - r.rxHz) / 1000000).toStringAsFixed(3)}'
                        '${r.ctcss != null ? '   Ton ${r.ctcss!.toStringAsFixed(1)}' : ''}'),
                    subtitle: Text('${r.qth}${r.locator.isNotEmpty ? ' · ${r.locator}' : ''}'
                        '${r.distance != null ? ' · ${r.distance!.toStringAsFixed(0)} km' : ''}', style: _dim),
                  ),
              ]),
      ),
      const N8Note('Relaisdaten: repeatermap.de. Bitte Subton und Ablage vor dem Senden prüfen – nicht jede Liste ist aktuell.'),
    ]);
  }
}
