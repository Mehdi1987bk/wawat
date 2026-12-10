import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'data/cache/cache_manager.dart';
import 'data/cache/data_cache_manager.dart';
import 'main.dart' show sl;
import 'presentation/resourses/wawat_dark.dart';
import 'screens/esim/esim_api.dart';
import 'screens/esim/esim_nav.dart';
import 'screens/esim/screens/esim_detail_screen.dart';
import 'screens/esim/screens/esim_destination_screen.dart';
import 'screens/esim/screens/esim_device_sheet.dart';
import 'screens/esim/screens/esim_my_screen.dart';
import 'screens/esim/screens/esim_terms_screen.dart';
import 'screens/esim/screens/esim_topup_screen.dart';

/// Модуль eSIM на выдуманных ответах — без сервера.
///
/// Зачем: магазин eSIM на боевом может быть выключен, а гость не видит «Мои
/// eSIM». Чтобы снять экраны с данными (пакеты, заказ, готовая eSIM, остаток,
/// пополнение), настоящий `Dio` подменяется адаптером, который отдаёт
/// заготовки по §7 гайда. Экраны, модели и форматирование — настоящие.
///
///     fvm flutter run -t lib/dev_esim.dart -d <симулятор>
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Боевое приложение инициализирует данные дат через GlobalMaterialLocalizations
  // (wawat_app.dart). У dev-харнесса таких делегатов нет, поэтому зовём вручную —
  // иначе DateFormat.MMMMd('az') из EsimFmt бросает LocaleDataException.
  await initializeDateFormatting();
  await Hive.initFlutter();

  final dio = Dio(BaseOptions(baseUrl: 'https://api.wawatair.com/api/v1'))
    ..httpClientAdapter = _FakeEsimServer();

  sl.registerLazySingleton<Dio>(() => dio);
  sl.registerLazySingleton<CacheManager>(() => DataCacheManager());
  await sl.get<CacheManager>().saveAccessToken('dev-token');

  // Прогреем конфиг магазина (курс, пределы дней, версия iOS).
  await EsimConfigStore.instance.ensure();

  runApp(const _DevEsimApp());
}

class _DevEsimApp extends StatefulWidget {
  const _DevEsimApp();
  @override
  State<_DevEsimApp> createState() => _DevEsimAppState();
}

class _DevEsimAppState extends State<_DevEsimApp> {
  bool _dark = false;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Wawat eSIM dev',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          brightness: Brightness.light,
          fontFamily: 'Instrument Sans',
          fontFamilyFallback: const ['Noto Sans'],
          scaffoldBackgroundColor: Colors.white,
          colorScheme: const ColorScheme.light(primary: Color(0xFF017BFE)),
          useMaterial3: true,
        ),
        darkTheme: ThemeData(
          brightness: Brightness.dark,
          fontFamily: 'Instrument Sans',
          fontFamilyFallback: const ['Noto Sans'],
          scaffoldBackgroundColor: WawatDark.bg,
          canvasColor: WawatDark.bg,
          colorScheme: const ColorScheme.dark(primary: Color(0xFF017BFE)),
          useMaterial3: true,
        ),
        themeMode: _dark ? ThemeMode.dark : ThemeMode.light,
        home: _DevHome(dark: _dark, onTheme: (v) => setState(() => _dark = v)),
      );
}

