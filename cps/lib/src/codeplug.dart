// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Die N8schicht
//
// Der Codeplug des RT-890 mit N8-Firmware: der Konfigurationsbereich des SPI-Speichers (0x3C1000–0x3CAFFF, 40 KB) und
// der Sektor der erweiterten Einstellungen (0x3D5000, 4 KB) als ein Abbild von 0xB000 Byte – dasselbe Abbild wie der
// CHIRP-Treiber in tools/chirp. Die Lage der Felder folgt radio/settings.h und radio/channels.h der Firmware.
import 'dart:convert';
import 'dart:typed_data';

const int configAddr = 0x3C1000;
const int configSize = 0xA000;
const int extAddr = 0x3D5000;
const int extSize = 0x1000;
const int imageSize = configSize + extSize;

const int channelCount = 999; // 1..999, dahinter VFO A und VFO B
const int channelBase = 0x1000;
const int channelSize = 32;
const int settingsBase = 0x30;
const int ext = configSize; // Lage der erweiterten Einstellungen im Abbild

// Codearten von app/css.h
const int codeCtcss = 0, codeDcsN = 1, codeDcsI = 2, codeOff = 3;

const List<double> ctcssTones = [
  67.0, 69.3, 71.9, 74.4, 77.0, 79.7, 82.5, 85.4, 88.5, 91.5, 94.8, 97.4, 100.0, 103.5, 107.2, 110.9, 114.8, 118.8,
  123.0, 127.3, 131.8, 136.5, 141.3, 146.2, 151.4, 156.7, 159.8, 162.2, 165.5, 167.9, 171.3, 173.8, 177.3, 179.9,
  183.5, 186.2, 189.9, 192.8, 196.6, 199.5, 203.5, 206.5, 210.7, 218.1, 225.7, 229.1, 233.6, 241.8, 250.3, 254.1,
];

/// DCS-Codes, die das Menü des Funkgeräts anbietet (app/css.c)
const List<int> dcsCodes = [
  23, 25, 26, 31, 32, 36, 43, 47, 51, 53, 54, 65, 71, 72, 73, 74, 114, 115, 116, 122, 125, 131, 132, 134, 143, 145,
  152, 155, 156, 162, 165, 172, 174, 205, 212, 223, 225, 226, 243, 244, 245, 246, 251, 252, 255, 261, 263, 265, 266,
  271, 274, 306, 311, 315, 325, 331, 332, 343, 346, 351, 356, 364, 365, 371, 411, 412, 413, 423, 431, 432, 445, 446,
  452, 454, 455, 462, 464, 465, 466, 503, 506, 516, 523, 526, 532, 546, 565, 606, 612, 624, 627, 631, 632, 645, 654,
  662, 664, 703, 712, 723, 731, 732, 734, 743, 754,
];

/// Ton- oder Codeeinstellung einer Richtung (Empfang oder Senden)
class Tone {
  final int type; // codeCtcss, codeDcsN, codeDcsI, codeOff
  final int value; // CTCSS in 0,1 Hz; DCS als Oktalzahl wie aufgedruckt (z. B. 754)
  const Tone(this.type, this.value);
  static const off = Tone(codeOff, 0);

  bool get isOff => type == codeOff;

  /// „88.5“, „D023N“, „D754I“ oder „–“
  String get label {
    switch (type) {
      case codeCtcss:
        return (value / 10).toStringAsFixed(1);
      case codeDcsN:
        return 'D${value.toString().padLeft(3, '0')}N';
      case codeDcsI:
        return 'D${value.toString().padLeft(3, '0')}I';
      default:
        return '–';
    }
  }

