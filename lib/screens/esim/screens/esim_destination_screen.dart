import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../presentation/resourses/theme_colors.dart';
import '../../flight/ui/flight_states.dart';
import '../../flight/ui/flight_tokens.dart';
import '../../flight/ui/flight_widgets.dart';
import '../data/esim_models.dart';
import '../esim_api.dart';
import '../esim_device.dart';
import '../esim_format.dart';
import '../esim_nav.dart';
import '../esim_text.dart';
import '../ui/esim_widgets.dart';
import 'esim_device_sheet.dart';
import 'esim_order_screen.dart';

/// Экраны 4/5/6 — направление: стандартные и посуточные пакеты страны, регион.
class EsimDestinationScreen extends StatefulWidget {
  const EsimDestinationScreen({super.key, required this.code});

  final String code;

  @override
  State<EsimDestinationScreen> createState() => _EsimDestinationScreenState();
}

class _EsimDestinationScreenState extends State<EsimDestinationScreen> {
  final _api = EsimApi();

  bool _loading = true;
  EsimApiError? _error;
  EsimDestinationDetail? _detail;

  int _tab = 0; // 0 — стандартные, 1 — посуточные
  String? _selectedStandardId;
  String? _selectedDailyId;
  int _days = 5;

  bool? _supportsEsim;