class _DevHome extends StatelessWidget {
  const _DevHome({required this.dark, required this.onTheme});
  final bool dark;
  final ValueChanged<bool> onTheme;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('eSIM — заглушки'),
        actions: [Switch(value: dark, onChanged: onTheme), const SizedBox(width: 8)],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Сервера нет: ответы выдуманы по §7 гайда. Экраны и '
              'модели — настоящие. Заказ открывает вебвью-оплату '
              '(example.com); «назад» = отмена, без «готовится».'),
          const SizedBox(height: 14),
          _go('1 · Магазин (главная)', () => EsimNav.open(context)),
          _go('4 · Страна TR (пакеты + посуточно + заказ)',
              () => EsimNav.push(context, const EsimDestinationScreen(code: 'TR'))),
          _go('6 · Регион «Avropa»',
              () => EsimNav.push(context, const EsimDestinationScreen(code: 'EU-42'))),
          _go('8 · Поддержка устройства (лист)',
              () => showEsimDeviceSheet(context, onContinue: () => Navigator.pop(context))),
          _go('14 · Мои eSIM', () => EsimNav.push(context, const EsimMyScreen())),
          _go('15 · eSIM: активная',
              () => EsimNav.push(context, const EsimDetailScreen(esimId: 'active'))),
          _go('16 · eSIM: мало осталось',
              () => EsimNav.push(context, const EsimDetailScreen(esimId: 'low'))),
          _go('15 · eSIM: посуточная',
              () => EsimNav.push(context, const EsimDetailScreen(esimId: 'daily'))),
          _go('17 · Пополнение',
              () => EsimNav.push(context, const EsimTopupScreen(esimId: 'active'))),
          _go('Условия продажи (markdown)',
              () => EsimNav.push(context, const EsimTermsScreen())),
        ],
      ),
    );
  }

  Widget _go(String label, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: FilledButton(onPressed: onTap, child: Text(label)),
      );
}

// ─────────────────────────── выдуманный сервер ───────────────────────────

String _iso(Duration offset) =>
    DateTime.now().toUtc().add(offset).toIso8601String().replaceFirst('Z', '+00:00');

const _gb = 1073741824;

Map<String, dynamic> _operator(String name, [String net = '5G']) =>
    {'name': name, 'network': net};

Map<String, dynamic> _destList(String code, String type, String name,
        String? flag, double? min, int cc,
        {String? operators, String net = '5G', bool popular = false,
        bool available = true, int pkg = 7, int daily = 4}) =>
    {
      'code': code,
      'type': type,
      'name': name,
      'flag_emoji': flag,
      'country_count': cc,
      'available': available,
      'min_price': min,
      'currency': 'USD',
      'package_count': pkg,
      'daily_package_count': daily,
      'network': net,
      'operators': operators,
      'popular': popular,
    };

Map<String, dynamic> _package(String id, String type, int bytes, String label,
        int days, double price,
        {String? badge, double? perGb, Map<String, dynamic>? daily}) =>
    {
      'id': id,
      'type': type,
      'data_bytes': bytes,
      'data_gb': bytes ~/ _gb,
      'data_label': label,
      'duration_days': days,
      'price': price,
      'currency': 'USD',
      'price_per_gb': perGb,
      'badge': badge,
      'daily': daily,
      'network': '5G',
      'speed': '3G/4G/5G',
      'operators': [_operator('Vodafone'), _operator('Turkcell')],
      'top_up': true,
      'validity_starts': 'first_connection',
      'install_within_days': 180,
      'hotspot': true,
      'ip_countries': ['NL', 'FR'],
      'ip_note': true,
    };

Map<String, dynamic> _countryDetail() => {
      'code': 'TR',
      'type': 'country',
      'name': 'Türkiyə',
      'flag_emoji': '🇹🇷',
      'country_count': 1,
      'available': true,
      'min_price': 0.99,
      'currency': 'USD',
      'package_count': 4,
      'daily_package_count': 2,
      'network': '5G',
      'operators': 'Vodafone · Türk Telekom · Turkcell',
      'popular': true,
      'hotspot': true,
      'calls': false,
      'sms': false,
      'ip_countries': ['NL', 'FR'],
      'ip_country_names': ['Niderland', 'Fransa'],
      'ip_note': true,
      'coverage': [
        {
          'code': 'TR',
          'name': 'Türkiyə',
          'flag_emoji': '🇹🇷',
          'operators': [_operator('Vodafone'), _operator('Turkcell')],
        },
      ],
      'daily_days': {'min': 1, 'max': 30},
      'packages': {
        'standard': [
          _package('p1', 'standard', 1 * _gb, '1 GB', 7, 0.99),
          _package('p2', 'standard', 5 * _gb, '5 GB', 30, 2.99,
              badge: 'popular', perGb: 0.6),
          _package('p3', 'standard', 10 * _gb, '10 GB', 30, 4.99,
              badge: 'best_value', perGb: 0.5),
          _package('p4', 'standard', 20 * _gb, '20 GB', 30, 8.99),
        ],
        'daily': [
          _package('d1', 'daily', 1 * _gb, '1 GB', 1, 0.99,
              daily: {'limit': 'throttle', 'throttle_speed': '512 Kbps'}),
          _package('d2', 'daily', 2 * _gb, '2 GB', 1, 1.49,
              daily: {'limit': 'cutoff'}),
        ],
      },
    };

