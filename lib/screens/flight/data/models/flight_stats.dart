library;

import '../flight_json.dart';
import 'airport.dart';

class DelaySpan {
  final Duration value;

  const DelaySpan(this.value);

  static DelaySpan? parse(Object? raw) {
    if (raw == null) return null;
    if (raw is num) return DelaySpan(Duration(minutes: raw.round()));
    final s = raw.toString().trim();
    if (s.isEmpty) return null;

    final negative = s.startsWith('-');
    final body = negative ? s.substring(1) : s;

    final hms = RegExp(r'^(\d+):(\d{2})(?::(\d{2}))?(?:\.\d+)?$').firstMatch(body);
    if (hms != null) {
      final d = Duration(
        hours: int.parse(hms.group(1)!),
        minutes: int.parse(hms.group(2)!),
        seconds: int.parse(hms.group(3) ?? '0'),
      );
      return DelaySpan(negative ? -d : d);
    }

    final plain = num.tryParse(body);
    if (plain != null) {
      final d = Duration(minutes: plain.round());
      return DelaySpan(negative ? -d : d);
    }
    return null;
  }

  int get minutes => value.inMinutes;
  bool get isNegative => value.isNegative;
}

class FlightDelayReport {
  final String? number;
  final List<FlightDelayStats> origins;
  final List<FlightDelayStats> destinations;

  const FlightDelayReport({
    this.number,
    this.origins = const [],
    this.destinations = const [],
  });

  factory FlightDelayReport.fromJson(Map<String, dynamic> json) =>
      FlightDelayReport(
        number: jString(json['number']),
        origins: jMapList(json['origins'])
            .map(FlightDelayStats.fromJson)
            .toList(growable: false),
        destinations: jMapList(json['destinations'])
            .map(FlightDelayStats.fromJson)
            .toList(growable: false),
      );

  bool get isEmpty =>
      origins.every((item) => item.isEmpty) &&
      destinations.every((item) => item.isEmpty);

  static FlightDelayStats? pick(List<FlightDelayStats> items, int? hourUtc) {
    if (items.isEmpty) return null;
    if (hourUtc != null) {
      for (final item in items) {
        if (item.scheduledHourUtc == hourUtc) return item;
      }
    }
    return items.reduce((best, item) =>
        (item.numConsideredFlights ?? 0) > (best.numConsideredFlights ?? 0)
            ? item
            : best);
  }
}

class FlightDelayStats {
  final String? airportIcao;
  final int? scheduledHourUtc;
  final DelaySpan? medianDelay;
  final List<DelayPercentile> percentiles;
  final List<DelayBracket> brackets;
  final int? numConsideredFlights;
  final String? delayClass;

  final String? fromUtc;
  final String? toUtc;

  const FlightDelayStats({
    this.airportIcao,
    this.scheduledHourUtc,
    this.medianDelay,
    this.percentiles = const [],
    this.brackets = const [],
    this.numConsideredFlights,
    this.delayClass,
    this.fromUtc,
    this.toUtc,
  });

  factory FlightDelayStats.fromJson(Map<String, dynamic> json) =>
      FlightDelayStats(
        airportIcao: jString(json['airportIcao']),
        scheduledHourUtc: jInt(json['scheduledHourUtc']),
        medianDelay: DelaySpan.parse(json['medianDelay']),
        percentiles: DelayPercentile.parseAll(json['delayPercentiles']),
        brackets: DelayBracket.parseAll(json['numFlightsDelayedBrackets']),
        numConsideredFlights: jInt(json['numConsideredFlights']),
        delayClass: jString(json['class']),
        fromUtc: jString(json['fromUtc']),
        toUtc: jString(json['toUtc']),
      );

  bool get isEmpty =>
      medianDelay == null &&
      percentiles.isEmpty &&
      brackets.isEmpty &&
      numConsideredFlights == null;
}

class DelayPercentile {
  final num percentile;
  final DelaySpan? delay;

  const DelayPercentile(this.percentile, this.delay);

