import 'dart:async';

import 'package:flutter/widgets.dart';

/// Автообновление открытого экрана (§3): карточка рейса в воздухе и радар — не
/// чаще раза в 90 секунд, табло — не чаще раза в 60.
///
/// Тик пропускается, если приложение свёрнуто, поверх экрана открыт другой или
/// прошлый тик ещё не закончился: бюджет запросов на это не тратится.
mixin FAutoRefresh<T extends StatefulWidget> on State<T> {
  Timer? _autoRefresh;
  bool _ticking = false;

  void startAutoRefresh(Duration every, Future<void> Function() tick) {
    _autoRefresh?.cancel();
    _autoRefresh = Timer.periodic(every, (_) => _run(tick));
  }

  Future<void> _run(Future<void> Function() tick) async {
    if (!mounted || _ticking) return;
    final state = WidgetsBinding.instance.lifecycleState;
    if (state != null && state != AppLifecycleState.resumed) return;
    if (ModalRoute.of(context)?.isCurrent == false) return;
    _ticking = true;
    try {
      await tick();
    } catch (_) {
      // Фоновый тик ошибок не показывает: на экране остаётся то, что было.
    } finally {
      _ticking = false;
    }
  }

  @override
  void dispose() {
    _autoRefresh?.cancel();
    super.dispose();
  }
}
