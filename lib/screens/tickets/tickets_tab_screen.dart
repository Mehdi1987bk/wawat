import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../presentation/resourses/theme_colors.dart';
import '../../services/localization_service.dart';
import 'tickets_text.dart';

class TicketsTabScreen extends StatelessWidget {
  const TicketsTabScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final media = MediaQuery.of(context);

    return ListenableBuilder(
      listenable: LocalizationService.instance,
      builder: (context, _) => ColoredBox(
        color: cScreen(isDark),
        child: Padding(
          padding: EdgeInsets.only(
            top: media.padding.top,
            bottom: 64 + media.padding.bottom,
            left: 32,
            right: 32,
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 72,
                  height: 72,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: cBrandSoft(isDark),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Icon(
                    PhosphorIconsRegular.ticket,
                    size: 34,
                    color: cBrandText(isDark),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  ticketsSoonTitle(),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 20,
                    height: 1.25,
                    fontWeight: FontWeight.w700,
                    color: cText(isDark),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  ticketsSoonBody(),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.4,
                    fontWeight: FontWeight.w400,
                    color: cText2(isDark),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
