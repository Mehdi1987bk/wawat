import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../presentation/resourses/theme_colors.dart';
import '../../data/flight_error.dart';
import '../../data/flight_json.dart';
import '../../data/flight_repository.dart';
import '../../data/models/airport.dart';
import '../../data/models/flight_stats.dart';
import '../../flight_routes.dart';
import '../../flight_shell.dart';
import '../../flight_text.dart';
import '../../ui/flight_states.dart';
import '../../ui/flight_tokens.dart';
import '../../ui/flight_widgets.dart';
import 'airport_board_screen.dart';
import 'airport_feeds_screen.dart';

/// `airport/delays`, `delays-past`, `delays-period` и `delays-none` — один
/// экран с тремя режимами.
///
/// Ответ идёт от провайдера как есть, поля в camelCase: на каждой стороне
/// `medianDelay`, `delayIndex`, `numTotal`, `numQualifiedTotal`,
/// `numCancelled`. Разбивки «0–15 / 15–30 / 30–60 / 60+» в этом ответе
/// **нет** — она есть только в статистике рейса (`/flights/{number}/delays`),
/// поэтому в прототипе такие полосы нарисованы, а здесь их нет: выдумывать
/// проценты нельзя (§16).
///
/// Причины задержки (погода, ветер, METAR) в модуле тоже нет источника.
///
/// Окно — максимум 12 часов: сервер молча обрезает `to` до `from + 12 ч`, а
/// фактическое окно возвращает в `meta.from` / `meta.to`. Суток или недели
/// одним запросом не бывает — каждые 12 часов это отдельный запрос.
///
/// С окном приходит массив снимков с шагом 15 минут, и каждый снимок покрывает
/// два часа. «Keçmiş an» запрашивает момент − 15 минут … момент и показывает
/// последний снимок, «Dövr» строит график по всем.
///
/// `data: null` плюс `meta.unavailable_reason` — не ошибка, а спокойное
/// пустое состояние: по измерениям так отвечает GYD. Причина английская и на
/// экран не выводится.
class AirportDelaysScreen extends StatefulWidget {
  const AirportDelaysScreen({super.key, required this.code, this.airport});

  final String code;
  final Airport? airport;

  @override
  State<AirportDelaysScreen> createState() => _AirportDelaysScreenState();
}

enum _Mode { now, past, period }

class _AirportDelaysScreenState extends State<AirportDelaysScreen> {
  final _repo = FlightRepository.instance;

  _Mode _mode = _Mode.now;
  List<AirportDelays> _snapshots = const [];
  FlightError? _error;
  String? _stale;
  String? _windowFrom;
  String? _windowTo;
  bool _loading = true;

  late DateTime _moment = _localNow.subtract(const Duration(hours: 12));
  late DateTime _from = DateTime(_localNow.year, _localNow.month, _localNow.day, 6);
  late DateTime _to = DateTime(_localNow.year, _localNow.month, _localNow.day, 18);

  @override
  void initState() {
    super.initState();
    _load();
  }