Map<String, dynamic> _regionDetail() => {
      'code': 'EU-42',
      'type': 'region',
      'name': 'Avropa',
      'flag_emoji': null,
      'country_count': 41,
      'available': true,
      'min_price': 3.99,
      'currency': 'USD',
      'package_count': 5,
      'daily_package_count': 0,
      'network': '4G',
      'operators': null,
      'popular': true,
      'hotspot': true,
      'ip_note': false,
      'ip_country_names': [],
      'coverage': [
        for (final c in const [
          ['TR', 'Türkiyə', '🇹🇷'],
          ['DE', 'Almaniya', '🇩🇪'],
          ['FR', 'Fransa', '🇫🇷'],
          ['IT', 'İtaliya', '🇮🇹'],
          ['ES', 'İspaniya', '🇪🇸'],
          ['NL', 'Niderland', '🇳🇱'],
        ])
          {
            'code': c[0],
            'name': c[1],
            'flag_emoji': c[2],
            'operators': [_operator('Orange', '4G')],
          },
      ],
      'daily_days': {'min': 1, 'max': 30},
      'packages': {
        'standard': [
          _package('r1', 'standard', 3 * _gb, '3 GB', 30, 3.99),
          _package('r2', 'standard', 10 * _gb, '10 GB', 30, 9.99,
              badge: 'popular', perGb: 1.0),
        ],
        'daily': [],
      },
    };

Map<String, dynamic> _install() => {
      'lpa': 'LPA:1\$rsp-eu.simlessly.com\$B1CA5A707D30488AA84D670AADD14416',
      'smdp_address': 'rsp-eu.simlessly.com',
      'activation_code': 'B1CA5A707D30488AA84D670AADD14416',
      'qr_url': null,
      'qr_payload': 'LPA:1\$rsp-eu.simlessly.com\$B1CA5A707D30488AA84D670AADD14416',
      'ios_install_url':
          'https://esimsetup.apple.com/esim_qrcode_provisioning?carddata=LPA:1\$rsp-eu.simlessly.com\$B1CA5A707D30488AA84D670AADD14416',
      'apn': null,
    };

Map<String, dynamic> _esim(String id) {
  switch (id) {
    case 'low':
      return _esimBody(
        id: 'low',
        status: 'active',
        label: 'Aktiv',
        total: 5 * _gb,
        used: (4.7 * _gb).round(),
        usedPercent: 94,
        low: true,
        daysLeft: 11,
      );
    case 'daily':
      return _esimDaily();
    case 'notinstalled':
      return _esimBody(
        id: 'notinstalled',
        status: 'not_installed',
        label: 'Quraşdırılmayıb',
        total: 5 * _gb,
        used: 0,
        usedPercent: 0,
        daysLeft: null,
        installDaysLeft: 170,
      );
    default:
      return _esimBody(
        id: 'active',
        status: 'active',
        label: 'Aktiv',
        total: 5 * _gb,
        used: (2.6 * _gb).round(),
        usedPercent: 51,
        daysLeft: 18,
      );
  }
}

