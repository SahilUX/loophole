/// What to tell the person about the ring's clock, or null while it is close enough. [offset] is the ring's time minus
/// the phone's, in seconds. The ring stamps every reading with its own clock. Which of the two is wrong is unknown.
String? clockWarning(int offset) {
  final off = offset.abs();
  if (off <= 120) return null;
  final minutes = (off / 60).round();
  final hours = (off / 3600).round();
  final amount = minutes <= 90
      ? '$minutes minutes'
      : hours <= 48
      ? '$hours hours'
      : '${(off / 86400).round()} days';
  final way = offset < 0 ? 'behind' : 'ahead of';
  return 'At the last sync, your ring\'s clock was about $amount $way your phone\'s. '
      'If your phone\'s time is right, new readings get the wrong time. '
      'Loophole can\'t set the ring\'s clock.';
}
