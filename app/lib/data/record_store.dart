// On-phone storage for synced history records: one JSON array per line, one file per ring. Kept in app storage.
import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../ring/protocol.dart';

class RecordStore {
  RecordStore(this._file);
  final File _file;

  static Future<RecordStore> open(String ringName) async {
    final dir = await getApplicationSupportDirectory();
    return RecordStore(File('${dir.path}/records_$ringName.jsonl'));
  }

  static List<Object?> _encode(Record r) => [
    r.index,
    r.timestamp,
    r.hr,
    r.rmssdMs,
    r.spo2,
    r.pulseConfidence,
    r.skinTempC,
    r.secondTempC,
    r.motion,
    r.steps,
    r.byte28,
    r.byte29,
  ];

  static Record _decode(List<dynamic> a) => Record(
    index: a[0] as int,
    timestamp: a[1] as int,
    hr: a[2] as int,
    rmssdMs: a[3] as int,
    spo2: a[4] as int,
    pulseConfidence: a[5] as int,
    skinTempC: (a[6] as num?)?.toDouble(),
    secondTempC: (a[7] as num?)?.toDouble(),
    motion: a[8] as int,
    steps: a[9] as int,
    byte28: a[10] as int,
    byte29: a[11] as int,
  );

  /// The records in the order they were stored, so the last one is where the next sync resumes. A record can be there
  /// more than once, after a write that failed halfway or from an older version.
  Future<List<Record>> load() async {
    if (!await _file.exists()) return [];
    final stored = <Record>[];
    for (final line in await _file.readAsLines()) {
      if (line.isEmpty) continue;
      try {
        stored.add(_decode(jsonDecode(line) as List<dynamic>));
      } on Object {
        // skip a torn last line from an interrupted write
      }
    }
    return stored;
  }

  Future<void> append(Iterable<Record> records) async {
    final torn = await _endsMidLine();
    final sink = _file.openWrite(mode: FileMode.append);
    if (torn) sink.writeln();
    for (final r in records) {
      sink.writeln(jsonEncode(_encode(r)));
    }
    await sink.close();
  }

  /// An interrupted write leaves a line without its end; the next record must not be joined to it.
  Future<bool> _endsMidLine() async {
    if (!await _file.exists()) return false;
    final f = await _file.open();
    try {
      final length = await f.length();
      if (length == 0) return false;
      await f.setPosition(length - 1);
      return await f.readByte() != 0x0A;
    } finally {
      await f.close();
    }
  }

  Future<void> clear() async {
    if (await _file.exists()) await _file.delete();
  }
}