Map<String, dynamic> _esimBody({
  required String id,
  required String status,
  required String label,
  required int total,
  required int used,
  required int usedPercent,
  bool low = false,
  int? daysLeft,
  int? installDaysLeft,
}) =>
    {
      'id': id,
      'status': status,
      'status_label': label,
      'tab': status == 'not_installed'
          ? 'not_installed'
          : (status == 'expired' || status == 'canceled' ? 'expired' : 'active'),
      'destination':
          {'code': 'TR', 'type': 'country', 'name': 'Türkiyə', 'flag_emoji': '🇹🇷'},
      'plan': {
        'type': 'standard',
        'data_bytes': total,
        'data_label': '${total ~/ _gb} GB',
        'duration_days': 30,
        'days': null,
      },
      'usage': {
        'total_bytes': total,
        'used_bytes': used,
        'remaining_bytes': total - used,
        'used_percent': usedPercent,
        'updated_at': _iso(const Duration(minutes: -5)),
        'low': low,
        'low_threshold_percent': 90,
      },
      'daily': null,
      'validity': {
        'starts': 'first_connection',
        'activated_at':
            status == 'not_installed' ? null : _iso(const Duration(days: -12)),
        'expires_at': daysLeft == null
            ? null
            : _iso(Duration(days: daysLeft)),
        'days_left': daysLeft,
        'install_by': _iso(const Duration(days: 170)),
        'install_days_left': installDaysLeft,
        'ended_at': null,
      },
      'installed': status != 'not_installed',
      'removed_from_device': false,
      'network': {
        'network': '5G',
        'operators': [_operator('Vodafone')],
      },
      'ip_countries': ['NL', 'FR'],
      'iccid': '8943108170003131575',
      'can_top_up': true,
      'created_at': _iso(const Duration(days: -12)),
      'install': _install(),
      'usage_days': [
        for (var i = 6; i >= 0; i--)
          {
            'date': DateTime.now()
                .subtract(Duration(days: i))
                .toIso8601String()
                .substring(0, 10),
            'bytes': [0, 120, 350, 540, 210, 480, 300][6 - i] * 1048576,
          },
      ],
      'top_ups': [],
    };

Map<String, dynamic> _esimDaily() => {
      'id': 'daily',
      'status': 'active',
      'status_label': 'Aktiv',
      'tab': 'active',
      'destination':
          {'code': 'TR', 'type': 'country', 'name': 'Türkiyə', 'flag_emoji': '🇹🇷'},
      'plan': {
        'type': 'daily',
        'data_bytes': 1 * _gb,
        'data_label': '1 GB',
        'duration_days': 5,
        'days': 5,
      },
      'usage': {
        'total_bytes': 5 * _gb,
        'used_bytes': (2.4 * _gb).round(),
        'remaining_bytes': (2.6 * _gb).round(),
        'used_percent': 48,
        'updated_at': _iso(const Duration(minutes: -12)),
        'low': false,
        'low_threshold_percent': 90,
      },
      'daily': {
        'limit_bytes': 1 * _gb,
        'used_today_bytes': (0.88 * _gb).round(),
        'remaining_today_bytes': (0.12 * _gb).round(),
        'day': 3,
        'days': 5,
        'limit': 'throttle',
        'throttle_speed': '512 Kbps',
      },
      'validity': {
        'starts': 'first_connection',
        'activated_at': _iso(const Duration(days: -2)),
        'expires_at': _iso(const Duration(days: 2)),
        'days_left': 2,
        'install_by': _iso(const Duration(days: 170)),
        'install_days_left': null,
        'ended_at': null,
      },
      'installed': true,
      'removed_from_device': false,
      'network': {'network': '5G', 'operators': [_operator('Turkcell')]},
      'ip_countries': ['NL'],
      'iccid': '8943108170003131575',
      'can_top_up': true,
      'created_at': _iso(const Duration(days: -2)),
      'install': _install(),
      'usage_days': [
        for (var i = 6; i >= 0; i--)
          {
            'date': DateTime.now()
                .subtract(Duration(days: i))
                .toIso8601String()
                .substring(0, 10),
            'bytes': [0, 0, 940, 1000, 880, 0, 0][6 - i] * 1048576,
          },
      ],
      'top_ups': [],
    };

