// Fetching new history records and merging them into the stored ones, apart from Bluetooth and storage.
import 'protocol.dart';

/// The records to merge after [newest], the last one fetched and stored: not always the one with the latest time,
/// because the ring's clock can move back. The reply's last record is the next [newest]. [first] and [last] are the
/// ring's record range, and [request] asks the ring for its records from an index on.
///
/// The reply should begin with [newest] itself. If it has records but not that one, the ring was reset and has counted
/// past the old index, so everything it holds is asked for. The first reply is then dropped: storing it when the
/// second one fails or is cut short would hide the records before it from the next sync. An empty reply says nothing
/// about a reset (it is also what a timeout gives), so the next sync tries again.
Future<List<Record>> fetchHistory({
  required Record? newest,
  required int? first,
  required int last,
  required Future<List<Record>> Function(int start) request,
}) async {
  final oldest = historyResume(first, last, null);
  final start = historyResume(first, last, newest?.index);
  final got = await _requestRange(start, last, request);
  if (newest == null || start == oldest || got.isEmpty) return got;
  final known = got.any(
    (r) => r.index == newest.index && r.timestamp == newest.timestamp,
  );
  return known ? got : _requestRange(oldest, last, request);
}

/// The records from [start] to [last]. It isn't known whether one request streams on after index 65535, so if the
/// reply stops there, the rest is asked for from 0. A reply cut short before that is left for the next sync: asking
/// from 0 would leave a gap.
Future<List<Record>> _requestRange(
  int start,
  int last,
  Future<List<Record>> Function(int start) request,
) async {
  final got = await request(start);
  final stoppedAtEnd =
      start > last &&
      got.any((r) => r.index == 0xFFFF) &&
      got.every((r) => r.index >= start);
  return stoppedAtEnd ? [...got, ...await request(0)] : got;
}

/// The records of [got] that [records] doesn't have yet, each once and in the order of [got]. The index alone
/// doesn't identify a record: it may wrap or restart.
List<Record> newRecords(List<Record> records, Iterable<Record> got) {
  final seen = {for (final r in records) (r.index, r.timestamp)};
  return [
    for (final r in got)
      if (seen.add((r.index, r.timestamp))) r,
  ];
}

/// Adds the [newRecords] of [got] to [records], and keeps [records] sorted by time.
void mergeRecords(List<Record> records, Iterable<Record> got) {
  final added = newRecords(records, got);
  if (added.isNotEmpty) {
    records
      ..addAll(added)
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
  }
}
