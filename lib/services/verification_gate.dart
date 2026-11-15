import 'dart:async';

import 'package:flutter/widgets.dart';

/// Значения `verification_status` — из `me` и из тела `403
/// VERIFICATION_REQUIRED`.
abstract final class VerificationStatus {
  static const verified = 'verified';
  static const none = 'none';
  static const pending = 'pending';
  static const processing = 'processing';
  static const awaitingPayment = 'awaiting_payment';
  static const rejected = 'rejected';

  static const _known = {
    verified,
    none,
    pending,
    processing,
    awaitingPayment,
    rejected,
  };

  /// Незнакомое или пустое значение — «не подавал»: шторка тогда ведёт
  /// на подачу документов, а это безопасный путь при любом статусе.
  static String normalize(Object? raw) {
    final value = raw?.toString().trim().toLowerCase() ?? '';
    return _known.contains(value) ? value : none;
  }

  static bool isUnderReview(String status) =>
      status == pending || status == processing;
}

/// Серверное правило «без верификации нельзя писать, публиковать и
/// заключать сделки» глазами приложения.
///
/// Источник правды — сервер. Состояние живёт только в памяти: его кладут
/// ответы `GET /auth/me`, login, register и `PATCH /profile` (через
/// [absorbResponse] в перехватчике) и тело `403 VERIFICATION_REQUIRED`
/// ([markRequired]). При возврате приложения на передний план `me`
/// перезапрашивается — правило могут включить в любой момент.
class VerificationGate extends ChangeNotifier with WidgetsBindingObserver {
  VerificationGate({
    Future<void> Function()? refreshMe,
    DateTime Function()? clock,
  })  : _refreshMe = refreshMe,
        _now = clock ?? DateTime.now;

  static final VerificationGate instance = VerificationGate();

  Future<void> Function()? _refreshMe;
  final DateTime Function() _now;

  bool _required = false;
  String _status = VerificationStatus.none;

  /// Правило включено и пользователь не верифицирован (`me.verification_required`).
  bool get required => _required;

  /// `me.verification_status`; при выключенном правиле может быть любым.
  String get status => _status;

  Future<void>? _refreshing;
  DateTime? _lastResumeRefresh;
  bool _attached = false;

  static const resumeRefreshGap = Duration(seconds: 15);

  /// Подключить обновление `me` при возврате на передний план.
  void attach({Future<void> Function()? refreshMe}) {
    if (refreshMe != null) _refreshMe = refreshMe;
    if (_attached) return;
    _attached = true;
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final now = _now();
    final last = _lastResumeRefresh;
    if (last != null && now.difference(last) < resumeRefreshGap) return;
    _lastResumeRefresh = now;
    unawaited(refresh());
  }

  /// Перезапросить `GET /auth/me`. Параллельные вызовы склеиваются в один.
  Future<void> refresh() {
    final running = _refreshing;
    if (running != null) return running;
    final refreshMe = _refreshMe;
    if (refreshMe == null) return Future<void>.value();
    final future = () async {
      try {
        await refreshMe();
      } catch (_) {
        // Гость, нет сети, 401 — состояние остаётся прежним.
      } finally {
        _refreshing = null;
      }
    }();
    _refreshing = future;
    return future;
  }

  /// Ответ сервера с текущим пользователем.
  ///
  /// `GET /auth/me`, login и register описывают пользователя целиком: нет
  /// полей — значит, правила для него нет. `PATCH /profile` и прочие
  /// ответы меняют состояние, только если поля в них есть.
  void absorbResponse(String method, String path, Object? body) {
    final upper = method.toUpperCase();
    final isMe = upper == 'GET' && path.endsWith('/auth/me');
    final isAuth = upper == 'POST' &&
        (path.endsWith('/auth/login') || path.endsWith('/auth/register'));
    final isProfile = upper == 'PATCH' && path.endsWith('/profile');
    if (!isMe && !isAuth && !isProfile) return;
    final user = _findUser(body);
    if (user == null) return;
    absorbUser(user, authoritative: isMe || isAuth);
  }

  void absorbUser(Map<dynamic, dynamic> user, {bool authoritative = true}) {
    if (user.containsKey('verification_required')) {
      final required = _bool(user['verification_required']);
      final rawStatus = user['verification_status'];
      _set(
        required,
        rawStatus == null
            ? (required ? VerificationStatus.none : _status)
            : VerificationStatus.normalize(rawStatus),
      );
      return;
    }
    if (authoritative) _set(false, _status);
  }

  /// Тело `403 VERIFICATION_REQUIRED`.
  void markRequired(Object? status) {
    _set(true, VerificationStatus.normalize(status));
  }

  /// Выход из аккаунта.
  void reset() => _set(false, VerificationStatus.none);

  void _set(bool required, String status) {
    if (_required == required && _status == status) return;
    _required = required;
    _status = status;
    notifyListeners();
  }

  static Map<dynamic, dynamic>? _findUser(Object? body) {
    if (body is! Map) return null;
    final data = body['data'];
    final candidates = <Object?>[
      if (data is Map) data['user'],
      body['user'],
      data,
      body,
    ];
    for (final candidate in candidates) {
      if (candidate is Map && candidate.containsKey('verification_required')) {
        return candidate;
      }
    }
    // Полей нет: для /auth/me это сам пользователь, для login — `data.user`.
    if (data is Map && data['user'] is Map) return data['user'] as Map;
    if (data is Map && data.containsKey('id')) return data;
    return null;
  }

  static bool _bool(Object? value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    final text = value?.toString().trim().toLowerCase();
    return text == 'true' || text == '1';
  }
}