  static Tone parse(String s) {
    s = s.trim().toUpperCase().replaceAll(',', '.');
    if (s.isEmpty || s == '–' || s == '-' || s == 'AUS' || s == 'OFF') return off;
    final d = RegExp(r'^D?(\d{3})([NI])$').firstMatch(s);
    if (d != null) {
      final v = int.parse(d.group(1)!);
      if (!dcsCodes.contains(v)) throw FormatException('DCS-Code $v gibt es am Funkgerät nicht');
      return Tone(d.group(2) == 'N' ? codeDcsN : codeDcsI, v);
    }
    final f = double.tryParse(s);
    if (f != null) {
      final t = ctcssTones.indexWhere((x) => (x - f).abs() < 0.05);
      if (t < 0) throw FormatException('$s Hz ist kein CTCSS-Ton');
      return Tone(codeCtcss, (ctcssTones[t] * 10).round());
    }
    throw FormatException('„$s“ ist weder CTCSS (z. B. 88.5) noch DCS (z. B. D023N)');
  }

  int get raw {
    switch (type) {
      case codeCtcss:
        return (type << 12) | (value & 0xFFF);
      case codeDcsN:
      case codeDcsI:
        return (type << 12) | int.parse('$value', radix: 8);
      default:
        return codeOff << 12;
    }
  }

  static Tone fromRaw(int raw) {
    final type = raw >> 12, code = raw & 0xFFF;
    switch (type) {
      case codeCtcss:
        return Tone(type, code);
      case codeDcsN:
      case codeDcsI:
        return Tone(type, int.parse((code & 0x1FF).toRadixString(8)));
      default:
        return off;
    }
  }

  @override
  bool operator ==(Object other) => other is Tone && other.type == type && other.value == value;
  @override
  int get hashCode => type * 4096 + value;
}

enum Modulation { fm, am, lsb, usb }

const modulationLabels = ['FM', 'AM', 'LSB', 'USB'];
const bclLabels = ['Aus', 'Träger', 'CTCSS/DCS'];

/// Ein Kanal (32 Byte, ChannelInfo_t)
class Channel {
  int rxHz; // Empfangsfrequenz in Hz
  int txHz; // Sendefrequenz in Hz
  Tone rxTone, txTone;
  Modulation modulation;
  bool narrow, lowPower, scanAdd;
  int bcl; // 0 aus, 1 Träger, 2 CTCSS/DCS
  int scramble; // 0 aus, 1–8
  int scanLists; // 8 Bit, eine pro Scanliste
  String name; // bis 10 Zeichen
  // unveränderte Bytes (Golay/Verschlüsselung, 0x11, 0x14, 0x15)
  Uint8List raw;

  Channel({
    required this.rxHz,
    int? txHz,
    this.rxTone = Tone.off,
    this.txTone = Tone.off,
    this.modulation = Modulation.fm,
    this.narrow = true,
    this.lowPower = false,
    this.scanAdd = true,
    this.bcl = 0,
    this.scramble = 0,
    this.scanLists = 0xFF,
    this.name = '',
    Uint8List? raw,
  })  : txHz = txHz ?? rxHz,
        raw = raw ?? _template();

  /// Vorgaben wie ein im Menü gespeicherter Kanal
  static Uint8List _template() {
    final b = Uint8List(channelSize);
    b[0x11] = 0x11;
    b[0x14] = 0xFF;
    b[0x15] = 0xFF;
    return b;
  }

  int get offsetHz => txHz - rxHz;

  /// „+600 kHz“, „−7,6 MHz“, „Split“ oder ""
  String get duplexLabel {
    final d = offsetHz;
    if (d == 0) return '';
    if (d.abs() > 70000000) return 'Split';
    final khz = d.abs() / 1000;
    final s = khz >= 1000 ? '${(khz / 1000).toStringAsFixed(khz % 1000 == 0 ? 0 : 1).replaceAll('.', ',')} MHz' : '${khz.toStringAsFixed(khz % 1 == 0 ? 0 : 1).replaceAll('.', ',')} kHz';
    return '${d > 0 ? '+' : '−'}$s';
  }

  String get modeLabel {
    switch (modulation) {
      case Modulation.fm:
        return narrow ? 'FM 12,5' : 'FM 25';
      case Modulation.am:
        return narrow ? 'AM schmal' : 'AM';
      case Modulation.lsb:
        return 'LSB';
      case Modulation.usb:
        return 'USB';
    }
  }

