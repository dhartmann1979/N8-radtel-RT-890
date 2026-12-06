// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Die N8schicht
//
// Funkmodus, Grundeinstellungen, Bandplan, Frequenzpläne (CSV/CHIRP) und RepeaterMap
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:n8_rt890_cps/src/codeplug.dart';
import 'package:n8_rt890_cps/src/plans.dart';

void main() {
  group('Funkmodus', () {
    test('Freenet- und PMR-Kanäle wie in der Firmware (app/freifunk.c)', () {
      expect(freenetHz, [149025000, 149037500, 149050000, 149087500, 149100000, 149112500]);
      final c = File('../app/freifunk.c').readAsStringSync();
      final m = RegExp(r'Freenet\[6\] = \{([^}]*)\}').firstMatch(c)!;
      final offsets = m.group(1)!.split(',').map((s) => int.parse(s.trim()) * 10 + 149000000).toList();
      expect(offsets, freenetHz);
      expect(pmrHz.first, 446006250);
      expect(pmrHz.last, 446193750);
    });

    test('Felder im erweiterten Bereich 0x1C..0x1F mit Magic', () {
      final cp = Codeplug.empty();
      expect(cp.freifunk, isFalse);
      expect(cp.ffPmrPercent, 50);
      cp.freifunk = true;
      cp.ffPmrPercent = 30;
      cp.ffFreenetPercent = 150; // wird auf 100 begrenzt
      expect(cp.image[ext + 0x1C], 0x5A);
      expect(cp.image[ext + 0x1D] & 1, 1);
      expect(cp.image[ext + 0x1E], 30);
      expect(cp.image[ext + 0x1F], 100);
      final back = Codeplug.fromImage(cp.toBlob());
      expect(back.freifunk, isTrue);
      expect(back.ffPmrPercent, 30);
    });

    test('Sendeerlaubnis im Freifunk wie die Firmware', () {
      expect(ffTxAllowed(Channel(rxHz: 446006250, narrow: true)), isTrue);
      expect(ffTxAllowed(Channel(rxHz: 446006250, narrow: false)), isFalse); // breit
      expect(ffTxAllowed(Channel(rxHz: 149087500, narrow: true)), isTrue);
      expect(ffTxAllowed(Channel(rxHz: 149031250, narrow: true)), isFalse); // kein Freenet-Kanal
      expect(ffTxAllowed(Channel(rxHz: 145500000, narrow: true)), isFalse);
      expect(ffTxAllowed(Channel(rxHz: 446006250, narrow: true, modulation: Modulation.am)), isFalse);
      expect(freifunkChannels().every(ffTxAllowed), isTrue);
    });
  });

  test('Grundeinstellungen: übernehmen ändert keine Kanäle', () {
    final a = Codeplug.empty()
      ..welcome = 'Profil A'
      ..squelch = 7
      ..freifunk = true
      ..aprsLocator = 'JO42GG';
    final snap = a.settingsSnapshot();
    final b = demoCodeplug();
    final before = b.channels.whereType<Channel>().map((c) => c.rxHz).toList();
    b.applySettings(snap);
    expect(b.welcome, 'Profil A');
    expect(b.squelch, 7);
    expect(b.freifunk, isTrue);
    expect(b.aprsLocator, 'JO42GG');
    final again = Codeplug.fromImage(b.toBlob());
    expect(again.channels.whereType<Channel>().map((c) => c.rxHz).toList(), before);
  });

  test('Bandplan: eingebaut und CSV-Import', () {
    expect(iaruR1.segmentOf(145500000)!.usage, 'FM Simplex');
    expect(iaruR1.segmentOf(144800000)!.note, contains('APRS'));
    expect(iaruR1.segmentOf(145650000)!.usage, 'FM-Relaisausgaben');
    expect(iaruR1.segmentOf(146500000), isNull);
    final p = BandPlan.parse('von_mhz;bis_mhz;nutzung;hinweis\n145,2;145,6;FM;Anruf\n144,0;144,1;CW;\n');
    expect(p.segments.first.usage, 'CW'); // sortiert
    expect(p.segmentOf(145300000)!.note, 'Anruf');
    final again = BandPlan.parse(p.toJsonText());
    expect(again.segments.length, 2);
  });

  test('Frequenzplan: eigenes CSV hin und zurück', () {
    final list = [
      Channel(rxHz: 438800000, txHz: 431200000, name: 'DB0MDN', txTone: Tone.parse('67.0'), narrow: false),
      Channel(rxHz: 446006250, name: 'PMR 1', narrow: true, lowPower: true),
    ];
    final r = parseChannelCsv(channelsToCsv(list));
    expect(r.skipped, isEmpty);
    expect(r.channels.length, 2);
    expect(r.channels[0].txHz, 431200000);
    expect(r.channels[0].txTone.label, '67.0');
    expect(r.channels[0].narrow, isFalse);
    expect(r.channels[1].narrow, isTrue);
    expect(r.channels[1].lowPower, isTrue);
  });

  test('Frequenzplan: CHIRP-CSV, digitale Einträge werden übersprungen', () {
    const chirp = 'Location,Name,Frequency,Duplex,Offset,Tone,rToneFreq,cToneFreq,DtcsCode,DtcsPolarity,Mode,TStep\n'
        '1,DB0XYZ,439.275000,-,7.600000,Tone,71.9,88.5,023,NN,FM,12.50\n'
        '2,PMR1,446.006250,,0.000000,TSQL,88.5,94.8,023,NN,NFM,6.25\n'
        '3,DMR-TG,439.500000,-,7.600000,,88.5,88.5,023,NN,DMR,12.50\n'
        '4,DCS,145.500000,,0.000000,DTCS,88.5,88.5,754,RN,FM,12.50\n';
    final r = parseChannelCsv(chirp);
    expect(r.channels.length, 3);
    expect(r.skipped.single, contains('DMR'));
    expect(r.channels[0].txHz, 431675000);
    expect(r.channels[0].txTone.label, '71.9');
    expect(r.channels[0].rxTone.isOff, isTrue);
    expect(r.channels[1].narrow, isTrue);
    expect(r.channels[1].rxTone.label, '94.8');
    expect(r.channels[2].txTone.label, 'D754I');
    expect(r.channels[2].rxTone.label, 'D754N');
  });

  test('RepeaterMap: JSON lesen, nur FM, Kanal mit Subton', () {
    const json = '{"repeaters":['
        '{"call":"db0mdn","mode":"FM","rx":438.8,"tx":431.2,"lat":52.29,"lon":8.92,"qth":"Minden","ctcss":"67.0"},'
        '{"call":"DB0DMR","mode":"DMR","rx":439.5,"tx":431.9,"lat":52.3,"lon":8.9},'
        '{"call":"DB0SDA","mode":"FM","rx":145.65,"tx":145.05,"locator":"JO42"}]}';
    final l = parseRepeaterMap(json);
    expect(l.length, 3);
    expect(l.where((r) => r.analog).length, 2);
    final ch = l.first.toChannel();
    expect(ch.name, 'DB0MDN');
    expect(ch.rxHz, 438800000);
    expect(ch.txHz, 431200000);
    expect(ch.txTone.label, '67.0');
    expect(ch.rxTone.isOff, isTrue);
  });

  test('Locator und Entfernung', () {
    final (lat, lon) = locatorToLatLon('JO42GG');
    expect(lat, closeTo(52.27, 0.05));
    expect(lon, closeTo(8.54, 0.05));
    expect(distanceKm(52.29, 8.92, 52.52, 13.40), closeTo(306, 5)); // Minden – Berlin
  });

  test('Kanäle eintragen überspringt Doppelte', () {
    final cp = Codeplug.empty();
    expect(addChannels(cp, freifunkChannels()), 22);
    expect(addChannels(cp, freifunkChannels()), 0);
  });

  test('RepeaterMap-Suche ohne Token: Tabelle lesen, Ein-/Ausgabe richtig herum', () {
    final l = parseRepeaterMapSearch(File('test/fixtures/repeatermap_search.html').readAsStringSync());
    expect(l.length, 4);
    final hx = l.first;
    expect(hx.call, 'DB0HX');
    expect(hx.qth, 'Höxter');
    expect(hx.rxHz, 439287500); // Ausgabe des Relais = unsere Empfangsfrequenz
    expect(hx.txHz, 431687500); // Eingabe = unsere Sendefrequenz
    expect(hx.distance, 11.8);
    expect(hx.lat, closeTo(51.7652, 1e-6));
    expect(l.where((r) => r.analog).length, 3); // DMR fällt weg
    final ch = l[3].toChannel();
    expect(ch.offsetHz, -600000);
  });

  test('RepeaterMap-Detailseite: Subton aus Bemerkungen oder Modus-Details, Rufton 1750 ignoriert', () {
    final html = File('test/fixtures/repeatermap_detail.html').readAsStringSync();
    expect(parseRepeaterMapTone(html, 439025000), 67.0);
    expect(parseRepeaterMapTone(html, 145687500), 88.5);
    expect(parseRepeaterMapTone(html, 438837500), isNull); // DMR ohne Ton
    expect(parseRepeaterMapTone(html, 145500000), isNull); // nicht auf der Seite
    final r = Repeater(call: 'DB0UG', rxHz: 439025000, txHz: 431425000)..ctcss = 67.0;
    expect(r.toChannel().txTone.label, '67.0');
    expect((Repeater(call: 'X', rxHz: 439025000, txHz: 431425000)..ctcss = 66.6).toChannel().txTone.isOff, isTrue);
  });
}