  @override
  void initState() {
    super.initState();
    _load();
    EsimDevice.supportsEsim().then((v) {
      if (mounted) setState(() => _supportsEsim = v);
    });
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final detail = await _api.destination(widget.code);
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _loading = false;
        _selectedStandardId = _defaultPick(detail.standard);
        _selectedDailyId = _defaultPick(detail.daily);
        _days = detail.dailyMax > 0 && detail.dailyMax < 5 ? detail.dailyMax : 5;
        if (_days < detail.dailyMin) _days = detail.dailyMin;
        if (detail.standard.isEmpty && detail.daily.isNotEmpty) _tab = 1;
      });
    } on EsimApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e;
      });
    }
  }

  /// По умолчанию — пакет с `badge = popular`, иначе первый.
  String? _defaultPick(List<EsimPackage> list) {
    if (list.isEmpty) return null;
    final popular = list.where((p) => p.badge == 'popular');
    return (popular.isNotEmpty ? popular.first : list.first).id;
  }

  @override
  Widget build(BuildContext context) {
    final d = fDark(context);
    final detail = _detail;
    return Scaffold(
      backgroundColor: cScreen(d),
      body: Column(
        children: [
          _hero(d, detail),
          if (_loading)
            const Expanded(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: FListSkeleton(rows: 4),
              ),
            )
          else if (_error != null)
            Expanded(child: _errorView(d))
          else if (detail != null)
            Expanded(child: _content(d, detail)),
        ],
      ),
      bottomNavigationBar:
          (!_loading && _error == null && detail != null) ? _bottom(d, detail) : null,
    );
  }

  Widget _errorView(bool d) => Center(
        child: EsimErrorView(
          error: _error!,
          onRetry: _load,
          notFoundTitle: et('esim.destination_not_found',
              'Bu istiqamət üçün hazırda paket yoxdur.'),
        ),
      );

  Widget _hero(bool d, EsimDestinationDetail? detail) => FSky(
        padding: const EdgeInsets.only(bottom: 16),
        child: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 4),
              FSkyHeader(
                title: detail?.name ?? '',
                onBack: () => Navigator.of(context).maybePop(),
              ),
              const SizedBox(height: 10),
              if (detail != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      _heroBadge(detail),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              detail.name,
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _heroSubtitle(detail),
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: FT.onHero(.72),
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
        ),
      );

  Widget _heroBadge(EsimDestinationDetail detail) {
    if (detail.isCountry && detail.flagEmoji != null) {
      return Container(
        height: 48,
        width: 48,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
            color: Colors.white, shape: BoxShape.circle),
        child: Text(detail.flagEmoji!, style: const TextStyle(fontSize: 26)),
      );
    }
    return Container(
      height: 48,
      width: 48,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .16),
        shape: BoxShape.circle,
      ),
      child: Icon(
        detail.type == EsimDestType.global
            ? PhosphorIconsFill.globe
            : PhosphorIconsFill.globeHemisphereEast,
        size: 24,
        color: Colors.white,
      ),
    );
  }

  String _heroSubtitle(EsimDestinationDetail detail) {
    if (!detail.isCountry) {
      return et('esim.region.countries', ':count ölkə · bir eSIM',
          {'count': '${detail.countryCount}'});
    }
    final base = [detail.operators, detail.network]
        .where((e) => e != null && e.isNotEmpty)
        .join(' ');
    if (detail.hotspot) {
      return '$base · ${et('esim.destination.hotspot', 'hotspot dəstəklənir')}';
    }
    return base;
  }

  Widget _content(bool d, EsimDestinationDetail detail) {
    final showSegments = detail.standard.isNotEmpty && detail.daily.isNotEmpty;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        if (!detail.isCountry) ...[
          _coverageRow(d, detail),
          const SizedBox(height: 16),
        ],
        if (showSegments) ...[
          FSegment(
            items: [
              et('esim.destination.tab_standard', 'Paketlər'),
              et('esim.destination.tab_daily', 'Gündəlik'),
            ],
            index: _tab,
            onChanged: (i) => setState(() => _tab = i),
          ),
          const SizedBox(height: 16),
        ],
        if (_tab == 0 && detail.standard.isNotEmpty)
          ..._standardBody(d, detail)
        else if (detail.daily.isNotEmpty)
          ..._dailyBody(d, detail),
      ],
    );
  }

  // ───────────────── стандартные пакеты (экран 4) ─────────────────

  List<Widget> _standardBody(bool d, EsimDestinationDetail detail) {
    final selected = detail.standard
        .firstWhere((p) => p.id == _selectedStandardId,
            orElse: () => detail.standard.first);
    return [
      for (final p in detail.standard) ...[
        _packageRow(d, p, p.id == _selectedStandardId,
            () => setState(() => _selectedStandardId = p.id)),
        const SizedBox(height: 10),
      ],
      const SizedBox(height: 6),
      _paramsCard(d, detail, selected),
      if (detail.ipNote && detail.ipCountryNames.isNotEmpty) ...[
        const SizedBox(height: 12),
        EsimNoteBlock(
          icon: PhosphorIconsFill.globeHemisphereEast,
          text: et('esim.info.ip_note',
              'İnternet :countries üzərindən işləyir: IP ünvanın xarici '
              'görünəcək. Bəzi yerli bank tətbiqləri bunu məhdudlaşdıra bilər.',
              {'countries': detail.ipCountryNames.join(', ')}),
        ),
      ],
    ];
  }

  Widget _packageRow(
      bool d, EsimPackage p, bool selected, VoidCallback onTap) {
    final hasBadge = p.badge != null;
    final row = FPickRow(
      selected: selected,
      onTap: onTap,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.dataLabel,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: cText(d),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _packageDaysLine(p),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: cText3(d),
                  ),
                ),
              ],
            ),
          ),
          Text(
            EsimFmt.money(p.price, currency: p.currency),
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: cText(d),
            ),
          ),
          const SizedBox(width: 12),
        ],
      ),
    );
    if (!hasBadge) return row;
    final isBest = p.badge == 'best_value';
    return Padding(
      padding: const EdgeInsets.only(top: 9),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          row,
          Positioned(
            left: 14,
            top: -9,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: isBest ? const Color(0xFF10B981) : FT.brand,
                borderRadius: FT.rPill,
              ),
              child: Text(
                isBest
                    ? et('esim.badge.best_value', 'Ən sərfəli')
                    : et('esim.badge.popular', 'Populyar'),
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: .2,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _packageDaysLine(EsimPackage p) {
    final days = et('esim.package.days', ':count gün',
        {'count': '${p.durationDays}'});
    if ((p.badge == 'popular' || p.badge == 'best_value') &&
        p.pricePerGb != null) {
      final perGb = et('esim.package.per_gb', '1 GB = :price',
          {'price': EsimFmt.money(p.pricePerGb!, currency: p.currency)});
      return '$days · $perGb';
    }
    return days;
  }

  Widget _paramsCard(bool d, EsimDestinationDetail detail, EsimPackage p) {
    final op = p.operators.isNotEmpty ? p.operators.first : null;
    final network = op != null
        ? '${op.name} · ${op.network ?? p.network ?? ''}'
        : (p.network ?? '');
    final starts = p.validityStarts == 'installation'
        ? et('esim.info.installation', 'quraşdırılanda')
        : et('esim.info.first_connection', 'ilk qoşulmada');
    return FCard(
      child: Column(
        children: [
          FRow(et('esim.info.network', 'Şəbəkə'), value: network),
          FRow(et('esim.info.validity_starts', 'Müddət başlayır'),
              value: starts),
          FRow(
            et('esim.info.topup', 'Paketi artırmaq'),
            value: p.topUp
                ? et('esim.info.topup_yes', 'mümkündür')
                : et('esim.info.topup_no', 'mümkün deyil'),
            valueColor: p.topUp ? FT.ok(d) : null,
          ),
          FRow(
            et('esim.info.calls_sms', 'Zəng və SMS'),
            value: et('esim.info.data_only', 'yalnız internet'),
            last: true,
          ),
        ],
      ),
    );
  }

  // ───────────────── посуточные пакеты (экран 5) ─────────────────

  List<Widget> _dailyBody(bool d, EsimDestinationDetail detail) {
    final selected = detail.daily.firstWhere((p) => p.id == _selectedDailyId,
        orElse: () => detail.daily.first);
    return [
      Text(
        et('esim.daily.intro',
            'Gündəlik paket qısa səfər üçündür: hər gün yeni limit, istədiyin '
            'qədər gün seç.'),
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          height: 1.45,
          color: cText2(d),
        ),
      ),
      const SizedBox(height: 14),
      for (final p in detail.daily) ...[
        _dailyRow(d, p, p.id == _selectedDailyId,
            () => setState(() => _selectedDailyId = p.id)),
        const SizedBox(height: 10),
      ],
      const SizedBox(height: 6),
      _daysCard(d, detail, selected),
    ];
  }

  Widget _dailyRow(bool d, EsimPackage p, bool selected, VoidCallback onTap) {
    final limit = p.daily;
    final String sub;
    if (limit == null) {
      sub = '';
    } else {
      switch (limit.limit) {
        case 'cutoff':
          sub = et('esim.daily.cutoff',
              'limit bitəndə gün sonuna qədər dayanır');
          break;
        case 'unlimited':
          sub = et('esim.daily.unlimited', 'limitsiz');
          break;
        default:
          sub = et('esim.daily.throttle', 'limit bitəndə sürət azalır (:speed)',
              {'speed': limit.throttleSpeed ?? ''});
      }
    }
    return FPickRow(
      selected: selected,
      onTap: onTap,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  et('esim.daily.per_day', ':volume / gün',
                      {'volume': p.dataLabel}),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: cText(d),
                  ),
                ),
                if (sub.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    sub,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: cText3(d),
                    ),
                  ),
                ],
              ],
            ),
          ),
          Text(
            EsimFmt.money(p.price, currency: p.currency),
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: cText(d),
            ),
          ),
          const SizedBox(width: 12),
        ],
      ),
    );
  }

  Widget _daysCard(bool d, EsimDestinationDetail detail, EsimPackage p) {
    final min = detail.dailyMin > 0 ? detail.dailyMin : 1;
    final max = detail.dailyMax > 0 ? detail.dailyMax : 30;
    return FCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FCardTitle(et('esim.daily.how_many_days', 'Neçə gün?')),
          const SizedBox(height: 12),
          EsimStepper(
            value: _days.clamp(min, max),
            min: min,
            max: max,
            onChanged: (v) => setState(() => _days = v),
          ),
          const SizedBox(height: 12),
          Center(
            child: Text(
              et('esim.daily.summary', ':volume / gün × :days gün',
                  {'volume': p.dataLabel, 'days': '$_days'}),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: cText3(d),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ───────────────── охват региона (экран 6) ─────────────────

  Widget _coverageRow(bool d, EsimDestinationDetail detail) => FListRow(
        icon: PhosphorIconsBold.mapPin,
        iconBackground: FT.brand50(d),
        iconColor: FT.brand600(d),
        title: et('esim.region.covered_title', 'Əhatə olunan ölkələr'),
        subtitle: et('esim.search.region_countries', ':count ölkə',
            {'count': '${detail.countryCount}'}),
        onTap: () => _showCoverage(detail),
      );

  void _showCoverage(EsimDestinationDetail detail) {
    final controller = TextEditingController();
    showEsimSheet(
      context,
      expand: true,
      builder: (ctx) => _CoverageSheet(
        detail: detail,
        controller: controller,
      ),
    );
  }

  // ───────────────── нижняя панель ─────────────────

  Widget? _bottom(bool d, EsimDestinationDetail detail) {
    final daily = _tab == 1 ||
        (detail.standard.isEmpty && detail.daily.isNotEmpty);
    final EsimPackage? pkg = daily
        ? _find(detail.daily, _selectedDailyId)
        : _find(detail.standard, _selectedStandardId);
    if (pkg == null) return null;
    final total = daily ? pkg.price * _days : pkg.price;
    final priceText = EsimFmt.money(total, currency: pkg.currency);

    Widget? above;
    if (daily) {
      above = EsimBottomNote(
        et('esim.daily.total_line', ':days gün × :price',
            {'days': '$_days', 'price': EsimFmt.money(pkg.price,
                currency: pkg.currency)}),
      );
    } else if (_supportsEsim == true) {
      above = GestureDetector(
        onTap: () => showEsimDeviceSheet(
          context,
          onContinue: () {
            Navigator.of(context).pop();
            _openOrder(pkg, daily);
          },
        ),
        child: RichText(
          textAlign: TextAlign.center,
          text: TextSpan(
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: cText3(d),
            ),
            children: [
              TextSpan(
                  text: et('esim.device_supported',
                      'Sənin cihazın eSIM dəstəkləyir')),
              const TextSpan(text: ' · '),
              TextSpan(
                text: et('esim.device_check', 'yoxla'),
                style: TextStyle(color: FT.brand600(d)),
              ),
            ],
          ),
        ),
      );
    }

    return EsimBottomBar(
      above: above,
      child: FPrimaryButton(
        label: et('esim.continue_price', 'Davam et · :price',
            {'price': priceText}),
        onTap: () => _continue(pkg, daily),
      ),
    );
  }

  EsimPackage? _find(List<EsimPackage> list, String? id) {
    for (final p in list) {
      if (p.id == id) return p;
    }
    return list.isEmpty ? null : list.first;
  }

  Future<void> _continue(EsimPackage pkg, bool daily) async {
    // Не поддерживает → сначала лист экрана 8 (покупку не блокируем).
    if (_supportsEsim == false) {
      showEsimDeviceSheet(
        context,
        onContinue: () {
          Navigator.of(context).pop();
          _openOrder(pkg, daily);
        },
      );
      return;
    }
    _openOrder(pkg, daily);
  }

  void _openOrder(EsimPackage pkg, bool daily) {
    final detail = _detail!;
    EsimNav.push(
      context,
      EsimOrderScreen(
        packageId: pkg.id,
        days: daily ? _days : null,
        destinationCode: widget.code,
        destinationName: detail.name,
        destType: detail.type,
        flagEmoji: detail.flagEmoji,
      ),
    );
  }
}

/// Лист охвата региона: поиск по странам + список.
class _CoverageSheet extends StatefulWidget {
  const _CoverageSheet({required this.detail, required this.controller});
  final EsimDestinationDetail detail;
  final TextEditingController controller;
  @override
  State<_CoverageSheet> createState() => _CoverageSheetState();
}

class _CoverageSheetState extends State<_CoverageSheet> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final d = fDark(context);
    final list = widget.detail.coverage
        .where((c) => c.name.toLowerCase().contains(_q.toLowerCase()))
        .toList();
    return SizedBox(
      height: MediaQuery.of(context).size.height * .78,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    et('esim.region.covered_title', 'Əhatə olunan ölkələr'),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: cText(d),
                    ),
                  ),
                ),
                FBadge('${widget.detail.countryCount}', tone: FTone.info),
              ],
            ),
            const SizedBox(height: 12),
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
                      controller: widget.controller,
                      onChanged: (v) => setState(() => _q = v.trim()),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: cText(d),
                      ),
                      decoration: InputDecoration(
                        isDense: true,
                        border: InputBorder.none,
                        contentPadding:
                            const EdgeInsets.symmetric(vertical: 12),
                        hintText:
                            et('esim.region.search_country', 'Ölkə axtar'),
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
            const SizedBox(height: 10),
            Expanded(
              child: ListView.separated(
                itemCount: list.length,
                separatorBuilder: (_, __) =>
                    Divider(height: 1, color: cLine(d)),
                itemBuilder: (_, i) {
                  final c = list[i];
                  final op = c.operators.isNotEmpty ? c.operators.first : null;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    child: Row(
                      children: [
                        EsimFlag(
                            type: EsimDestType.country,
                            flagEmoji: c.flagEmoji,
                            size: 34),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                c.name,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: cText(d),
                                ),
                              ),
                              if (op != null)
                                Text(
                                  '${op.name} · ${op.network ?? ''}',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: cMuted(d),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            SizedBox(
              width: double.infinity,
              child: FGhostButton(
                label: et('esim.close', 'Bağla'),
                onTap: () => Navigator.of(context).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
