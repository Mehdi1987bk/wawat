import 'package:dio/dio.dart';

import 'flight_envelope.dart';
import 'flight_error.dart';
import 'flight_json.dart';
import 'flight_throttle.dart';
import 'models/aircraft.dart';
import 'models/airport.dart';
import 'models/flight.dart';
import 'models/flight_stats.dart';
import 'models/flight_watch.dart';

class FlightApi {
  FlightApi(this._dio, {this.baseUrl = 'https://api.wawatair.com/api/v1'});

  final Dio _dio;
  final String baseUrl;

  static final FlightThrottle _throttle = FlightThrottle();

  Future<int> unreadNotificationCount() async {
    final response = await _send('GET', '/notifications/unread-count');
    final data = jMap(jMap(response.data)?['data']);
    return jInt(data?['unread_count']) ?? 0;
  }


  Future<FlightEnvelope<List<String>>> searchFlightNumbers(
    String query, {
    int? limit,
  }) =>
      _get('/flights/search', query: {
        'q': query,
        if (limit != null) 'limit': limit,
      }, convert: (raw) => jStringList(raw));

  Future<FlightEnvelope<List<String>>> flightDates(
    String number, {
    String? from,
    String? to,
  }) =>
      _get('/flights/${_seg(number)}/dates', query: {
        if (from != null) 'from': from,
        if (to != null) 'to': to,
      }, convert: (raw) => jStringList(raw));

  Future<FlightEnvelope<List<FlightSummary>>> flights(
    String number,
    String date,
  ) =>
      _get('/flights/${_seg(number)}/$date', convert: _summaries);

  Future<FlightEnvelope<FlightDetail>> flightDetail(
    String number,
    String date, {
    String? departureCode,
  }) =>
      _get('/flights/${_seg(number)}/$date/detail', query: {
        if (departureCode != null) 'departure_code': departureCode,
      }, convert: (raw) {
        final m = jMap(raw);
        return m == null ? null : FlightDetail.fromJson(m);
      });

  Future<FlightEnvelope<List<FlightSummary>>> flightsByRegistration(
    String registration,
    String date,
  ) =>
      _get('/flights/by-registration/${_seg(registration)}/$date',
          convert: _summaries);

  Future<FlightEnvelope<List<FlightSummary>>> routeFlights(
    String from,
    String to,
    String date,
  ) =>
      _get('/routes/${_seg(from)}/${_seg(to)}/$date', convert: _summaries);

  Future<FlightEnvelope<List<FlightSummary>>> flightHistory(
    String number, {
    String? from,
    String? to,
  }) =>
      _get('/flights/${_seg(number)}/history', query: {
        if (from != null) 'from': from,
        if (to != null) 'to': to,
      }, convert: _summaries);

  Future<FlightEnvelope<FlightDelayReport>> flightDelays(String number) =>
      _get('/flights/${_seg(number)}/delays', convert: (raw) {
        final m = jMap(raw);
        return m == null ? null : FlightDelayReport.fromJson(m);
      });


  Future<FlightEnvelope<List<AirportSummary>>> airports({int? limit}) =>
      _get('/airports', query: {
        if (limit != null) 'limit': limit,
      }, convert: _airports);

  Future<FlightEnvelope<List<AirportSummary>>> searchAirports(
    String query, {
    int? limit,
  }) =>
      _get('/airports/search', query: {
        'q': query,
        if (limit != null) 'limit': limit,
      }, convert: _airports);

  Future<FlightEnvelope<List<AirportSummary>>> nearbyAirports({
    required double lat,
    required double lon,
    int? radiusKm,
    int? limit,
  }) =>
      _get('/airports/search', query: {
        'lat': lat,
        'lon': lon,
        if (radiusKm != null) 'radius_km': radiusKm,
        if (limit != null) 'limit': limit,
      }, convert: _airports);

  Future<FlightEnvelope<Airport>> airport(String code) =>
      _get('/airports/${_seg(code)}', convert: (raw) {
        final m = jMap(raw);
        return m == null ? null : Airport.fromJson(m);
      });

  Future<FlightEnvelope<List<Runway>>> runways(String code) =>
      _get('/airports/${_seg(code)}/runways',
          convert: (raw) =>
              jMapList(raw).map(Runway.fromJson).toList(growable: false));

  Future<FlightEnvelope<List<FlightSummary>>> board(
    String code, {
    String? direction,
    String? from,
    String? to,
  }) =>
      _get('/airports/${_seg(code)}/board', query: {
        if (direction != null) 'direction': direction,
        if (from != null) 'from': from,
        if (to != null) 'to': to,
      }, convert: _summaries);

  Future<FlightEnvelope<List<AirportDelays>>> airportDelays(
    String code, {
    String? date,
    String? from,
    String? to,
  }) =>
      _get('/airports/${_seg(code)}/delays', query: {
        if (date != null) 'date': date,
        if (from != null) 'from': from,
        if (to != null) 'to': to,
      }, convert: AirportDelays.parseAll);

  Future<FlightEnvelope<List<AirportRoute>>> airportRoutes(
    String code, {
    String? date,
  }) =>
      _get('/airports/${_seg(code)}/routes', query: {
        if (date != null) 'date': date,
      },
          convert: (raw) =>
              jMapList(raw).map(AirportRoute.fromJson).toList(growable: false));

  Future<FlightEnvelope<SolarInfo>> solar(String code, {String? date}) =>
      _get('/airports/${_seg(code)}/solar', query: {
        if (date != null) 'date': date,
      }, convert: (raw) {
        final m = jMap(raw);
        return m == null ? null : SolarInfo.fromJson(m);
      });

