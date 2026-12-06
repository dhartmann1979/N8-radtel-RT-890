// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Die N8schicht
//
// Bandpläne, Frequenzpläne (Kanallisten als CSV, auch im CHIRP-Format) und der RepeaterMap-Import.
// Alles nur analog: Das RT-890 hat den Funkchip BK4819 und kann weder DMR noch andere Digitalarten.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'codeplug.dart';

// ---------------------------------------------------------------- Bandplan

class BandSegment {
  final int fromHz, toHz;
  final String usage; // z. B. „FM-Relaisausgaben“
  final String note; // z. B. „Anruf 145,500“
  const BandSegment(this.fromHz, this.toHz, this.usage, [this.note = '']);

  bool contains(int hz) => hz >= fromHz && hz < toHz;
  Map<String, dynamic> toJson() => {'from': formatMHz(fromHz), 'to': formatMHz(toHz), 'usage': usage, 'note': note};
}

class BandPlan {
  final String name;
  final List<BandSegment> segments;
  const BandPlan(this.name, this.segments);

  BandSegment? segmentOf(int hz) {
    for (final s in segments) {
      if (s.contains(hz)) return s;
    }
    return null;
  }

  String toCsv() => [
        'von_mhz;bis_mhz;nutzung;hinweis',
        for (final s in segments) '${formatMHz(s.fromHz)};${formatMHz(s.toHz)};${s.usage};${s.note}',
      ].join('\n');

  String toJsonText() => const JsonEncoder.withIndent('  ').convert({'name': name, 'segments': [for (final s in segments) s.toJson()]});

  /// CSV (von;bis;nutzung;hinweis, Trenner ; oder ,) oder JSON ({name, segments:[{from,to,usage,note}]})
  static BandPlan parse(String text, {String name = 'Importierter Bandplan'}) {
    final t = text.trim();
    if (t.startsWith('{')) {
      final j = jsonDecode(t) as Map<String, dynamic>;
      return BandPlan(
        (j['name'] as String?) ?? name,
        [
          for (final s in (j['segments'] as List))
            BandSegment(_mhz(s['from']), _mhz(s['to']), '${s['usage'] ?? ''}', '${s['note'] ?? ''}'),
        ],
      );
    }
    final segs = <BandSegment>[];
    for (final row in csvRows(t)) {
      if (row.length < 3) continue;
      final from = _tryMhz(row[0]), to = _tryMhz(row[1]);
      if (from == null || to == null) continue; // Kopfzeile, Kommentar
      segs.add(BandSegment(from, to, row[2], row.length > 3 ? row[3] : ''));
    }
    if (segs.isEmpty) throw const FormatException('Keine Bandsegmente gefunden (erwartet: von_mhz;bis_mhz;nutzung;hinweis)');
    segs.sort((a, b) => a.fromHz.compareTo(b.fromHz));
    return BandPlan(name, segs);
  }
}

int _mhz(Object? v) => (double.parse('$v'.replaceAll(',', '.')) * 1000000).round();
int? _tryMhz(String v) {
  final d = double.tryParse(v.trim().replaceAll(',', '.'));
  return d == null ? null : (d * 1000000).round();
}

BandSegment _seg(double a, double b, String u, [String n = '']) =>
    BandSegment((a * 1000000).round(), (b * 1000000).round(), u, n);

