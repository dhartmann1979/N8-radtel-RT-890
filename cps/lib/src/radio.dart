// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Die N8schicht
//
// Das Kabel-Protokoll des RT-890 (115200 8N1). Zwei Betriebsarten:
//
//  Normalbetrieb (Funkgerät normal eingeschaltet), Befehle aus app/uart.c der Firmware:
//    35 00 00 10 Sum          Hallo                               -> 06
//    52 Hi Lo Sum             128 Byte lesen ab SPI-Adresse Hi:Lo*128 -> 52 Hi Lo Daten[128] Sum
//    56 00 00 Sum             Firmware-Information                -> 56 00 00 Info[128] Sum
//    49 Hi Lo Daten[128] Sum  Block des Konfigurationsbereichs schreiben (Block 0 löscht ihn) -> 06
//    4D Hi Lo Daten[128] Sum  Block der erweiterten Einstellungen schreiben -> 06
//    35 00 00 EE Sum          Ende; nach dem Schreiben sichert das Gerät die Einstellungen und startet neu
//
//  Bootloader (Seitentaste 1 + 2 beim Einschalten, grüne LED), nach DualTachyons RT-890-Flasher:
//    52 00 00 Sum             Antwort FF = Bootloader
//    39 00 00 55 Sum          Programmbereich löschen              -> 06
//    57 Hi Lo Daten[128] Sum  128 Byte an Offset Hi:Lo schreiben    -> 06
import 'dart:typed_data';

import 'codeplug.dart';
import 'link.dart';

const int blockSize = 128;
const int fwMax = 0xEC00; // 59 KB Programmbereich 0x08001400..0x08010000
const int flashBase = 0x08001400;
const int flashEnd = 0x08010000;
const int spiBlocks = 32768; // 4 MB

class RadioError implements Exception {
  final String message;
  RadioError(this.message);
  @override
  String toString() => message;
}

int checksum(List<int> b) => b.fold(0, (s, x) => (s + x) & 0xFF);

Uint8List frame(int cmd, int hi, int lo, [List<int> data = const []]) {
  final f = [cmd, hi, lo, ...data];
  return Uint8List.fromList([...f, checksum(f)]);
}

typedef Progress = void Function(int done, int total);

/// Wartet, bis n Bytes im Puffer sind (oder die Zeit abläuft) und nimmt sie heraus
Future<Uint8List> readExact(ByteLink link, int n, int timeoutMs) async {
  final end = DateTime.now().add(Duration(milliseconds: timeoutMs));
  while (link.length < n && DateTime.now().isBefore(end) && !link.lost) {
    await sleepMs(2);
  }
  return link.take(n);
}

Future<void> drain(ByteLink link) async {
  await sleepMs(80);
  link.clear();
}

/// Information der Firmware (Befehl 0x56)
class FirmwareInfo {
  final int version, flags;
  final String build;
  FirmwareInfo(this.version, this.flags, this.build);
  bool get extSettings => flags & 1 != 0;
}

class CpsSession {
  final ByteLink link;
  CpsSession(this.link);

  Future<void> hello() async {
    List<int> last = [];
    for (var i = 0; i < 3; i++) {
      link.clear();
      await link.write(frame(0x35, 0, 0, [0x10]));
      last = await readExact(link, 1, 1000);
      if (last.length == 1 && last[0] == 0x06) return;
      await drain(link);
    }
    if (last.isEmpty) {
      throw RadioError('Das Funkgerät antwortet nicht. Kabel fest einstecken und das Gerät normal einschalten '
          '(nicht im Bootloader).');
    }
    if (last[0] == 0xFF) throw RadioError('Das Gerät antwortet mit FF – ist es im Bootloader? Dann bitte normal einschalten.');
    throw RadioError('Unerwartete Antwort 0x${last[0].toRadixString(16)}');
  }

  Future<void> end() async => link.write(frame(0x35, 0, 0, [0xEE]));

