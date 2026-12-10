import 'package:flutter/material.dart';

import '../../../data/cache/cache_manager.dart';
import '../../../main.dart';
import '../../home/tabs/home_tab/widget/auth_modal_utils.dart';

abstract final class FlightAuth {
  static Future<bool> signedIn() async {
    final token = await sl.get<CacheManager>().getToken();
    return token != null && token.isNotEmpty;
  }

  static void present(BuildContext context, {VoidCallback? onDone}) {
    AuthModalUtils.showAuthRequiredModal(
      context,
      onLoginSuccess: onDone,
      onRegisterSuccess: onDone,
    );
  }
}
