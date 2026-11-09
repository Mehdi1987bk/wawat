import 'package:flutter_test/flutter_test.dart';
import 'package:buking/support/duration_label.dart';

void main() {
  group('DurationLabel.fromSeconds', () {
    test('converts 65 seconds to 1:05', () {
      expect(DurationLabel.fromSeconds(65), equals('1:05'));
    });

    test('converts 3600 seconds to 60:00', () {
      expect(DurationLabel.fromSeconds(3600), equals('60:00'));
    });

    test('converts 0 seconds to 0:00', () {
      expect(DurationLabel.fromSeconds(0), equals('0:00'));
    });

    test('converts negative seconds to 0:00', () {
      expect(DurationLabel.fromSeconds(-10), equals('0:00'));
    });

    test('converts 59 seconds to 0:59', () {
      expect(DurationLabel.fromSeconds(59), equals('0:59'));
    });

    test('converts 60 seconds to 1:00', () {
      expect(DurationLabel.fromSeconds(60), equals('1:00'));
    });

    test('converts 3661 seconds to 61:01', () {
      expect(DurationLabel.fromSeconds(3661), equals('61:01'));
    });

    test('pads seconds with zero for single digit', () {
      expect(DurationLabel.fromSeconds(5), equals('0:05'));
    });
  });
}