  static Channel? decode(Uint8List b) {
    final bd = ByteData.sublistView(b);
    final rx = bd.getUint32(0, Endian.little);
    final flags = b[0x10];
    if (rx == 0 || rx == 0xFFFFFFFF || (flags & 1) == 1) return null; // Bit 0 gesetzt: leer
    var tx = bd.getUint32(6, Endian.little);
    if (tx == 0 || tx == 0xFFFFFFFF) tx = rx;
    var name = '';
    for (final c in b.sublist(22, 32)) {
      if (c == 0 || c == 0xFF) break;
      name += (c >= 0x20 && c < 0x7F) ? String.fromCharCode(c) : ' ';
    }
    return Channel(
      rxHz: rx * 10,
      txHz: tx * 10,
      rxTone: Tone.fromRaw(bd.getUint16(4, Endian.little)),
      txTone: Tone.fromRaw(bd.getUint16(10, Endian.little)),
      modulation: Modulation.values[(flags >> 1) & 3],
      bcl: (flags >> 3) & 3,
      scanAdd: (flags >> 5) & 1 == 1,
      lowPower: (flags >> 6) & 1 == 1,
      narrow: (flags >> 7) & 1 == 1,
      scramble: b[0x12],
      scanLists: b[0x13],
      name: name.trimRight(),
      raw: Uint8List.fromList(b),
    );
  }

  Uint8List encode() {
    final b = Uint8List.fromList(raw);
    final bd = ByteData.sublistView(b);
    bd.setUint32(0, rxHz ~/ 10, Endian.little);
    bd.setUint16(4, rxTone.raw, Endian.little);
    bd.setUint32(6, txHz ~/ 10, Endian.little);
    bd.setUint16(10, txTone.raw, Endian.little);
    b[0x10] = (modulation.index << 1) | ((bcl & 3) << 3) | (scanAdd ? 0x20 : 0) | (lowPower ? 0x40 : 0) | (narrow ? 0x80 : 0);
    b[0x12] = scramble;
    b[0x13] = scanLists;
    final n = ascii.encode(name.padRight(10).substring(0, 10).replaceAll(RegExp(r'[^\x20-\x7E]'), ' '));
    b.setRange(22, 32, n);
    return b;
  }

  Channel copy() => Channel.decode(encode())!;
}

/// Ein Maidenhead-Locator ist gültig (4 oder 6 Stellen)
bool validLocator(String s) => RegExp(r'^[A-Ra-r]{2}[0-9]{2}([A-Xa-x]{2})?$').hasMatch(s.trim());

class Codeplug {
  final Uint8List image;
  final List<Channel?> channels;

  Codeplug._(this.image, this.channels);

  factory Codeplug.fromImage(Uint8List img) {
    if (img.length != imageSize) throw FormatException('Ein RT-890-Codeplug hat $imageSize Byte, nicht ${img.length}');
    final image = Uint8List.fromList(img);
    final ch = <Channel?>[
      for (var i = 0; i < channelCount; i++)
        Channel.decode(Uint8List.sublistView(image, channelBase + i * channelSize, channelBase + (i + 1) * channelSize)),
    ];
    return Codeplug._(image, ch);
  }

  /// Ein leerer Codeplug (wie nach dem Werksreset: alle Kanäle leer)
  factory Codeplug.empty() {
    final img = Uint8List(imageSize)..fillRange(0, imageSize, 0xFF);
    img.fillRange(0, 0x30, 0x20);
    return Codeplug.fromImage(img);
  }

  static Codeplug fromBlob(Uint8List b) => Codeplug.fromImage(b);
  Uint8List toBlob() => Uint8List.fromList(image);

  /// Kanäle zurück ins Abbild schreiben
  void encode() {
    for (var i = 0; i < channelCount; i++) {
      final at = channelBase + i * channelSize;
      final c = channels[i];
      if (c == null) {
        image.fillRange(at, at + channelSize, 0xFF);
        image.fillRange(at + 22, at + 32, 0x20); // wie „Kanal löschen“ im Menü
      } else {
        image.setRange(at, at + channelSize, c.encode());
      }
    }
  }

