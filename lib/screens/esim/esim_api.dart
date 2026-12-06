import 'dart:io';
import 'dart:math';

import 'package:dio/dio.dart';

import '../../data/cache/cache_manager.dart';
import '../../main.dart' show sl, baseUrl;
import 'data/esim_models.dart';

/// Ошибка eSIM по единому конверту (§2 гайда): `{ message, code, errors?,
/// retry_after? }`. `message` уже переведён сервером — его можно показывать как
/// есть; решения принимаются по `code` и HTTP-статусу.
class EsimApiError implements Exception {
  EsimApiError({
    required this.status,
    required this.code,
    required this.message,
    this.retryAfter,
    this.network = false,
  });

  final int? status;
  final String? code;
  final String message;
  final int? retryAfter;

  /// Нет связи/таймаут: по правилу приложения это предупреждение, не ошибка.
  final bool network;

  bool get isFeatureDisabled => code == 'FEATURE_DISABLED';
  bool get isPackageUnavailable => code == 'ESIM_PACKAGE_UNAVAILABLE';
  bool get isTopupUnavailable => code == 'ESIM_TOPUP_UNAVAILABLE';
  bool get isOrderNotPayable => code == 'ESIM_ORDER_NOT_PAYABLE';
  bool get isValidation => code == 'VALIDATION_ERROR' || status == 422;
  bool get isForbidden => code == 'FORBIDDEN';
  bool get isNotFound => status == 404 || code == 'NOT_FOUND';
  bool get isServiceUnavailable =>
      status == 503 || code == 'SERVICE_UNAVAILABLE';
  bool get isRateLimited => status == 429 || code == 'RATE_LIMITED';
  bool get isUnauthenticated => status == 401 || code == 'UNAUTHENTICATED';

  @override
  String toString() => 'EsimApiError($status, $code): $message';
}

/// Клиент eSIM поверх общего `Dio` (Bearer-токен и `Accept-Language`
/// подставляет перехватчик приложения). Для POST — заголовок
/// `Idempotency-Key` (§2): один ключ на одно нажатие, тот же при повторе.
class EsimApi {
  EsimApi([Dio? dio]) : _dio = dio ?? sl.get<Dio>();

  final Dio _dio;

  // ─── публичные эндпоинты ───

  Future<EsimConfig> config() async =>
      EsimConfig.fromJson(await _getData('/esim/config'));

  Future<EsimDevices> devices() async =>
      EsimDevices.fromJson(await _getData('/esim/devices'));

  Future<List<EsimDestination>> destinations({
    bool popular = false,
    String? type,
  }) async {
    final data = await _get('/esim/destinations', query: {
      if (popular) 'popular': '1',
      if (type != null) 'type': type,
    });
    return _listOf(data, EsimDestination.fromJson);
  }

  Future<({List<EsimDestination> countries, List<EsimDestination> regions})>
      search(String q, {CancelToken? cancel}) async {
    final data = await _get('/esim/search', query: {'q': q}, cancel: cancel);
    final map = _dataMap(data);
    return (
      countries: _listOf(map['countries'], EsimDestination.fromJson),
      regions: _listOf(map['regions'], EsimDestination.fromJson),
    );
  }

  Future<EsimDestinationDetail> destination(String code) async =>
      EsimDestinationDetail.fromJson(await _getData('/esim/destinations/$code'));

  Future<EsimTermsPage> termsPage(String slug) async =>
      EsimTermsPage.fromJson(await _getData('/pages/$slug'));

  // ─── заказ и оплата ───

  Future<EsimQuote> quote({
    required String packageId,
    int? days,
    String? promoCode,
    String? esimId,
  }) async {
    final data = await _post('/esim/orders/quote', body: {
      'package_id': packageId,
      'days': days,
      if (promoCode != null) 'promo_code': promoCode,
      if (esimId != null) 'esim_id': esimId,
    });
    return EsimQuote.fromJson(_dataMap(data));
  }

  Future<EsimOrder> createOrder({
    required String packageId,
    int? days,
    String? promoCode,
  }) async {
    final data = await _post(
      '/esim/orders',
      body: {
        'package_id': packageId,
        'days': days,
        if (promoCode != null) 'promo_code': promoCode,
      },
      idempotent: true,
    );
    return EsimOrder.fromJson(_dataMap(data));
  }

  Future<EsimOrder> pay(String orderId, {String? mockOutcome}) async {
    final data = await _post(
      '/esim/orders/$orderId/pay',
      body: {if (mockOutcome != null) 'mock_outcome': mockOutcome},
      idempotent: true,
    );
    return EsimOrder.fromJson(_dataMap(data));
  }

  Future<EsimOrder> order(String id) async =>
      EsimOrder.fromJson(_dataMap(await _get('/esim/orders/$id')));

  // ─── мои eSIM ───

