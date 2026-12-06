import '../../services/localization_service.dart';

/// Текст модуля eSIM.
///
/// Все подписи интерфейса идут из CMS (`GET /api/v1/content?lang=…`), ключи
/// `esim.*` и `enum.esim_*` (§12 гайда). В коде — азербайджанский запас на
/// случай, если бэкенд ключ ещё не завёл: ровно тот текст, что в таблице §12.
/// Ни одной «сырой» строки интерфейса мимо этого помощника быть не должно.
///
/// Плейсхолдеры CMS — вида `:name` (§11), не `{name}`, как в остальном
/// приложении. Поэтому подстановка здесь своя: регулярным выражением
/// `:([a-z_]+)` по словарю значений. Так `:days` не ломается о `:day`, а
/// незнакомый плейсхолдер остаётся как есть.
String et(String key, String fallback, [Map<String, String>? params]) {
  final raw = LocalizationService.instance.rawValue(key) ?? fallback;
  if (params == null || params.isEmpty) return raw;
  return raw.replaceAllMapped(_placeholder, (m) {
    final name = m.group(1)!;
    return params.containsKey(name) ? params[name]! : m.group(0)!;
  });
}

final RegExp _placeholder = RegExp(r':([a-z_]+)');
