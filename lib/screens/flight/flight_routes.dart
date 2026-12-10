import 'package:flutter/material.dart';

import 'data/models/flight.dart';
import 'flight_shell.dart';
import 'screens/airport/airport_list_screen.dart';
import 'screens/flight_home_screen.dart';
import 'screens/map/map_radar_screen.dart';
import 'screens/more/more_root_screen.dart';
import 'screens/search/search_home_screen.dart';
import 'screens/watch/watch_center_screen.dart';

abstract final class FlightNav {
  static Future<T?> push<T>(BuildContext context, Widget screen) =>
      Navigator.of(context).push<T>(
        MaterialPageRoute<T>(builder: (_) => screen),
      );

  static Future<T?> replace<T>(BuildContext context, Widget screen) =>
      Navigator.of(context).pushReplacement<T, dynamic>(
        MaterialPageRoute<T>(builder: (_) => screen),
      );

  static Future<void> open(BuildContext context) =>
      push(context, const FlightHomeScreen());

  static Future<void> section(BuildContext context, FlightSection section) {
    final screen = switch (section) {
      FlightSection.map => const MapRadarScreen(),
      FlightSection.search => const SearchHomeScreen(),
      FlightSection.airports => const AirportListScreen(),
      FlightSection.watch => const WatchCenterScreen(),
      FlightSection.more => const MoreRootScreen(),
    };
    return replace(context, screen);
  }

  static Future<void> toSection(BuildContext context, FlightSection s) =>
      section(context, s);
}

typedef FlightPicked = void Function(FlightKey key);
