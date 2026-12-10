import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/services.dart';

abstract final class EsimDevice {
  static const _channel = MethodChannel('az.buking.buking/esim_device');

  static bool? _supports;
  static bool _asked = false;

  static String? _marketingName;
  static String? _iosVersion;

  static Future<bool?> supportsEsim() async {
    if (_asked) return _supports;
    _asked = true;
    try {
      _supports = await _channel.invokeMethod<bool>('supportsEsim');
    } catch (_) {
      _supports = null;
    }
    return _supports;
  }

  static Future<String?> marketingName() async {
    if (_marketingName != null) return _marketingName;
    final info = DeviceInfoPlugin();
    try {
      if (Platform.isIOS) {
        final ios = await info.iosInfo;
        _iosVersion = ios.systemVersion;
        _marketingName = ios.utsname.machine.startsWith('x86') ||
                ios.utsname.machine == 'arm64'
            ? ios.name
            : ios.modelName;
      } else if (Platform.isAndroid) {
        final a = await info.androidInfo;
        _marketingName = a.model;
      }
    } catch (_) {}
    return _marketingName;
  }

  static Future<bool> supportsOneTap(String minVersion) async {
    if (!Platform.isIOS) return false;
    await marketingName();
    final v = _iosVersion;
    if (v == null) return false;
    return _atLeast(v, minVersion);
  }

  static bool _atLeast(String version, String min) {
    List<int> parse(String s) =>
        s.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final a = parse(version);
    final b = parse(min);
    for (var i = 0; i < b.length; i++) {
      final ai = i < a.length ? a[i] : 0;
      if (ai != b[i]) return ai > b[i];
    }
    return true;
  }
}
