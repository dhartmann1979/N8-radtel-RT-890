// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Die N8schicht
//
// Firmware-Quellen: mitgeliefert (Assets der App) oder das neueste GitHub-Release mit SHA-256-Prüfung
import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;

const githubRepo = 'dhartmann1979/N8-radtel-RT-890';
const variants = ['Standard', 'APRS'];

String assetName(String variant) => 'N8-RT-890-$variant-PCB2.0.bin';

Future<Uint8List?> bundledFirmware(String variant) async {
  try {
    final d = await rootBundle.load('assets/firmware/${assetName(variant)}');
    return d.buffer.asUint8List(d.offsetInBytes, d.lengthInBytes);
  } catch (_) {
    return null;
  }
}

class Download {
  final Uint8List data;
  final String tag;
  final bool verified;
  Download(this.data, this.tag, this.verified);
}

Future<Download> latestFirmware(String variant) async {
  final name = assetName(variant);
  final r = await http.get(Uri.parse('https://api.github.com/repos/$githubRepo/releases/latest'),
      headers: {'Accept': 'application/vnd.github+json', 'User-Agent': 'N8-RT-890-CPS'});
  if (r.statusCode != 200) throw Exception('GitHub antwortet mit ${r.statusCode} – gibt es schon ein Release?');
  final j = jsonDecode(r.body) as Map<String, dynamic>;
  final assets = {for (final a in (j['assets'] as List)) a['name'] as String: a['browser_download_url'] as String};
  final url = assets[name];
  if (url == null) throw Exception('Im Release ${j['tag_name']} fehlt $name');
  final bin = await http.get(Uri.parse(url));
  if (bin.statusCode != 200) throw Exception('Download fehlgeschlagen (${bin.statusCode})');
  var verified = false;
  final shaUrl = assets['$name.sha256'];
  if (shaUrl != null) {
    final want = (await http.get(Uri.parse(shaUrl))).body.split(RegExp(r'\s+')).first.toLowerCase();
    if (sha256.convert(bin.bodyBytes).toString() != want) throw Exception('Prüfsumme stimmt nicht – Download beschädigt');
    verified = true;
  }
  return Download(bin.bodyBytes, j['tag_name'] as String? ?? '?', verified);
}
