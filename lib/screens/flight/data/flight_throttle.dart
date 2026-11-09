import 'dart:async';

/// Свой бюджет раздела (§3): **не больше 3 запросов одновременно и 3 в
/// секунду**, остальные ждут в очереди. Превышение сервер возвращает до
/// контроллера — ни данных, ни кэша, — поэтому дешевле не превышать вовсе.
///
/// Минутный потолок (45 авторизованному, 15 гостю) этим не контролируется:
/// его держат debounce поиска, 30-секундный кэш табло и карточки и запрет
/// опрашивать подписанный рейс.
class FlightThrottle {
  FlightThrottle({this.perSecond = 3, this.concurrent = 3});

  final int perSecond;
  final int concurrent;

  int _running = 0;
  final _waiters = <Completer<void>>[];

  final _sent = <DateTime>[];
  Future<void> _tail = Future<void>.value();

  /// Пропускает вызов, когда свободно одно из [concurrent] мест и не исчерпан
  /// лимит [perSecond]. Очередь честная: вызовы уходят в порядке прихода.
  Future<T> run<T>(Future<T> Function() action) {
    final slot = _tail.then((_) async {
      await _acquire();
      await _waitForSlot();
    });
    _tail = slot.catchError((_) {});
    return slot.then((_) async {
      try {
        return await action();
      } finally {
        _release();
      }
    });
  }

  Future<void> _acquire() async {
    if (_running < concurrent) {
      _running++;
      return;
    }
    final waiter = Completer<void>();
    _waiters.add(waiter);
    await waiter.future;
  }

  /// Место передаётся следующему напрямую, счётчик при этом не меняется.
  void _release() {
    if (_waiters.isEmpty) {
      _running--;
      return;
    }
    _waiters.removeAt(0).complete();
  }

  Future<void> _waitForSlot() async {
    while (true) {
      final now = DateTime.now();
      _sent.removeWhere((t) => now.difference(t).inMilliseconds >= 1000);
      if (_sent.length < perSecond) {
        _sent.add(now);
        return;
      }
      final oldest = _sent.first;
      final wait = 1000 - now.difference(oldest).inMilliseconds;
      await Future<void>.delayed(Duration(milliseconds: wait < 1 ? 1 : wait));
    }
  }
}
