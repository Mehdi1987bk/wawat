import 'flight_json.dart';

class FlightMeta {
  final bool cached;
  final bool stale;
  final DateTime? fetchedAt;
  final String? unavailableReason;

  final String? from;
  final String? to;
  final String? direction;

  const FlightMeta({
    this.cached = false,
    this.stale = false,
    this.fetchedAt,
    this.unavailableReason,
    this.from,
    this.to,
    this.direction,
  });

  static const empty = FlightMeta();

  factory FlightMeta.fromJson(Map<String, dynamic> json) => FlightMeta(
        cached: jBool(json['cached']),
        stale: jBool(json['stale']),
        fetchedAt: jUtc(json['fetched_at']),
        unavailableReason: jString(json['unavailable_reason']),
        from: jString(json['from']),
        to: jString(json['to']),
        direction: jString(json['direction']),
      );

  bool get hasFetchedAt => fetchedAt != null;
}

class FlightEnvelope<T> {
  final T? data;
  final FlightMeta meta;
  final String? message;

  const FlightEnvelope({this.data, this.meta = FlightMeta.empty, this.message});

  bool get isUnavailable => data == null;

  FlightEnvelope<R> map<R>(R Function(T value) convert) => FlightEnvelope<R>(
        data: data == null ? null : convert(data as T),
        meta: meta,
        message: message,
      );

  static FlightEnvelope<T> parse<T>(
    Map<String, dynamic> json,
    T? Function(Object? raw) convert,
  ) {
    final rawMeta = jMap(json['meta']);
    return FlightEnvelope<T>(
      data: convert(json['data']),
      meta: rawMeta == null ? FlightMeta.empty : FlightMeta.fromJson(rawMeta),
      message: jString(json['message']),
    );
  }
}
