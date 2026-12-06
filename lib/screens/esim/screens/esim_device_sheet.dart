import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../presentation/resourses/theme_colors.dart';
import '../../flight/ui/flight_states.dart';
import '../../flight/ui/flight_tokens.dart';
import '../../flight/ui/flight_widgets.dart';
import '../data/esim_models.dart';
import '../esim_api.dart';
import '../esim_nav.dart';
import '../esim_text.dart';
import '../ui/esim_widgets.dart';

/// Экран 8 (лист) — «этот телефон может не поддерживать eSIM». Никогда не
/// блокирует покупку: кнопка «Yenə də davam et» ведёт дальше.
Future<void> showEsimDeviceSheet(
  BuildContext context, {
  required VoidCallback onContinue,
}) {
  return showEsimSheet(
    context,
    builder: (ctx) {
      final d = fDark(ctx);
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                height: 56,
                width: 56,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: FT.brand50(d),
                  borderRadius: FT.rIcon,
                ),
                child: Icon(PhosphorIconsFill.deviceMobileCamera,
                    size: 28, color: FT.brand600(d)),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              et('esim.device.title', 'Bu telefon eSIM dəstəkləməyə bilər'),
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: cText(d),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              et('esim.device.body',
                  'Almazdan əvvəl yoxla. eSIM quraşdırılmasa, pulu geri '
                  'qaytarırıq, amma bu bir neçə gün çəkə bilər.'),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                height: 1.45,
                color: cText2(d),
              ),
            ),
            const SizedBox(height: 14),
            EsimStepRow(
                number: 1,
                text: et('esim.device.step1', 'Telefonda *#06# yığ')),
            EsimStepRow(
                number: 2,
                text: et('esim.device.step2',
                    'Ekranda EID nömrəsi varsa, eSIM dəstəklənir')),
            EsimStepRow(
                number: 3,
                text: et('esim.device.step3',
                    'Telefon operatora kilidli olmamalıdır')),
            const SizedBox(height: 10),
            FGhostButton(
              label: et('esim.device.list', 'Dəstəklənən telefonların siyahısı'),
              icon: PhosphorIconsBold.listMagnifyingGlass,
              onTap: () => EsimNav.push(ctx, const EsimDevicesScreen()),
            ),
            const SizedBox(height: 10),
            FPrimaryButton(
              label: et('esim.device.continue_anyway', 'Yenə də davam et'),
              onTap: onContinue,
            ),
          ],
        ),
      );
    },
  );
}

/// Экран списка поддерживаемых устройств — `GET /esim/devices`.
class EsimDevicesScreen extends StatefulWidget {
  const EsimDevicesScreen({super.key});

  @override
  State<EsimDevicesScreen> createState() => _EsimDevicesScreenState();
}

class _EsimDevicesScreenState extends State<EsimDevicesScreen> {
  final _api = EsimApi();
  bool _loading = true;
  EsimApiError? _error;
  EsimDevices? _devices;
  String _q = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final devices = await _api.devices();
      if (!mounted) return;
      setState(() {
        _devices = devices;
        _loading = false;
      });
    } on EsimApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e;
      });
    }
  }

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
          et('esim.devices.title', 'Dəstəklənən telefonlar'),
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: cText(d),
          ),
        ),
      ),
      body: _loading
          ? const Padding(
              padding: EdgeInsets.all(16),
              child: FListSkeleton(rows: 5),
            )
          : _error != null
              ? Center(child: EsimErrorView(error: _error!, onRetry: _load))
              : _body(d, _devices!),
    );
  }

  Widget _body(bool d, EsimDevices devices) {
    final q = _q.toLowerCase();
    final brands = devices.brands
        .map((b) => (
              b,
              q.isEmpty
                  ? b.models
                  : b.models
                      .where((m) => m.toLowerCase().contains(q))
                      .toList(),
            ))
        .where((e) => e.$2.isNotEmpty || q.isEmpty)
        .toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: cFill(d),
            borderRadius: FT.rField,
            border: Border.all(color: cLine(d)),
          ),
          child: Row(
            children: [
              Icon(PhosphorIconsBold.magnifyingGlass,
                  size: 16, color: cMuted(d)),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  onChanged: (v) => setState(() => _q = v.trim()),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: cText(d),
                  ),
                  decoration: InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    hintText: et('esim.devices.search', 'Model axtar'),
                    hintStyle: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: cMuted(d),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        for (final entry in brands) ...[
          _brandCard(d, entry.$1, entry.$2),
          const SizedBox(height: 12),
        ],
        if (devices.checkHint != null) ...[
          EsimNoteBlock(
            icon: PhosphorIconsFill.info,
            tone: FTone.info,
            text: devices.checkHint!,
          ),
          const SizedBox(height: 10),
        ],
        if (devices.disclaimer != null)
          EsimBottomNote(devices.disclaimer!, center: false),
      ],
    );
  }

  Widget _brandCard(bool d, EsimDeviceBrand brand, List<String> models) =>
      FCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FCardTitle(brand.brand),
            const SizedBox(height: 8),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                for (final m in models)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: cFill(d),
                      borderRadius: FT.rPill,
                      border: Border.all(color: cLine(d)),
                    ),
                    child: Text(
                      m,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: cText2(d),
                      ),
                    ),
                  ),
              ],
            ),
            if (brand.note != null) ...[
              const SizedBox(height: 10),
              Text(
                brand.note!,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  height: 1.4,
                  color: cMuted(d),
                ),
              ),
            ],
          ],
        ),
      );
}
