import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../main.dart' show sl;
import '../../../presentation/resourses/theme_colors.dart';
import '../../flight/ui/flight_tokens.dart';
import '../../flight/ui/flight_widgets.dart';
import '../../payments/receipt_pdf.dart';
import '../data/esim_models.dart';
import '../esim_device.dart';
import '../esim_api.dart';
import '../esim_nav.dart';
import '../esim_text.dart';
import '../ui/esim_widgets.dart';
import 'esim_install_ios_screen.dart';
import 'esim_install_qr_screen.dart';

/// Экран 10 — «eSIM готова». У покупки в заказе есть `esim` с данными установки.
class EsimReadyScreen extends StatefulWidget {
  const EsimReadyScreen({super.key, required this.order});

  final EsimOrder order;

  @override
  State<EsimReadyScreen> createState() => _EsimReadyScreenState();
}

class _EsimReadyScreenState extends State<EsimReadyScreen> {
  bool _oneTap = false;
  bool _downloading = false;

  Esim get _esim => widget.order.esim!;

  @override
  void initState() {
    super.initState();
    final min = EsimConfigStore.instance.value?.iosOneTapMinVersion ?? '17.4';
    EsimDevice.supportsOneTap(min).then((v) {
      if (mounted) setState(() => _oneTap = v);
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = fDark(context);
    final e = _esim;
    final plan = e.plan;
    final days = et('esim.package.days', ':count gün',
        {'count': '${plan.durationDays}'});
    final title = '${e.destination.name} · ${plan.dataLabel} · $days';
    final body = plan.type == 'daily'
        ? et('esim.ready.body', ':title. İndi quraşdır, internet isə yalnız '
            'səfər ölkəsində işə düşəcək.', {'title': title})
        : (e.validity.starts == 'installation'
            ? et('esim.ready.body_install_starts',
                ':title. Müddət quraşdırılan kimi başlayır — səfərə 1 gün '
                'qalmış quraşdır.', {'title': title})
            : et('esim.ready.body', ':title. İndi quraşdır, internet isə '
                'yalnız səfər ölkəsində işə düşəcək.', {'title': title}));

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
                  color: FT.okBg(d),
                  shape: BoxShape.circle,
                ),
                child: Icon(PhosphorIconsFill.checkCircle,
                    size: 44, color: FT.ok(d)),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              et('esim.ready.title', 'eSIM hazırdır!'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: cText(d),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              body,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                height: 1.5,
                color: cText2(d),
              ),
            ),
            const SizedBox(height: 24),
            if (_oneTap)
              FPrimaryButton(
                label: et('esim.ready.install_iphone', 'iPhone-a quraşdır'),
                icon: PhosphorIconsFill.appleLogo,
                onTap: () =>
                    EsimNav.push(context, EsimInstallIosScreen(esim: e)),
              )
            else
              FPrimaryButton(
                label: et('esim.ready.install_android', 'Telefona quraşdır'),
                icon: PhosphorIconsBold.downloadSimple,
                onTap: () =>
                    EsimNav.push(context, EsimInstallQrScreen(esim: e)),
              ),
            const SizedBox(height: 10),
            FSecondaryButton(
              label: et('esim.ready.qr_or_manual', 'QR kod və ya əl ilə'),
              icon: PhosphorIconsBold.qrCode,
              onTap: () => EsimNav.push(context, EsimInstallQrScreen(esim: e)),
            ),
            const SizedBox(height: 20),
            EsimNoteBlock(
              icon: PhosphorIconsFill.lightbulb,
              tone: FTone.info,
              title: et('esim.ready.tip_title', 'Məsləhət'),
              text: et('esim.ready.tip_body',
                  'Quraşdırmanı Wi-Fi-da, səfərdən əvvəl et. Çatanda Ayarlar → '
                  'Mobil rabitə bölməsində bu eSIM-i data üçün seç və "Data '
                  'rouminqi"ni aç.'),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    et('esim.ready.emailed',
                        'Məlumat e-poçtuna da göndərildi'),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: cMuted(d),
                    ),
                  ),
                ),
                if (widget.order.receipt?.isPaid == true) ...[
                  Text(' · ',
                      style: TextStyle(color: cMuted(d), fontSize: 11.5)),
                  _downloading
                      ? SizedBox(
                          height: 13,
                          width: 13,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation(FT.brand600(d)),
                          ),
                        )
                      : InkWell(
                          onTap: _openReceipt,
                          child: Text(
                            et('esim.ready.receipt', 'Qəbz'),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: FT.brand600(d),
                            ),
                          ),
                        ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openReceipt() async {
    final url = widget.order.receipt?.pdfUrl;
    if (url == null || url.isEmpty) return;
    setState(() => _downloading = true);
    try {
      final dio = sl.get<Dio>();
      final res = await dio.get<List<int>>(
        url,
        options: Options(responseType: ResponseType.bytes),
      );
      final bytes = Uint8List.fromList(res.data ?? const []);
      final number = widget.order.receipt?.number ?? '';
      final file = ReceiptPdfFile(
        number.isEmpty ? 'wawatair-esim.pdf' : 'wawatair-$number.pdf',
        bytes,
      );
      final saved = await const ReceiptPdfStore().save(file);
      if (!mounted) return;
      await const ReceiptPdfStore().open(saved);
    } catch (_) {
      if (mounted) fToast(context, et('esim.error.load_title', 'Alınmadı'));
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }
}