/// Vereinfachter Bandplan nach IARU Region 1 / DARC für 2 m und 70 cm (Orientierung, ohne Gewähr – maßgeblich ist der
/// aktuelle Bandplan des DARC). Eigene oder aktuellere Pläne lassen sich als CSV oder JSON importieren.
final iaruR1 = BandPlan('IARU Region 1 (vereinfacht)', [
  _seg(144.000, 144.025, 'Satellit (abwärts)'),
  _seg(144.025, 144.150, 'CW, EME', 'CW-Anruf 144,050'),
  _seg(144.150, 144.400, 'CW, SSB', 'SSB-Anruf 144,300'),
  _seg(144.400, 144.490, 'Baken'),
  _seg(144.490, 144.794, 'Alle Betriebsarten, Digital', 'SSTV 144,500'),
  _seg(144.794, 144.990, 'Digitale Betriebsarten', 'APRS 144,800'),
  _seg(144.990, 145.194, 'FM-Relaiseingaben (−600 kHz)'),
  _seg(145.194, 145.206, 'Weltraumfunk'),
  _seg(145.206, 145.5935, 'FM Simplex', 'Anruf 145,500'),
  _seg(145.5935, 145.7935, 'FM-Relaisausgaben', 'Ablage −600 kHz'),
  _seg(145.794, 145.806, 'Weltraumfunk', 'ISS 145,800'),
  _seg(145.806, 146.000, 'Satellit'),
  _seg(430.000, 432.000, 'Alle Betriebsarten, Relaiseingaben (−7,6 MHz)'),
  _seg(432.000, 432.100, 'CW, EME'),
  _seg(432.100, 432.400, 'CW, SSB', 'SSB-Anruf 432,200'),
  _seg(432.400, 432.500, 'Baken'),
  _seg(432.500, 433.000, 'Alle Betriebsarten'),
  _seg(433.000, 433.400, 'FM-Relaiseingaben (+1,6 MHz)'),
  _seg(433.400, 434.000, 'FM Simplex, Digital', 'Anruf 433,500'),
  _seg(434.000, 434.594, 'Alle Betriebsarten, ATV'),
  _seg(434.594, 434.981, 'FM-Relaisausgaben (−1,6 MHz)'),
  _seg(435.000, 438.000, 'Satellit'),
  _seg(438.000, 440.000, 'ATV, Digital, FM-Relaisausgaben', 'Ablage −7,6 MHz'),
]);

/// Dienste außerhalb des Amateurfunks, die das RT-890 empfangen kann (Freifunk: Senden nur PMR446/Freenet)
final freifunkPlan = BandPlan('Freifunk (Deutschland)', [
  _seg(149.01875, 149.11875, 'Freenet', '6 Kanäle, 12,5 kHz'),
  _seg(446.0, 446.2, 'PMR446', '16 Kanäle analog, 12,5 kHz'),
]);

// ---------------------------------------------------------------- CSV

/// Einfache CSV-Zerlegung: Trenner ; oder , (erkannt an der ersten Zeile), Anführungszeichen erlaubt
List<List<String>> csvRows(String text) {
  final lines = const LineSplitter().convert(text.replaceAll('\r', ''));
  final first = lines.firstWhere((l) => l.trim().isNotEmpty && !l.startsWith('#'), orElse: () => '');
  final sep = ';'.allMatches(first).length >= ','.allMatches(first).length && first.contains(';') ? ';' : ',';
  final rows = <List<String>>[];
  for (final l in lines) {
    if (l.trim().isEmpty || l.startsWith('#')) continue;
    final cells = <String>[];
    var cur = StringBuffer();
    var q = false;
    for (var i = 0; i < l.length; i++) {
      final ch = l[i];
      if (ch == '"') {
        if (q && i + 1 < l.length && l[i + 1] == '"') {
          cur.write('"');
          i++;
        } else {
          q = !q;
        }
      } else if (ch == sep && !q) {
        cells.add(cur.toString().trim());
        cur = StringBuffer();
      } else {
        cur.write(ch);
      }
    }
    cells.add(cur.toString().trim());
    rows.add(cells);
  }
  return rows;
}

String _csvCell(String v) => v.contains(';') || v.contains('"') ? '"${v.replaceAll('"', '""')}"' : v;

// ---------------------------------------------------------------- Frequenzpläne (Kanallisten)

/// Kanalliste als CSV (eigenes Format der N8-CPS): name;rx_mhz;tx_mhz;rx_ton;tx_ton;schmal;leistung
String channelsToCsv(Iterable<Channel> list) => [
      'name;rx_mhz;tx_mhz;rx_ton;tx_ton;schmal;leistung;modulation',
      for (final c in list)
        [
          _csvCell(c.name),
          formatMHz(c.rxHz),
          formatMHz(c.txHz),
          c.rxTone.isOff ? '' : c.rxTone.label,
          c.txTone.isOff ? '' : c.txTone.label,
          c.narrow ? 'ja' : 'nein',
          c.lowPower ? 'niedrig' : 'hoch',
          c.modulation.name.toUpperCase(),
        ].join(';'),
    ].join('\n');

/// Ergebnis eines Imports: Kanäle und Hinweise zu übersprungenen Zeilen
class ImportResult {
  final List<Channel> channels;
  final List<String> skipped;
  ImportResult(this.channels, this.skipped);
}

