import 'dart:async';

import 'package:flutter/widgets.dart';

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