  int get usedChannels => channels.where((c) => c != null).length;

  // ------------------------------------------------------------------ Texte

  String _text(int at, int len) {
    var s = '';
    for (final c in image.sublist(at, at + len)) {
      if (c == 0 || c == 0xFF) break;
      s += (c >= 0x20 && c < 0x7F) ? String.fromCharCode(c) : ' ';
    }
    return s.trimRight();
  }

  void _setText(int at, int len, String v) {
    final b = ascii.encode(v.padRight(len).substring(0, len).replaceAll(RegExp(r'[^\x20-\x7E]'), ' '));
    image.setRange(at, at + len, b);
  }

  /// Begrüßungstext beim Start (32 Zeichen)
  String get welcome => _text(0, 32);
  set welcome(String v) => _setText(0, 32, v);

  /// Eigene ID / Gerätename (16 Zeichen)
  String get deviceName => _text(0x20, 16);
  set deviceName(String v) => _setText(0x20, 16, v);

  // ------------------------------------------------------------------ Einstellungen (gSettings, 0x30)

  bool _bit(int at, int bit) => (image[at] >> bit) & 1 == 1;
  void _setBit(int at, int bit, bool v) => image[at] = v ? image[at] | (1 << bit) : image[at] & ~(1 << bit);
  int _bits(int at, int shift, int width) => (image[at] >> shift) & ((1 << width) - 1);
  void _setBits(int at, int shift, int width, int v) {
    final m = ((1 << width) - 1) << shift;
    image[at] = (image[at] & ~m) | ((v << shift) & m);
  }

  bool get keyBeep => _bit(settingsBase, 1);
  set keyBeep(bool v) => _setBit(settingsBase, 1, v);
  bool get startupTone => _bit(settingsBase, 3);
  set startupTone(bool v) => _setBit(settingsBase, 3, v);
  bool get showWelcome => _bit(settingsBase, 5);
  set showWelcome(bool v) => _setBit(settingsBase, 5, v);
  bool get showVoltage => _bit(settingsBase, 6);
  set showVoltage(bool v) => _setBit(settingsBase, 6, v);
  bool get showLogo => _bit(settingsBase, 7);
  set showLogo(bool v) => _setBit(settingsBase, 7, v);

  int get rogerBeep => _bits(settingsBase + 1, 5, 2);
  set rogerBeep(int v) => _setBits(settingsBase + 1, 5, 2, v);
  bool get dualDisplay => _bit(settingsBase + 2, 0);
  set dualDisplay(bool v) => _setBit(settingsBase + 2, 0, v);
  int get squelch => _bits(settingsBase + 2, 4, 4);
  set squelch(int v) => _setBits(settingsBase + 2, 4, 4, v.clamp(0, 9));
  int get displayTimer => image[settingsBase + 3];
  set displayTimer(int v) => image[settingsBase + 3] = v;
  int get timeoutTimer => image[settingsBase + 5];
  set timeoutTimer(int v) => image[settingsBase + 5] = v;
  bool get dualStandby => _bit(settingsBase + 0x0B, 6);
  set dualStandby(bool v) => _setBit(settingsBase + 0x0B, 6, v);

  // ------------------------------------------------------------------ Erweiterte Einstellungen (gExtendedSettings)

  bool get extValid => image[ext] != 0xFF || image[ext + 0x0F] != 0xFF;

  bool get darkMode => image[ext] == 0xFF || _bit(ext, 3);
  set darkMode(bool v) => _setBit(ext, 3, v);
  int get micGain => image[ext + 0x0F] == 0xFF ? 19 : _bits(ext + 0x0F, 1, 6);
  set micGain(int v) => _setBits(ext + 0x0F, 1, 6, v.clamp(0, 31));

