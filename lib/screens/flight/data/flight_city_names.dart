import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'flight_json.dart';
import 'models/airport.dart';
import 'flight_repository.dart';

abstract final class FlightCityNames {
  static Map<String, String> _cities = const {};
  static bool _loaded = false;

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

  static String? city(String? code) =>
      code == null ? null : _cities[code.toUpperCase()];

  static String label(String? code) {
    if (code == null || code.isEmpty) return '—';
    final name = city(code);
    return name == null ? code : '$name ($code)';
  }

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
    }
  }
}