  Future<FlightEnvelope<AirportFeeds>> feeds(String code) =>
      _get('/airports/${_seg(code)}/feeds', convert: (raw) {
        final m = jMap(raw);
        return m == null ? null : AirportFeeds.fromJson(m);
      });

  Future<FlightEnvelope<List<GlobalDelayItem>>> globalDelays({String? date}) =>
      _get('/airports/delays', query: {
        if (date != null) 'date': date,
      },
          convert: (raw) => jMapList(raw)
              .map(GlobalDelayItem.fromJson)
              .toList(growable: false));

  Future<FlightEnvelope<AirportDistance>> distance(
    String from,
    String to,
  ) =>
      _get('/airports/${_seg(from)}/distance/${_seg(to)}', convert: (raw) {
        final m = jMap(raw);
        return m == null ? null : AirportDistance.fromJson(m);
      });


  Future<FlightEnvelope<List<FleetItem>>> searchAircraft(
    String query, {
    int? limit,
  }) =>
      _get('/aircraft/search', query: {
        'q': query,
        if (limit != null) 'limit': limit,
      }, convert: (raw) {
        final list = raw is List ? raw : jMap(raw)?['items'];
        return jMapList(list).map(FleetItem.fromJson).toList(growable: false);
      });

  Future<FlightEnvelope<Aircraft>> aircraft(String registration) =>
      _get('/aircraft/${_seg(registration)}', convert: (raw) {
        final m = jMap(raw);
        return m == null ? null : Aircraft.fromJson(m);
      });

  Future<FlightEnvelope<List<ProviderRegistration>>> aircraftRegistrations(
    String registration,
  ) =>
      _get('/aircraft/${_seg(registration)}/registrations',
          convert: (raw) => jMapList(raw)
              .map(ProviderRegistration.fromJson)
              .toList(growable: false));

  Future<FlightEnvelope<ProviderAircraftImage>> aircraftImage(
    String registration,
  ) =>
      _get('/aircraft/${_seg(registration)}/image', convert: (raw) {
        final m = jMap(raw);
        return m == null ? null : ProviderAircraftImage.fromJson(m);
      });

  Future<FlightEnvelope<FleetPage>> fleet(
    String airline, {
    int? perPage,
    int? offset,
  }) =>
      _get('/airlines/${_seg(airline)}/fleet', query: {
        if (perPage != null) 'per_page': perPage,
        if (offset != null) 'offset': offset,
      }, convert: (raw) {
        final m = jMap(raw);
        return m == null ? null : FleetPage.fromJson(m);
      });


  Future<FlightEnvelope<FlightDataHealth>> health() =>
      _get('/flight-data/health', convert: (raw) {
        final m = jMap(raw);
        return m == null ? null : FlightDataHealth.fromJson(m);
      });


  Future<FlightEnvelope<List<FlightWatch>>> watches() =>
      _get('/me/flight-watches',
          convert: (raw) =>
              jMapList(raw).map(FlightWatch.fromJson).toList(growable: false));

  Future<FlightEnvelope<FlightWatch>> watch(
    String number,
    String date, {
    String? departureCode,
    int? listingId,
    List<String>? events,
    int? muteHours,
  }) =>
      _request<FlightWatch>(
        'POST',
        '/flights/${_seg(number)}/$date/watch',
        body: {
          if (departureCode != null) 'departure_code': departureCode,
          if (listingId != null) 'listing_id': listingId,
          if (events != null && events.isNotEmpty) 'events': events,
          if (muteHours != null) 'mute_hours': muteHours,
        },
        convert: (raw) {
          final m = jMap(raw);
          return m == null ? null : FlightWatch.fromJson(m);
        },
      );

  Future<void> unwatch(
    String number,
    String date, {
    String? departureCode,
  }) async {
    await _send(
      'DELETE',
      '/flights/${_seg(number)}/$date/watch',
      query: {
        if (departureCode != null) 'departure_code': departureCode,
      },
    );
  }


  static List<FlightSummary> _summaries(Object? raw) =>
      jMapList(raw).map(FlightSummary.fromJson).toList(growable: false);

  static List<AirportSummary> _airports(Object? raw) =>
      jMapList(raw).map(AirportSummary.fromJson).toList(growable: false);

  static String _seg(String value) => Uri.encodeComponent(value.trim());

  Future<FlightEnvelope<T>> _get<T>(
    String path, {
    Map<String, Object?>? query,
    required T? Function(Object? raw) convert,
  }) =>
      _request<T>('GET', path, query: query, convert: convert);

  Future<FlightEnvelope<T>> _request<T>(
    String method,
    String path, {
    Map<String, Object?>? query,
    Object? body,
    required T? Function(Object? raw) convert,
  }) async {
    final response = await _send(method, path, query: query, body: body);
    final data = response.data;
    if (data is Map) {
      return FlightEnvelope.parse<T>(Map<String, dynamic>.from(data), convert);
    }
    return FlightEnvelope<T>(data: convert(data));
  }

  Future<Response<dynamic>> _send(
    String method,
    String path, {
    Map<String, Object?>? query,
    Object? body,
  }) =>
      _throttle.run(() async {
        try {
          return await _dio.request<dynamic>(
            '$baseUrl$path',
            data: body,
            queryParameters: query == null || query.isEmpty ? null : query,
            options: Options(method: method),
          );
        } catch (error) {
          throw FlightError.from(error);
        }
      });
}
