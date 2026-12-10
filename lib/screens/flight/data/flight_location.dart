import 'package:geolocator/geolocator.dart';

class FlightGeo {
  FlightGeo._();

  static Future<FlightPlace> current() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return const FlightPlace.unavailable(FlightPlaceProblem.serviceOff);
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever) {
      return const FlightPlace.unavailable(FlightPlaceProblem.blocked);
    }
    if (permission == LocationPermission.denied) {
      return const FlightPlace.unavailable(FlightPlaceProblem.denied);
    }

    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 12),
        ),
      );
      return FlightPlace(
        lat: position.latitude,
        lon: position.longitude,
        accuracyM: position.accuracy,
      );
    } catch (_) {
      return const FlightPlace.unavailable(FlightPlaceProblem.noFix);
    }
  }
}

enum FlightPlaceProblem { serviceOff, denied, blocked, noFix }

class FlightPlace {
  final double? lat;
  final double? lon;
  final double? accuracyM;
  final FlightPlaceProblem? problem;

  const FlightPlace({
    required this.lat,
    required this.lon,
    this.accuracyM,
  }) : problem = null;

  const FlightPlace.unavailable(this.problem)
      : lat = null,
        lon = null,
        accuracyM = null;

  bool get hasPlace => lat != null && lon != null;
}
