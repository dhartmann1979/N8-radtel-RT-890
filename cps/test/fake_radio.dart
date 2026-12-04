// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Die N8schicht
//
// Ein simuliertes RT-890 als Byte-Leitung: Normalbetrieb (Befehle aus app/uart.c) oder Bootloader
import 'dart:typed_data';

import 'package:n8_rt890_cps/src/link.dart';
import 'package:n8_rt890_cps/src/radio.dart';

class FakeRadio extends ByteLink {
  bool bootloader;
  final Uint8List spi = Uint8List(4 * 1024 * 1024);
  final Uint8List flash = Uint8List(fwMax);
  bool erased = false, ended = false, extCommand;
  int writes = 0;
  final _in = BytesBuilder();

  FakeRadio({this.bootloader = false, this.extCommand = true}) {
    for (var i = 0; i < spi.length; i++) {
      spi[i] = (i * 7 + (i >> 9)) & 0xFF;
    }
  }

  void _answer(List<int> b) => received(b);

  @override
  Future<void> write(List<int> data) async {
    _in.add(data);
    var buf = _in.takeBytes();
    while (buf.isNotEmpty) {
      final cmd = buf[0];
      final need = {0x35: 5, 0x52: 4, 0x56: 4, 0x39: 5, 0x49: 132, 0x4D: 132, 0x57: 132}[cmd];
      if (need == null) {
        _answer([0xFF]);
        buf = buf.sublist(1);
        continue;
      }
      if (buf.length < need) break;
      final pkt = buf.sublist(0, need);
      buf = buf.sublist(need);
      if (checksum(pkt.sublist(0, need - 1)) != pkt.last) continue;
      _handle(pkt);
    }
    _in.add(buf);
  }

  void _handle(Uint8List p) {
    final block = p[1] << 8 | p[2];
    if (bootloader) {
      switch (p[0]) {
        case 0x52:
          _answer([0xFF]);
        case 0x39:
          erased = true;
          flash.fillRange(0, flash.length, 0xFF);
          _answer([0x06]);
        case 0x57:
          if (!erased) return;
          flash.setRange(block, block + 128, p.sublist(3, 131));
          _answer([0x06]);
      }
      return;
    }
    switch (p[0]) {
      case 0x35:
        if (p[3] == 0x10) _answer([0x06]);
        if (p[3] == 0xEE) ended = true;
      case 0x52:
        final d = [0x52, p[1], p[2], ...spi.sublist(block * 128, block * 128 + 128)];
        _answer([...d, checksum(d)]);
      case 0x56:
        if (!extCommand) {
          _answer([0xFF, 0xFF, 0xFF, 0xFF]);
          return;
        }
        final info = Uint8List(128)..setRange(0, 8, 'RT890CFW'.codeUnits);
        info[8] = 1;
        info[9] = 1;
        info.setRange(16, 23, 'abc1234'.codeUnits);
        final d = [0x56, 0, 0, ...info];
        _answer([...d, checksum(d)]);
      case 0x49:
      case 0x4D:
        final base = p[0] == 0x49 ? 0x3C1000 : 0x3D5000;
        if (block == 0) spi.fillRange(base, base + (p[0] == 0x49 ? 0xA000 : 0x1000), 0xFF);
        spi.setRange(base + block * 128, base + block * 128 + 128, p.sublist(3, 131));
        writes++;
        _answer([0x06]);
    }
  }

  @override
  Future<void> close() async {}
}
