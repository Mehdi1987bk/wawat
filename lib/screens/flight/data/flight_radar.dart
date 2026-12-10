import 'flight_auth.dart';
import 'flight_envelope.dart';
import 'flight_link_store.dart';
import 'flight_map_prefs.dart';
import 'flight_repository.dart';
import 'models/flight.dart';
import 'models/flight_enums.dart';
import 'models/flight_watch.dart';

class RadarFlight {
  final FlightKey key;
  final String displayNumber;

  final FlightSummary? listed;

  final FlightDetail? detail;

  final bool watched;

  final int? listingId;

  const RadarFlight({
    required this.key,
    required this.displayNumber,
    this.listed,
    this.detail,
    this.watched = false,
    this.listingId,
  });

  RadarFlight withDetail(FlightDetail? value) => RadarFlight(
        key: key,
        displayNumber: displayNumber,
        listed: listed,
        detail: value,
        watched: watched,
        listingId: listingId,
      );

  FlightSummary? get summary => detail?.summary ?? listed;

  String? get status => summary?.status;
  String? get statusLabel => summary?.statusLabel;
  String? get departureCode =>
      detail?.departure.airport?.code ?? listed?.departureCode;
  String? get arrivalCode =>
      detail?.arrival.airport?.code ?? listed?.arrivalCode;

  FlightLocation? get location => detail?.location;

  bool get hasPosition => location?.hasPosition == true;

  double? get progress => detail?.progressPercent?.toDouble();

  List<TrackPoint> get path => detail?.track ?? const [];

  bool get isLive => summary?.isLive == true;

  int? get altitudeM => location?.shownAltitudeM;
  double? get speedKmh => location?.groundSpeedKmh;
  double? get track => location?.trueTrack;
  int? get vsiFpm => location?.vsiFpm;

  bool get isCargo => summary?.isCargo ?? false;
  bool get isCanceled => FlightStatus.isCanceled(status);

  bool get airborne => FlightStatus.isInAir(status) || summary?.isLive == true;

  String? get airlineKey {
    final airline = summary?.airline;
    final value = airline?.iata ?? airline?.icao ?? airline?.name;
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed.toUpperCase();
  }

  String? get airlineName {
    final airline = summary?.airline;
    final value = airline?.name ?? airline?.iata ?? airline?.icao;
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }
}

class FlightRadarData {
  final List<RadarFlight> flights;

  final bool signedIn;

  final FlightMeta? meta;

  final int withoutDetail;

  const FlightRadarData({
    this.flights = const [],
    this.signedIn = false,
    this.meta,
    this.withoutDetail = 0,
  });

  int get total => flights.length;
  int get positioned => flights.where((f) => f.isLive).length;
  int get estimated =>
      flights.where((f) => !f.hasPosition && f.progress != null).length;
}

abstract final class FlightRadar {
  static const maxDetails = 20;

  static Future<FlightRadarData> load({bool force = false}) async {
    final repo = FlightRepository.instance;
    final signedIn = await FlightAuth.signedIn();

    var rows = <RadarFlight>[];
    FlightMeta? meta;

    if (signedIn) {
      final envelope = await repo.watches(force: force);
      meta = envelope.meta;
      for (final watch in envelope.data ?? const <FlightWatch>[]) {
        final flight = watch.flight;
        final key = flight?.key;
        if (flight == null || key == null) continue;
        rows.add(RadarFlight(
          key: key,
          displayNumber: flight.displayNumber,
          listed: flight,
          watched: true,
          listingId: watch.listingId,
        ));
      }
    }

    final limited = rows.length > maxDetails ? rows.sublist(0, maxDetails) : rows;
    final out = <RadarFlight>[];
    for (final row in limited) {
      FlightDetail? detail;
      try {
        detail = (await repo.flightDetail(row.key, force: force)).data;
      } catch (_) {
        detail = null;
      }
      out.add(row.withDetail(detail));
    }

    return FlightRadarData(
      flights: [...out, ...rows.skip(limited.length)],
      signedIn: signedIn,
      meta: meta,
      withoutDetail: rows.length - limited.length,
    );
  }

  static Future<FlightRadarData> refreshAirborne(FlightRadarData data) async {
    final repo = FlightRepository.instance;
    final out = <RadarFlight>[];
    for (final row in data.flights) {
      if (row.detail == null || !FlightStatus.isInAir(row.status)) {
        out.add(row);
        continue;
      }
      try {
        out.add(row.withDetail((await repo.flightDetail(row.key)).data));
      } catch (_) {
        out.add(row);
      }
    }
    return FlightRadarData(
      flights: out,
      signedIn: data.signedIn,
      meta: data.meta,
      withoutDetail: data.withoutDetail,
    );
  }
}

List<RadarFlight> fRadarFiltered(
  List<RadarFlight> flights,
  FlightMapPrefs prefs,
) {
  return flights.where((flight) {
    switch (prefs.scope) {
      case FMapScope.all:
        break;
      case FMapScope.watched:
        if (!flight.watched) return false;
      case FMapScope.ourRoutes:
        if (kFlightListingLinkEnabled && flight.listingId == null) return false;
    }
    if (prefs.airborneOnly && !flight.airborne) return false;
    if (prefs.positionOnly && !flight.hasPosition) return false;
    if (!prefs.showCargo && flight.isCargo) return false;
    final airline = prefs.airline;
    if (airline != null && flight.airlineKey != airline) return false;
    switch (prefs.altitude) {
      case FMapAltitude.any:
        break;
      case FMapAltitude.high:
        final altitude = flight.altitudeM;
        if (altitude == null || altitude < 10000) return false;
      case FMapAltitude.descending:
        final vsi = flight.vsiFpm;
        final approaching = flight.status == FlightStatus.approaching;
        if (!approaching && (vsi == null || vsi >= -100)) return false;
    }
    return true;
  }).toList(growable: false);
}

List<RadarAirline> fRadarAirlines(List<RadarFlight> flights) {
  final map = <String, String>{};
  for (final flight in flights) {
    final key = flight.airlineKey;
    if (key == null) continue;
    map.putIfAbsent(key, () => flight.airlineName ?? key);
  }
  final out = map.entries
      .map((e) => RadarAirline(key: e.key, name: e.value))
      .toList();
  out.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return out;
}

class RadarAirline {
  final String key;
  final String name;

  const RadarAirline({required this.key, required this.name});
}
