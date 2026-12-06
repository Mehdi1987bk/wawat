import 'dart:async';

import 'package:dio/dio.dart';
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

/// Экран 3 — поиск по направлениям. С 2 символов, debounce 300 мс, предыдущий
/// запрос отменяется.
class EsimSearchScreen extends StatefulWidget {
  const EsimSearchScreen({super.key});

  @override
  State<EsimSearchScreen> createState() => _EsimSearchScreenState();
}

class _EsimSearchScreenState extends State<EsimSearchScreen> {
  final _api = EsimApi();
  final _controller = TextEditingController();
  Timer? _debounce;
  CancelToken? _cancel;

  String _query = '';
  bool _loading = false;
  List<EsimDestination> _countries = const [];
  List<EsimDestination> _regions = const [];

  @override
  void dispose() {
    _debounce?.cancel();
    _cancel?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    final q = value.trim();
    if (q.length < 2) {
      _cancel?.cancel();
      setState(() {
        _query = q;
        _loading = false;
        _countries = const [];
        _regions = const [];
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 300), () => _run(q));
  }

  Future<void> _run(String q) async {
    _cancel?.cancel();
    final cancel = CancelToken();
    _cancel = cancel;
    setState(() {
      _query = q;
      _loading = true;
    });
    try {
      final res = await _api.search(q, cancel: cancel);
      if (!mounted || cancel.isCancelled) return;
      setState(() {
        _loading = false;
        _countries = res.countries;
        _regions = res.regions;
      });
    } on EsimApiError {
      if (!mounted || cancel.isCancelled) return;
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = fDark(context);
    return Scaffold(
      backgroundColor: cScreen(d),
      body: SafeArea(
        child: Column(
          children: [
            _searchBar(d),
            Expanded(child: _results(d)),
          ],
        ),
      ),
    );
  }

  Widget _searchBar(bool d) => Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        decoration: BoxDecoration(
          color: cBar(d),
          border: Border(bottom: BorderSide(color: cLine(d))),
        ),
        child: Row(
          children: [
            InkWell(
              onTap: () => Navigator.of(context).maybePop(),
              borderRadius: FT.rPill,
              child: Container(
                height: 40,
                width: 40,
                alignment: Alignment.center,
                child: Icon(PhosphorIconsBold.arrowLeft,
                    size: 20, color: cText(d)),
              ),
            ),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: cFill(d),
                  borderRadius: FT.rField,
                  border: Border.all(color: cLine(d)),
                ),
                child: Row(
                  children: [
                    Icon(PhosphorIconsBold.magnifyingGlass,
                        size: 17, color: cMuted(d)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _controller,
                        autofocus: true,
                        onChanged: _onChanged,
                        cursorColor: FT.brand,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: cText(d),
                        ),
                        decoration: InputDecoration(
                          isDense: true,
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding:
                              const EdgeInsets.symmetric(vertical: 12),
                          hintText: et('esim.home.search_placeholder',
                              'Hara gedirsən? Ölkə və ya region'),
                          hintStyle: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: cMuted(d),
                          ),
                        ),
                      ),
                    ),
                    if (_controller.text.isNotEmpty)
                      InkWell(
                        onTap: () {
                          _controller.clear();
                          _onChanged('');
                        },
                        borderRadius: FT.rPill,
                        child: Icon(PhosphorIconsBold.x,
                            size: 16, color: cMuted(d)),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );

  Widget _results(bool d) {
    if (_query.length < 2) return const SizedBox.shrink();
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: FListSkeleton(rows: 5),
      );
    }
    if (_countries.isEmpty && _regions.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 24),
        child: FEmptyResult(
          icon: PhosphorIconsDuotone.magnifyingGlass,
          title: et('esim.search.empty_title', '":query" üzrə heç nə tapılmadı',
              {'query': _query}),
          message: et('esim.search.empty_body',
              'Ölkənin adını başqa cür yaz və ya region seç'),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        if (_countries.isNotEmpty) ...[
          FSectionTitle(et('esim.search.countries', 'Ölkələr')),
          ..._join(_countries.map(_countryRow)),
        ],
        if (_regions.isNotEmpty) ...[
          if (_countries.isNotEmpty) const SizedBox(height: 18),
          FSectionTitle(
              et('esim.search.regions_covering', 'Bu ölkəni əhatə edən regionlar')),
          ..._join(_regions.map(_regionRow)),
        ],
      ],
    );
  }

  List<Widget> _join(Iterable<Widget> rows) {
    final out = <Widget>[];
    var first = true;
    for (final r in rows) {
      if (!first) out.add(const SizedBox(height: 8));
      first = false;
      out.add(r);
    }
    return out;
  }

  Widget _countryRow(EsimDestination c) {
    final d = fDark(context);
    if (!c.available) {
      return _card(
        leading: EsimFlag(type: c.type, flagEmoji: c.flagEmoji),
        title: _plainTitle(c.name, d),
        subtitle: et('esim.search.unavailable', 'Hazırda paket yoxdur'),
        trailing: FBadge(et('esim.search.soon', 'Tezliklə'), tone: FTone.mute),
      );
    }
    final count = c.packageCount + c.dailyPackageCount;
    final subtitle =
        '${et('esim.search.packages_count', ':count paket', {'count': '$count'})}'
        ' · ${c.network ?? ''}';
    return _card(
      leading: EsimFlag(type: c.type, flagEmoji: c.flagEmoji),
      title: _highlight(c.name, d),
      subtitle: subtitle,
      trailing: c.minPrice == null
          ? null
          : Text(
              et('esim.price.from_inline', ':price-dan',
                  {'price': EsimFmt.money(c.minPrice!, currency: c.currency)}),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: cText(d),
              ),
            ),
      onTap: () => EsimNav.push(context, EsimDestinationScreen(code: c.code)),
    );
  }

  Widget _regionRow(EsimDestination r) {
    final d = fDark(context);
    final isGlobal = r.type == EsimDestType.global;
    final firstCountry = _countries.isNotEmpty ? _countries.first.name : '';
    final subtitle = isGlobal
        ? et('esim.search.global_hint', 'bir neçə ölkəyə səyahət üçün')
        : et('esim.search.region_includes', ':country daxil · bir eSIM ilə',
            {'country': firstCountry});
    final title =
        '${r.name} · ${et('esim.search.region_countries', ':count ölkə', {'count': '${r.countryCount}'})}';
    return _card(
      leading: EsimFlag(type: r.type, flagEmoji: r.flagEmoji),
      title: _plainTitle(title, d),
      subtitle: subtitle,
      onTap: () => EsimNav.push(context, EsimDestinationScreen(code: r.code)),
    );
  }

  /// Карточка-строка результата поиска с заголовком-виджетом (для подсветки).
  Widget _card({
    required Widget leading,
    required Widget title,
    required String subtitle,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    final d = fDark(context);
    final body = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          leading,
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                title,
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                    color: cMuted(d),
                  ),
                ),
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 10), trailing],
        ],
      ),
    );
    final decorated = Container(
      decoration: BoxDecoration(
        color: cCard(d),
        borderRadius: FT.rField,
        border: Border.all(color: cLine(d)),
        boxShadow: FT.cardShadow(d),
      ),
      child: body,
    );
    if (onTap == null) return decorated;
    return InkWell(onTap: onTap, borderRadius: FT.rField, child: decorated);
  }

  Widget _plainTitle(String name, bool d) => Text(
        name,
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          color: cText(d),
        ),
      );

  /// Подсветка совпавшей части названия, когда ввод — его подстрока.
  Widget _highlight(String name, bool d) {
    final q = _query.toLowerCase();
    final lower = name.toLowerCase();
    final at = lower.indexOf(q);
    final style = TextStyle(
      fontSize: 13.5,
      fontWeight: FontWeight.w700,
      color: cText(d),
    );
    if (at < 0) return _plainTitle(name, d); // перевод/транслит — без подсветки
    return RichText(
      text: TextSpan(
        style: style,
        children: [
          TextSpan(text: name.substring(0, at)),
          TextSpan(
            text: name.substring(at, at + q.length),
            style: style.copyWith(
              color: FT.brand600(d),
              backgroundColor: FT.brand50(d),
            ),
          ),
          TextSpan(text: name.substring(at + q.length)),
        ],
      ),
    );
  }
}