  Future<({List<Esim> items, EsimCounts counts})> myEsims({
    String? status,
    int? limit,
  }) async {
    final res = await _getRaw('/esim/my', query: {
      if (status != null) 'status': status,
      if (limit != null) 'limit': '$limit',
    });
    final body = (res.data as Map).cast<String, dynamic>();
    final counts = EsimCounts.fromJson(
        ((body['meta'] as Map?)?['counts'] as Map?)?.cast<String, dynamic>());
    return (items: _listOf(body['data'], Esim.fromJson), counts: counts);
  }

  Future<Esim> myEsim(String id) async =>
      Esim.fromJson(_dataMap(await _get('/esim/my/$id')));

  Future<EsimTopups> topups(String id) async =>
      EsimTopups.fromJson(_dataMap(await _get('/esim/my/$id/topups')));

  Future<EsimOrder> createTopup(
    String id, {
    required String packageId,
    int? days,
    String? promoCode,
  }) async {
    final data = await _post(
      '/esim/my/$id/topups',
      body: {
        'package_id': packageId,
        'days': days,
        if (promoCode != null) 'promo_code': promoCode,
      },
      idempotent: true,
    );
    return EsimOrder.fromJson(_dataMap(data));
  }

  // ─── низкий уровень ───

  Future<Response<dynamic>> _getRaw(
    String path, {
    Map<String, String>? query,
    CancelToken? cancel,
  }) async {
    try {
      return await _dio.get<dynamic>(
        '$baseUrl$path',
        queryParameters: query,
        cancelToken: cancel,
      );
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<dynamic> _get(
    String path, {
    Map<String, String>? query,
    CancelToken? cancel,
  }) async =>
      (await _getRaw(path, query: query, cancel: cancel)).data;

  Future<Map<String, dynamic>> _getData(String path) async =>
      _dataMap(await _get(path));

  Future<dynamic> _post(
    String path, {
    Map<String, dynamic>? body,
    bool idempotent = false,
  }) async {
    try {
      final res = await _dio.post<dynamic>(
        '$baseUrl$path',
        data: body ?? const {},
        options: Options(
          headers: idempotent ? {'Idempotency-Key': newIdempotencyKey()} : null,
        ),
      );
      return res.data;
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Map<String, dynamic> _dataMap(dynamic data) {
    if (data is Map && data['data'] is Map) {
      return (data['data'] as Map).cast<String, dynamic>();
    }
    if (data is Map) return data.cast<String, dynamic>();
    return const {};
  }

  List<T> _listOf<T>(dynamic data, T Function(Map<String, dynamic>) f) {
    final list = data is Map ? data['data'] : data;
    if (list is! List) return const [];
    return list
        .whereType<Map>()
        .map((e) => f(e.cast<String, dynamic>()))
        .toList();
  }

  EsimApiError _mapError(DioException e) {
    if (_isNetwork(e)) {
      return EsimApiError(
        status: null,
        code: null,
        message: '',
        network: true,
      );
    }
    final data = e.response?.data;
    final map = data is Map ? data.cast<String, dynamic>() : const {};
    return EsimApiError(
      status: e.response?.statusCode,
      code: map['code']?.toString(),
      message: map['message']?.toString() ?? '',
      retryAfter: map['retry_after'] is num
          ? (map['retry_after'] as num).toInt()
          : int.tryParse('${map['retry_after']}'),
    );
  }

  bool _isNetwork(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionError:
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return true;
      case DioExceptionType.unknown:
        final cause = e.error;
        return cause is SocketException || cause is HttpException;
      default:
        return false;
    }
  }
}

/// UUID v4 для `Idempotency-Key` — без лишних зависимостей.
String newIdempotencyKey() {
  final r = Random.secure();
  final b = List<int>.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40; // версия 4
  b[8] = (b[8] & 0x3f) | 0x80; // вариант
  String h(int i) => b[i].toRadixString(16).padLeft(2, '0');
  final s = b.asMap().keys.map(h).join();
  return '${s.substring(0, 8)}-${s.substring(8, 12)}-${s.substring(12, 16)}'
      '-${s.substring(16, 20)}-${s.substring(20)}';
}

/// Кэш `/esim/config` на сессию (§8): читается при старте модуля и живёт до
/// перезапуска. Определяет, открыт ли магазин и параметры (курс, пределы дней).
class EsimConfigStore {
  EsimConfigStore._();
  static final EsimConfigStore instance = EsimConfigStore._();

  EsimConfig? _config;
  EsimConfig? get value => _config;

  Future<EsimConfig> ensure({bool force = false}) async {
    final cached = _config;
    if (cached != null && !force) return cached;
    final cfg = await EsimApi().config();
    _config = cfg;
    return cfg;
  }

  void clear() => _config = null;
}

/// Залогинен ли пользователь — «Мои eSIM» и заказы требуют токен.
Future<bool> esimSignedIn() async =>
    (await sl.get<CacheManager>().getAccessToken()) != null;
