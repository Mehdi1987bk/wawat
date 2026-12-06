import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../presentation/resourses/theme_colors.dart';
import '../../flight/ui/flight_tokens.dart';
import '../../flight/ui/flight_widgets.dart';
import '../data/esim_models.dart';
import '../esim_nav.dart';
import '../esim_text.dart';
import '../ui/esim_widgets.dart';
import 'esim_install_qr_screen.dart';

/// Экран 12 — iPhone: установка в одно касание (iOS 17.4+).
class EsimInstallIosScreen extends StatelessWidget {
  const EsimInstallIosScreen({super.key, required this.esim});

  final Esim esim;

  @override
  Widget build(BuildContext context) {
    final d = fDark(context);
    final name = et('esim.install.label_name', 'Wawatair :destination',
        {'destination': esim.destination.name});
    return Scaffold(
      backgroundColor: cScreen(d),
      appBar: AppBar(
        backgroundColor: cBar(d),
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(PhosphorIconsBold.arrowLeft, color: cText(d)),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text(
          et('esim.install.ios_title', 'Quraşdırma · iPhone'),
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: cText(d),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
        children: [
          FPrimaryButton(
            label: et('esim.install.ios_button', 'eSIM-i quraşdır'),
            icon: PhosphorIconsFill.appleLogo,
            onTap: () => _install(context),
          ),
          const SizedBox(height: 8),
          Center(
            child: Text(
              et('esim.install.ios_hint',
                  'Sistem pəncərəsi açılacaq · Wi-Fi lazımdır'),
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: cMuted(d),
              ),
            ),
          ),
          const SizedBox(height: 22),
          FCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FCardTitle(et('esim.install.next_title', 'Sonra nə etməli')),
                const SizedBox(height: 8),
                EsimStepRow(
                  number: 1,
                  text: et('esim.install.ios_step1',
                      '"Davam et" düyməsini bas və eSIM-ə ad ver, məsələn ":name"',
                      {'name': name}),
                ),
                EsimStepRow(
                  number: 2,
                  text: et('esim.install.ios_step2',
                      'Zənglər və SMS üçün əsas nömrəni saxla'),
                ),
                EsimStepRow(
                  number: 3,
                  text: et('esim.install.ios_step3',
                      'Mobil data üçün ":name" seç. "Mobil data keçidi"ni söndür',
                      {'name': name}),
                ),
                EsimStepRow(
                  number: 4,
                  text: et('esim.install.ios_step4',
                      'Səfərdə: Ayarlar → Mobil rabitə → ":name" → "Data '
                      'rouminqi"ni aç', {'name': name}),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          EsimNoteBlock(
            icon: PhosphorIconsFill.warning,
            tone: FTone.bad,
            text: et('esim.install.dont_delete',
                'eSIM-i telefondan silmə. Silinmiş eSIM-i yenidən quraşdırmaq '
                'olmur.'),
          ),
          const SizedBox(height: 16),
          Center(
            child: TextButton(
              onPressed: () =>
                  EsimNav.push(context, EsimInstallQrScreen(esim: esim)),
              child: Text(
                et('esim.ready.qr_or_manual', 'QR kod və ya əl ilə'),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: FT.brand600(d),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _install(BuildContext context) async {
    final url = esim.install?.iosInstallUrl;
    if (url == null || url.isEmpty) return;
    // URL передаём как есть, не перекодируя (§10.2).
    final uri = Uri.parse(url);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
