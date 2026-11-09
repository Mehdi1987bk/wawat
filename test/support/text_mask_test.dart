import 'package:flutter_test/flutter_test.dart';
import 'package:buking/support/text_mask.dart';

void main() {
  group('TextMask.maskEmail', () {
    test('masks email with @ correctly', () {
      expect(TextMask.maskEmail('anna@example.com'), equals('a***@example.com'));
    });

    test('handles single character email', () {
      expect(TextMask.maskEmail('a@example.com'), equals('a***@example.com'));
    });

    test('masks email with multiple @ symbols', () {
      expect(TextMask.maskEmail('user@domain@example.com'), equals('u***@domain@example.com'));
    });

    test('returns *** for string without @', () {
      expect(TextMask.maskEmail('notanemail'), equals('***'));
    });

    test('returns *** for empty string', () {
      expect(TextMask.maskEmail(''), equals('***'));
    });

    test('returns ***@domain for email with empty local part', () {
      expect(TextMask.maskEmail('@example.com'), equals('***@example.com'));
    });

    test('masks long email correctly', () {
      expect(TextMask.maskEmail('verylongemailaddress@example.com'),
        equals('v***@example.com'));
    });
  });
}