  DateTime get _localNow {
    return jLocalWallClock(widget.airport?.localTime) ?? DateTime.now();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _error != null || !FlightRepository.isPullRefresh;
      _error = null;
    });
    try {
      final result = switch (_mode) {
        // Без параметров — текущий момент.
        _Mode.now => await _repo.airportDelays(widget.code),
        _Mode.past => await _repo.airportDelays(
            widget.code,
            from: fApiLocalWindow(
              _moment.subtract(const Duration(minutes: 15)),
            ),
            to: fApiLocalWindow(_moment),
          ),
        _Mode.period => await _repo.airportDelays(
            widget.code,
            from: fApiLocalWindow(_from),
            to: fApiLocalWindow(_to),
          ),
      };
      if (!mounted) return;
      setState(() {
        _snapshots = result.data ?? const [];
        _stale = fStaleLineText(result.meta, place: widget.code);
        _windowFrom = result.meta.from;
        _windowTo = result.meta.to;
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

  @override
  Widget build(BuildContext context) {
    return FlightScaffold(
      onRefresh: _load,
      title: ft('airport_delays_title', '{code} · Gecikmələr', {
        'code': widget.code,
      }),
      stale: _stale,
      hero: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FSegment(
              onHero: true,
              index: _Mode.values.indexOf(_mode),
              items: [
                ft('delays_mode_now', 'İndi'),
                ft('delays_mode_past', 'Keçmiş an'),
                ft('delays_mode_period', 'Dövr'),
              ],
              onChanged: (value) {
                final mode = _Mode.values[value];
                if (mode == _mode) return;
                setState(() {
                  _mode = mode;
                  _snapshots = const [];
                });
                _load();
              },
            ),
            const SizedBox(height: 12),
            ..._heroControls(),
          ],
        ),
      ),
      slivers: [
        FlightBody(children: _body()),
      ],
    );
  }

  List<Widget> _heroControls() {
    switch (_mode) {
      case _Mode.now:
        return [
          Text(
            [
              widget.airport?.summary.fullName ?? widget.airport?.summary.name,
              ft('delays_now_hint', 'indiki an'),
            ].whereType<String>().join(' · '),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: FT.onHero(.74),
            ),
          ),
        ];
      case _Mode.past:
        return [
          FHeroPickField(
            label: ft('delays_moment', 'Seçilmiş an'),
            value: fApiLocalWindow(_moment).replaceFirst('T', ' '),
            hint: ft('delays_moment_window', 'Bu andan əvvəlki 2 saat'),
            onTap: () => _pickMoment(),
          ),
        ];
      case _Mode.period:
        return [
          Row(
            children: [
              Expanded(
                child: FHeroPickField(
                  label: ft('board_filter_start', 'Başlanğıc'),
                  value: fApiLocalWindow(_from).replaceFirst('T', ' '),
                  onTap: () => _pickRange(start: true),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FHeroPickField(
                  label: ft('board_filter_end', 'Son'),
                  value: fApiLocalWindow(_to).replaceFirst('T', ' '),
                  onTap: () => _pickRange(start: false),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                PhosphorIconsBold.clock,
                size: 13,
                color: FT.onHero(.66),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  ft(
                    'delays_window_cap',
                    'Bir dəfəyə ən çox 12 saatlıq pəncərə',
                  ),
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: FT.onHero(.66),
                  ),
                ),
              ),
            ],
          ),
        ];
    }
  }

  List<Widget> _body() {
    if (_loading) return const [FCardSkeleton(rows: 4), FCardSkeleton(rows: 4)];
    if (_error != null) {
      return [
        FErrorView(
          error: _error!,
          onRetry: _load,
          onFeeds: _openFeeds,
        ),
      ];
    }
    if (_snapshots.isEmpty) return [_none()];
    if (_mode == _Mode.period) return _periodBody(_snapshots);
    // В режиме «сейчас» снимок один, в «Keçmiş an» нужен последний.
    final delays = _snapshots.last;
    // Пустое состояние — только когда тела нет совсем. Если сторона пришла,
    // но без измерения, правда звучит как «неизвестно», а не «задержек нет»:
    // `medianDelay` и `delayIndex` приходят лишь при `numQualifiedTotal > 0`,
    // и это основной случай, а не краевой.
    if (delays.departures == null && delays.arrivals == null) {
      return [_none()];
    }
    return [
      if (delays.departures != null)
        _sideCard(
          title: ft('airport_departures', 'Gedişlər'),
          side: delays.departures!,
        ),
      if (delays.arrivals != null)
        _sideCard(
          title: ft('airport_arrivals', 'Gəlişlər'),
          side: delays.arrivals!,
        ),
      _windowCard(delays.from, delays.to),
      _explainNote(),
    ];
  }

  FInfoNote _explainNote() => FInfoNote(
        ft(
          'delays_explain',
          'Gecikmə cədvəl saatı ilə faktiki saat arasındakı fərqdir. '
              '«Hesablamaya düşən» rəqəmi ümumi uçuş sayına nə qədər '
              'yaxındırsa, statistika o qədər etibarlıdır.',
        ),
      );

  List<Widget> _periodBody(List<AirportDelays> snapshots) {
    if (snapshots.every((item) => item.departures == null && item.arrivals == null)) {
      return [_none()];
    }
    return [
      _periodCard(
        title: ft('airport_departures', 'Gedişlər'),
        snapshots: snapshots,
        sideOf: (snapshot) => snapshot.departures,
      ),
      _periodCard(
        title: ft('airport_arrivals', 'Gəlişlər'),
        snapshots: snapshots,
        sideOf: (snapshot) => snapshot.arrivals,
      ),
      // Фактическое окно — из `meta`: сервер мог обрезать выбранное.
      _windowCard(
        _windowFrom ?? snapshots.first.to,
        _windowTo ?? snapshots.last.to,
      ),
      _explainNote(),
    ];
  }

  Widget _periodCard({
    required String title,
    required List<AirportDelays> snapshots,
    required DelaySide? Function(AirportDelays snapshot) sideOf,
  }) {
    final d = fDark(context);
    final totals = DelayPeriodTotals.of(snapshots, sideOf);
    final index = totals.peakIndex;
    return FCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FCardTitle(
            title,
            trailing: FBadge(
              _indexLabel(index),
              tone: _indexTone(index),
              fontSize: 9.5,
            ),
          ),
          if (totals.hasMeasurement)
            SizedBox(
              height: 120,
              width: double.infinity,
              child: CustomPaint(
                painter: _DelayChartPainter(
                  bars: [
                    for (final snapshot in snapshots)
                      _ChartBar(
                        minutes: sideOf(snapshot)?.medianDelay?.minutes,
                        color: _indexTone(sideOf(snapshot)?.delayIndex).fg(d),
                      ),
                  ],
                  labels: _axisLabels(snapshots),
                  line: cLine(d),
                  label: cText3(d),
                ),
              ),
            )
          else
            Text(
              ft('delays_period_no_data', 'Bu dövr üçün ölçülmüş məlumat yoxdur'),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: cText3(d),
              ),
            ),
          const SizedBox(height: 10),
          FRow(
            ft('delays_peak_median', 'Ən yüksək median'),
            value: _medianText(totals.peakMedian),
          ),
          FRow(
            ft('delays_peak_index', 'Ən yüksək indeks'),
            value: index == null ? '—' : '${index.toStringAsFixed(1)} / 5.0',
          ),
          FRow(
            ft('delays_total', 'Uçuş sayı'),
            value: totals.numTotal?.toString() ?? '—',
          ),
          FRow(
            ft('delays_qualified', 'Hesablamaya düşən'),
            value: totals.numQualifiedTotal?.toString() ?? '—',
          ),
          FRow(
            ft('delays_cancelled', 'Ləğv edilən'),
            value: totals.numCancelled?.toString() ?? '—',
            last: true,
          ),
        ],
      ),
    );
  }

  /// Первая, средняя и последняя метка оси — `to.local` снимка.
  List<String> _axisLabels(List<AirportDelays> snapshots) {
    final picks = {0, snapshots.length ~/ 2, snapshots.length - 1}.toList()
      ..sort();
    return [
      for (final i in picks) _wallClock(jLocalWallClock(snapshots[i].to)),
    ];
  }

  String _wallClock(DateTime? at) => at == null
      ? ''
      : '${at.hour.toString().padLeft(2, '0')}:'
          '${at.minute.toString().padLeft(2, '0')}';

  /// Отрицательная медиана значит «раньше расписания» — знак терять нельзя.
  String _medianText(DelaySpan? median) {
    if (median == null) return '—';
    final text = fMinutesShort(median.value.inMinutes);
    return median.isNegative ? '−$text' : text;
  }

  /// `delays-none`: источник не ведёт статистику по этому лиману. Текст
  /// провайдера (`unavailable_reason`) человеку не показываем — он
  /// английский и нужен поддержке.
  Widget _none() {
    return FStateBlock(
      icon: PhosphorIconsFill.chartLineDown,
      title: ft('delays_none_title', '{code} üçün gecikmə statistikası yoxdur', {
        'code': widget.code,
      }),
      message: ft(
        'delays_none_message',
        'Mənbə bu liman üçün gecikmə hesabı aparmır. Cədvəl, lövhə və zolaq '
            'məlumatı normal işləyir — yalnız bu statistika gəlmir.',
      ),
      actions: [
        FSecondaryButton(
          label: ft('delays_none_feeds', 'Data mənbələrinə bax'),
          icon: PhosphorIconsBold.pulse,
          onTap: _openFeeds,
        ),
        FSecondaryButton(
          label: ft('delays_none_board', 'Lövhəyə keç'),
          icon: PhosphorIconsBold.airplaneTakeoff,
          onTap: () => FlightNav.push(
            context,
            AirportBoardScreen(code: widget.code, airport: widget.airport),
          ),
        ),
      ],
    );
  }

  Widget _sideCard({required String title, required DelaySide side}) {
    final d = fDark(context);
    final index = side.delayIndex;
    final tone = _indexTone(index);
    return FCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FCardTitle(
            title,
            trailing: FBadge(_indexLabel(index), tone: tone, fontSize: 9.5),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                _medianText(side.medianDelay),
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  height: 1,
                  color: cText(d),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                ft('delays_median_small', 'median gecikmə'),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: cText3(d),
                ),
              ),
            ],
          ),
          if (index != null) ...[
            const SizedBox(height: 12),
            FBarRow(
              label: ft('delays_index', 'Gecikmə indeksi'),
              value: '${index.toStringAsFixed(1)} / 5.0',
              percent: (index / 5 * 100).clamp(0, 100).toDouble(),
              color: tone.fg(d),
              last: true,
            ),
          ],
          const SizedBox(height: 10),
          FRow(
            ft('delays_total', 'Uçuş sayı'),
            value: side.numTotal?.toString() ?? '—',
          ),
          FRow(
            ft('delays_qualified', 'Hesablamaya düşən'),
            value: side.numQualifiedTotal?.toString() ?? '—',
          ),
          FRow(
            ft('delays_cancelled', 'Ləğv edilən'),
            value: side.numCancelled?.toString() ?? '—',
            last: true,
          ),
        ],
      ),
    );
  }

  Widget _windowCard(String? from, String? to) {
    return FCard(
      child: FRow(
        ft('delays_window', 'Pəncərə'),
        value: _windowValue(from, to),
        last: true,
      ),
    );
  }

  /// Фактическое окно всегда берётся из ответа: сервер мог обрезать наше.
  /// Часы — аэропорта, поэтому смещение не применяется.
  String _windowValue(String? from, String? to) {
    if (from == null || to == null) {
      return ft('delays_window_now', 'indiki an');
    }
    final a = jLocalWallClock(from);
    final b = jLocalWallClock(to);
    if (a == null || b == null) return '$from → $to';
    final hours = b.difference(a).inMinutes / 60;
    return '${_wallClock(a)} → ${_wallClock(b)} · '
        '${ft('delays_window_hours', '{n} saat', {
          'n': hours.toStringAsFixed(hours % 1 == 0 ? 0 : 1),
        })}';
  }

  /// «Normal / Yüksək / Ciddi» — из `delayIndex`; своего слова в ответе нет.
  String _indexLabel(double? index) {
    if (index == null) return ft('delays_index_unknown', 'Bilinmir');
    if (index < 2) return ft('delays_index_normal', 'Normal');
    if (index < 3.5) return ft('delays_index_high', 'Yüksək');
    return ft('delays_index_severe', 'Ciddi');
  }

  FTone _indexTone(double? index) {
    if (index == null) return FTone.mute;
    if (index < 2) return FTone.ok;
    if (index < 3.5) return FTone.warn;
    return FTone.bad;
  }

  void _openFeeds() =>
      FlightNav.push(context, AirportFeedsScreen(code: widget.code));

  Future<void> _pickMoment() async {
    final picked = await _pickStamp(_moment);
    if (!mounted || picked == null) return;
    setState(() => _moment = picked);
    _load();
  }

  Future<void> _pickRange({required bool start}) async {
    final picked = await _pickStamp(start ? _from : _to);
    if (!mounted || picked == null) return;
    setState(() {
      if (start) {
        _from = picked;
        // Больше 12 часов сервер всё равно обрежет — не даём выбрать лишнее.
        if (!_to.isAfter(_from) ||
            _to.difference(_from) > const Duration(hours: 12)) {
          _to = _from.add(const Duration(hours: 12));
        }
      } else {
        _to = picked;
        if (_to.difference(_from) > const Duration(hours: 12)) {
          _from = _to.subtract(const Duration(hours: 12));
        }
      }
    });
    _load();
  }

  Future<DateTime?> _pickStamp(DateTime current) async {
    final date = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: _localNow.subtract(const Duration(days: 365)),
      lastDate: _localNow.add(const Duration(days: 2)),
    );
    if (!mounted || date == null) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current.hour, minute: current.minute),
    );
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }
}

