import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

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
import 'esim_destination_screen.dart';
import 'esim_detail_screen.dart';
import 'esim_my_screen.dart';
import 'esim_search_screen.dart';
import 'esim_topup_screen.dart';

/// Экран 1 — главная eSIM (магазин). Экран 2 — её загрузка и ошибка.
class EsimHomeScreen extends StatefulWidget {
  const EsimHomeScreen({super.key});

  @override
  State<EsimHomeScreen> createState() => _EsimHomeScreenState();
}

enum _Tab { countries, regions, global }

class _EsimHomeScreenState extends State<EsimHomeScreen> {
  final _api = EsimApi();

  _Tab _tab = _Tab.countries;

  // Шапка видна сразу; грузится только содержимое под ней.
  bool _loading = true;
  EsimApiError? _error;

  Esim? _activeEsim;
  List<EsimDestination> _popular = const [];
  List<EsimDestination> _countries = const [];

  final _cache = <_Tab, List<EsimDestination>>{};
  final _cacheLoading = <_Tab, bool>{};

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
      final signedIn = await esimSignedIn();
      final results = await Future.wait([
        if (signedIn)
          _api.myEsims(status: 'active', limit: 1)
        else
          Future.value((items: <Esim>[], counts: const EsimCounts(
              active: 0, notInstalled: 0, expired: 0))),
        _api.destinations(popular: true),
        _api.destinations(type: 'country'),
      ]);
      final my = results[0] as ({List<Esim> items, EsimCounts counts});
      _activeEsim = my.items.isNotEmpty ? my.items.first : null;
      _popular = results[1] as List<EsimDestination>;
      _countries = results[2] as List<EsimDestination>;
      _cache[_Tab.countries] = _countries;
      if (!mounted) return;
      setState(() => _loading = false);
    } on EsimApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e;
      });
    }
  }

  Future<void> _loadTab(_Tab tab) async {
    if (tab == _Tab.countries || _cache.containsKey(tab) ||
        (_cacheLoading[tab] ?? false)) {
      return;
    }
    setState(() => _cacheLoading[tab] = true);
    try {
      final type = tab == _Tab.regions ? 'region' : 'global';
      final list = await _api.destinations(type: type);
      if (!mounted) return;
      setState(() {
        _cache[tab] = list;
        _cacheLoading[tab] = false;
      });
    } on EsimApiError {
      if (!mounted) return;
      setState(() => _cacheLoading[tab] = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = fDark(context);
    return Scaffold(
      backgroundColor: cScreen(d),
      body: Column(
        children: [
          _hero(d),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                children: _body(d),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _hero(bool d) => FSky(
        padding: const EdgeInsets.only(bottom: 18),
        child: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 4),
              FSkyHeader(
                title: et('esim.title', 'eSIM'),
                onBack: () => Navigator.of(context).maybePop(),
                actions: [
                  FSkyAction(
                    icon: PhosphorIconsBold.question,
                    onTap: _showHelp,
                  ),
                ],
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: SizedBox.shrink(),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${et('esim.home.hero_title', 'Səfərdə internet,')}\n'
                      '${et('esim.home.hero_title_2', 'SIM kart dəyişmədən')}',
                      style: const TextStyle(
                        fontSize: 24,
                        height: 1.2,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      et('esim.home.hero_subtitle',
                          '200+ ölkə · bir neçə dəqiqəyə quraşdırılır'),
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        height: 1.4,
                        color: FT.onHero(.72),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _searchButton(),
                  ],
                ),
              ),
            ],
          ),
        ),
      );

  Widget _searchButton() => InkWell(
        onTap: () => EsimNav.push(context, const EsimSearchScreen()),
        borderRadius: FT.rField,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .14),
            borderRadius: FT.rField,
            border: Border.all(color: Colors.white.withValues(alpha: .2)),
          ),
          child: Row(
            children: [
              Icon(PhosphorIconsBold.magnifyingGlass,
                  size: 17, color: FT.onHero(.7)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  et('esim.home.search_placeholder',
                      'Hara gedirsən? Ölkə və ya region'),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: FT.onHero(.72),
                  ),
                ),
              ),
            ],
          ),
        ),
      );

  List<Widget> _body(bool d) {
    if (_loading) {
      return const [
        FListSkeleton(rows: 2),
        SizedBox(height: 16),
        FListSkeleton(rows: 4),
      ];
    }
    if (_error != null) {
      // §4: закрытый магазин (403 FEATURE_DISABLED) — это не сбой сети.
      // Показываем «магазин закрыт», а не «проверь интернет», и без «Повторить».
      final disabled = _error!.isFeatureDisabled;
      return [
        Padding(
          padding: const EdgeInsets.only(top: 24),
          child: disabled
              ? FStateBlock(
                  icon: PhosphorIconsFill.storefront,
                  tone: FTone.info,
                  title: et('esim.disabled_title', 'eSIM mağazası bağlıdır'),
                  message:
                      et('esim.disabled', 'eSIM mağazası hazırda bağlıdır.'),
                )
              : FStateBlock(
                  icon: PhosphorIconsFill.wifiSlash,
                  tone: FTone.bad,
                  title:
                      et('esim.error.load_title', 'Paketləri yükləmək olmadı'),
                  message: et('esim.error.load_body',
                      'İnternet bağlantını yoxla və yenidən cəhd et.'),
                  actions: [
                    FPrimaryButton(
                      label: et('esim.error.retry', 'Yenidən cəhd et'),
                      icon: PhosphorIconsBold.arrowsClockwise,
                      onTap: _load,
                    ),
                  ],
                ),
        ),
      ];
    }

    return [
      if (_activeEsim != null) ...[
        _activeCard(d, _activeEsim!),
        const SizedBox(height: 16),
      ],
      _segments(),
      const SizedBox(height: 16),
      ..._tabBody(d),
      const SizedBox(height: 20),
      _howItWorks(d),
    ];
  }

  Widget _segments() => FSegment(
        items: [
          et('esim.tabs.countries', 'Ölkələr'),
          et('esim.tabs.regions', 'Regionlar'),
          et('esim.tabs.global', 'Qlobal'),
        ],
        index: _Tab.values.indexOf(_tab),
        onChanged: (i) {
          final tab = _Tab.values[i];
          setState(() => _tab = tab);
          _loadTab(tab);
        },
      );

  List<Widget> _tabBody(bool d) {
    if (_tab == _Tab.countries) {
      return [
        if (_popular.isNotEmpty) ...[
          FSectionTitle(et('esim.home.popular', 'Populyar istiqamətlər')),
          ..._destList(_popular),
          const SizedBox(height: 18),
        ],
        FSectionTitle(et('esim.home.all_countries', 'Bütün ölkələr')),
        ..._destList(_countries),
      ];
    }
    final list = _cache[_tab];
    if (list == null) return const [FListSkeleton(rows: 4)];
    return _destList(list);
  }

  List<Widget> _destList(List<EsimDestination> items) {
    final out = <Widget>[];
    for (var i = 0; i < items.length; i++) {
      if (i != 0) out.add(const SizedBox(height: 8));
      out.add(_destRow(items[i]));
    }
    return out;
  }

  Widget _destRow(EsimDestination dest) {
    final d = fDark(context);
    final String subtitle;
    if (dest.type == EsimDestType.country) {
      subtitle = dest.operators != null
          ? '${dest.operators} · ${dest.network ?? ''}'
          : (dest.network ?? '');
    } else {
      subtitle = et('esim.search.region_countries', ':count ölkə',
          {'count': '${dest.countryCount}'});
    }
    return FListRow(
      leading: EsimFlag(type: dest.type, flagEmoji: dest.flagEmoji),
      title: dest.name,
      subtitle: subtitle,
      trailing: _priceFrom(d, dest.minPrice, dest.currency),
      onTap: () => EsimNav.push(
        context,
        EsimDestinationScreen(code: dest.code),
      ),
    );
  }

  Widget _priceFrom(bool d, double? price, String currency) {
    if (price == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          et('esim.price.from_label', 'başlayır'),
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: cText3(d),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          EsimFmt.money(price, currency: currency),
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: cText(d),
          ),
        ),
      ],
    );
  }

  Widget _activeCard(bool d, Esim e) {
    final remaining = EsimFmt.data(e.usage.remainingBytes);
    final total = e.plan.dataLabel;
    final daysText = e.validity.daysLeft == null
        ? et('esim.my.starts_on_connection',
            'Müddət ilk qoşulmada başlayacaq')
        : et('esim.home.active_status', 'Aktiv · :days gün qalıb',
            {'days': '${e.validity.daysLeft}'});
    return FCard(
      onTap: () => EsimNav.push(context, EsimDetailScreen(esimId: e.id)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              EsimFlag(
                  type: e.destination.type, flagEmoji: e.destination.flagEmoji),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${e.destination.name} · ${e.plan.dataLabel}',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: cText(d),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      daysText,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: FT.ok(d),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Text(
                et('esim.home.remaining', 'Qalıq'),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: cText3(d),
                ),
              ),
              const Spacer(),
              Text(
                '$remaining / $total',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: cText(d),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          EsimBar(
            fraction: e.usage.remainingFraction,
            color: e.usage.low ? FT.warn(d) : FT.brand,
          ),
          const SizedBox(height: 14),
          // Кнопки друг под другом во всю ширину: «Mənim eSIM-lərim» в азер-
          // байджанском не влезает в половину строки рядом с «Paketi artır».
          if (e.canTopUp) ...[
            SizedBox(
              width: double.infinity,
              child: FSecondaryButton(
                label: et('esim.home.topup', 'Paketi artır'),
                icon: PhosphorIconsBold.plus,
                onTap: () =>
                    EsimNav.push(context, EsimTopupScreen(esimId: e.id)),
              ),
            ),
            const SizedBox(height: 8),
          ],
          SizedBox(
            width: double.infinity,
            child: FGhostButton(
              label: et('esim.home.my_esims', 'Mənim eSIM-lərim'),
              icon: PhosphorIconsBold.simCard,
              onTap: () => EsimNav.push(context, const EsimMyScreen()),
            ),
          ),
        ],
      ),
    );
  }

  Widget _howItWorks(bool d) => FCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FCardTitle(et('esim.home.how_title', 'Necə işləyir?')),
            const SizedBox(height: 10),
            _howStep(d, PhosphorIconsBold.globeHemisphereEast,
                et('esim.home.how_step1', 'Ölkəni və paketi seç')),
            _howStep(d, PhosphorIconsBold.creditCard,
                et('esim.home.how_step2', 'Kartla ödə')),
            _howStep(d, PhosphorIconsBold.downloadSimple,
                et('esim.home.how_step3', 'Bir toxunuşla quraşdır')),
          ],
        ),
      );

  Widget _howStep(bool d, IconData icon, String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            FIconChip(
              icon: icon,
              size: 36,
              iconSize: 18,
              background: FT.brand50(d),
              color: FT.brand600(d),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: cText(d),
                ),
              ),
            ),
          ],
        ),
      );

  void _showHelp() {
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
                color: cText(fDark(ctx)),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              et('esim.detail.help_body',
                  '1. Ayarlar → Mobil rabitə: bu eSIM açıqdır? '
                  '2. "Data rouminqi" açıqdır? 3. Mobil data üçün bu eSIM '
                  'seçilib? 4. Telefonu söndürüb yandır. Kömək etməsə, '
                  'dəstəyə yaz.'),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                height: 1.5,
                color: cText2(fDark(ctx)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
