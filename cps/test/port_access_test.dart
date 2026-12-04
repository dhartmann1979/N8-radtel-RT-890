// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Die N8schicht
//
// Berechtigungsprüfung an einer echten seriellen Schnittstelle (Pseudo-TTY): Sie darf nicht an "Illegal seek"
// scheitern, wie es die erste Version 0.2.0 tat.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:n8_rt890_cps/ui/common.dart';

void main() {
  test('Zugriff auf eine TTY wird richtig erkannt', () async {
    final py = await Process.start('python3', [
      '-c',
      'import os,pty,time\nm,s=pty.openpty()\nprint(os.ttyname(s),flush=True)\ntime.sleep(20)',
    ]);
    final tty = (await py.stdout.transform(utf8.decoder).transform(const LineSplitter()).first).trim();
    try {
      final a = await checkPortAccess(tty);
      expect(a.ok, isTrue, reason: a.message);
    } finally {
      py.kill();
    }
  }, skip: !Platform.isLinux);
}
