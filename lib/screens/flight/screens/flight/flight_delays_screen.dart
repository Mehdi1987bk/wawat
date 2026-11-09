import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../data/flight_error.dart';
import '../../data/flight_repository.dart';
import '../../data/models/flight_stats.dart';
import '../../flight_shell.dart';
import '../../flight_text.dart';
import '../../ui/flight_states.dart';
import '../../ui/flight_tokens.dart';
import '../../ui/flight_widgets.dart';

/// `flight/delays` — статистика задержек номера.
///
/// `GET /flights/{number}/delays` (§6.9) — отдельно по вылету и по прилёту:
/// медиана, персентили, группы, число учтённых рейсов и период наблюдения.
/// В каждом массиве по элементу на час расписания: берётся час этого рейса,
/// иначе — элемент с наибольшим числом рейсов.
class FlightDelaysScreen extends StatefulWidget {
  const FlightDelaysScreen({
    super.key,
    required this.number,
    required this.displayNumber,
    this.departureHourUtc,
    this.arrivalHourUtc,
  });

  final String number;
  final String displayNumber;

  /// Час вылета и прилёта этого рейса по расписанию, UTC.
  final int? departureHourUtc;
  final int? arrivalHourUtc;

  @override
  State<FlightDelaysScreen> createState() => _FlightDelaysScreenState();
}

class _FlightDelaysScreenState extends State<FlightDelaysScreen> {
  final _repo = FlightRepository.instance;

