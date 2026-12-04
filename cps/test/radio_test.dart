// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Die N8schicht
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:n8_rt890_cps/src/codeplug.dart';
import 'package:n8_rt890_cps/src/radio.dart';

import 'fake_radio.dart';

Uint8List firmware(String v) => File('assets/firmware/N8-RT-890-$v-PCB2.0.bin').readAsBytesSync();

void main() {
  test('Codeplug lesen, ändern, schreiben', () async {
    final r = FakeRadio();
    final cp = await readCodeplug(r);
    expect(cp.image.sublist(0, 128), r.spi.sublist(0x3C1000, 0x3C1080));
    expect(cp.image.sublist(ext, ext + 128), r.spi.sublist(0x3D5000, 0x3D5080));
    expect(r.ended, isTrue);

    for (var i = 0; i < channelCount; i++) {
      cp.channels[i] = null;
    }
    cp.channels[0] = Channel(rxHz: 144800000, name: 'APRS');
    cp.aprsLocator = 'JO42GG';
    r.ended = false;
    final info = await writeCodeplug(r, cp);
    expect(info!.extSettings, isTrue);
    expect(r.writes, (configSize + extSize) ~/ 128);
    expect(r.ended, isTrue);
    final back = Codeplug.fromImage(Uint8List.fromList([...r.spi.sublist(0x3C1000, 0x3CB000), ...r.spi.sublist(0x3D5000, 0x3D6000)]));
    expect(back.channels[0]!.name, 'APRS');
    expect(back.usedChannels, 1);
    expect(back.aprsLocator, 'JO42GG');
  });

  test('Firmware ohne 0x4D: nur Konfigurationsbereich', () async {
    final r = FakeRadio(extCommand: false);
    final cp = Codeplug.empty();
    final info = await writeCodeplug(r, cp);
    expect(info, isNull);
    expect(r.writes, configSize ~/ 128);
  });

  test('Firmware prüfen', () {
    for (final v in ['Standard', 'APRS']) {
      final c = checkFirmware(firmware(v));
      expect(c.n8, isTrue);
      expect(c.variant, v);
    }
    expect(() => checkFirmware(Uint8List(2000)), throwsA(isA<RadioError>()));
    expect(() => checkFirmware(Uint8List(fwMax + 1)), throwsA(isA<RadioError>()));
  });

  test('Flashen im Bootloader: Abbild bytegleich', () async {
    final r = FakeRadio(bootloader: true);
    final fw = firmware('Standard');
    final c = await flashFirmware(r, fw);
    expect(c.variant, 'Standard');
    expect(r.flash.sublist(0, fw.length), fw);
  });

  test('Flashen im Normalbetrieb wird abgelehnt', () async {
    expect(() => flashFirmware(FakeRadio(), firmware('APRS')), throwsA(isA<RadioError>()));
  });

  test('SPI-Backup: 4 MB', () async {
    final r = FakeRadio();
    final d = await backupSpi(r);
    expect(d.length, 4 * 1024 * 1024);
    expect(d, r.spi);
  }, timeout: const Timeout(Duration(minutes: 3)));
}
