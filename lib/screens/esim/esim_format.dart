import 'package:intl/intl.dart';

import '../../services/localization_service.dart';
import 'esim_text.dart';

abstract final class EsimFmt {
  EsimFmt._();

  static const int gb = 1073741824;
  static const int mb = 1048576;

  static String data(int bytes) {
    if (bytes >= gb) {
      final g = bytes / gb;
      final text = g >= 10 ? g.round().toString() : _trim1(g);
      return '$text GB';
    }
    final m = (bytes / mb).round();
    return '$m MB';
  }

  static String _trim1(double v) {
    final s = v.toStringAsFixed(1);
    return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
  }

  static String money(num amount, {String currency = 'USD'}) =>
      '${amount.toStringAsFixed(2)} ${_sign(currency)}';

  static String azn(num amount) => '${amount.toStringAsFixed(2)} ₼';

  static String _sign(String currency) {
    switch (currency.toUpperCase()) {
      case 'USD':
        return r'$';
      case 'AZN':
        return '₼';
      case 'EUR':
        return '€';
      default:
        return currency;
    }
  }

  static String get _locale {
    final l = LocalizationService.instance.locale;
    return l == 'ua' ? 'uk' : l;
  }

  static String dayMonth(DateTime? utc) {
    if (utc == null) return '—';
    return DateFormat.MMMMd(_locale).format(utc.toLocal());
  }

  static String dayMonthTime(DateTime? utc) {
    if (utc == null) return '—';
    return DateFormat.MMMMd(_locale).add_Hm().format(utc.toLocal());
  }

  static String weekdayShort(DateTime date) =>
      DateFormat.E(_locale).format(date);

  static String ago(DateTime? utc) {
    if (utc == null) return '—';
    final diff = DateTime.now().difference(utc.toLocal());
    final s = diff.inSeconds;
    if (s < 60) return et('esim.time.just_now', 'indicə');
    final m = diff.inMinutes;
    if (m < 60) {
      return et('esim.time.minutes_ago', ':n dəqiqə əvvəl', {'n': '$m'});
    }
    final h = diff.inHours;
    if (h < 24) return et('esim.time.hours_ago', ':n saat əvvəl', {'n': '$h'});
    final d = diff.inDays;
    return et('esim.time.days_ago', ':n gün əvvəl', {'n': '$d'});
  }

  static String iccid(String value) {
    if (value.length <= 8) return value;
    return '${value.substring(0, 4)}…${value.substring(value.length - 4)}';
  }

  static DateTime? parse(Object? raw) {
    if (raw is! String || raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }
}
