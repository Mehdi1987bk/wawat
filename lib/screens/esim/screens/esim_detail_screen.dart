import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../presentation/resourses/theme_colors.dart';
import '../../flight/ui/flight_states.dart';
import '../../flight/ui/flight_tokens.dart';
import '../../flight/ui/flight_widgets.dart';
import '../data/esim_models.dart';
import '../esim_api.dart';
import '../esim_format.dart';
import '../esim_nav.dart';
import '../esim_text.dart';
import '../ui/esim_widgets.dart';
import 'esim_topup_screen.dart';

/// Экран 15 / 16 — остаток и срок eSIM, «мало осталось» / «закончилось».
class EsimDetailScreen extends StatefulWidget {
  const EsimDetailScreen({super.key, required this.esimId});

  final String esimId;

  @override
  State<EsimDetailScreen> createState() => _EsimDetailScreenState();
}

class _EsimDetailScreenState extends State<EsimDetailScreen> {
  final _api = EsimApi();
  bool _loading = true;
  EsimApiError? _error;
  Esim? _esim;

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
      final e = await _api.myEsim(widget.esimId);
      if (!mounted) return;
      setState(() {
        _esim = e;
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
    final e = _esim;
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
          e == null
              ? ''
              : '${e.destination.name} · ${e.plan.dataLabel}',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: cText(d),
          ),
        ),
        actions: [
          IconButton(
            icon: Icon(PhosphorIconsBold.question, color: cText3(d)),
            onPressed: _showHelp,
          ),
        ],
      ),
      body: _loading
          ? const Padding(
              padding: EdgeInsets.all(16),
              child: FCardSkeleton(rows: 5),
            )
          : _error != null
              ? Center(child: EsimErrorView(error: _error!, onRetry: _load))
              : RefreshIndicator(onRefresh: _load, child: _content(d, e!)),
    );
  }

  Widget _content(bool d, Esim e) {
    final daily = e.plan.isDaily && e.daily != null;
    final ({String value, String unit}) center = daily
        ? _split(e.daily!.remainingTodayBytes)
        : _split(e.usage.remainingBytes);
    final fraction = daily
        ? (1 - e.daily!.usedTodayFraction)
        : e.usage.remainingFraction;
    final ringColor = e.status == 'depleted'
        ? FT.bad(d)
        : (e.usage.low ? FT.warn(d) : FT.brand);
    final total = daily
        ? EsimFmt.data(e.daily!.limitBytes)
        : EsimFmt.data(e.usage.totalBytes);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        if (e.removedFromDevice) ...[
          EsimNoteBlock(
            icon: PhosphorIconsFill.simCard,
            tone: FTone.mute,
            text: et('esim.detail.removed',
                'Bu eSIM telefondan silinib. Yenidən quraşdırmaq olmur — yeni '
                'eSIM al.'),
          ),
          const SizedBox(height: 16),
        ],
        if (e.usage.low && e.status != 'depleted') ...[
          EsimNoteBlock(
            icon: PhosphorIconsFill.warning,
            tone: FTone.warn,
            title: et('esim.low.title', 'İnternet bitmək üzrədir'),
            text: et('esim.low.body',
                'Cəmi :remaining qalıb. Artır ki, bağlantı kəsilməsin.',
                {'remaining': EsimFmt.data(e.usage.remainingBytes)}),
            action: _lowTopupAction(d, e),
          ),
          const SizedBox(height: 16),
        ],
        if (e.status == 'depleted') ...[
          EsimNoteBlock(
            icon: PhosphorIconsFill.warningCircle,
            tone: FTone.bad,
            title: et('esim.depleted.title', 'İnternet bitib'),
            text: et('esim.depleted.body',
                'Paketi artır, internet bir neçə dəqiqəyə bərpa olunacaq.'),
            action: _lowTopupAction(d, e),
          ),
          const SizedBox(height: 16),
        ],
        Center(
          child: EsimRing(
            fraction: fraction,
            color: ringColor,
            centerValue: center.value,
            centerUnit: center.unit,
            caption: et('esim.detail.left_of', 'qalıb · :total-dan',
                {'total': total}),
          ),
        ),
        if (daily) ...[
          const SizedBox(height: 10),
          Center(
            child: Text(
              e.daily!.day == null
                  ? et('esim.my.starts_on_connection',
                      'Müddət ilk qoşulmada başlayacaq')
                  : et('esim.my.daily_day',
                      'Gün :day / :days · limit hər gün yenilənir', {
                      'day': '${e.daily!.day}',
                      'days': '${e.daily!.days}',
                    }),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: cText3(d),
              ),
            ),
          ),
        ],
        const SizedBox(height: 20),
        _tiles(d, e),
        const SizedBox(height: 14),
        _updatedLine(d, e),
        const SizedBox(height: 16),
        _actions(d, e),
        if (e.usageDays.isNotEmpty) ...[
          const SizedBox(height: 20),
          _last7(d, e),
        ],
        const SizedBox(height: 16),
        _info(d, e),
        const SizedBox(height: 16),
        Center(
          child: TextButton(
            onPressed: _showHelp,
            child: Text(
              et('esim.detail.help', 'İnternet işləmir? Kömək al'),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: FT.brand600(d),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _lowTopupAction(bool d, Esim e) {
    if (!e.canTopUp) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FPrimaryButton(
          label: et('esim.home.topup', 'Paketi artır'),
          icon: PhosphorIconsBold.plus,
          onTap: () => EsimNav.push(context, EsimTopupScreen(esimId: e.id)),
        ),
        const SizedBox(height: 6),
        Text(
          et('esim.low.same_esim',
              'Eyni eSIM-ə əlavə olunur · yenidən quraşdırmaq lazım deyil'),
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: cText3(d),
          ),
        ),
      ],
    );
  }

  Widget _tiles(bool d, Esim e) {
    final daysLeft = e.validity.daysLeft;
    return FEqualRow(
      children: [
        Expanded(
          child: EsimStatTile(
            value: EsimFmt.data(e.usage.usedBytes),
            label: et('esim.detail.used', 'işlənib'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: EsimStatTile(
            value: daysLeft == null
                ? '—'
                : '$daysLeft ${et('esim.unit.days', 'gün')}',
            label: et('esim.detail.days_left', 'qalıb'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: EsimStatTile(
            value: e.statusLabel,
            label: et('esim.detail.status', 'status'),
          ),
        ),
      ],
    );
  }

  Widget _updatedLine(bool d, Esim e) => Column(
        children: [
          Text(
            et('esim.detail.updated', ':time yeniləndi',
                {'time': EsimFmt.ago(e.usage.updatedAt)}),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: cText3(d),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            et('esim.detail.usage_delay',
                'İstifadə məlumatı operatordan 2–3 saat gecikmə ilə gəlir'),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: cMuted(d),
            ),
          ),
        ],
      );

  Widget _actions(bool d, Esim e) {
    final canInstall = e.install != null && !e.removedFromDevice;
    final buttons = <Widget>[
      if (e.canTopUp)
        Expanded(
          child: FPrimaryButton(
            label: et('esim.detail.topup', 'Paketi artır'),
            icon: PhosphorIconsBold.plus,
            onTap: () => EsimNav.push(context, EsimTopupScreen(esimId: e.id)),
          ),
        ),
      if (canInstall)
        Expanded(
          child: FSecondaryButton(
            label: et('esim.detail.install', 'Quraşdırma'),
            icon: PhosphorIconsBold.downloadSimple,
            onTap: () => EsimNav.openInstall(context, e.id),
          ),
        ),
    ];
    if (buttons.isEmpty) return const SizedBox.shrink();
    final spaced = <Widget>[];
    for (var i = 0; i < buttons.length; i++) {
      if (i != 0) spaced.add(const SizedBox(width: 8));
      spaced.add(buttons[i]);
    }
    return Row(children: spaced);
  }

  Widget _last7(bool d, Esim e) {
    final days = e.usageDays;
    final maxBytes =
        days.map((x) => x.bytes).fold<int>(1, (a, b) => b > a ? b : a);
    return FCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FCardTitle(et('esim.detail.last7', 'Son 7 gün')),
          const SizedBox(height: 14),
          SizedBox(
            height: 92,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final day in days)
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Container(
                          height: (72 * (day.bytes / maxBytes)).clamp(3, 72),
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          decoration: BoxDecoration(
                            color: day.bytes == 0 ? cLine(d) : FT.brand,
                            borderRadius: FT.rSoft,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          EsimFmt.weekdayShort(day.date),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: cMuted(d),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _info(bool d, Esim e) {
    final op = e.network.operators.isNotEmpty ? e.network.operators.first : null;
    final network = op != null
        ? '${op.name} · ${op.network ?? e.network.network ?? ''}'
        : (e.network.network ?? '—');
    return FCard(
      child: Column(
        children: [
          FRow(et('esim.detail.network', 'Şəbəkə'), value: network),
          FRow(et('esim.detail.activated', 'Aktivləşib'),
              value: EsimFmt.dayMonthTime(e.validity.activatedAt)),
          FRow(et('esim.detail.expires', 'Bitir'),
              value: EsimFmt.dayMonthTime(e.validity.expiresAt)),
          FRow(
            et('esim.detail.iccid', 'ICCID'),
            valueWidget: InkWell(
              onTap: () {
                Clipboard.setData(ClipboardData(text: e.iccid));
                fToast(context, et('esim.install.copied', 'Kopyalandı'));
              },
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    EsimFmt.iccid(e.iccid),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: cText(d),
                      fontFamily: 'monospace',
                      fontFamilyFallback: const ['Menlo', 'Courier'],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(PhosphorIconsBold.copy, size: 14, color: FT.brand600(d)),
                ],
              ),
            ),
            last: true,
          ),
        ],
      ),
    );
  }

  ({String value, String unit}) _split(int bytes) {
    if (bytes >= EsimFmt.gb) {
      final g = bytes / EsimFmt.gb;
      final v = g >= 10 ? g.round().toString() : _trim1(g);
      return (value: v, unit: 'GB');
    }
    return (value: '${(bytes / EsimFmt.mb).round()}', unit: 'MB');
  }

  String _trim1(double v) {
    final s = v.toStringAsFixed(1);
    return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
  }

  void _showHelp() {
    final d = fDark(context);
    showEsimSheet(
      context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              et('esim.detail.help', 'İnternet işləmir? Kömək al'),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: cText(d),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              et('esim.detail.help_body',
                  '1. Ayarlar → Mobil rabitə: bu eSIM açıqdır? 2. "Data '
                  'rouminqi" açıqdır? 3. Mobil data üçün bu eSIM seçilib? '
                  '4. Telefonu söndürüb yandır. Kömək etməsə, dəstəyə yaz.'),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                height: 1.5,
                color: cText2(d),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FGhostButton(
                label: et('esim.failed.contact_support', 'Dəstəyə yaz'),
                icon: PhosphorIconsBold.envelope,
                onTap: () async {
                  final email =
                      EsimConfigStore.instance.value?.supportEmail;
                  Navigator.of(ctx).pop();
                  if (email == null) return;
                  final uri = Uri(scheme: 'mailto', path: email);
                  if (await canLaunchUrl(uri)) {
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