Map<String, dynamic> _order(String id, String status,
        {bool ready = false, String? checkoutUrl}) =>
    {
      'id': id,
      'kind': 'purchase',
      'status': status,
      'status_label': status,
      'destination':
          {'code': 'TR', 'type': 'country', 'name': 'Türkiyə', 'flag_emoji': '🇹🇷'},
      'package': {
        'id': 'p2',
        'type': 'standard',
        'data_bytes': 5 * _gb,
        'data_label': '5 GB',
        'duration_days': 30,
        'unit_price': 2.99,
        'network': '5G',
        'daily': null,
        'validity_starts': 'first_connection',
        'install_within_days': 180,
        'top_up': true,
      },
      'days': null,
      'amount': {
        'list': 2.99,
        'discount': 0,
        'total': 2.99,
        'currency': 'USD',
        'azn': 5.08,
        'azn_rate': 1.7,
      },
      'promo': null,
      'payment': {
        'method': 'card',
        'status': ready ? 'paid' : 'awaiting_provider',
        'checkout_url': checkoutUrl,
        'mock': true,
      },
      'progress': {
        'paid': true,
        'provisioning': !ready,
        'ready': ready,
      },
      'failure': null,
      'refund': null,
      'esim_id': ready ? 'notinstalled' : null,
      'esim': ready ? _esim('notinstalled') : null,
      'created_at': _iso(const Duration(seconds: -5)),
      'receipt': {
        'kind': 'esim',
        'number': 'WA-MBJ20X9S',
        'title': 'eSIM · Türkiyə · 5 GB · 30 gün',
        'amount': 2.99,
        'currency': 'USD',
        'is_paid': ready,
        'pdf_url': null,
        'items': [
          {'label': 'Xidmət', 'value': 'eSIM · Türkiyə · 5 GB · 30 gün'},
        ],
      },
    };