/// Kanalliste lesen: eigenes CSV-Format oder CHIRP-CSV (Location,Name,Frequency,Duplex,Offset,Tone,rToneFreq,...).
/// Digitale Einträge (DMR, D-STAR, DV, C4FM …) werden übersprungen – das RT-890 kann nur analog.
ImportResult parseChannelCsv(String text) {
  final rows = csvRows(text);
  if (rows.isEmpty) throw const FormatException('Die Datei ist leer');
  final head = [for (final h in rows.first) h.toLowerCase()];
  final out = <Channel>[];
  final skipped = <String>[];
  final isChirp = head.contains('frequency') && head.contains('duplex');
  int col(String n) => head.indexOf(n);
  String at(List<String> r, int i) => i >= 0 && i < r.length ? r[i] : '';

  for (final (n, r) in rows.skip(1).indexed) {
    final line = n + 2;
    try {
      if (isChirp) {
        final mode = at(r, col('mode')).toUpperCase();
        if (mode.isNotEmpty && !const ['FM', 'NFM', 'AM', 'USB', 'LSB'].contains(mode)) {
          skipped.add('Zeile $line: $mode (digital, das RT-890 kann nur analog)');
          continue;
        }
        final rx = parseMHz(at(r, col('frequency')));
        final duplex = at(r, col('duplex'));
        final off = at(r, col('offset')).isEmpty ? 0 : parseMHzRaw(at(r, col('offset')));
        final tx = switch (duplex) { '+' => rx + off, '-' => rx - off, 'split' => off, _ => rx };
        final toneMode = at(r, col('tone'));
        Tone txTone = Tone.off, rxTone = Tone.off;
        if (toneMode == 'Tone') {
          txTone = Tone.parse(at(r, col('rtonefreq')));
        } else if (toneMode == 'TSQL') {
          txTone = rxTone = Tone.parse(at(r, col('ctonefreq')));
        } else if (toneMode == 'DTCS') {
          final code = at(r, col('dtcscode')).padLeft(3, '0');
          final pol = at(r, col('dtcspolarity'));
          txTone = Tone.parse('D$code${pol.startsWith('R') ? 'I' : 'N'}');
          rxTone = Tone.parse('D$code${pol.length > 1 && pol[1] == 'R' ? 'I' : 'N'}');
        }
        out.add(Channel(
          rxHz: rx,
          txHz: tx,
          name: at(r, col('name')),
          rxTone: rxTone,
          txTone: txTone,
          narrow: mode == 'NFM',
          modulation: switch (mode) { 'AM' => Modulation.am, 'USB' => Modulation.usb, 'LSB' => Modulation.lsb, _ => Modulation.fm },
        ));
      } else {
        if (r.length < 2) continue;
        final rx = parseMHz(r[1]);
        final tx = r.length > 2 && r[2].isNotEmpty ? parseMHz(r[2]) : rx;
        final mod = r.length > 7 ? r[7].toUpperCase() : 'FM';
        if (!const ['FM', 'AM', 'USB', 'LSB', ''].contains(mod)) {
          skipped.add('Zeile $line: $mod (digital, das RT-890 kann nur analog)');
          continue;
        }
        out.add(Channel(
          rxHz: rx,
          txHz: tx,
          name: r[0],
          rxTone: r.length > 3 && r[3].isNotEmpty ? Tone.parse(r[3]) : Tone.off,
          txTone: r.length > 4 && r[4].isNotEmpty ? Tone.parse(r[4]) : Tone.off,
          narrow: r.length > 5 && const ['ja', 'yes', '1', 'true', 'schmal', 'n'].contains(r[5].toLowerCase()),
          lowPower: r.length > 6 && const ['niedrig', 'low', 'l', '1'].contains(r[6].toLowerCase()),
          modulation: switch (mod) { 'AM' => Modulation.am, 'USB' => Modulation.usb, 'LSB' => Modulation.lsb, _ => Modulation.fm },
        ));
      }
    } catch (e) {
      skipped.add('Zeile $line: ${e is FormatException ? e.message : e}');
    }
  }
  return ImportResult(out, skipped);
}

/// MHz-Wert ohne Bereichsprüfung (für Ablagen wie 0.600000)
int parseMHzRaw(String s) => (double.parse(s.trim().replaceAll(',', '.')) * 1000000).round();

/// Kanäle in freie Plätze eintragen; gleiche RX+TX-Frequenz wird übersprungen. Rückgabe: Anzahl eingetragen
int addChannels(Codeplug cp, Iterable<Channel> list) {
  var added = 0;
  for (final c in list) {
    if (cp.channels.any((x) => x != null && x.rxHz == c.rxHz && x.txHz == c.txHz)) continue;
    final free = cp.channels.indexWhere((x) => x == null);
    if (free < 0) break;
    cp.channels[free] = c;
    added++;
  }
  return added;
}