  static List<DelayPercentile> parseAll(Object? raw) {
    final out = <DelayPercentile>[];
    if (raw is List) {
      for (final item in raw) {
        if (item is Map) {
          final m = Map<String, dynamic>.from(item);
          final p = jDouble(m['percentile'] ?? m['p'] ?? m['key']);
          final d = DelaySpan.parse(
              m['delay'] ?? m['time'] ?? m['value'] ?? m['span']);
          if (p != null) out.add(DelayPercentile(_tidy(p), d));
        }
      }
    } else if (raw is Map) {
      raw.forEach((key, value) {
        final p = jDouble(key.toString().replaceAll(RegExp(r'[^0-9.]'), ''));
        if (p != null) out.add(DelayPercentile(_tidy(p), DelaySpan.parse(value)));
      });
    }
    out.sort((a, b) => a.percentile.compareTo(b.percentile));
    return out;
  }

  static num _tidy(double v) => v == v.roundToDouble() ? v.round() : v;

  String get label => 'P$percentile';
}

class DelayBracket {
  final DelaySpan? from;
  final DelaySpan? to;
  final int? numFlights;

  final double? share;

  const DelayBracket({this.from, this.to, this.numFlights, this.share});

  static List<DelayBracket> parseAll(Object? raw) => jMapList(raw)
      .map((m) => DelayBracket(
            from: DelaySpan.parse(m['delayedFrom']),
            to: DelaySpan.parse(m['delayedTo']),
            numFlights: jInt(m['num']),
            share: jDouble(m['percentage']),
          ))
      .toList(growable: false);

  String range(String minuteSuffix) {
    final a = from?.minutes;
    final b = to?.minutes;
    if (a == null && b == null) return '—';
    if (a == null) return '< $b $minuteSuffix';
    if (b == null) return '$a+ $minuteSuffix';
    final dash = a < 0 || b < 0 ? ' … ' : '–';
    return '$a$dash$b $minuteSuffix';
  }
}

class DelaySide {
  final DelaySpan? medianDelay;

  final double? delayIndex;

  final int? numTotal;
  final int? numQualifiedTotal;
  final int? numCancelled;

  const DelaySide({
    this.medianDelay,
    this.delayIndex,
    this.numTotal,
    this.numQualifiedTotal,
    this.numCancelled,
  });

  factory DelaySide.fromJson(Map<String, dynamic> json) => DelaySide(
        medianDelay: DelaySpan.parse(json['medianDelay']),
        delayIndex: jDouble(json['delayIndex']),
        numTotal: jInt(json['numTotal']),
        numQualifiedTotal: jInt(json['numQualifiedTotal']),
        numCancelled: jInt(json['numCancelled']),
      );

  bool get hasMeasurement => delayIndex != null || medianDelay != null;
}

class AirportDelays {
  final String? airportIcao;

  final String? from;
  final String? to;

  final DateTime? fromUtc;
  final DateTime? toUtc;
  final DelaySide? departures;
  final DelaySide? arrivals;

  const AirportDelays({
    this.airportIcao,
    this.from,
    this.to,
    this.fromUtc,
    this.toUtc,
    this.departures,
    this.arrivals,
  });

  factory AirportDelays.fromJson(Map<String, dynamic> json) {
    final dep = jMap(json['departuresDelayInformation']);
    final arr = jMap(json['arrivalsDelayInformation']);
    return AirportDelays(
      airportIcao: jString(json['airportIcao']),
      from: jLocalOf(json['from']),
      to: jLocalOf(json['to']),
      fromUtc: jUtcOf(json['from']),
      toUtc: jUtcOf(json['to']),
      departures: dep == null ? null : DelaySide.fromJson(dep),
      arrivals: arr == null ? null : DelaySide.fromJson(arr),
    );
  }

  static List<AirportDelays>? parseAll(Object? raw) {
    if (raw is List) {
      return jMapList(raw).map(AirportDelays.fromJson).toList(growable: false);
    }
    final single = jMap(raw);
    return single == null ? null : [AirportDelays.fromJson(single)];
  }

  bool get hasAnyMeasurement =>
      (departures?.hasMeasurement ?? false) ||
      (arrivals?.hasMeasurement ?? false);
}

class DelayPeriodTotals {
  final int? numTotal;
  final int? numQualifiedTotal;
  final int? numCancelled;
  final DelaySpan? peakMedian;
  final double? peakIndex;

  const DelayPeriodTotals({
    this.numTotal,
    this.numQualifiedTotal,
    this.numCancelled,
    this.peakMedian,
    this.peakIndex,
  });

