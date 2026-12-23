// The phone's haptics, by what they mean. The phone's own setting decides whether anything is felt.
import 'dart:async';

import 'package:flutter/services.dart';

abstract final class Haptics {
  static void selection() => _play(HapticFeedback.selectionClick);
  static void toggle() => _play(HapticFeedback.lightImpact);
  static void commit() => _play(HapticFeedback.mediumImpact);

  // Android gives nothing for the next three below version 11; the app needs 12.
  static void success() => _play(HapticFeedback.successNotification);
  static void warning() => _play(HapticFeedback.warningNotification);
  static void error() => _play(HapticFeedback.errorNotification);

  /// Success or error for how something ended. Null, for nothing done, is silent.
  static void result(bool? ok) {
    if (ok != null) ok ? success() : error();
  }

  /// Not awaited, and a failure is dropped: feedback must never hold up or break what was tapped.
  static void _play(Future<void> Function() feedback) =>
      unawaited(feedback().catchError((Object _) {}));
}
