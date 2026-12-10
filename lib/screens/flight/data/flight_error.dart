import 'package:dio/dio.dart';

import '../../../services/api_error.dart';

class FlightError implements Exception {
  final ApiError api;

  final String? reason;

  final Duration? bodyRetryAfter;

  const FlightError(this.api, {this.reason, this.bodyRetryAfter});

  factory FlightError.from(Object error) {
    final api = ApiError.from(error);
    String? reason;
    Duration? retry;

    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map) {
        final errors = data['errors'];
        if (errors is Map) {
          final raw = errors['reason'];
          if (raw is List && raw.isNotEmpty) {
            reason = raw.first?.toString();
          } else if (raw != null) {
            reason = raw.toString();
          }
        }
        final seconds = data['retry_after'];
        final parsed = seconds is num
            ? seconds.round()
            : int.tryParse(seconds?.toString() ?? '');
        if (parsed != null && parsed > 0) retry = Duration(seconds: parsed);
      }
    }

    return FlightError(api, reason: reason, bodyRetryAfter: retry);
  }

  bool get isNotFound => api.code == 'NOT_FOUND' || api.statusCode == 404;

  bool get isValidation => api.isValidation;

  bool get isRateLimited => api.isRateLimited;

  bool get isServiceDown =>
      api.code == 'FLIGHT_DATA_UNAVAILABLE' || api.statusCode == 503;

  bool get isUnauthenticated => api.isUnauthenticated;

  bool get isNetwork => api.noConnection || api.timeout;

  Duration? get retryAfter => api.retryAfter ?? bodyRetryAfter;

  int get retrySeconds {
    final d = retryAfter;
    if (d == null) return 0;
    final s = d.inSeconds;
    return s < 0 ? 0 : s;
  }

  Map<String, String> get fieldErrors => api.fieldErrors;

  String display([String? fallback]) => api.display(fallback);

  @override
  String toString() =>
      'FlightError(${api.statusCode} ${api.code}: ${api.message})';
}
