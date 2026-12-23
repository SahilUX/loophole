import 'package:flutter_test/flutter_test.dart';
import 'package:loophole/ring/clock.dart';

void main() {
  test('says nothing within two minutes', () {
    for (final s in [0, 119, 120, -119, -120]) {
      expect(clockWarning(s), isNull, reason: '$s');
    }
  });

  test('says how far off the clock is, and which way', () {
    for (final (s, text) in [
      (121, 'about 2 minutes ahead'),
      (-121, 'about 2 minutes behind'),
      (-420, 'about 7 minutes behind'),
      (5400, 'about 90 minutes ahead'),
      (5460, 'about 2 hours ahead'),
      (-48 * 3600, 'about 48 hours behind'),
      (-30 * 86400, 'about 30 days behind'),
    ]) {
      expect(clockWarning(s), contains(text), reason: '$s');
    }
  });
}