  factory DelayPeriodTotals.of(
    List<AirportDelays> snapshots,
    DelaySide? Function(AirportDelays snapshot) sideOf,
  ) {
    DelaySpan? peakMedian;
    double? peakIndex;
    for (final snapshot in snapshots) {
      final side = sideOf(snapshot);
      final median = side?.medianDelay;
      if (median != null &&
          (peakMedian == null || median.value > peakMedian.value)) {
        peakMedian = median;
      }
      final index = side?.delayIndex;
      if (index != null && (peakIndex == null || index > peakIndex)) {
        peakIndex = index;
      }
    }

    int? total;
    int? qualified;
    int? cancelled;
    DateTime? edge;
    for (final snapshot in snapshots.reversed) {
      final from = snapshot.fromUtc;
      final to = snapshot.toUtc;
      if (from == null || to == null) continue;
      if (edge != null && to.isAfter(edge)) continue;
      edge = from;
      final side = sideOf(snapshot);
      if (side == null) continue;
      total = (total ?? 0) + (side.numTotal ?? 0);
      qualified = (qualified ?? 0) + (side.numQualifiedTotal ?? 0);
      cancelled = (cancelled ?? 0) + (side.numCancelled ?? 0);
    }
    return DelayPeriodTotals(
      numTotal: total,
      numQualifiedTotal: qualified,
      numCancelled: cancelled,
      peakMedian: peakMedian,
      peakIndex: peakIndex,
    );
  }

  bool get hasMeasurement => peakMedian != null || peakIndex != null;
}

class AirportRoute {
  final RouteDestination? destination;
  final double? averageDailyFlights;
  final List<RouteOperator> operators;

  const AirportRoute({
    this.destination,
    this.averageDailyFlights,
    this.operators = const [],
  });

  factory AirportRoute.fromJson(Map<String, dynamic> json) {
    final dest = jMap(json['destination']);
    return AirportRoute(
      destination: dest == null ? null : RouteDestination.fromJson(dest),
      averageDailyFlights: jDouble(json['averageDailyFlights']),
      operators: jMapList(json['operators'])
          .map(RouteOperator.fromJson)
          .toList(growable: false),
    );
  }
}

class RouteDestination {
  final String? icao;
  final String? iata;
  final String? name;
  final String? municipalityName;
  final String? countryCode;
  final double? lat;
  final double? lon;

  const RouteDestination({
    this.icao,
    this.iata,
    this.name,
    this.municipalityName,
    this.countryCode,
    this.lat,
    this.lon,
  });

  factory RouteDestination.fromJson(Map<String, dynamic> json) {
    final loc = jMap(json['location']);
    return RouteDestination(
      icao: jString(json['icao']),
      iata: jString(json['iata']),
      name: jString(json['name']),
      municipalityName: jString(json['municipalityName']),
      countryCode: jString(json['countryCode']),
      lat: jDouble(loc?['lat']),
      lon: jDouble(loc?['lon']),
    );
  }

  String? get code => iata ?? icao;
  bool get hasPosition => lat != null && lon != null;
}

class RouteOperator {
  final String? name;
  final String? iata;
  final String? icao;

  const RouteOperator({this.name, this.iata, this.icao});

  factory RouteOperator.fromJson(Map<String, dynamic> json) => RouteOperator(
        name: jString(json['name']),
        iata: jString(json['iata']),
        icao: jString(json['icao']),
      );
}

class SolarInfo {
  final double? sunElevation;
  final double? sunAzimuth;

  final List<String> dayTime;

  final Map<String, String> points;

  const SolarInfo({
    this.sunElevation,
    this.sunAzimuth,
    this.dayTime = const [],
    this.points = const {},
  });

  static const order = <String>[
    'dawnAstronomical',
    'dawnNautical',
    'dawnCivil',
    'sunrise',
    'noonTrue',
    'sunset',
    'duskCivil',
    'duskNautical',
    'duskAstronomical',
  ];

  factory SolarInfo.fromJson(Map<String, dynamic> json) {
    final points = <String, String>{};
    for (final key in order) {
      final v = jLocalOf(json[key]);
      if (v != null) points[key] = v;
    }
    return SolarInfo(
      sunElevation: _degrees(json['sunElevation']),
      sunAzimuth: _degrees(json['sunAzimuth']),
      dayTime: jStringList(json['dayTime']),
      points: points,
    );
  }

  static double? _degrees(Object? raw) =>
      raw is Map ? jDouble(raw['deg']) : jDouble(raw);