  bool get aprsInitialised => image[ext + 0x14] == 0xA5;
  void _aprsInit() {
    if (aprsInitialised) return;
    image[ext + 0x14] = 0xA5;
    image[ext + 0x15] = 0x02; // aus, Signalton an
    image.fillRange(ext + 0x16, ext + 0x1C, 0x20);
    image[ext + 0x0D] = 33; // MENU lang: APRS-Liste (wie beim ersten Start der APRS-Firmware)
  }

  bool get aprsEnabled => aprsInitialised && _bit(ext + 0x15, 0);
  set aprsEnabled(bool v) {
    _aprsInit();
    _setBit(ext + 0x15, 0, v);
  }

  bool get aprsBeep => !aprsInitialised || _bit(ext + 0x15, 1);
  set aprsBeep(bool v) {
    _aprsInit();
    _setBit(ext + 0x15, 1, v);
  }

  String get aprsLocator => aprsInitialised ? _text(ext + 0x16, 6) : '';
  set aprsLocator(String v) {
    _aprsInit();
    _setText(ext + 0x16, 6, v.trim().toUpperCase());
  }

  // ------------------------------------------------------------------ Funkmodus AFU / Freifunk (ext 0x1C..0x1F)

  static const ffMagic = 0x5A;
  static const ffPmrDefault = 50, ffFreenetDefault = 100;

  bool get ffInitialised => image[ext + 0x1C] == ffMagic;
  void _ffInit() {
    if (ffInitialised) return;
    image[ext + 0x1C] = ffMagic;
    image[ext + 0x1D] = 0; // AFU
    image[ext + 0x1E] = ffPmrDefault;
    image[ext + 0x1F] = ffFreenetDefault;
  }

  /// true = Freifunk (Senden nur PMR446/Freenet, FM schmal, Leistung begrenzt), false = AFU
  bool get freifunk => ffInitialised && _bit(ext + 0x1D, 0);
  set freifunk(bool v) {
    _ffInit();
    _setBit(ext + 0x1D, 0, v);
  }

  int _pct(int at, int def) => !ffInitialised || image[at] == 0 || image[at] > 100 ? def : image[at];

  /// Leistung auf PMR446 in % des kalibrierten „Niedrig“-Bias (1–100)
  int get ffPmrPercent => _pct(ext + 0x1E, ffPmrDefault);
  set ffPmrPercent(int v) {
    _ffInit();
    image[ext + 0x1E] = v.clamp(1, 100);
  }

  /// Leistung auf Freenet in % des kalibrierten „Niedrig“-Bias (1–100)
  int get ffFreenetPercent => _pct(ext + 0x1F, ffFreenetDefault);
  set ffFreenetPercent(int v) {
    _ffInit();
    image[ext + 0x1F] = v.clamp(1, 100);
  }

  // ------------------------------------------------------------------ Grundeinstellungen (alles außer den Kanälen)

  /// Bereich der Kanäle 1–999 und der beiden VFOs im Abbild: bleibt beim Übernehmen von Grundeinstellungen unberührt
  static const channelsEnd = channelBase + (channelCount + 2) * channelSize;

  /// Grundeinstellungen als eigenes Abbild (Kanalbereich leer)
  Uint8List settingsSnapshot() {
    encode();
    final s = Uint8List.fromList(image);
    s.fillRange(channelBase, channelsEnd, 0xFF);
    return s;
  }

  /// Grundeinstellungen aus einem Abbild übernehmen; Kanäle und VFOs bleiben
  void applySettings(Uint8List snapshot) {
    if (snapshot.length != imageSize) throw FormatException('Grundeinstellungen haben $imageSize Byte, nicht ${snapshot.length}');
    image.setRange(0, channelBase, snapshot);
    image.setRange(channelsEnd, imageSize, snapshot, channelsEnd);
  }
}

/// Freenet (Deutschland): 6 Kanäle
const freenetHz = [149025000, 149037500, 149050000, 149087500, 149100000, 149112500];

/// PMR446: 16 Kanäle, 446,00625 MHz + n × 12,5 kHz
final pmrHz = [for (var i = 0; i < 16; i++) 446006250 + i * 12500];

