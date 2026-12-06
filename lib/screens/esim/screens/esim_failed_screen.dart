import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../presentation/resourses/theme_colors.dart';
import '../../flight/ui/flight_tokens.dart';
import '../../flight/ui/flight_widgets.dart';
import '../data/esim_models.dart';
import '../esim_api.dart';
import '../esim_format.dart';
import '../esim_nav.dart';
import '../esim_text.dart';
import 'esim_destination_screen.dart';
import 'esim_my_screen.dart';

/// Экран 11 — eSIM не выдана, деньги возвращаются.
class EsimFailedScreen extends StatelessWidget {
  const EsimFailedScreen({super.key, required this.order});

  final EsimOrder order;

  @override
  Widget build(BuildContext context) {
    final d = fDark(context);
    final refund = order.refund;
    final amountLine = refund?.amountAzn != null
        ? '${EsimFmt.money(order.amount.total, currency: order.amount.currency)}'
            ' (${EsimFmt.azn(refund!.amountAzn!)})'
        : EsimFmt.money(order.amount.total, currency: order.amount.currency);
    final refundText = refund?.status == 'done'
        ? et('esim.failed.refund_done', 'tamamlandı')
        : et('esim.failed.refund_started', 'başladı');

    return Scaffold(
      backgroundColor: cScreen(d),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
          children: [
            Center(
              child: Container(
                height: 76,
                width: 76,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: FT.badBg(d),
                  shape: BoxShape.circle,
                ),
                child: Icon(PhosphorIconsFill.warningCircle,
                    size: 44, color: FT.bad(d)),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              et('esim.failed.title', 'eSIM-i yaratmaq olmadı'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w700,
                color: cText(d),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              et('esim.failed.body',
                  'Bu paket hazırda əlçatan deyil. Pulun tam olaraq kartına '
                  'qaytarılır.'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                height: 1.5,
                color: cText2(d),
              ),
            ),
            const SizedBox(height: 22),
            FCard(
              child: Column(
                children: [
                  FRow(et('esim.failed.amount', 'Məbləğ'), value: amountLine),
                  FRow(
                    et('esim.failed.refund', 'Qaytarılma'),
                    value: refundText,
                    valueColor: refund?.status == 'done' ? FT.ok(d) : null,
                  ),
                  FRow(
                    et('esim.failed.card_eta', 'Kartda görünəcək'),
                    value: et('esim.failed.card_eta_value', ':days iş günü',
                        {'days': refund?.cardDays ?? '1-5'}),
                    last: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            if (order.destination != null)
              FPrimaryButton(
                label: et('esim.failed.choose_other', 'Başqa paket seç'),
                onTap: () => EsimNav.replace(
                  context,
                  EsimDestinationScreen(code: order.destination!.code),
                ),
              ),
            const SizedBox(height: 10),
            FGhostButton(
              label: et('esim.failed.contact_support', 'Dəstəyə yaz'),
              icon: PhosphorIconsBold.envelope,
              onTap: _contactSupport,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _contactSupport() async {
    final email = EsimConfigStore.instance.value?.supportEmail;
    if (email == null) return;
    final uri = Uri(scheme: 'mailto', path: email);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }
}

/// Экран-результат «Pul qaytarıldı» — отмена без ошибки выдачи (`refunded`,
/// `failure == null`).
class EsimRefundedScreen extends StatelessWidget {
  const EsimRefundedScreen({super.key, required this.order});

  final EsimOrder order;

  @override
  Widget build(BuildContext context) {
    final d = fDark(context);
    return Scaffold(
      backgroundColor: cScreen(d),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
          child: Column(
            children: [
              const Spacer(),
              Container(
                height: 76,
                width: 76,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: FT.infoBg(d),
                  shape: BoxShape.circle,
                ),
                child: Icon(PhosphorIconsFill.arrowCounterClockwise,
                    size: 40, color: FT.info(d)),
              ),
              const SizedBox(height: 18),
              Text(
                et('esim.refunded.title', 'Pul qaytarıldı'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                  color: cText(d),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                et('esim.refunded.body',
                    'Sifariş ləğv olundu, pul kartına qaytarıldı. Kartda 1–5 iş '
                    'günü ərzində görünəcək.'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  height: 1.5,
                  color: cText2(d),
                ),
              ),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                child: FPrimaryButton(
                  label: et('esim.home.my_esims', 'Mənim eSIM-lərim'),
                  onTap: () => EsimNav.replace(context, const EsimMyScreen()),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
