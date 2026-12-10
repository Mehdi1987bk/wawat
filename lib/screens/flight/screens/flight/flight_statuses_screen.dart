import 'package:flutter/material.dart';

import '../../../../services/localization_service.dart';
import '../../flight_shell.dart';
import '../../flight_text.dart';
import '../../ui/flight_states.dart';
import '../../ui/flight_status_visual.dart';
import '../../ui/flight_widgets.dart';

class FlightStatusesScreen extends StatelessWidget {
  const FlightStatusesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return FlightScaffold(
      title: ft('statuses_title', 'Uçuş statusları'),
      hero: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: FHeroIntro(
          title: ft('statuses_hero', '{n} uçuş statusu', {
            'n': '${flightStatusOrder.length}',
          }),
          message: ft(
            'statuses_hero_message',
            'Hər statusun öz rəngi və ikonu var. Mətni server göndərir, rəng '
                'və ikon tətbiqdə seçilir.',
          ),
        ),
      ),
      slivers: [
        FlightBody(
          children: [
            FGroupCard(
              children: [
                for (final status in flightStatusOrder) _row(status),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _row(String status) {
    final visual = fStatusVisual(status);
    return FListRow(
      flat: true,
      icon: visual.icon,
      title: tr('enum.flight_status.$status', visual.label),
      subtitle: visual.hint,
      showCaret: false,
      trailing: FBadge(status, tone: visual.tone, fontSize: 9),
    );
  }
}