// ---------------------------------------------------------------- Locator, Entfernung

/// Maidenhead-Locator (4 oder 6 Stellen) → Mitte des Feldes (Breite, Länge)
(double, double) locatorToLatLon(String loc) {
  final l = loc.trim().toUpperCase();
  if (!validLocator(l)) throw FormatException('„$loc“ ist kein Locator');
  var lon = (l.codeUnitAt(0) - 65) * 20.0 - 180 + (l.codeUnitAt(2) - 48) * 2.0;
  var lat = (l.codeUnitAt(1) - 65) * 10.0 - 90 + (l.codeUnitAt(3) - 48) * 1.0;
  if (l.length >= 6) {
    lon += (l.codeUnitAt(4) - 65) * (2 / 24) + 1 / 24;
    lat += (l.codeUnitAt(5) - 65) * (1 / 24) + 0.5 / 24;
  } else {
    lon += 1;
    lat += 0.5;
  }
  return (lat, lon);
}

double distanceKm(double lat1, double lon1, double lat2, double lon2) {
  const r = 6371.0;
  double rad(double d) => d * math.pi / 180;
  final a = math.pow(math.sin(rad(lat2 - lat1) / 2), 2) +
      math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.pow(math.sin(rad(lon2 - lon1) / 2), 2);
  return 2 * r * math.asin(math.sqrt(a));
}

// ---------------------------------------------------------------- RepeaterMap

/// Ein Relais aus repeatermap.de (rx = Ausgabe des Relais = Empfangsfrequenz, tx = Eingabe = Sendefrequenz)
class Repeater {
  final String call, qth, mode, locator;
  final int rxHz, txHz;
  final double? lat, lon;
  double? ctcss; // Subton beim Senden; aus der Detailseite nachgeladen, wenn die Liste keinen hat
  double? distance;
  Repeater({
    required this.call,
    required this.rxHz,
    required this.txHz,
    this.qth = '',
    this.mode = 'FM',
    this.locator = '',
    this.lat,
    this.lon,
    this.ctcss,
  });

  bool get analog => mode.toUpperCase() == 'FM';

  /// Als Kanal: Name = Rufzeichen (10 Zeichen), Subton nur beim Senden (üblich bei FM-Relais)
  Channel toChannel({bool narrow = false}) => Channel(
        rxHz: rxHz,
        txHz: txHz,
        name: call.length > 10 ? call.substring(0, 10) : call,
        txTone: _tone(ctcss),
        narrow: narrow,
      );
}

Tone _tone(double? hz) {
  if (hz == null) return Tone.off;
  try {
    return Tone.parse(hz.toStringAsFixed(1));
  } catch (_) {
    return Tone.off; // kein Standard-CTCSS-Ton: lieber ohne als falsch
  }
}

double? _num(Object? v) => v == null ? null : double.tryParse('$v'.replaceAll(',', '.'));

/// JSON von repeatermap.de (Liste unter „repeaters“ oder „relais“) lesen
List<Repeater> parseRepeaterMap(String text) {
  final j = jsonDecode(text);
  final list = j is Map ? (j['repeaters'] ?? j['relais'] ?? const []) as List : j as List;
  final out = <Repeater>[];
  for (final e in list) {
    if (e is! Map) continue;
    final rx = _num(e['rx']), tx = _num(e['tx']);
    if (rx == null || tx == null || rx <= 0) continue;
    final ct = _num(e['ctcss'] ?? e['ctcss_tx'] ?? e['tone'] ?? e['subton']);
    out.add(Repeater(
      call: '${e['call'] ?? ''}'.trim().toUpperCase(),
      qth: '${e['qth'] ?? ''}'.trim(),
      mode: '${e['mode'] ?? 'FM'}'.trim(),
      locator: '${e['locator'] ?? ''}'.trim().toUpperCase(),
      rxHz: (rx * 1000000).round(),
      txHz: (tx * 1000000).round(),
      lat: _num(e['lat']),
      lon: _num(e['lon']),
      ctcss: ct != null && ct >= 60 && ct <= 260 ? ct : null,
    ));
  }
  return out;
}

