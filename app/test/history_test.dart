// Syncing and storing history records, with invented records and no Bluetooth.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:loophole/data/record_store.dart';
import 'package:loophole/ring/history.dart';
import 'package:loophole/ring/protocol.dart';

import 'frames.dart';

Record rec(int index, int minute) => Record(
  index: index,
  timestamp: fakeTime + minute * 60,
  hr: 61,
  rmssdMs: 42,
  spo2: 97,
  pulseConfidence: 3,
  skinTempC: 30.5,
  secondTempC: null,
  motion: 5,
  steps: 12,
  byte28: 0,
  byte29: 0,
);

List<(int, int)> ids(Iterable<Record> records) => [
  for (final r in records) (r.index, (r.timestamp - fakeTime) ~/ 60),
];

void main() {
  group('fetchHistory', () {
    late List<int> asked;
    setUp(() => asked = []);

    Future<List<Record>> fetch(
      Record? newest,
      int? first,
      int last,
      Map<int, List<Record>> replies,
    ) => fetchHistory(
      newest: newest,
      first: first,
      last: last,
      request: (start) async {
        asked.add(start);
        return replies[start]!;
      },
    );

    test('first sync asks for everything', () async {
      final all = [rec(10, 0), rec(11, 5)];
      expect(await fetch(null, 10, 11, {10: all}), all);
      expect(asked, [10]);
    });

    test('asks from the known record on, once', () async {
      final reply = [rec(20, 50), rec(21, 55)];
      expect(await fetch(rec(20, 50), 10, 21, {20: reply}), reply);
      expect(asked, [20]);
    });

    test('wrapped, and the reply streams on: one request', () async {
      final reply = [rec(65535, 50), rec(0, 55), rec(1, 60)];
      expect(await fetch(rec(65535, 50), 60000, 1, {65535: reply}), reply);
      expect(asked, [65535]);
    });

    test('wrapped, and the reply stops at 65535: the rest from 0', () async {
      final end = [rec(65534, 45), rec(65535, 50)];
      final rest = [rec(0, 55), rec(1, 60)];
      final replies = {65534: end, 0: rest};
      expect(await fetch(rec(65534, 45), 60000, 1, replies), [...end, ...rest]);
      expect(asked, [65534, 0]);
      asked.clear();
      expect(await fetch(null, 65534, 1, replies), [...end, ...rest]);
      expect(asked, [65534, 0]);
    });

    test('wrapped after a reset: the rest from 0 there too', () async {
      final all = [rec(65533, 90), rec(65534, 95), rec(65535, 100)];
      final rest = [rec(0, 105)];
      final got = await fetch(rec(65534, 45), 65533, 0, {
        65534: all.sublist(1),
        65533: all,
        0: rest,
      });
      expect(asked, [65534, 0, 65533, 0]);
      expect(got, [...all, ...rest]);
    });

    test('wrapped, and the reply is cut short: no request from 0', () async {
      final reply = [rec(65533, 40), rec(65534, 45)];
      expect(await fetch(rec(65533, 40), 60000, 1, {65533: reply}), reply);
      expect(asked, [65533]);
    });

    test('wrapped, and nothing comes from 0: the first part', () async {
      final reply = [rec(65535, 50)];
      final got = await fetch(rec(65535, 50), 60000, 1, {65535: reply, 0: []});
      expect(got, reply);
      expect(asked, [65535, 0]);
    });

    test('65535 is the newest record: no request from 0', () async {
      final reply = [rec(65534, 45), rec(65535, 50)];
      expect(await fetch(rec(65534, 45), 60000, 65535, {65534: reply}), reply);
      expect(asked, [65534]);
    });

    test('reset and still below the old index: from the oldest', () async {
      final reply = [rec(1, 100), rec(2, 105)];
      expect(await fetch(rec(20, 50), 1, 2, {1: reply}), reply);
      expect(asked, [1]);
    });

    test('reset and counted past the old index: from the oldest', () async {
      final all = [for (var i = 1; i <= 25; i++) rec(i, 100 + i)];
      final got = await fetch(rec(20, 50), 1, 25, {
        20: all.sublist(19),
        1: all,
      });
      expect(asked, [20, 1]);
      expect(got, all);
    });

    test('the same time under another index is not the known record', () async {
      final all = [rec(19, 45), rec(20, 49), rec(21, 50)];
      final got = await fetch(rec(20, 50), 19, 21, {
        20: all.sublist(1),
        19: all,
      });
      expect(asked, [20, 19]);
      expect(got, all);
    });

    test('an empty reply is not a reset', () async {
      expect(await fetch(rec(20, 50), 1, 25, {20: []}), isEmpty);
      expect(asked, [20]);
    });

    test('reset, then no second reply: nothing to store', () async {
      final got = await fetch(rec(20, 50), 1, 25, {
        20: [rec(20, 120)],
        1: [],
      });
      expect(asked, [20, 1]);
      expect(got, isEmpty);
    });

    test('the oldest record is not asked for twice', () async {
      final reply = [rec(20, 120), rec(21, 125)];
      expect(await fetch(rec(20, 50), 20, 21, {20: reply}), reply);
      expect(asked, [20]);
    });
  });

  test('merge adds only new records and sorts by time', () {
    final records = [rec(65535, 0), rec(0, 5)];
    final got = [
      rec(0, 5),
      rec(2, 15),
      rec(1, 10),
      rec(1, 10),
      rec(0, 20), // an old index after a reset
    ];
    final added = newRecords(records, got);
    mergeRecords(records, got);
    expect(ids(added), [(2, 15), (1, 10), (0, 20)]);
    expect(ids(records), [(65535, 0), (0, 5), (1, 10), (2, 15), (0, 20)]);
    expect(newRecords(records, added), isEmpty);
    mergeRecords(records, added);
    expect(records, hasLength(5));
  });

  test('a file gives the records back in the order they were stored', () async {
    final dir = await Directory.systemTemp.createTemp('loophole_test');
    addTearDown(() => dir.delete(recursive: true));
    final store = RecordStore(File('${dir.path}/records.jsonl'));
    expect(await store.load(), isEmpty);
    await store.append([rec(7, 5), rec(8, 10)]);
    await store.append([rec(7, 5), rec(8, 10), rec(7, 60), rec(6, 0)]);
    final stored = await store.load();
    expect(ids(stored).last, (6, 0));
    final records = <Record>[];
    mergeRecords(records, stored);
    expect(ids(records), [(6, 0), (7, 5), (8, 10), (7, 60)]);
  });

  test('the ring\'s clock moved back: a cut-off reply is continued', () async {
    final dir = await Directory.systemTemp.createTemp('loophole_test');
    addTearDown(() => dir.delete(recursive: true));
    final store = RecordStore(File('${dir.path}/records.jsonl'));
    // The clock went back by 100 minutes after record 20. The ring sends three records per reply.
    final ring = [
      rec(20, 200),
      for (var i = 21; i <= 26; i++) rec(i, 100 + (i - 21) * 5),
    ];
    await store.append([ring.first]);
    final asked = <int>[];
    // Each round starts from the file, as after a restart.
    for (var round = 0; round < 3; round++) {
      final stored = await store.load();
      final got = await fetchHistory(
        newest: stored.last,
        first: 10,
        last: 26,
        request: (start) async {
          asked.add(start);
          return ring.where((r) => r.index >= start).take(3).toList();
        },
      );
      await store.append(newRecords(stored, got));
    }
    expect(asked, [20, 22, 24]);
    expect(ids(await store.load()), ids(ring));
  });

  test('a record saved after a torn line is not lost', () async {
    final dir = await Directory.systemTemp.createTemp('loophole_test');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/records.jsonl');
    final store = RecordStore(file);
    await store.append([rec(7, 5), rec(8, 10)]);
    final whole = await file.readAsString();
    await file.writeAsString(whole.substring(0, whole.length - 6));
    await store.append([rec(8, 10), rec(9, 15)]);
    expect(ids(await store.load()), [(7, 5), (8, 10), (9, 15)]);
    await store.append([rec(10, 20)]);
    expect((await file.readAsLines()).where((l) => l.isEmpty), isEmpty);
  });
}
