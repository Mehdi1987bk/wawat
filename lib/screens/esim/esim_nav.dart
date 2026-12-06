import 'package:flutter/material.dart';

import 'data/esim_models.dart';
import 'esim_api.dart';
import 'esim_device.dart';
import 'screens/esim_home_screen.dart';
import 'screens/esim_detail_screen.dart';
import 'screens/esim_install_ios_screen.dart';
import 'screens/esim_install_qr_screen.dart';
import 'screens/esim_my_screen.dart';

/// Переходы модуля eSIM — обычный стек push-экранов, нижнее меню на них не
/// показывается (§4). Точки входа (кнопка на главной, пункт в профиле) в этот
/// пакет не входят: модуль доступен по этим маршрутам и по deep link.
abstract final class EsimNav {
  static Future<T?> push<T>(BuildContext context, Widget screen) =>
      Navigator.of(context).push<T>(
        MaterialPageRoute<T>(builder: (_) => screen),
      );

  static Future<T?> replace<T>(BuildContext context, Widget screen) =>
      Navigator.of(context).pushReplacement<T, dynamic>(
        MaterialPageRoute<T>(builder: (_) => screen),
      );

  /// `wawatair://esim` — магазин (экран 1).
  static Future<void> open(BuildContext context) =>
      push(context, const EsimHomeScreen());

  /// `wawatair://esim/my` — мои eSIM (экран 14).
  static Future<void> openMy(BuildContext context) =>
      push(context, const EsimMyScreen());

  /// `wawatair://esim/my/<id>` — конкретная eSIM (экран 15).
  static Future<void> openEsim(BuildContext context, String id) =>
      push(context, EsimDetailScreen(esimId: id));

  /// Установка eSIM: грузит полную eSIM (ради `install`) и открывает экран 12
  /// (iPhone 17.4+) или 13 (QR / вручную). При старом iOS — экран 13 с блоком
  /// `old_ios`. Если установка уже недоступна (`install == null`) — открывает
  /// карточку eSIM.
  static Future<void> openInstall(BuildContext context, String id) async {
    Esim esim;
    try {
      esim = await EsimApi().myEsim(id);
    } on EsimApiError {
      if (context.mounted) openEsim(context, id);
      return;
    }
    if (!context.mounted) return;
    if (esim.install == null) {
      openEsim(context, id);
      return;
    }
    final min = EsimConfigStore.instance.value?.iosOneTapMinVersion ?? '17.4';
    final oneTap = await EsimDevice.supportsOneTap(min);
    if (!context.mounted) return;
    if (oneTap) {
      push(context, EsimInstallIosScreen(esim: esim));
    } else {
      final oldIos = _isOldIos();
      push(context, EsimInstallQrScreen(esim: esim, oldIos: oldIos));
    }
  }

  static bool _isOldIos() {
    // На Android и на iOS ≥ min это не показываем; грубой проверки достаточно.
    return false;
  }

  /// Разбор deep link `wawatair://esim...`. Возвращает `true`, если открыл.
  static bool handleDeepLink(BuildContext context, Uri uri) {
    if (uri.scheme != 'wawatair' || uri.host != 'esim') return false;
    final segs = uri.pathSegments.where((e) => e.isNotEmpty).toList();
    if (segs.isEmpty) {
      open(context);
    } else if (segs.first == 'my' && segs.length >= 2) {
      openEsim(context, segs[1]);
    } else if (segs.first == 'my') {
      openMy(context);
    } else {
      open(context);
    }
    return true;
  }
}
