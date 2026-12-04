// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Die N8schicht
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:n8_rt890_cps/src/codeplug.dart';

void main() {
  test('Kanal: Bytes wie ChannelInfo_t der Firmware', () {
    final c = Channel(
      rxHz: 438800000,
      txHz: 431200000,
      rxTone: Tone.parse('88.5'),
      txTone: Tone.parse('D023N'),
      narrow: true,
      lowPower: true,
      name: 'DB0MDN',
      scanLists: 0x05,
    );
    final b = c.encode();
    final bd = ByteData.sublistView(b);
    expect(bd.getUint32(0, Endian.little), 43880000); // 10-Hz-Schritte
    expect(bd.getUint16(4, Endian.little), 885); // CTCSS, Code-Art 0
    expect(bd.getUint32(6, Endian.little), 43120000);
    expect(bd.getUint16(10, Endian.little), (codeDcsN << 12) | 0x13); // D023 = 0o23
    expect(b[0x10] & 1, 0, reason: 'Bit 0 = leer');
    expect(b[0x10] >> 7, 1, reason: 'schmal');
    expect((b[0x10] >> 6) & 1, 1, reason: 'niedrige Leistung');
    expect(b[0x13], 5);
    expect(String.fromCharCodes(b.sublist(22, 32)), 'DB0MDN    ');
    final d = Channel.decode(b)!;
    expect(d.rxHz, 438800000);
    expect(d.duplexLabel, '−7,6 MHz');
    expect(d.rxTone.label, '88.5');
    expect(d.txTone.label, 'D023N');
    expect(d.modeLabel, 'FM 12,5');
  });

  test('Leerer Kanal (FF) und gelöschter Kanal', () {
    expect(Channel.decode(Uint8List(32)..fillRange(0, 32, 0xFF)), isNull);
    final cp = Codeplug.empty();
    expect(cp.usedChannels, 0);
    cp.channels[4] = Channel(rxHz: 145500000);
    cp.encode();
    final again = Codeplug.fromImage(cp.image);
    expect(again.usedChannels, 1);
    expect(again.channels[4]!.rxHz, 145500000);
  });

  test('Töne prüfen', () {
    expect(() => Tone.parse('88.4'), throwsFormatException);
    expect(() => Tone.parse('D024N'), throwsFormatException);
    expect(Tone.parse('').isOff, isTrue);
    expect(Tone.fromRaw(Tone.parse('D754I').raw).label, 'D754I');
  });

  test('Erweiterte Einstellungen und APRS', () {
    final cp = Codeplug.empty();
    expect(cp.darkMode, isTrue, reason: 'gelöschter Sektor = N8-Design');
    cp.aprsLocator = 'jo42gg';
    cp.aprsEnabled = true;
    expect(cp.image[ext + 0x14], 0xA5);
    expect(String.fromCharCodes(cp.image.sublist(ext + 0x16, ext + 0x1C)), 'JO42GG');
    expect(cp.image[ext + 0x15] & 3, 3);
    expect(cp.image[ext + 0x0D], 33, reason: 'MENU lang = APRS-Liste');
    cp.micGain = 25;
    expect(cp.micGain, 25);
    cp.squelch = 4;
    expect(cp.squelch, 4);
    expect(validLocator('JO42'), isTrue);
    expect(validLocator('JZ42'), isFalse);
  });

  test('Freifunk-Kanäle', () {
    final l = freifunkChannels();
    expect(l.length, 22);
    expect(formatMHz(l[0].rxHz), '446.00625');
    expect(formatMHz(l[15].rxHz), '446.19375');
    expect(l.every((c) => c.narrow && c.lowPower), isTrue);
  });
}