/// Online von repeatermap.de laden. Die Schnittstelle braucht einen API-Token (auf Anfrage beim Betreiber,
/// https://repeatermap.de/Imprint.php). Mit Standort und Radius kommt nur die Umgebung.
Future<List<Repeater>> fetchRepeaterMap(String token, {double? lat, double? lon, int? radiusKm}) async {
  final q = <String, String>{
    if (lat != null && lon != null && radiusKm != null) ...{'lat': '$lat', 'lon': '$lon', 'radius': '$radiusKm'},
  };
  final uri = Uri.https('repeatermap.de', '/api/v1/repeaters.php', q.isEmpty ? null : q);
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    final req = await client.getUrl(uri);
    req.headers.set('X-API-Token', token.trim().toLowerCase());
    req.headers.set(HttpHeaders.userAgentHeader, 'N8-RT-890-CPS');
    final res = await req.close().timeout(const Duration(seconds: 30));
    final body = await res.transform(utf8.decoder).join();
    if (res.statusCode == 401 || res.statusCode == 403) {
      throw StateError('RepeaterMap lehnt den Token ab (HTTP ${res.statusCode}).');
    }
    if (res.statusCode != 200) throw StateError('RepeaterMap antwortet mit HTTP ${res.statusCode}.');
    return parseRepeaterMap(body);
  } finally {
    client.close(force: true);
  }
}

/// Beispiel-Relais für die Bilder der Doku (erfunden nach dem Muster echter Einträge)
List<Repeater> demoRepeaters() => [
      Repeater(call: 'DB0MDN', rxHz: 438800000, txHz: 431200000, qth: 'Minden', locator: 'JO42KG', lat: 52.29, lon: 8.92, ctcss: 67.0),
      Repeater(call: 'DB0SDA', rxHz: 145650000, txHz: 145050000, qth: 'Porta Westfalica', locator: 'JO42JG', lat: 52.24, lon: 8.85, ctcss: 88.5),
      Repeater(call: 'DB0OWL', rxHz: 439275000, txHz: 431675000, qth: 'Bielefeld', locator: 'JO42HA', lat: 52.02, lon: 8.53, ctcss: 71.9),
      Repeater(call: 'DB0HFD', rxHz: 145737500, txHz: 145137500, qth: 'Herford', locator: 'JO42IC', lat: 52.11, lon: 8.67),
      Repeater(call: 'DB0DMR', mode: 'DMR', rxHz: 439500000, txHz: 431900000, qth: 'Minden', lat: 52.3, lon: 8.9),
      Repeater(call: 'DB0LIP', rxHz: 438725000, txHz: 431125000, qth: 'Detmold', locator: 'JO41JW', lat: 51.93, lon: 8.88, ctcss: 67.0),
      Repeater(call: 'DB0NIE', rxHz: 145600000, txHz: 145000000, qth: 'Nienburg', locator: 'JO42JP', lat: 52.64, lon: 9.21, ctcss: 88.5),
    ];


// ---------------------------------------------------------------- RepeaterMap ohne Token: die öffentliche Suche

String _html(String s) => s
    .replaceAll(RegExp(r'<[^>]+>'), ' ')
    .replaceAll('&nbsp;', ' ')
    .replaceAll('&amp;', '&')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&#039;', "'")
    .replaceAllMapped(RegExp(r'&#(\d+);'), (m) => String.fromCharCode(int.parse(m.group(1)!)))
    .replaceAllMapped(RegExp(r'&([a-zA-Z]+);'), (m) => _entities[m.group(1)] ?? m.group(0)!)
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

const _entities = {
  'auml': 'ä', 'ouml': 'ö', 'uuml': 'ü', 'Auml': 'Ä', 'Ouml': 'Ö', 'Uuml': 'Ü', 'szlig': 'ß',
  'eacute': 'é', 'egrave': 'è', 'aacute': 'á', 'agrave': 'à', 'ccedil': 'ç', 'ndash': '–', 'mdash': '—', 'deg': '°',
};