  FlightDelayReport? _report;
  int _side = 0;
  FlightError? _error;
  String? _stale;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _error != null || !FlightRepository.isPullRefresh;
      _error = null;
    });
    try {
      final result = await _repo.flightDelays(widget.number);
      if (!mounted) return;
      setState(() {
        _report = result.data;
        // Открываем ту сторону, по которой есть что показать.
        _side = _statsFor(0) == null && _statsFor(1) != null ? 1 : 0;
        _stale = fStaleLineText(result.meta);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = FlightError.from(e);
        _loading = false;
      });
    }
  }

  FlightDelayStats? _statsFor(int side) {
    final report = _report;
    if (report == null) return null;
    final stats = side == 0
        ? FlightDelayReport.pick(report.origins, widget.departureHourUtc)
        : FlightDelayReport.pick(report.destinations, widget.arrivalHourUtc);
    return stats == null || stats.isEmpty ? null : stats;
  }

  @override
  Widget build(BuildContext context) {
    return FlightScaffold(
      onRefresh: _load,
      title: ft('delays_title', 'Gecikmə statistikası'),
      subtitle: widget.displayNumber,
      hero: _report == null || _report!.isEmpty ? null : _hero(),
      stale: _stale,
      slivers: [
        FlightBody(children: _body(context)),
      ],
    );
  }

  Widget _hero() {
    final stats = _statsFor(_side);
    final median = stats?.medianDelay?.minutes;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FSegment(
            onHero: true,
            index: _side,
            items: [
              ft('delays_side_departure', 'Uçuş'),
              ft('delays_side_arrival', 'Eniş'),
            ],
            onChanged: (value) => setState(() => _side = value),
          ),
          if (median != null) ...[
            const SizedBox(height: 14),
            Text(
              ft('delays_median', 'MEDİAN GECİKMƏ'),
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: .6,
                color: FT.onHero(.6),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  median < 0 ? '−${median.abs()}' : '$median',
                  style: const TextStyle(
                    fontSize: 40,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    height: 1,
                    letterSpacing: -1,
                  ),
                ),
                const SizedBox(width: 6),
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    ft('unit_minute', 'dəqiqə'),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: FT.onHero(.7),
                    ),
                  ),
                ),
              ],
            ),
            if (stats?.numConsideredFlights != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  ft(
                    'delays_based_on',
                    '{n} uçuş əsasında hesablanıb',
                    {'n': '${stats!.numConsideredFlights}'},
                  ),
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: FT.onHero(.6),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  List<Widget> _body(BuildContext context) {
    if (_loading) return const [FCardSkeleton(rows: 4)];
    if (_error != null) {
      return [FErrorView(error: _error!, onRetry: _load)];
    }
    final stats = _statsFor(_side);
    if (stats == null) {
      return [
        FCalmEmpty(
          icon: PhosphorIconsFill.timer,
          title: ft('delays_empty', 'Statistika yoxdur'),
          message: ft(
            'delays_empty_message',
            'Bu nömrə üzrə ölçülmüş uçuş sayı statistika üçün azdır.',
          ),
        ),
      ];
    }

    return [
      if (stats.percentiles.isNotEmpty) _percentiles(context, stats),
      if (stats.brackets.isNotEmpty) _brackets(context, stats),
      FCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FRow(
              ft('delays_considered', 'Nəzərə alınan uçuş'),
              value: stats.numConsideredFlights == null
                  ? null
                  : '${stats.numConsideredFlights}',
            ),
            FRow(
              ft('delays_period', 'Müşahidə dövrü'),
              value: stats.fromUtc == null || stats.toUtc == null
                  ? null
                  : '${fDateStringShort(stats.fromUtc)} – '
                      '${fDateStringShort(stats.toUtc)}',
              last: true,
            ),
          ],
        ),
      ),
    ];
  }

  /// Провайдер присылает персентили через каждые пять пунктов; на экране
  /// только те, что объясняет подпись ниже.
  static const _shownPercentiles = <num>[50, 75, 90, 95];

  Widget _percentiles(BuildContext context, FlightDelayStats stats) {
    final d = fDark(context);
    final picked = stats.percentiles
        .where((item) => _shownPercentiles.contains(item.percentile))
        .toList(growable: false);
    final tiles =
        picked.isNotEmpty ? picked : stats.percentiles.take(4).toList();
    return FCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FCardTitle(ft('delays_percentiles', 'Persentillər')),
          const SizedBox(height: 4),
          FEqualRow(
            children: [
              for (var i = 0; i < tiles.length; i++) ...[
                if (i != 0) const SizedBox(width: 8),
                Expanded(child: _percentileTile(d, tiles[i])),
              ],
            ],
          ),
          const SizedBox(height: 11),
          FInfoNote(
            ft(
              'delays_percentiles_note',
              'P90 = 10 uçuşdan 9-u bu gecikmədən az gecikib. Yüksək P95 '
                  'nadir, amma uzun gecikmələri göstərir.',
            ),
          ),
        ],
      ),
    );
  }

  Widget _percentileTile(bool d, DelayPercentile percentile) {
    final minutes = percentile.delay?.minutes;
    final p = percentile.percentile;
    final color = p <= 50
        ? FT.ok(d)
        : (p <= 90 ? FT.warn(d) : FT.bad(d));
    return FMiniTile(
      label: percentile.label,
      value: minutes == null
          ? '—'
          : '$minutes ${ft('unit_min_short', 'dəq')}',
      valueColor: color,
    );
  }

  Widget _brackets(BuildContext context, FlightDelayStats stats) {
    final d = fDark(context);
    return FCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FCardTitle(ft('delays_brackets', 'Gecikmə qrupları')),
          const SizedBox(height: 8),
          for (var i = 0; i < stats.brackets.length; i++)
            _bracketRow(
              d,
              stats.brackets[i],
              last: i == stats.brackets.length - 1,
            ),
        ],
      ),
    );
  }

  Widget _bracketRow(
    bool d,
    DelayBracket bracket, {
    required bool last,
  }) {
    final flights = bracket.numFlights ?? 0;
    final percent = (bracket.share ?? 0) * 100;
    final from = bracket.from?.minutes;
    final color = from == null || from <= 15
        ? FT.ok(d)
        : (from < 60 ? FT.warn(d) : FT.bad(d));
    return FBarRow(
      label: bracket.range(ft('unit_min_short', 'dəq')),
      value: '${ft('delays_flights', '{n} uçuş', {'n': '$flights'})} · '
          '${percent.round()}%',
      percent: percent,
      color: color,
      last: last,
    );
  }
}
