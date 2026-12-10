import 'package:flutter_test/flutter_test.dart';
import 'package:loophole/analysis/daily.dart';
import 'package:loophole/demo.dart';

void main() {
  test('demo mode is off unless asked for at build time', () {
    expect(kDemo, isFalse);
  });

  test('demo readings make whole nights', () {
    final now = DateTime(2030, 3, 10, 16);
    final recs = demoRecords(nights: 21, now: now);
    final ns = nights(recs, days: 21, today: now);
    expect(ns.length, greaterThanOrEqualTo(20));
    for (final n in ns) {
      expect(n.sleep.duration.inHours, inInclusiveRange(6, 9));
    }
    expect(
      demoRecords(nights: 0, now: now).every(
        (r) =>
            r.timestamp >= DateTime(2030, 3, 10).millisecondsSinceEpoch ~/ 1000,
      ),
      isTrue,
    );
  });
}