  Future<Uint8List?> _query(int cmd, int block, {bool refusalOk = false}) async {
    final req = frame(cmd, block >> 8 & 0xFF, block & 0xFF);
    var error = 'keine Antwort';
    for (var i = 0; i < 3; i++) {
      link.clear();
      await link.write(req);
      final first = await readExact(link, 1, 1000);
      if (first.isEmpty) {
        error = 'Zeitüberschreitung';
        continue;
      }
      if (first[0] != cmd) {
        error = 'abgelehnt (0x${first[0].toRadixString(16)})';
        await drain(link);
        if (refusalOk) return null;
        continue;
      }
      final rest = await readExact(link, blockSize + 3, 1000);
      final f = [...first, ...rest];
      if (f.length != blockSize + 4) {
        error = 'kurze Antwort (${f.length} Byte)';
        await drain(link);
        continue;
      }
      if (f[1] != req[1] || f[2] != req[2]) {
        error = 'falscher Block in der Antwort';
        await drain(link);
        continue;
      }
      if (checksum(f.sublist(0, f.length - 1)) != f.last) {
        error = 'Prüfsumme falsch';
        continue;
      }
      return Uint8List.fromList(f.sublist(3, 3 + blockSize));
    }
    throw RadioError('Befehl 0x${cmd.toRadixString(16)} Block $block: $error');
  }

  Future<Uint8List> readBlock(int address) async => (await _query(0x52, address ~/ blockSize))!;

  Future<FirmwareInfo?> info() async {
    try {
      final d = await _query(0x56, 0, refusalOk: true);
      if (d == null || String.fromCharCodes(d.sublist(0, 8)) != 'RT890CFW') return null;
      return FirmwareInfo(d[8], d[9], String.fromCharCodes(d.sublist(16, 32).takeWhile((c) => c != 0)));
    } on RadioError {
      await drain(link);
      return null;
    }
  }

  Future<void> writeBlock(int cmd, int block, List<int> data) async {
    final req = frame(cmd, block >> 8 & 0xFF, block & 0xFF, data);
    List<int> ans = [];
    for (var i = 0; i < 3; i++) {
      link.clear();
      await link.write(req);
      ans = await readExact(link, 1, block == 0 ? 10000 : 1000); // Block 0 löscht erst den Bereich
      if (ans.length == 1 && ans[0] == 0x06) return;
      await drain(link);
    }
    throw RadioError('Block $block wurde nicht angenommen (${ans.isEmpty ? 'keine Antwort' : '0x${ans[0].toRadixString(16)}'})');
  }
}

/// Codeplug aus dem Funkgerät lesen (Konfigurationsbereich + erweiterte Einstellungen)
Future<Codeplug> readCodeplug(ByteLink link, {Progress? progress}) async {
  final s = CpsSession(link);
  await s.hello();
  final img = BytesBuilder();
  const total = imageSize ~/ blockSize;
  var done = 0;
  try {
    for (final (base, size) in const [(configAddr, configSize), (extAddr, extSize)]) {
      for (var off = 0; off < size; off += blockSize) {
        img.add(await s.readBlock(base + off));
        progress?.call(++done, total);
      }
    }
  } finally {
    await s.end();
  }
  return Codeplug.fromImage(img.toBytes());
}

/// Codeplug ins Funkgerät schreiben. Das Gerät startet danach neu.
Future<FirmwareInfo?> writeCodeplug(ByteLink link, Codeplug cp, {Progress? progress}) async {
  cp.encode();
  final s = CpsSession(link);
  await s.hello();
  final info = await s.info();
  final img = cp.image;
  final jobs = <(int, int, Uint8List)>[
    if (info?.extSettings ?? false)
      for (var off = 0; off < extSize; off += blockSize) (0x4D, off ~/ blockSize, img.sublist(ext + off, ext + off + blockSize)),
    for (var off = 0; off < configSize; off += blockSize) (0x49, off ~/ blockSize, img.sublist(off, off + blockSize)),
  ];
  try {
    for (final (i, (cmd, block, data)) in jobs.indexed) {
      await s.writeBlock(cmd, block, data);
      progress?.call(i + 1, jobs.length);
    }
  } finally {
    await s.end();
  }
  return info;
}

// ---------------------------------------------------------------- Firmware

class FirmwareCheck {
  final int size;
  final bool n8;
  final String? version, variant;
  FirmwareCheck(this.size, this.n8, this.version, this.variant);
  String get label => n8 ? 'N8-RT-890 V$version ${variant ?? ''}'.trim() : 'fremde Firmware (nicht N8)';
}

