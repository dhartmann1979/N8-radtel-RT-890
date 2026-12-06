// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Die N8schicht
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../src/codeplug.dart';
import '../src/state.dart';
import 'common.dart';
import 'theme.dart';

Widget _noCodeplug(void Function(String) go) => PageFrame(title: 'Codeplug', children: [
  N8Block(
    title: 'Kein Codeplug geladen',
    icon: Icons.info_outline,
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Lies den Codeplug aus dem Funkgerät, öffne ein Projekt oder fang leer an.'),
      const SizedBox(height: 12),
      Wrap(spacing: 8, children: [
        FilledButton(onPressed: () => go('transfer'), child: const Text('Lesen & Schreiben')),
        OutlinedButton(onPressed: () => go('projects'), child: const Text('Projekte')),
      ]),
    ]),
  ),
]);

// ---------------------------------------------------------------- Allgemein

class GeneralPage extends StatefulWidget {
  final AppState state;
  final void Function(String) go;
  const GeneralPage({super.key, required this.state, required this.go});
  @override
  State<GeneralPage> createState() => _GeneralPageState();
}

class _GeneralPageState extends State<GeneralPage> {
  late final welcome = TextEditingController(text: widget.state.codeplug?.welcome);
  late final device = TextEditingController(text: widget.state.codeplug?.deviceName);

  @override
  Widget build(BuildContext context) {
    final cp = widget.state.codeplug;
    if (cp == null) return _noCodeplug(widget.go);
    void set(void Function() f) {
      setState(f);
      widget.state.changed();
    }

    Widget sw(String label, bool v, void Function(bool) f, [String? sub]) => SwitchListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      title: Text(label),
      subtitle: sub == null ? null : Text(sub, style: const TextStyle(color: n8Dim)),
      value: v,
      onChanged: (x) => set(() => f(x)),
    );

    return PageFrame(title: 'Allgemein', children: [
      BlockRow(children: [
        N8Block(
          title: 'Texte',
          icon: Icons.badge_outlined,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextField(
              controller: welcome,
              maxLength: 32,
              decoration: const InputDecoration(labelText: 'Begrüßungstext beim Start'),
              onChanged: (v) => set(() => cp.welcome = v),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: device,
              maxLength: 16,
              decoration: const InputDecoration(labelText: 'Eigene ID (Rufzeichen, Personal ID)'),
              onChanged: (v) => set(() => cp.deviceName = v.toUpperCase()),
            ),
          ]),
        ),
        N8Block(
          title: 'Anzeige & Ton',
          icon: Icons.tune,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            sw('N8-Design (dunkel)', cp.darkMode, (v) => cp.darkMode = v, 'Aus = helles Design'),
            sw('Zwei VFOs anzeigen', cp.dualDisplay, (v) => cp.dualDisplay = v),
            sw('Tastenton', cp.keyBeep, (v) => cp.keyBeep = v),
            sw('Startton', cp.startupTone, (v) => cp.startupTone = v),
            sw('Startlogo', cp.showLogo, (v) => cp.showLogo = v),
            sw('Spannung beim Start', cp.showVoltage, (v) => cp.showVoltage = v),
            sw('Begrüßungstext beim Start', cp.showWelcome, (v) => cp.showWelcome = v),
          ]),
        ),
        N8Block(
          title: 'Funk',
          icon: Icons.settings_input_antenna,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Rauschsperre: ${cp.squelch}'),
            Slider(value: cp.squelch.toDouble(), min: 0, max: 9, divisions: 9, label: '${cp.squelch}', onChanged: (v) => set(() => cp.squelch = v.round())),
            Text('Mikrofon-Verstärkung: ${cp.micGain}'),
            Slider(value: cp.micGain.toDouble(), min: 0, max: 31, divisions: 31, label: '${cp.micGain}', onChanged: (v) => set(() => cp.micGain = v.round())),
            const SizedBox(height: 8),
            DropdownButtonFormField<int>(
              initialValue: cp.rogerBeep,
              decoration: const InputDecoration(labelText: 'Roger-Ton'),
              items: const [
                DropdownMenuItem(value: 0, child: Text('Aus')),
                DropdownMenuItem(value: 1, child: Text('Roger 1')),
                DropdownMenuItem(value: 2, child: Text('Roger 2')),
                DropdownMenuItem(value: 3, child: Text('ID senden')),
              ],
              onChanged: (v) => set(() => cp.rogerBeep = v ?? 0),
            ),
            sw('Zweikanal-Überwachung', cp.dualStandby, (v) => cp.dualStandby = v),
          ]),
        ),
      ]),
      const N8Note('Alle übrigen Einstellungen (Suchlauf, Tasten, DTMF …) bleiben, wie sie im Funkgerät stehen, und lassen '
          'sich am Gerät im N8-Menü ändern.'),
    ]);
  }
}

