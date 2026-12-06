import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../presentation/resourses/theme_colors.dart';
import '../../flight/ui/flight_tokens.dart';
import '../../flight/ui/flight_widgets.dart';
import '../data/esim_models.dart';
import '../esim_text.dart';
import '../ui/esim_widgets.dart';

/// Экран 13 — QR-код и ручной ввод. Кнопок/иконок «Поделиться» нет; QR
/// сохраняется в галерею.
class EsimInstallQrScreen extends StatefulWidget {
  const EsimInstallQrScreen({super.key, required this.esim, this.oldIos = false});

  final Esim esim;

  /// iOS < 17.4: сверху блок `old_ios`, одно касание недоступно.
  final bool oldIos;

  @override
  State<EsimInstallQrScreen> createState() => _EsimInstallQrScreenState();
}

class _EsimInstallQrScreenState extends State<EsimInstallQrScreen> {
  static const _channel = MethodChannel('az.buking.buking/esim_device');

  int _tab = 0; // 0 — QR, 1 — вручную
  bool _saving = false;

  EsimInstall get _install => widget.esim.install!;

  @override
  Widget build(BuildContext context) {
    final d = fDark(context);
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
          et('esim.install.qr_title', 'Quraşdırma · QR kod'),
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: cText(d),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          if (widget.oldIos) ...[
            EsimNoteBlock(
              icon: PhosphorIconsFill.info,
              tone: FTone.warn,
              text: et('esim.install.old_ios',
                  'Bu iPhone-da bir toxunuşla quraşdırma yoxdur (iOS 17.4+ '
                  'lazımdır). QR kodu başqa ekrandan skan et və ya kodu əl ilə '
                  'daxil et.'),
            ),
            const SizedBox(height: 16),
          ],
          FSegment(
            items: [
              et('esim.install.tab_qr', 'QR kod'),
              et('esim.install.tab_manual', 'Əl ilə'),
            ],
            index: _tab,
            onChanged: (i) => setState(() => _tab = i),
          ),
          const SizedBox(height: 16),
          if (_tab == 0) ..._qrTab(d) else ..._manualTab(d),
        ],
      ),
    );
  }

  List<Widget> _qrTab(bool d) {
    return [
      FCard(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: FT.rTile,
              ),
              child: _qrImage(),
            ),
            const SizedBox(height: 14),
            Text(
              et('esim.install.qr_hint',
                  'QR kodu başqa ekrandan skan et: Ayarlar → Şəbəkə → SIM → '
                  'eSIM əlavə et'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                height: 1.4,
                color: cText3(d),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      FSecondaryButton(
        label: et('esim.install.qr_save', 'QR-u yadda saxla'),
        icon: PhosphorIconsBold.downloadSimple,
        onTap: _saving ? null : _saveQr,
      ),
      if (Platform.isAndroid) ...[
        const SizedBox(height: 16),
        EsimNoteBlock(
          icon: PhosphorIconsFill.info,
          tone: FTone.info,
          text: et('esim.install.android_steps',
              'Android: Ayarlar → Şəbəkə və internet → SIM-lər → eSIM əlavə et '
              '→ QR kodu skan et və ya "Kodu əl ilə daxil et" seç.'),
        ),
        const SizedBox(height: 12),
        FGhostButton(
          label: et('esim.install.open_settings', 'SIM ayarlarını aç'),
          icon: PhosphorIconsBold.gear,
          onTap: _openSettings,
        ),
      ],
    ];
  }

  Widget _qrImage() {
    final payload = _install.qrPayload;
    if (payload.isNotEmpty) {
      return QrImageView(
        data: payload,
        version: QrVersions.auto,
        size: 236,
        gapless: true,
        backgroundColor: Colors.white,
        errorCorrectionLevel: QrErrorCorrectLevel.M,
      );
    }
    final url = _install.qrUrl;
    if (url != null && url.isNotEmpty) {
      return Image.network(url, height: 236, width: 236, fit: BoxFit.contain);
    }
    return const SizedBox(height: 236, width: 236);
  }

  List<Widget> _manualTab(bool d) {
    final apn = _install.apn;
    return [
      FCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FCardTitle(et('esim.install.manual_title', 'Əl ilə daxil etmək üçün')),
            const SizedBox(height: 4),
            EsimCopyRow(
              label: et('esim.install.smdp', 'SM-DP+ ünvanı'),
              shown: _install.smdpAddress,
              copyValue: _install.smdpAddress,
            ),
            EsimCopyRow(
              label: et('esim.install.code', 'Aktivləşdirmə kodu'),
              shown: _install.activationCode,
              copyValue: _install.activationCode,
            ),
            if (apn != null && apn.isNotEmpty)
              EsimCopyRow(
                label: et('esim.install.apn', 'APN'),
                shown: apn,
                copyValue: apn,
              ),
            // Полная строка LPA — её часто просят Android при ручном вводе.
            EsimCopyRow(
              label: 'LPA',
              shown: _install.lpa,
              copyValue: _install.lpa,
              last: true,
            ),
          ],
        ),
      ),
      if (Platform.isAndroid) ...[
        const SizedBox(height: 16),
        FGhostButton(
          label: et('esim.install.open_settings', 'SIM ayarlarını aç'),
          icon: PhosphorIconsBold.gear,
          onTap: _openSettings,
        ),
      ],
    ];
  }

  Future<void> _saveQr() async {
    setState(() => _saving = true);
    try {
      final painter = QrPainter(
        data: _install.qrPayload,
        version: QrVersions.auto,
        gapless: true,
        errorCorrectionLevel: QrErrorCorrectLevel.M,
      );
      final data = await painter.toImageData(600);
      if (data == null) throw 'render';
      final bytes = data.buffer.asUint8List();
      // gal сам запросит разрешение на фото и бросит, если отказано.
      await Gal.putImageBytes(bytes, name: 'wawatair-esim-qr');
      if (mounted) {
        fToast(context, et('esim.install.copied', 'Kopyalandı'));
      }
    } catch (_) {
      // отрисовка не удалась — у пользователя остаётся QR на экране
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _openSettings() async {
    try {
      await _channel.invokeMethod('openSimSettings');
    } catch (_) {}
  }
}
