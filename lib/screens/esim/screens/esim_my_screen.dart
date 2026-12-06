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
import 'esim_home_screen.dart';
import 'esim_topup_screen.dart';

/// Экран 14 / 18 — «Мои eSIM» по вкладкам + пустые состояния.
class EsimMyScreen extends StatefulWidget {
  const EsimMyScreen({super.key});

  @override
  State<EsimMyScreen> createState() => _EsimMyScreenState();
}

class _EsimMyScreenState extends State<EsimMyScreen> {
  final _api = EsimApi();

  bool _loading = true;
  EsimApiError? _error;
  List<Esim> _all = const [];
  EsimCounts _counts = const EsimCounts(active: 0, notInstalled: 0, expired: 0);
  String _tab = 'active';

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
      final res = await _api.myEsims();
      if (!mounted) return;
      setState(() {
        _all = res.items;
        _counts = res.counts;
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

  List<Esim> get _filtered => _all.where((e) => e.tab == _tab).toList();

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
          et('esim.my.title', 'Mənim eSIM-lərim'),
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
              child: FListSkeleton(rows: 4),
            )
          : _error != null
              ? Center(child: EsimErrorView(error: _error!, onRetry: _load))
              : _body(d),
    );
  }

  Widget _body(bool d) {
    final empty = _counts.total == 0;
    if (empty) return _emptyAll(d);
    return Column(
      children: [
        _tabs(d),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _load,
            child: _list(d),
          ),
        ),
      ],
    );
  }

  Widget _tabs(bool d) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: FSegment(
          items: [
            '${et('esim.my.tab_active', 'Aktiv')} · ${_counts.active}',
            '${et('esim.my.tab_not_installed', 'Quraşdırılmayıb')} · ${_counts.notInstalled}',
            '${et('esim.my.tab_expired', 'Bitib')} · ${_counts.expired}',
          ],
          index: const ['active', 'not_installed', 'expired'].indexOf(_tab),
          onChanged: (i) => setState(
              () => _tab = const ['active', 'not_installed', 'expired'][i]),
        ),
      );

  Widget _list(bool d) {
    final items = _filtered;
    if (items.isEmpty) {
      return ListView(
        children: [
          const SizedBox(height: 40),
          _emptyTab(d),
        ],
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, i) => _card(d, items[i]),
    );
  }

  Widget _card(bool d, Esim e) {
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
                      e.plan.isDaily
                          ? '${e.destination.name} · ${et('esim.daily.per_day', ':volume / gün', {
                              'volume': e.plan.dataLabel
                            })}'
                          : '${e.destination.name} · ${e.plan.dataLabel}',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: cText(d),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _subtitle(e),
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: cText3(d),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              _badge(d, e),
            ],
          ),
          ..._cardExtras(d, e),
        ],
      ),
    );
  }

  String _subtitle(Esim e) {
    switch (e.status) {
      case 'not_installed':
        return et('esim.my.install_within',
            'Quraşdırılmayıb · :days gün ərzində quraşdır',
            {'days': '${e.validity.installDaysLeft ?? ''}'});
      case 'expired':
      case 'canceled':
        return et('esim.my.ended_on', ':date tarixində bitib · :used işlənib', {
          'date': EsimFmt.dayMonth(e.validity.endedAt ?? e.validity.expiresAt),
          'used': EsimFmt.data(e.usage.usedBytes),
        });
      default:
        if (e.plan.isDaily) {
          return e.daily?.day == null
              ? et('esim.my.starts_on_connection',
                  'Müddət ilk qoşulmada başlayacaq')
              : et('esim.my.daily_day',
                  'Gün :day / :days · limit hər gün yenilənir', {
                  'day': '${e.daily!.day}',
                  'days': '${e.daily!.days}',
                });
        }
        if (e.validity.daysLeft == null) {
          return et('esim.my.starts_on_connection',
              'Müddət ilk qoşulmada başlayacaq');
        }
        return et('esim.my.days_left', ':days gün qalıb · :date tarixinədək', {
          'days': '${e.validity.daysLeft}',
          'date': EsimFmt.dayMonth(e.validity.expiresAt),
        });
    }
  }

  Widget _badge(bool d, Esim e) {
    switch (e.status) {
      case 'not_installed':
        return FBadge(et('esim.my.badge_new', 'YENİ'),
            tone: FTone.info, fontSize: 10);
      case 'depleted':
        return FBadge(et('esim.my.badge_depleted', 'İNTERNET BİTİB'),
            tone: FTone.bad, fontSize: 10);
      case 'suspended':
        return FBadge(et('esim.my.badge_suspended', 'DAYANDIRILIB'),
            tone: FTone.mute, fontSize: 10);
      case 'expired':
      case 'canceled':
        return FBadge(et('esim.my.badge_expired', 'BİTİB'),
            tone: FTone.mute, fontSize: 10);
      default:
        if (e.usage.low) {
          return FBadge(et('esim.my.badge_low', 'AZ QALIB'),
              tone: FTone.warn, fontSize: 10);
        }
        return FBadge(et('esim.my.badge_active', 'AKTİV'),
            tone: FTone.ok, fontSize: 10);
    }
  }

  List<Widget> _cardExtras(bool d, Esim e) {
    // Остаток + бар для активных; кнопки для отдельных статусов.
    if (e.status == 'active' || e.status == 'depleted') {
      final daily = e.plan.isDaily && e.daily != null;
      final label = daily
          ? et('esim.my.today_left', 'Bu gün qalıb')
          : et('esim.my.remaining', 'Qalıq');
      final remaining = daily
          ? EsimFmt.data(e.daily!.remainingTodayBytes)
          : EsimFmt.data(e.usage.remainingBytes);
      final total =
          daily ? EsimFmt.data(e.daily!.limitBytes) : e.plan.dataLabel;
      final fraction = daily
          ? (1 - e.daily!.usedTodayFraction)
          : e.usage.remainingFraction;
      return [
        const SizedBox(height: 14),
        Row(
          children: [
            Text(
              label,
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
          fraction: fraction,
          color: e.status == 'depleted'
              ? FT.bad(d)
              : (e.usage.low ? FT.warn(d) : FT.brand),
        ),
        if (e.status == 'depleted' && e.canTopUp) ...[
          const SizedBox(height: 12),
          FSecondaryButton(
            label: et('esim.home.topup', 'Paketi artır'),
            icon: PhosphorIconsBold.plus,
            onTap: () => EsimNav.push(context, EsimTopupScreen(esimId: e.id)),
          ),
        ],
      ];
    }
    if (e.status == 'not_installed') {
      return [
        const SizedBox(height: 12),
        FPrimaryButton(
          label: et('esim.my.install_now', 'İndi quraşdır'),
          icon: PhosphorIconsBold.downloadSimple,
          onTap: () => EsimNav.openInstall(context, e.id),
        ),
      ];
    }
    if (e.status == 'expired' || e.status == 'canceled') {
      return [
        const SizedBox(height: 12),
        FSecondaryButton(
          label: et('esim.my.buy_new', 'Yenisini al'),
          onTap: () => EsimNav.push(
            context,
            EsimDestinationScreen(code: e.destination.code),
          ),
        ),
        const SizedBox(height: 8),
        EsimBottomNote(
          et('esim.my.delete_hint', 'Köhnə eSIM-i telefonundan silə bilərsən'),
        ),
      ];
    }
    return const [];
  }

  Widget _emptyAll(bool d) => Center(
        child: FStateBlock(
          icon: PhosphorIconsFill.simCard,
          title: et('esim.my.empty_title', 'Hələ eSIM-in yoxdur'),
          message: et('esim.my.empty_body',
              'Səfərdən əvvəl al, çatan kimi internetin olsun.'),
          actions: [
            FPrimaryButton(
              label: et('esim.my.empty_cta', 'eSIM seç'),
              onTap: () => EsimNav.replace(context, const EsimHomeScreen()),
            ),
          ],
        ),
      );

  Widget _emptyTab(bool d) => FStateBlock(
        icon: PhosphorIconsFill.simCard,
        title: et('esim.my.empty_title', 'Hələ eSIM-in yoxdur'),
        message: et('esim.my.empty_body',
            'Səfərdən əvvəl al, çatan kimi internetin olsun.'),
      );
}
