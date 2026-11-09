import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'flight_json.dart';
import 'models/airport.dart';
import 'flight_repository.dart';

/// Названия городов по коду аэропорта.
///
/// В ответе табло города нет — только `arrival_code` / `departure_code`
/// (§9.8), а строка должна читаться как «İstanbul (IST)». Делать запрос на
/// каждую строку нельзя: бюджет `throttle:flightdata` — 3 запроса в секунду,
/// а на табло их двадцать. Поэтому один раз за сеанс берётся наш каталог
/// лиманов и дальше код раскрывается по памяти; чего в каталоге нет,
/// показывается кодом — выдумывать город неоткуда.
abstract final class FlightCityNames {
  static Map<String, String> _cities = const {};
  static bool _loaded = false;

  /// Каталог берётся по максимуму, который принимает сервер (`limit` до 50,
  /// §5.2). Если запрос не прошёл, остаётся список по умолчанию.
  static Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    final repo = FlightRepository.instance;
    List<AirportSummary>? list;
    try {
      list = (await repo.airports(limit: 50)).data;
    } catch (_) {
      try {
        list = (await repo.airports()).data;
      } catch (_) {
        list = null;
      }
    }
    if (list == null) return;
    final map = <String, String>{};
    for (final airport in list) {
      final city = airport.city ?? airport.name;
      if (city == null || city.isEmpty) continue;
      for (final code in [airport.code, airport.iata, airport.icao]) {
        if (code != null && code.isNotEmpty) map[code.toUpperCase()] = city;
      }
    }
    _cities = map;
  }

  /// Город, если он известен; иначе `null`.
  static String? city(String? code) =>
      code == null ? null : _cities[code.toUpperCase()];

  /// «İstanbul (IST)» — или просто «IST», когда города нет.
  static String label(String? code) {
    if (code == null || code.isEmpty) return '—';
    final name = city(code);
    return name == null ? code : '$name ($code)';
  }

  /// Пополняется теми аэропортами, которые экраны и так загрузили.
  static void remember(Iterable<AirportSummary> airports) {
    if (airports.isEmpty) return;
    final map = Map<String, String>.of(_cities);
    for (final airport in airports) {
      final city = airport.city ?? airport.name;
      if (city == null || city.isEmpty) continue;
      for (final code in [airport.code, airport.iata, airport.icao]) {
        if (code != null && code.isNotEmpty) map[code.toUpperCase()] = city;
      }
    }
    _cities = map;
  }
}

/// Карточки аэропортов на телефоне. Экрану задержек по миру название даёт
/// только #11, по запросу на строку (§9.2), поэтому однажды найденное хранится
/// долго: город и координаты аэропорта не меняются.
abstract final class FlightAirportDiskCache {
  static const _key = 'flight_airport_summaries_v1';
  static const _ttl = Duration(days: 30);

  static Map<String, dynamic>? _rows;

  static Future<Map<String, dynamic>> _all() async {
    final loaded = _rows;
    if (loaded != null) return loaded;
    var rows = <String, dynamic>{};
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw != null) rows = jMap(jsonDecode(raw)) ?? rows;
    } catch (_) {
      // Испорченный кэш — просто пустой кэш.
    }
    return _rows = rows;
  }

  static Future<AirportSummary?> read(String icao) async {
    final row = jMap((await _all())[icao]);
    if (row == null) return null;
    final at = DateTime.tryParse(row['at']?.toString() ?? '');
    if (at == null || DateTime.now().difference(at) > _ttl) return null;
    return AirportSummary(
      code: jString(row['code']) ?? icao,
      iata: jString(row['iata']),
      icao: jString(row['icao']),
      name: jString(row['name']),
      city: jString(row['city']),
      country: jString(row['country']),
      lat: jDouble(row['lat']),
      lon: jDouble(row['lon']),
    );
  }

  static Future<void> write(String icao, AirportSummary airport) async {
    final rows = await _all();
    rows[icao] = {
      'code': airport.code,
      'iata': airport.iata,
      'icao': airport.icao,
      'name': airport.name,
      'city': airport.city,
      'country': airport.country,
      'lat': airport.lat,
      'lon': airport.lon,
      'at': DateTime.now().toIso8601String(),
    };
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode(rows));
    } catch (_) {
      // Не сохранилось — в следующий раз спросим сервер.
    }
  }
}
