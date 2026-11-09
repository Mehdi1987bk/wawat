/// Разбор JSON модуля рейсов.
///
/// Сервер выбрасывает пустые ключи целиком (§7.2), поэтому везде проверяется
/// наличие ключа, а не только значение.
library;

Map<String, dynamic>? jMap(Object? v) =>
    v is Map ? Map<String, dynamic>.from(v) : null;

List<Map<String, dynamic>> jMapList(Object? v) => v is List
    ? v
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList(growable: false)
    : const [];

List<String> jStringList(Object? v) => v is List
    ? v
        .map((e) => e?.toString().trim() ?? '')
        .where((e) => e.isNotEmpty)
        .toList(growable: false)
    : const [];

String? jString(Object? v) {
  if (v == null) return null;
  final s = v.toString().trim();
  return s.isEmpty ? null : s;
}

int? jInt(Object? v) {
  if (v is bool) return null;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v?.toString().trim() ?? '');
}

double? jDouble(Object? v) {
  if (v is bool) return null;
  if (v is num) return v.toDouble();
  return double.tryParse(v?.toString().trim() ?? '');
}

bool jBool(Object? v) {
  if (v is bool) return v;
  if (v is num) return v != 0;
  final s = v?.toString().trim().toLowerCase();
  return s == 'true' || s == '1';
}

/// `null`, когда ключа нет: отличается от `false` там, где отсутствие значит
/// «неизвестно» (`departure_confirmed` у стороны без живого потока).
bool? jBoolOrNull(Object? v) {
  if (v == null) return null;
  return jBool(v);
}

DateTime? jUtc(Object? v) {
  final s = jString(v);
  if (s == null) return null;
  return DateTime.tryParse(s)?.toUtc();
}

/// Местное время провайдера приходит парой `{utc, local}` (§6.10, §6.12).
String? jLocalOf(Object? v) => v is Map ? jString(v['local']) : jString(v);

DateTime? jUtcOf(Object? v) => jUtc(v is Map ? v['utc'] : v);

/// Настенные часы из строки вида `2026-11-09T23:33:24+04:00`.
///
/// `DateTime.tryParse` переводит такую строку в UTC, и `.hour` даёт 19, а не
/// 23. Поэтому смещение отрезается: нужны именно цифры, которые показывают
/// часы в зале аэропорта.
DateTime? jLocalWallClock(String? raw) {
  if (raw == null) return null;
  final match = RegExp(r'^(\d{4}-\d{2}-\d{2})[T ](\d{2}:\d{2}(?::\d{2})?)')
      .firstMatch(raw.trim());
  return match == null
      ? null
      : DateTime.tryParse('${match.group(1)}T${match.group(2)}');
}

/// Часы аэропорта прямо сейчас. Из `local_time` берётся только смещение: сам
/// ответ кэшируется, и время в нём отстаёт на срок жизни кэша.
DateTime? jLocalNow(String? raw) {
  if (raw == null) return null;
  final match = RegExp(r'([+-])(\d{2}):(\d{2})$').firstMatch(raw.trim());
  if (match == null) return jLocalWallClock(raw);
  final offset = Duration(
    hours: int.parse(match.group(2)!),
    minutes: int.parse(match.group(3)!),
  );
  final utc = DateTime.now().toUtc();
  final t = match.group(1) == '-' ? utc.subtract(offset) : utc.add(offset);
  return DateTime(t.year, t.month, t.day, t.hour, t.minute, t.second);
}