  bool? get isNight {
    final values = dayTime.map((value) => value.toLowerCase()).toList();
    if (values.contains('night')) return true;
    if (values.contains('day')) return false;
    return sunElevation == null ? null : sunElevation! < 0;
  }

  String? get sunrise => points['sunrise'];
  String? get sunset => points['sunset'];
}

class AirportFeeds {
  final FeedInfo schedules;
  final FeedInfo live;
  final FeedInfo adsb;

  const AirportFeeds({
    this.schedules = const FeedInfo(),
    this.live = const FeedInfo(),
    this.adsb = const FeedInfo(),
  });

  factory AirportFeeds.fromJson(Map<String, dynamic> json) => AirportFeeds(
        schedules:
            FeedInfo.fromJson(jMap(json['flightSchedulesFeed']) ?? const {}),
        live: FeedInfo.fromJson(
            jMap(json['liveFlightUpdatesFeed']) ?? const {}),
        adsb: FeedInfo.fromJson(jMap(json['adsbUpdatesFeed']) ?? const {}),
      );
}

class FeedInfo {
  final String? service;
  final String? status;
  final String? minAvailableLocalDate;
  final String? maxAvailableLocalDate;

  const FeedInfo({
    this.service,
    this.status,
    this.minAvailableLocalDate,
    this.maxAvailableLocalDate,
  });

  factory FeedInfo.fromJson(Map<String, dynamic> json) => FeedInfo(
        service: jString(json['service']),
        status: jString(json['status']),
        minAvailableLocalDate: jString(json['minAvailableLocalDate']),
        maxAvailableLocalDate: jString(json['maxAvailableLocalDate']),
      );
}

class AirportDistance {
  final AirportRef? from;
  final AirportRef? to;
  final double? meter;
  final double? km;
  final double? mile;
  final double? nm;

  final String? approxFlightTime;

  const AirportDistance({
    this.from,
    this.to,
    this.meter,
    this.km,
    this.mile,
    this.nm,
    this.approxFlightTime,
  });

  factory AirportDistance.fromJson(Map<String, dynamic> json) {
    final gc = jMap(json['greatCircleDistance']) ?? const {};
    return AirportDistance(
      from: _ref(json['from']),
      to: _ref(json['to']),
      meter: jDouble(gc['meter']),
      km: jDouble(gc['km']),
      mile: jDouble(gc['mile']),
      nm: jDouble(gc['nm']),
      approxFlightTime: jString(json['approxFlightTime']),
    );
  }

  static AirportRef? _ref(Object? raw) {
    final m = jMap(raw);
    if (m == null) return null;
    final loc = jMap(m['location']);
    return AirportRef(
      iata: jString(m['iata']),
      icao: jString(m['icao']),
      name: jString(m['name']),
      municipality: jString(m['municipalityName'] ?? m['municipality']),
      countryCode: jString(m['countryCode'] ?? m['country_code']),
      timeZone: jString(m['timeZone'] ?? m['time_zone']),
      lat: jDouble(loc?['lat'] ?? m['lat']),
      lon: jDouble(loc?['lon'] ?? m['lon']),
    );
  }
}

class GlobalDelayItem {
  final String? airportIcao;
  final DelaySide? departures;
  final DelaySide? arrivals;

  const GlobalDelayItem({this.airportIcao, this.departures, this.arrivals});

  factory GlobalDelayItem.fromJson(Map<String, dynamic> json) {
    final dep = jMap(json['departuresDelayInformation']);
    final arr = jMap(json['arrivalsDelayInformation']);
    return GlobalDelayItem(
      airportIcao: jString(json['airportIcao']),
      departures: dep == null ? null : DelaySide.fromJson(dep),
      arrivals: arr == null ? null : DelaySide.fromJson(arr),
    );
  }

  double? get worstIndex {
    final a = departures?.delayIndex;
    final b = arrivals?.delayIndex;
    if (a == null) return b;
    if (b == null) return a;
    return a > b ? a : b;
  }

  DelaySpan? get worstMedian {
    final a = departures?.medianDelay;
    final b = arrivals?.medianDelay;
    if (a == null) return b;
    if (b == null) return a;
    return a.value >= b.value ? a : b;
  }

  int get totalFlights =>
      (departures?.numTotal ?? 0) + (arrivals?.numTotal ?? 0);

  bool get hasMeasurement =>
      (departures?.hasMeasurement ?? false) ||
      (arrivals?.hasMeasurement ?? false);
}
