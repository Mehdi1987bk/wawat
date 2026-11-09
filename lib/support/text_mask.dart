class TextMask {
  static String maskEmail(String email) {
    if (!email.contains('@')) {
      return '***';
    }

    final parts = email.split('@');
    if (parts.isEmpty) {
      return '***';
    }

    final localPart = parts[0];
    final domain = parts.sublist(1).join('@');

    if (localPart.isEmpty) {
      return '***@$domain';
    }

    final first = localPart[0];
    return '$first***@$domain';
  }
}