// ---------------------------------------------------------------- Kanäle

class ChannelsPage extends StatefulWidget {
  final AppState state;
  final void Function(String) go;
  const ChannelsPage({super.key, required this.state, required this.go});
  @override
  State<ChannelsPage> createState() => _ChannelsPageState();
}

class _ChannelsPageState extends State<ChannelsPage> {
  String filter = '';
  bool showEmpty = false;

  static const _cols = [44.0, 120.0, 100.0, 90.0, 90.0, 70.0, 70.0, 80.0, 110.0, 230.0];

  Widget _row(List<Widget> cells, {Color? color, VoidCallback? onTap, bool head = false}) => InkWell(
    onTap: onTap,
    child: Container(
      color: color,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(children: [
        for (var i = 0; i < cells.length; i++)
          i < _cols.length ? SizedBox(width: _cols[i], child: cells[i]) : Expanded(child: cells[i]),
      ]),
    ),
  );

  /// Bandplan-Segment der Sendefrequenz; im Freifunk zusätzlich „nur RX“, wenn die Firmware hier nicht senden lässt
  Widget _planCell(Codeplug cp, Channel ch) {
    if (cp.freifunk && !ffTxAllowed(ch)) {
      return const Tooltip(
        message: 'Funkmodus Freifunk: Senden nur auf PMR446/Freenet mit FM schmal',
        child: Text('nur RX (Freifunk)', style: TextStyle(color: n8Warn)),
      );
    }
    final ff = ffBandOf(ch.txHz);
    if (ff != FfBand.none) return Text(ff == FfBand.pmr446 ? 'PMR446' : 'Freenet', style: const TextStyle(color: n8Dim));
    final seg = widget.state.bandPlan.segmentOf(ch.txHz);
    final ham = ch.txHz >= 144000000 && ch.txHz < 146000000 || ch.txHz >= 430000000 && ch.txHz < 440000000;
    if (seg == null) {
      return Text(ham ? 'außerhalb des Plans' : '–', style: TextStyle(color: ham ? n8Warn : n8Dim), overflow: TextOverflow.ellipsis);
    }
    return Tooltip(
      message: '${formatMHz(seg.fromHz)}–${formatMHz(seg.toHz)} ${seg.note}',
      child: Text(seg.usage, style: const TextStyle(color: n8Dim), overflow: TextOverflow.ellipsis),
    );
  }

  Future<void> _edit(int index) async {
    final cp = widget.state.codeplug!;
    final res = await showDialog<Channel?>(
      context: context,
      builder: (c) => ChannelDialog(number: index + 1, channel: cp.channels[index]?.copy()),
    );
    if (res == null) return;
    setState(() => cp.channels[index] = res.rxHz == 0 ? null : res);
    widget.state.changed();
  }