/// Ergebnisseite von https://repeatermap.de/search.php?q=… lesen. Die Seite listet RX und TX aus Sicht des
/// Relais: „RX“ ist die Eingabe (unsere Sendefrequenz), „TX“ die Ausgabe (unsere Empfangsfrequenz).
/// Spalten: Rufzeichen | RX (MHz) | TX (MHz) | Mode | QTH | Locator | Entfernung (km) | Karte
List<Repeater> parseRepeaterMapSearch(String html) {
  final out = <Repeater>[];
  final body = RegExp(r'<tbody>(.*?)</tbody>', dotAll: true).firstMatch(html)?.group(1) ?? '';
  for (final row in RegExp(r'<tr[^>]*>(.*?)</tr>', dotAll: true).allMatches(body)) {
    final raw = [for (final c in RegExp(r'<td[^>]*>(.*?)</td>', dotAll: true).allMatches(row.group(1)!)) c.group(1)!];
    if (raw.length < 7) continue;
    final cells = raw.map(_html).toList();
    final inMhz = _num(cells[1]), outMhz = _num(cells[2]);
    if (inMhz == null || outMhz == null || outMhz <= 0) continue;
    // Koordinaten aus dem Kartenlink „index.php#12/51.7652/9.3702“
    final geo = RegExp(r'#\d+/(-?\d+(?:\.\d+)?)/(-?\d+(?:\.\d+)?)').firstMatch(raw.length > 7 ? raw[7] : raw[1]);
    out.add(Repeater(
      call: cells[0].toUpperCase(),
      rxHz: (outMhz * 1000000).round(),
      txHz: (inMhz * 1000000).round(),
      mode: cells[3],
      qth: cells[4],
      locator: cells[5].toUpperCase(),
      lat: geo == null ? null : double.parse(geo.group(1)!),
      lon: geo == null ? null : double.parse(geo.group(2)!),
    )..distance = _num(cells[6]));
  }
  return out;
}

/// Subton aus Modus-Details oder Bemerkungen einer Detailseite (detail.php?callsign=…), passend zur Ausgabe
/// [outputHz]. Erkannt werden z. B. „CTCSS 67Hz“, „ctcss:71.9“, „Subton 88,5 Hz“, „PL 94.8“, „Ton 77.0“.
/// „Rufton 1750 Hz“ ist kein Subton und wird ignoriert.
double? parseRepeaterMapTone(String html, int outputHz) {
  final body = RegExp(r'<tbody>(.*?)</tbody>', dotAll: true).firstMatch(html)?.group(1) ?? '';
  final tone = RegExp(r'\b(?:ctcss|subton|pl|ton)\s*[:=]?\s*(\d{2,3}(?:[.,]\d)?)(?!\d)\s*(?:hz)?', caseSensitive: false);
  for (final row in RegExp(r'<tr[^>]*>(.*?)</tr>', dotAll: true).allMatches(body)) {
    final cells = [for (final c in RegExp(r'<td[^>]*>(.*?)</td>', dotAll: true).allMatches(row.group(1)!)) c.group(1)!];
    if (cells.length < 6) continue;
    final out = _num(_html(cells[0]));
    if (out == null || (out * 1000000).round() != outputHz) continue;
    final text = '${cells[4]} ${cells[5]}'.replaceAll(RegExp(r'title="[^"]*"'), '');
    final m = tone.firstMatch(_html(text));
    if (m == null) continue;
    final v = double.parse(m.group(1)!.replaceAll(',', '.'));
    if (v >= 60 && v <= 260) return v;
  }
  return null;
}

Future<String> _getText(Uri uri) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    final req = await client.getUrl(uri);
    req.headers.set(HttpHeaders.userAgentHeader, 'N8-RT-890-CPS');
    final res = await req.close().timeout(const Duration(seconds: 30));
    final body = await res.transform(utf8.decoder).join();
    if (res.statusCode != 200) throw StateError('repeatermap.de antwortet mit HTTP ${res.statusCode}.');
    return body;
  } finally {
    client.close(force: true);
  }
}

/// Öffentliche Suche auf repeatermap.de, ohne Token: 6-stelliger Locator (Relais im Umkreis von 50 km),
/// Rufzeichen, QTH, Frequenz in MHz oder Ortsname
Future<List<Repeater>> searchRepeaterMap(String query) async =>
    parseRepeaterMapSearch(await _getText(Uri.https('repeatermap.de', '/search.php', {'q': query.trim()})));

/// Subtöne für die gewählten FM-Relais von ihren Detailseiten holen (eine Seite je Rufzeichen)
Future<void> fetchRepeaterMapTones(List<Repeater> list, {void Function(int done, int total)? progress}) async {
  final calls = {for (final r in list) if (r.ctcss == null && r.call.isNotEmpty) r.call}.toList();
  for (final (i, call) in calls.indexed) {
    try {
      final html = await _getText(Uri.https('repeatermap.de', '/detail.php', {'callsign': call}));
      for (final r in list.where((r) => r.call == call && r.ctcss == null)) {
        r.ctcss = parseRepeaterMapTone(html, r.rxHz);
      }
    } catch (_) {
      // ohne Subton weiter; die Liste bleibt nutzbar
    }
    progress?.call(i + 1, calls.length);
  }
}
