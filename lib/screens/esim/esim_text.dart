import '../../services/localization_service.dart';

String et(String key, String fallback, [Map<String, String>? params]) {
  final raw = LocalizationService.instance.rawValue(key) ?? fallback;
  if (params == null || params.isEmpty) return raw;
  return raw.replaceAllMapped(_placeholder, (m) {
    final name = m.group(1)!;
    return params.containsKey(name) ? params[name]! : m.group(0)!;
  });
}

final RegExp _placeholder = RegExp(r':([a-z_]+)');