class _ChartBar {
  const _ChartBar({required this.minutes, required this.color});

  /// `null` — у снимка нет измерения: столбика нет, а не нулевая задержка.
  final int? minutes;
  final Color color;
}

/// Медианная задержка по времени: высота — минуты (ниже нуля — раньше
/// расписания), цвет — `delayIndex` того же снимка.
class _DelayChartPainter extends CustomPainter {
  _DelayChartPainter({
    required this.bars,
    required this.labels,
    required this.line,
    required this.label,
  });

  final List<_ChartBar> bars;
  final List<String> labels;
  final Color line;
  final Color label;

  static const _axisHeight = 18.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (bars.isEmpty) return;
    final values = bars.map((bar) => bar.minutes).whereType<int>();
    final top = math.max(15, values.fold<int>(0, math.max));
    final bottom = values.fold<int>(0, math.min);
    final plot = size.height - _axisHeight;
    final perMinute = plot / (top - bottom);
    final zero = top * perMinute;

    final slot = size.width / bars.length;
    final width = math.max(1.5, slot * .68);
    for (var i = 0; i < bars.length; i++) {
      final minutes = bars[i].minutes;
      if (minutes == null) continue;
      final x = slot * i + (slot - width) / 2;
      // Нулевая медиана тоже измерение — оставляем ей тонкую черту.
      final height = math.max(2.0, minutes.abs() * perMinute);
      final y = minutes >= 0 ? zero - height : zero;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, y, width, height),
          const Radius.circular(1.5),
        ),
        Paint()..color = bars[i].color,
      );
    }

    canvas.drawLine(
      Offset(0, zero),
      Offset(size.width, zero),
      Paint()
        ..color = line
        ..strokeWidth = 1,
    );

    for (var i = 0; i < labels.length; i++) {
      final painter = TextPainter(
        text: TextSpan(
          text: labels[i],
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: label,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final dx = labels.length == 1
          ? 0.0
          : (size.width - painter.width) * i / (labels.length - 1);
      painter.paint(canvas, Offset(dx, size.height - 13));
    }
  }

  @override
  bool shouldRepaint(_DelayChartPainter old) =>
      old.bars != bars || old.labels != labels || old.line != line;
}