class _FakeEsimServer implements HttpClientAdapter {
  // Счётчик опросов заказа: первый — «готовится», второй — «готова».
  final _orderPolls = <String, int>{};

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final path = options.uri.path.replaceFirst('/api/v1', '');
    final s = path.split('/').where((e) => e.isNotEmpty).toList();
    final q = options.uri.queryParameters;
    final body = _route(options.method.toUpperCase(), s, q);
    return _json(body ?? {'data': <dynamic>[]});
  }

  Map<String, dynamic>? _route(
      String method, List<String> s, Map<String, String> q) {
    if (s.isEmpty) return null;
    if (s.first == 'pages') {
      return {
        'data': {
          'slug': 'esim-terms',
          'title': 'eSIM satış şərtləri',
          'body': '## Ümumi şərtlər\n\neSIM yalnız internet üçündür, zəng və '
              'SMS yoxdur.\n\n- Paket ödənişdən sonra aktivləşir.\n- '
              'Quraşdırıldıqdan sonra pul qaytarılmır.\n- Dəstək: '
              'support@wawatair.com\n\n## Pulun qaytarılması\n\neSIM '
              'verilməzsə, məbləğ tam qaytarılır.',
          'updated_at': _iso(const Duration(days: -10)),
        },
      };
    }
    if (s.first != 'esim') return {'data': <dynamic>[]};

    if (s.length == 2 && s[1] == 'config') {
      return {
        'data': {
          'enabled': true,
          'currency': 'USD',
          'azn_rate': 1.7,
          'daily_days': {'min': 1, 'max': 30},
          'low_data_percent': 90,
          'payment_methods': ['card'],
          'mock_payments': true,
          'ios_one_tap_min_version': '17.4',
          'terms_page': 'esim-terms',
          'support_email': 'support@wawatair.com',
        },
      };
    }

    if (s.length == 2 && s[1] == 'devices') {
      return {
        'data': {
          'brands': [
            {
              'brand': 'Apple iPhone',
              'models': ['iPhone 17 Pro Max', 'iPhone 16', 'iPhone 15',
                  'iPhone 14', 'iPhone 13', 'iPhone SE (2022)', 'iPhone XR'],
              'note': 'Çin, Honkonq və Makaoda satılan iPhone-lar eSIM '
                  'dəstəkləmir.',
            },
            {
              'brand': 'Samsung',
              'models': ['Galaxy S25 Ultra', 'Galaxy S24', 'Galaxy Z Fold6',
                  'Galaxy A55'],
              'note': 'ABŞ və Koreya versiyalarında eSIM olmaya bilər.',
            },
            {
              'brand': 'Google Pixel',
              'models': ['Pixel 9 Pro', 'Pixel 8', 'Pixel 7a'],
              'note': null,
            },
          ],
          'check_hint': 'Ən dəqiq yoxlama: telefonda *#06# yığ. Ekranda EID '
              'nömrəsi görünürsə, eSIM dəstəklənir.',
          'disclaimer':
              'Telefon operator tərəfindən kilidlənməməlidir. Siyahı tam deyil.',
        },
      };
    }

    if (s.length == 2 && s[1] == 'destinations') {
      if (q['popular'] == '1') return {'data': _popular()};
      final type = q['type'] ?? 'country';
      if (type == 'region') {
        return {
          'data': [
            _destList('EU-42', 'region', 'Avropa', null, 3.99, 41,
                net: '4G', popular: true),
            _destList('AS-30', 'region', 'Asiya', null, 4.49, 22, net: '4G'),
            _destList('BALKAN', 'region', 'Balkan', null, 2.99, 9, net: '4G'),
          ],
        };
      }
      if (type == 'global') {
        return {
          'data': [
            _destList('GL-139', 'global', 'Qlobal 139 ölkə', null, 12.99, 139,
                net: '4G', operators: null),
            _destList('GL-80', 'global', 'Qlobal 80 ölkə', null, 8.99, 80,
                net: '4G'),
          ],
        };
      }
      return {'data': _countries()};
    }

    if (s.length == 2 && s[1] == 'search') {
      final query = (q['q'] ?? '').toLowerCase();
      final all = _countries();
      final match = all
          .where((c) =>
              (c['name'] as String).toLowerCase().contains(query) ||
              query.startsWith('tür') ||
              query.startsWith('тур') ||
              query.startsWith('turk'))
          .toList();
      return {
        'data': {
          'countries': match.isEmpty && query.length < 4 ? all.take(3).toList() : match,
          'regions': [
            _destList('EU-42', 'region', 'Avropa', null, 3.99, 41, net: '4G'),
          ],
        },
      };
    }

    if (s.length == 3 && s[1] == 'destinations') {
      final code = s[2];
      if (code.startsWith('EU') || code.startsWith('AS') ||
          code.startsWith('GL') || code == 'BALKAN') {
        return {'data': _regionDetail()};
      }
      return {'data': _countryDetail()};
    }

    if (s.length == 3 && s[1] == 'orders' && s[2] == 'quote') {
      final promo = q['promo_code'];
      return {'data': _quote(promo)};
    }

    if (s.length == 2 && s[1] == 'orders' && method == 'POST') {
      // Платный заказ с WebView-оплатой: статус pending_payment + checkout_url.
      // Так проверяется возврат из вебвью (назад = abandoned, без processing).
      return {
        'data': _order('ord1', 'pending_payment',
            checkoutUrl: 'https://example.com/pay'),
      };
    }

    if (s.length == 3 && s[1] == 'orders' && method == 'GET') {
      final id = s[2];
      final n = (_orderPolls[id] ?? 0) + 1;
      _orderPolls[id] = n;
      return {'data': _order(id, n >= 2 ? 'ready' : 'processing', ready: n >= 2)};
    }

    if (s.length == 4 && s[1] == 'orders' && s[3] == 'pay') {
      return {'data': _order(s[2], 'processing')};
    }

    if (s.length == 2 && s[1] == 'my') {
      final status = q['status'];
      final list = [
        _esim('active'),
        _esim('low'),
        _esimDaily(),
        _esim('notinstalled'),
        _expiredEsim(),
      ];
      final filtered = status == null
          ? list
          : list.where((e) => e['tab'] == status).toList();
      final limited = q['limit'] != null
          ? filtered.take(int.tryParse(q['limit']!) ?? filtered.length).toList()
          : filtered;
      return {
        'data': limited,
        'meta': {
          'counts': {'active': 3, 'not_installed': 1, 'expired': 1},
        },
      };
    }

    if (s.length == 3 && s[1] == 'my') {
      return {'data': _esim(s[2])};
    }

    if (s.length == 4 && s[1] == 'my' && s[3] == 'topups') {
      if (method == 'POST') return {'data': _order('top1', 'processing')};
      return {
        'data': {
          'esim': _esim('active'),
          'can_top_up': true,
          'daily_days': {'min': 1, 'max': 30},
          'packages': [
            _package('t1', 'standard', 5 * _gb, '5 GB', 30, 2.99),
            _package('t2', 'standard', 10 * _gb, '10 GB', 30, 4.99),
          ],
        },
      };
    }

    return null;
  }

  Map<String, dynamic> _quote(String? promo) {
    final applicable = promo != null && promo.toUpperCase() == 'WSMALL1';
    final discount = applicable ? 1.0 : 0.0;
    return {
      'package': _package('p2', 'standard', 5 * _gb, '5 GB', 30, 2.99,
          badge: 'popular', perGb: 0.6),
      'days': null,
      'unit_price': 2.99,
      'amount': {
        'list': 2.99,
        'discount': discount,
        'total': 2.99 - discount,
        'currency': 'USD',
        'azn': ((2.99 - discount) * 1.7),
        'azn_rate': 1.7,
      },
      'promo': promo == null
          ? null
          : {
              'code': promo,
              'applicable': applicable,
              'reason': applicable ? null : 'invalid',
              'discount': discount,
            },
    };
  }

  List<Map<String, dynamic>> _popular() => [
        _destList('TR', 'country', 'Türkiyə', '🇹🇷', 0.99, 1,
            operators: 'Vodafone · Turkcell', popular: true),
        _destList('GE', 'country', 'Gürcüstan', '🇬🇪', 1.49, 1,
            operators: 'Magti · Geocell', net: '4G'),
        _destList('AE', 'country', 'BƏƏ', '🇦🇪', 2.99, 1,
            operators: 'Etisalat · du'),
        _destList('RU', 'country', 'Rusiya', '🇷🇺', 1.99, 1,
            operators: 'MTS · Megafon', net: '4G'),
      ];

  List<Map<String, dynamic>> _countries() => [
        _destList('TR', 'country', 'Türkiyə', '🇹🇷', 0.99, 1,
            operators: 'Vodafone · Turkcell', popular: true),
        _destList('AE', 'country', 'BƏƏ', '🇦🇪', 2.99, 1,
            operators: 'Etisalat · du'),
        _destList('DE', 'country', 'Almaniya', '🇩🇪', 3.49, 1,
            operators: 'Telekom · Vodafone'),
        _destList('FR', 'country', 'Fransa', '🇫🇷', 3.29, 1,
            operators: 'Orange · SFR'),
        _destList('GE', 'country', 'Gürcüstan', '🇬🇪', 1.49, 1,
            operators: 'Magti', net: '4G'),
        _destList('GB', 'country', 'Böyük Britaniya', '🇬🇧', 3.99, 1,
            operators: 'EE · O2'),
        _destList('US', 'country', 'ABŞ', '🇺🇸', 4.49, 1,
            operators: 'T-Mobile · AT&T'),
        _destList('RU', 'country', 'Rusiya', '🇷🇺', 1.99, 1,
            operators: 'MTS', net: '4G'),
      ];

  Map<String, dynamic> _expiredEsim() {
    final e = _esimBody(
      id: 'expired',
      status: 'expired',
      label: 'Bitib',
      total: 5 * _gb,
      used: (4.9 * _gb).round(),
      usedPercent: 98,
      daysLeft: 0,
    );
    e['validity']['ended_at'] = _iso(const Duration(days: -3));
    e['can_top_up'] = false;
    e['install'] = null;
    return e;
  }

  ResponseBody _json(Map<String, dynamic> body, [int code = 200]) =>
      ResponseBody.fromString(jsonEncode(body), code, headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      });

  @override
  void close({bool force = false}) {}
}