/// Dienst einer Sendefrequenz im Funkmodus Freifunk (wie app/freifunk.c der Firmware)
enum FfBand { none, pmr446, freenet }

FfBand ffBandOf(int hz) => pmrHz.contains(hz) ? FfBand.pmr446 : (freenetHz.contains(hz) ? FfBand.freenet : FfBand.none);

/// Darf dieser Kanal im Funkmodus Freifunk senden? Nur PMR446/Freenet, nur FM schmal (wie die Firmware prüft)
bool ffTxAllowed(Channel c) => ffBandOf(c.txHz) != FfBand.none && c.narrow && c.modulation == Modulation.fm;

/// Freifunk-Kanäle für Deutschland: PMR446 (16 Kanäle, 12,5 kHz) und Freenet (6 Kanäle)
List<Channel> freifunkChannels({bool pmr = true, bool freenet = true}) => [
      if (pmr)
        for (var i = 0; i < 16; i++)
          Channel(rxHz: 446006250 + i * 12500, name: 'PMR ${i + 1}', narrow: true, lowPower: true),
      if (freenet)
        for (final (i, f) in freenetHz.indexed)
          Channel(rxHz: f, name: 'Freenet ${i + 1}', narrow: true, lowPower: true),
    ];

/// MHz-Text („438.80000“) in Hz; Komma oder Punkt
int parseMHz(String s) {
  s = s.trim().replaceAll(',', '.').replaceAll(' ', '');
  final v = double.tryParse(s);
  if (v == null) throw FormatException('„$s“ ist keine Frequenz');
  final hz = (v * 1000000).round();
  if (hz < 10000000 || hz > 1300000000) throw FormatException('${s.isEmpty ? '?' : s} MHz liegt außerhalb von 10–1300 MHz');
  if (hz % 10 != 0) throw FormatException('Auflösung ist 10 Hz');
  return hz;
}

String formatMHz(int hz) => (hz / 1000000).toStringAsFixed(5);

/// Beispiel-Codeplug für die Bilder der Doku
Codeplug demoCodeplug() {
  final cp = Codeplug.empty();
  cp.welcome = 'Die N8schicht';
  cp.deviceName = 'DL0N8';
  cp.squelch = 3;
  cp.darkMode = true;
  cp.aprsEnabled = true;
  cp.image.fillRange(settingsBase, settingsBase + 0x60, 0);
  cp.keyBeep = true;
  cp.startupTone = true;
  cp.showLogo = true;
  cp.showVoltage = true;
  cp.squelch = 3;
  cp.displayTimer = 6;
  cp.micGain = 19;
  cp.aprsLocator = 'JO42GG';
  final list = <Channel>[
    Channel(rxHz: 144800000, name: 'APRS', narrow: false),
    Channel(rxHz: 145500000, name: 'Anruf 2m', narrow: false),
    Channel(rxHz: 438800000, txHz: 431200000, name: 'DB0MDN', rxTone: Tone.parse('67.0'), txTone: Tone.parse('67.0'), narrow: false, scanLists: 0x03),
    Channel(rxHz: 145650000, txHz: 145050000, name: 'DB0SDA', txTone: Tone.parse('88.5'), narrow: false, scanLists: 0x01),
    Channel(rxHz: 439275000, txHz: 431675000, name: 'DB0OWL', txTone: Tone.parse('71.9'), narrow: false, scanLists: 0x01),
    Channel(rxHz: 433500000, name: 'Anruf 70', narrow: false),
    Channel(rxHz: 121500000, name: 'Notfrequ.', modulation: Modulation.am, narrow: false, lowPower: true, scanLists: 0),
    Channel(rxHz: 145825000, name: 'ISS', narrow: false, scanLists: 0),
    ...freifunkChannels(freenet: false).take(8),
  ];
  for (var i = 0; i < list.length; i++) {
    cp.channels[i] = list[i];
  }
  cp.encode();
  return cp;
}