  @override
  Widget build(BuildContext context) {
    final cp = widget.state.codeplug;
    if (cp == null) return _noCodeplug(widget.go);
    final f = filter.toLowerCase();
    final rows = <int>[
      for (var i = 0; i < channelCount; i++)
        if ((cp.channels[i] != null || showEmpty) &&
            (f.isEmpty ||
                (cp.channels[i]?.name.toLowerCase().contains(f) ?? false) ||
                (cp.channels[i] != null && formatMHz(cp.channels[i]!.rxHz).contains(f)) ||
                '${i + 1}' == f))
          i,
    ];
    final nextFree = cp.channels.indexWhere((c) => c == null);
    const dim = TextStyle(color: n8Dim);
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Text('Kanäle (${cp.usedChannels} / $channelCount)', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
          const Spacer(),
          SizedBox(
            width: 220,
            child: TextField(
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search, size: 18), hintText: 'Suchen (Name, MHz, Nr.)'),
              onChanged: (v) => setState(() => filter = v.trim()),
            ),
          ),
          const SizedBox(width: 12),
          FilterChip(label: const Text('Leere zeigen'), selected: showEmpty, onSelected: (v) => setState(() => showEmpty = v)),
          const SizedBox(width: 12),
          FilledButton.icon(
            onPressed: nextFree < 0 ? null : () => _edit(nextFree),
            icon: const Icon(Icons.add),
            label: const Text('Neuer Kanal'),
          ),
        ]),
        const SizedBox(height: 16),
        Expanded(
          child: Card(
            clipBehavior: Clip.antiAlias,
            child: Column(children: [
              _row(head: true, color: n8Panel2, const [
                Text('Nr.', style: TextStyle(color: n8Blue, fontWeight: FontWeight.w600)),
                Text('Name', style: TextStyle(color: n8Blue, fontWeight: FontWeight.w600)),
                Text('RX MHz', style: TextStyle(color: n8Blue, fontWeight: FontWeight.w600)),
                Text('Ablage', style: TextStyle(color: n8Blue, fontWeight: FontWeight.w600)),
                Text('Art', style: TextStyle(color: n8Blue, fontWeight: FontWeight.w600)),
                Text('RX-Ton', style: TextStyle(color: n8Blue, fontWeight: FontWeight.w600)),
                Text('TX-Ton', style: TextStyle(color: n8Blue, fontWeight: FontWeight.w600)),
                Text('Leistung', style: TextStyle(color: n8Blue, fontWeight: FontWeight.w600)),
                Text('Scanlisten', style: TextStyle(color: n8Blue, fontWeight: FontWeight.w600)),
                Text('Bandplan (TX)', style: TextStyle(color: n8Blue, fontWeight: FontWeight.w600)),
                SizedBox(),
              ]),
              const Divider(height: 1),
              Expanded(
                child: rows.isEmpty
                    ? const Center(child: Text('Keine Kanäle. „Neuer Kanal“ oder Codeplug › Freifunk-Kanäle.', style: dim))
                    : ListView.separated(
                        itemCount: rows.length,
                        separatorBuilder: (_, _) => const Divider(height: 1, color: n8Line),
                        itemBuilder: (c, k) {
                          final i = rows[k];
                          final ch = cp.channels[i];
                          if (ch == null) {
                            return _row(onTap: () => _edit(i), [Text('${i + 1}', style: dim), const Text('leer', style: dim)]);
                          }
                          final lists = [for (var b = 0; b < 8; b++) if (ch.scanLists >> b & 1 == 1) '${b + 1}'].join(' ');
                          return _row(onTap: () => _edit(i), [
                            Text('${i + 1}'),
                            Text(ch.name.isEmpty ? '–' : ch.name),
                            Text(formatMHz(ch.rxHz)),
                            Text(ch.duplexLabel, style: dim),
                            Text(ch.modeLabel),
                            Text(ch.rxTone.label, style: ch.rxTone.isOff ? dim : null),
                            Text(ch.txTone.label, style: ch.txTone.isOff ? dim : null),
                            Text(ch.lowPower ? 'Niedrig' : 'Hoch'),
                            Text(lists.isEmpty ? '–' : lists, style: dim),
                            _planCell(cp, ch),
                            Align(
                              alignment: Alignment.centerRight,
                              child: IconButton(
                                tooltip: 'Löschen',
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(Icons.delete_outline, size: 18),
                                onPressed: () {
                                  setState(() => cp.channels[i] = null);
                                  widget.state.changed();
                                },
                              ),
                            ),
                          ]);
                        },
                      ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

class ChannelDialog extends StatefulWidget {
  final int number;
  final Channel? channel;
  const ChannelDialog({super.key, required this.number, this.channel});
  @override
  State<ChannelDialog> createState() => _ChannelDialogState();
}

class _ChannelDialogState extends State<ChannelDialog> {
  late final Channel ch = widget.channel ?? Channel(rxHz: 145500000, narrow: false);
  late final name = TextEditingController(text: ch.name);
  late final rx = TextEditingController(text: formatMHz(ch.rxHz));
  late final tx = TextEditingController(text: formatMHz(ch.txHz));
  late final rxTone = TextEditingController(text: ch.rxTone.isOff ? '' : ch.rxTone.label);
  late final txTone = TextEditingController(text: ch.txTone.isOff ? '' : ch.txTone.label);
  String? error;

  void _offset(int khz) {
    try {
      final r = parseMHz(rx.text);
      setState(() => tx.text = formatMHz(r + khz * 1000));
    } catch (_) {}
  }

  void _save() {
    try {
      ch.rxHz = parseMHz(rx.text);
      ch.txHz = tx.text.trim().isEmpty ? ch.rxHz : parseMHz(tx.text);
      ch.rxTone = Tone.parse(rxTone.text);
      ch.txTone = Tone.parse(txTone.text);
      ch.name = name.text;
      Navigator.pop(context, ch);
    } on FormatException catch (e) {
      setState(() => error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Kanal ${widget.number}'),
    content: SizedBox(
      width: 560,
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextField(
            controller: name,
            maxLength: 10,
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[\x20-\x7E]'))],
            decoration: const InputDecoration(labelText: 'Name (10 Zeichen, ohne Umlaute)'),
          ),
          Row(children: [
            Expanded(child: TextField(controller: rx, decoration: const InputDecoration(labelText: 'RX MHz'))),
            const SizedBox(width: 12),
            Expanded(child: TextField(controller: tx, decoration: const InputDecoration(labelText: 'TX MHz'))),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 6, children: [
            for (final (l, k) in const [('Simplex', 0), ('2 m −600 kHz', -600), ('70 cm −7,6 MHz', -7600), ('70 cm +7,6 MHz', 7600)])
              ActionChip(label: Text(l), onPressed: () => _offset(k)),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: TextField(controller: rxTone, decoration: const InputDecoration(labelText: 'RX-Ton (z. B. 88.5 oder D023N)'))),
            const SizedBox(width: 12),
            Expanded(child: TextField(controller: txTone, decoration: const InputDecoration(labelText: 'TX-Ton'))),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: DropdownButtonFormField<Modulation>(
                initialValue: ch.modulation,
                decoration: const InputDecoration(labelText: 'Modulation'),
                items: [for (final m in Modulation.values) DropdownMenuItem(value: m, child: Text(modulationLabels[m.index]))],
                onChanged: (v) => setState(() => ch.modulation = v ?? Modulation.fm),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: DropdownButtonFormField<bool>(
                initialValue: ch.narrow,
                decoration: const InputDecoration(labelText: 'Bandbreite'),
                items: const [DropdownMenuItem(value: true, child: Text('Schmal (12,5 kHz)')), DropdownMenuItem(value: false, child: Text('Breit (25 kHz)'))],
                onChanged: (v) => setState(() => ch.narrow = v ?? true),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: DropdownButtonFormField<bool>(
                initialValue: ch.lowPower,
                decoration: const InputDecoration(labelText: 'Leistung'),
                items: const [DropdownMenuItem(value: false, child: Text('Hoch')), DropdownMenuItem(value: true, child: Text('Niedrig'))],
                onChanged: (v) => setState(() => ch.lowPower = v ?? false),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: DropdownButtonFormField<int>(
                initialValue: ch.bcl,
                decoration: const InputDecoration(labelText: 'Belegt-Sperre'),
                items: [for (var i = 0; i < 3; i++) DropdownMenuItem(value: i, child: Text(bclLabels[i]))],
                onChanged: (v) => setState(() => ch.bcl = v ?? 0),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: DropdownButtonFormField<int>(
                initialValue: ch.scramble.clamp(0, 8),
                decoration: const InputDecoration(labelText: 'Scrambler'),
                items: [for (var i = 0; i <= 8; i++) DropdownMenuItem(value: i, child: Text(i == 0 ? 'Aus' : '$i'))],
                onChanged: (v) => setState(() => ch.scramble = v ?? 0),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          const Text('Scanlisten', style: TextStyle(color: n8Dim)),
          Wrap(spacing: 6, children: [
            for (var b = 0; b < 8; b++)
              FilterChip(
                label: Text('${b + 1}'),
                selected: ch.scanLists >> b & 1 == 1,
                onSelected: (v) => setState(() => ch.scanLists = v ? ch.scanLists | (1 << b) : ch.scanLists & ~(1 << b)),
              ),
          ]),
          if (error != null) Padding(padding: const EdgeInsets.only(top: 12), child: N8Note(error!, color: n8Bad, icon: Icons.error_outline)),
        ]),
      ),
    ),
    actions: [
      if (widget.channel != null)
        TextButton(onPressed: () => Navigator.pop(context, Channel(rxHz: 0)), child: const Text('Löschen', style: TextStyle(color: n8Bad))),
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Abbrechen')),
      FilledButton(onPressed: _save, child: const Text('Übernehmen')),
    ],
  );
}

// ---------------------------------------------------------------- APRS

class AprsPage extends StatefulWidget {
  final AppState state;
  final void Function(String) go;
  const AprsPage({super.key, required this.state, required this.go});
  @override
  State<AprsPage> createState() => _AprsPageState();
}

class _AprsPageState extends State<AprsPage> {
  late final loc = TextEditingController(text: widget.state.codeplug?.aprsLocator);
  String? error;

  @override
  Widget build(BuildContext context) {
    final cp = widget.state.codeplug;
    if (cp == null) return _noCodeplug(widget.go);
    void set(void Function() f) {
      setState(f);
      widget.state.changed();
    }

    return PageFrame(title: 'APRS-Empfang', children: [
      BlockRow(children: [
        N8Block(
          title: 'Empfang',
          icon: Icons.location_on_outlined,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('APRS-Empfang einschalten'),
              subtitle: const Text('Laufschrift und Stationsliste auf der Frequenz des aktiven VFO (144,800 MHz)', style: TextStyle(color: n8Dim)),
              value: cp.aprsEnabled,
              onChanged: (v) => set(() => cp.aprsEnabled = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Signalton bei neuer Station'),
              value: cp.aprsBeep,
              onChanged: (v) => set(() => cp.aprsBeep = v),
            ),
          ]),
        ),
        N8Block(
          title: 'Eigener Standort',
          icon: Icons.my_location,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextField(
              controller: loc,
              maxLength: 6,
              decoration: InputDecoration(labelText: 'QTH-Locator (z. B. JO42GG)', errorText: error),
              onChanged: (v) {
                if (v.trim().isEmpty || validLocator(v)) {
                  set(() {
                    error = null;
                    cp.aprsLocator = v;
                  });
                } else {
                  setState(() => error = '4 oder 6 Stellen, z. B. JO42 oder JO42GG');
                }
              },
            ),
            const Text('Damit zeigt das Funkgerät Entfernung und Richtung zu jeder gehörten Station.', style: TextStyle(color: n8Dim)),
          ]),
        ),
      ]),
      const N8Note('Nur mit der Firmware-Variante „APRS“. Die Standard-Variante ignoriert diese Einstellungen.'),
    ]);
  }
}

// ---------------------------------------------------------------- Freifunk

class FreifunkPage extends StatefulWidget {
  final AppState state;
  final void Function(String) go;
  const FreifunkPage({super.key, required this.state, required this.go});
  @override
  State<FreifunkPage> createState() => _FreifunkPageState();
}

class _FreifunkPageState extends State<FreifunkPage> {
  bool pmr = true, freenet = true;

  void _add() {
    final cp = widget.state.codeplug!;
    final list = freifunkChannels(pmr: pmr, freenet: freenet);
    var added = 0;
    for (final c in list) {
      if (cp.channels.any((x) => x != null && x.rxHz == c.rxHz)) continue;
      final free = cp.channels.indexWhere((x) => x == null);
      if (free < 0) break;
      cp.channels[free] = c;
      added++;
    }
    widget.state.changed();
    toast(context, '$added Kanäle angelegt (schon vorhandene Frequenzen übersprungen).');
    widget.go('channels');
  }

  @override
  Widget build(BuildContext context) {
    if (widget.state.codeplug == null) return _noCodeplug(widget.go);
    return PageFrame(title: 'Freifunk-Kanäle', children: [
      N8Block(
        title: 'Fertige Kanäle für Deutschland',
        icon: Icons.wifi_tethering,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: pmr,
            onChanged: (v) => setState(() => pmr = v ?? false),
            title: const Text('PMR446 – 16 Kanäle, 446,00625–446,19375 MHz'),
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: freenet,
            onChanged: (v) => setState(() => freenet = v ?? false),
            title: const Text('Freenet – 6 Kanäle, 149,0250–149,1125 MHz'),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(onPressed: pmr || freenet ? _add : null, icon: const Icon(Icons.add), label: const Text('In freie Kanäle eintragen')),
          ),
        ]),
      ),
      const N8Note(
          'Die Kanäle werden mit 12,5 kHz und niedriger Leistung angelegt. Das RT-890 ist kein zugelassenes PMR446- oder '
          'Freenet-Gerät: Auf diesen Kanälen ist ohne Zulassung nur Empfang erlaubt.',
          color: n8Warn,
          icon: Icons.warning_amber),
    ]);
  }
}