/// Prüft ein Firmware-Abbild; wirft RadioError, wenn es nicht zum RT-890 passen kann
FirmwareCheck checkFirmware(Uint8List d) {
  if (d.length < 1024) throw RadioError('Die Datei ist zu klein für eine RT-890-Firmware (${d.length} Byte).');
  if (d.length > fwMax) throw RadioError('Die Datei ist zu groß: ${d.length} Byte, erlaubt sind höchstens $fwMax.');
  final bd = ByteData.sublistView(d);
  final sp = bd.getUint32(0, Endian.little), reset = bd.getUint32(4, Endian.little);
  if (sp <= 0x20000000 || sp > 0x20004000) {
    throw RadioError('Ungültiger Stack-Zeiger 0x${sp.toRadixString(16)} – keine RT-890-Firmware (oder verschlüsselt).');
  }
  if (reset & 1 == 0 || (reset & ~1) < flashBase || (reset & ~1) >= flashEnd) {
    throw RadioError('Ungültiger Startvektor 0x${reset.toRadixString(16)} – passt nicht zum RT-890.');
  }
  final text = String.fromCharCodes(d);
  final m = RegExp(r'N8-RT-890 V([0-9.]+) (APRS|Standard)').firstMatch(text) ?? RegExp(r'N8-RT-890 V([0-9.]+)').firstMatch(text);
  return FirmwareCheck(d.length, m != null, m?.group(1), m != null && m.groupCount >= 2 ? m.group(2) : null);
}

/// Antwortet das Gerät als Bootloader (true) oder im Normalbetrieb (false)?
Future<bool> isBootloader(ByteLink link) async {
  link.clear();
  await link.write(frame(0x52, 0, 0));
  final first = await readExact(link, 1, 1500);
  if (first.isEmpty) throw RadioError('Das Funkgerät antwortet nicht. Kabel, Anschluss und Modus prüfen.');
  if (first[0] == 0xFF) {
    await drain(link);
    return true;
  }
  await readExact(link, blockSize + 3, 500);
  return false;
}

/// Firmware in den Bootloader schreiben
Future<FirmwareCheck> flashFirmware(ByteLink link, Uint8List fw, {Progress? progress, bool Function()? cancel}) async {
  final chk = checkFirmware(fw);
  if (!await isBootloader(link)) {
    throw RadioError('Das Funkgerät ist nicht im Bootloader: ausschalten, Seitentaste 1 und 2 halten, einschalten '
        '(grüne LED).');
  }
  link.clear();
  await link.write(frame(0x39, 0, 0, [0x55]));
  final e = await readExact(link, 1, 10000);
  if (e.length != 1 || e[0] != 0x06) throw RadioError('Löschen fehlgeschlagen.');
  for (var off = 0; off < fw.length; off += blockSize) {
    if (cancel?.call() ?? false) throw RadioError('Abgebrochen – das Gerät bleibt im Bootloader, einfach neu flashen.');
    final chunk = Uint8List(blockSize)..setRange(0, (fw.length - off).clamp(0, blockSize), fw, off);
    link.clear();
    await link.write(frame(0x57, off >> 8 & 0xFF, off & 0xFF, chunk));
    final a = await readExact(link, 1, 2000);
    final last = off + blockSize >= fw.length;
    if (a.length != 1 || a[0] != 0x06) {
      if (last && fw.length == fwMax) break; // volles Abbild: das Gerät startet vor der Bestätigung neu
      throw RadioError('Schreiben bei 0x${off.toRadixString(16)} fehlgeschlagen. Im Bootloader neu starten und wiederholen.');
    }
    progress?.call((off + blockSize).clamp(0, fw.length), fw.length);
  }
  return chk;
}

/// 4 MB SPI-Speicher sichern (Normalbetrieb)
Future<Uint8List> backupSpi(ByteLink link, {Progress? progress, bool Function()? cancel}) async {
  if (await isBootloader(link)) {
    throw RadioError('Das Funkgerät ist im Bootloader. Für das Backup bitte normal einschalten.');
  }
  final s = CpsSession(link);
  final out = BytesBuilder(copy: false);
  for (var b = 0; b < spiBlocks; b++) {
    if (cancel?.call() ?? false) throw RadioError('Backup abgebrochen.');
    out.add(await s.readBlock(b * blockSize));
    if (b % 64 == 0 || b == spiBlocks - 1) progress?.call(b + 1, spiBlocks);
  }
  return out.toBytes();
}
