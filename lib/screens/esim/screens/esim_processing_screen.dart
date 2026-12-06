import 'dart:async';

import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../presentation/resourses/theme_colors.dart';
import '../../flight/ui/flight_tokens.dart';
import '../../flight/ui/flight_widgets.dart';
import '../data/esim_models.dart';
import '../esim_api.dart';
import '../esim_nav.dart';
import '../esim_text.dart';
import '../ui/esim_widgets.dart';
import 'esim_failed_screen.dart';
import 'esim_my_screen.dart';
import 'esim_ready_screen.dart';

/// Сигнал экрану 7: оплата отклонена — показать лист ошибки оплаты.
const String kEsimPaymentFailed = 'payment_failed';

/// Экран 9 — «оплата принята, eSIM готовится». Опрашивает
/// `GET /esim/orders/{id}` (§9): каждые 2 с первые 60 с, затем каждые 10 с до
/// 5 мин. Решение об успехе — только по этому ответу, не по deep link.
class EsimProcessingScreen extends StatefulWidget {
  const EsimProcessingScreen({super.key, required this.orderId});

  final String orderId;

  @override
  State<EsimProcessingScreen> createState() => _EsimProcessingScreenState();
}

class _EsimProcessingScreenState extends State<EsimProcessingScreen>
    with WidgetsBindingObserver {
  final _api = EsimApi();
  Timer? _timer;
  final _started = DateTime.now();

  EsimOrder? _order;
  bool _slow = false; // >60 с без результата
  bool _done = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _poll();
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Таймер останавливается, когда экран не виден (§9).
    if (state == AppLifecycleState.resumed) {
      if (!_done) _poll();
    } else {
      _timer?.cancel();
    }
  }

  void _schedule() {
    _timer?.cancel();
    if (_done) return;
    final elapsed = DateTime.now().difference(_started);
    if (elapsed.inMinutes >= 5) {
      setState(() => _slow = true);
      return; // сервер доведёт заказ сам и пришлёт пуш
    }
    final interval = elapsed.inSeconds < 60
        ? const Duration(seconds: 2)
        : const Duration(seconds: 10);
    if (elapsed.inSeconds >= 60 && !_slow) setState(() => _slow = true);
    _timer = Timer(interval, _poll);
  }

  Future<void> _poll() async {
    try {
      final order = await _api.order(widget.orderId);
      if (!mounted || _done) return;
      setState(() => _order = order);
      if (_resolve(order)) return;
    } on EsimApiError {
      // Сетевую/временную ошибку просто переждём следующим тиком.
    }
    _schedule();
  }

  /// Возвращает `true`, если дошли до терминального статуса и ушли с экрана.
  bool _resolve(EsimOrder order) {
    switch (order.status) {
      case 'ready':
        _done = true;
        EsimNav.replace(context, EsimReadyScreen(order: order));
        return true;
      case 'failed':
        _done = true;
        EsimNav.replace(context, EsimFailedScreen(order: order));
        return true;
      case 'refunded':
        _done = true;
        if (order.failure != null) {
          EsimNav.replace(context, EsimFailedScreen(order: order));
        } else {
          EsimNav.replace(context, EsimRefundedScreen(order: order));
        }
        return true;
      case 'payment_failed':
        _done = true;
        Navigator.of(context).pop(kEsimPaymentFailed);
        return true;
      case 'pending_payment':
        // Банк ещё не подтвердил. Через 30 с — назад на экран 7 за новой
        // ссылкой оплаты (§9).
        if (DateTime.now().difference(_started).inSeconds > 30) {
          _done = true;
          Navigator.of(context).pop(kEsimPaymentFailed);
          return true;
        }
        return false;
      default:
        return false; // paid / processing — продолжаем ждать
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = fDark(context);
    final order = _order;
    final awaiting = order?.status == 'pending_payment';
    return Scaffold(
      backgroundColor: cScreen(d),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              const Center(
                child: SizedBox(
                  height: 48,
                  width: 48,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    valueColor: AlwaysStoppedAnimation(FT.brand),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                et('esim.processing.title', 'eSIM hazırlanır'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: cText(d),
                ),
              ),
              const SizedBox(height: 10),
              if (!awaiting)
                Center(
                  child: FBadge(
                    et('esim.processing.paid', 'Ödəniş qəbul olundu'),
                    tone: FTone.ok,
                    icon: PhosphorIconsFill.checkCircle,
                  ),
                ),
              const SizedBox(height: 14),
              Text(
                awaiting
                    ? et('esim.processing.awaiting_payment',
                        'Ödəniş yoxlanılır…')
                    : _slow
                        ? et('esim.processing.slow',
                            'Bir az uzun çəkir. Hazır olanda bildiriş göndərəcəyik.')
                        : et('esim.processing.body',
                            'eSIM-ini hazırlayırıq. Adətən bir neçə saniyə çəkir.'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  height: 1.45,
                  color: cText2(d),
                ),
              ),
              const SizedBox(height: 22),
              if (!awaiting) _steps(d, order?.progress),
              const Spacer(),
              if (_slow) ...[
                FSecondaryButton(
                  label: et('esim.home.my_esims', 'Mənim eSIM-lərim'),
                  icon: PhosphorIconsBold.simCard,
                  onTap: () => EsimNav.replace(context, const EsimMyScreen()),
                ),
                const SizedBox(height: 12),
              ],
              Text(
                et('esim.processing.background',
                    'Tətbiqi bağlasan da proses davam edir. Hazır olanda '
                    'bildiriş göndərəcəyik.'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  height: 1.4,
                  color: cMuted(d),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _steps(bool d, EsimProgress? p) {
    final paid = p?.paid ?? false;
    final provisioning = p?.provisioning ?? false;
    final ready = p?.ready ?? false;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: cCard(d),
        borderRadius: FT.rCard,
        border: Border.all(color: cLine(d)),
      ),
      child: Column(
        children: [
          EsimStepRow(
            number: 1,
            text: et('esim.processing.step_paid', 'Ödəniş təsdiqləndi'),
            done: paid,
          ),
          EsimStepRow(
            number: 2,
            text: et('esim.processing.step_profile', 'eSIM profili yaradılır'),
            done: ready,
            active: provisioning && !ready,
          ),
          EsimStepRow(
            number: 3,
            text: et('esim.processing.step_ready', 'Quraşdırmağa hazırdır'),
            done: ready,
          ),
        ],
      ),
    );
  }
}
