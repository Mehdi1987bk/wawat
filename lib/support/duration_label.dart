class DurationLabel {
  static String fromSeconds(int seconds) {
    if (seconds <= 0) {
      return '0:00';
    }

    final minutes = seconds ~/ 60;
    final secs = seconds % 60;

    return '$minutes:${secs.toString().padLeft(2, '0')}';
  }
}
