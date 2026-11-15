import 'dart:async';

import 'package:buking/services/api_error.dart';
import 'package:buking/services/verification_gate.dart';
import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _me(Map<String, dynamic> fields) => {
      'data': {'id': 'U1', 'username': 'aysel', ...fields},
    };

void main() {
  group('VerificationGate', () {
    test('GET /auth/me с полями включает правило', () {
      final gate = VerificationGate();
      gate.absorbResponse('GET', '/api/v1/auth/me', _me({
        'verification_required': true,
        'verification_status': 'awaiting_payment',
      }));
      expect(gate.required, isTrue);
      expect(gate.status, VerificationStatus.awaitingPayment);
    });

    test('me без полей — правила нет (старый сервер / выключено)', () {
      final gate = VerificationGate()..markRequired('pending');
      gate.absorbResponse('GET', '/api/v1/auth/me', _me(const {}));
      expect(gate.required, isFalse);
    });

    test('login: пользователь лежит в data.user', () {
      final gate = VerificationGate();
      gate.absorbResponse('POST', '/api/v1/auth/login', {
        'data': {
          'token': 't',
          'user': {
            'id': 'U1',
            'verification_required': '1',
            'verification_status': 'rejected',
          },
        },
      });
      expect(gate.required, isTrue);
      expect(gate.status, VerificationStatus.rejected);
    });

    test('PATCH /profile без полей ничего не меняет', () {
      final gate = VerificationGate()..markRequired('none');
      gate.absorbResponse('PATCH', '/api/v1/profile', _me(const {}));
      expect(gate.required, isTrue);
    });

    test('прочие ответы не трогают состояние', () {
      final gate = VerificationGate()..markRequired('none');
      gate.absorbResponse('GET', '/api/v1/listings', {
        'data': {'id': 'L1', 'verification_required': false},
      });
      expect(gate.required, isTrue);
    });

    test('незнакомый статус — «не подавал»', () {
      final gate = VerificationGate()..markRequired('something_new');
      expect(gate.status, VerificationStatus.none);
      expect(VerificationStatus.isUnderReview('processing'), isTrue);
    });

    test('verified и выключенное правило снимают замок', () {
      final gate = VerificationGate()..markRequired('pending');
      var notified = 0;
      gate.addListener(() => notified++);
      gate.absorbResponse('GET', '/api/v1/auth/me', _me({
        'verification_required': false,
        'verification_status': 'verified',
      }));
      expect(gate.required, isFalse);
      expect(gate.status, VerificationStatus.verified);
      expect(notified, 1);
    });

    test('параллельные refresh — один запрос me', () async {
      var calls = 0;
      final done = Completer<void>();
      final gate = VerificationGate(refreshMe: () {
        calls++;
        return done.future;
      });
      final a = gate.refresh();
      final b = gate.refresh();
      done.complete();
      await Future.wait([a, b]);
      expect(calls, 1);
      await gate.refresh();
      expect(calls, 2);
    });

    test('ошибка me проглатывается, состояние прежнее', () async {
      final gate = VerificationGate(refreshMe: () async => throw 'offline')
        ..markRequired('none');
      await gate.refresh();
      expect(gate.required, isTrue);
    });

    test('возврат на передний план — не чаще раза в 15 секунд', () async {
      var now = DateTime(2026, 11, 15, 12);
      var calls = 0;
      final gate = VerificationGate(
        refreshMe: () async => calls++,
        clock: () => now,
      );
      gate.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await Future<void>.delayed(Duration.zero);
      gate.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await Future<void>.delayed(Duration.zero);
      expect(calls, 1);
      now = now.add(const Duration(seconds: 16));
      gate.didChangeAppLifecycleState(AppLifecycleState.paused);
      gate.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await Future<void>.delayed(Duration.zero);
      expect(calls, 2);
    });

    test('reset при выходе', () {
      final gate = VerificationGate()..markRequired('pending');
      gate.reset();
      expect(gate.required, isFalse);
      expect(gate.status, VerificationStatus.none);
    });
  });

  group('ApiError', () {
    DioException error(int status, Map<String, dynamic> body) => DioException(
          requestOptions: RequestOptions(path: '/x'),
          response: Response(
            requestOptions: RequestOptions(path: '/x'),
            statusCode: status,
            data: body,
          ),
        );

    test('403 VERIFICATION_REQUIRED — экрану молчать', () {
      final e = error(403, {
        'message': 'Hesabınızı təsdiqləyin.',
        'code': 'VERIFICATION_REQUIRED',
        'verification_status': 'none',
      });
      expect(isVerificationGateError(e), isTrue);
    });

    test('409 COUNTERPARTY_NOT_VERIFIED — обычный текст сервера', () {
      final e = error(409, {
        'message': 'Qarşı tərəf hələ verifikasiyadan keçməyib.',
        'code': 'COUNTERPARTY_NOT_VERIFIED',
      });
      expect(isVerificationGateError(e), isFalse);
      expect(ApiError.from(e).isCounterpartyNotVerified, isTrue);
      expect(errorMessage(e), 'Qarşı tərəf hələ verifikasiyadan keçməyib.');
    });

    test('EMAIL_NOT_VERIFIED — не шторка верификации', () {
      final e = error(403, {'code': 'EMAIL_NOT_VERIFIED'});
      expect(isVerificationGateError(e), isFalse);
    });
  });
}
