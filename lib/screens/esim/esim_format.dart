import 'package:intl/intl.dart';

import '../../services/localization_service.dart';
import 'esim_text.dart';

/// Форматирование модуля eSIM (§11 гайда).
///
/// Бизнес-логику клиент не считает: цены, подписи объёма (`data_label`),
/// статусы приходят готовыми. Эти помощники — только для случаев, когда у нас
/// на руках сырое число (остаток в байтах, дата ISO) и готовой подписи нет.
abstract final class EsimFmt {
  EsimFmt._();

  static const int gb = 1073741824;
  static const int mb = 1048576;

  /// Объём: ≥1 GB → `X GB` (один знак если <10, без знаков если ≥10);
  /// <1 GB → целые `MB`. Готовые подписи пакетов берём из `data_label`.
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

  /// Деньги: `2.99 $` — два знака, пробел, знак валюты.
  static String money(num amount, {String currency = 'USD'}) =>
      '${amount.toStringAsFixed(2)} ${_sign(currency)}';

  /// Манаты: `5.08 ₼`.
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

  /// Локаль `intl` из языка приложения (`ua` → `uk`).
  static String get _locale {
    final l = LocalizationService.instance.locale;
    return l == 'ua' ? 'uk' : l;
  }

  /// `3 dekabr` — день и месяц.
  static String dayMonth(DateTime? utc) {
    if (utc == null) return '—';
    return DateFormat.MMMMd(_locale).format(utc.toLocal());
  }

  /// `3 dekabr, 14:05` — с временем.
  static String dayMonthTime(DateTime? utc) {
    if (utc == null) return '—';
    return DateFormat.MMMMd(_locale).add_Hm().format(utc.toLocal());
  }

  /// Короткий день недели для столбиков «Son 7 gün».
  static String weekdayShort(DateTime date) =>
      DateFormat.E(_locale).format(date);

  /// Относительное время «5 dəqiqə əvvəl» от метки в прошлом.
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

  /// ICCID как `8937…4812` — первые 4 + последние 4; копируется полный.
  static String iccid(String value) {
    if (value.length <= 8) return value;
    return '${value.substring(0, 4)}…${value.substring(value.length - 4)}';
  }

  /// Разбор ISO-метки сервера; `null`/пусто → null.
  static DateTime? parse(Object? raw) {
    if (raw is! String || raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }
}
