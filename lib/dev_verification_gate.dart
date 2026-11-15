// Демо правила верификации без сервера.
//
//   fvm flutter run -t lib/dev_verification_gate.dart
//
// Подставной сервер отвечает так, как описано в задании: `me` с
// `verification_required` / `verification_status`, `403
// VERIFICATION_REQUIRED` на запись, `can_send_message` /
// `send_block_reason` в разговоре, `awaiting_counterparty_verification` в
// карточках сделки. Запросы идут через настоящий `CallInterceptor`, так
// что шторку открывает тот же код, что и в приложении.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'call_interceptor.dart';
import 'data/cache/cache_manager.dart';
import 'data/network/api/chat_api.dart';
import 'data/network/response/chat_response.dart';
import 'data/network/response/content_response.dart';
import 'data/network/response/user.dart';
import 'domain/repositories/auth_repository.dart';
import 'main.dart' show sl, baseUrl;
import 'presentation/resourses/wawat_dark.dart';
import 'screens/chat/bloc/chat_realtime.dart';
import 'screens/chat/chat/chat_conversation_screen.dart';
import 'screens/home/tabs/profile_tab/deals/deal_detail_screen.dart';
import 'screens/home/tabs/profile_tab/profile_tab_screen.dart';
import 'screens/verification_gate/verification_required_sheet.dart';
import 'services/localization_service.dart';
import 'services/theme_manager.dart';
import 'services/verification_gate.dart';
import 'wawat_app.dart' show navigatorKey;

final _server = _FakeServer();
final _dio = Dio()..httpClientAdapter = _server;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  _dio.interceptors.add(CallInterceptor());
  sl
    ..registerSingleton<Dio>(_dio)
    ..registerSingleton<CacheManager>(_DevSession())
    ..registerSingleton<AuthRepository>(_DevRepository())
    ..registerSingleton<ChatApi>(ChatApi(_dio))
    ..registerSingleton<ChatRealtime>(_FakeRealtime());
  VerificationGate.instance.attach(
    refreshMe: () => _dio.get<Object?>('$baseUrl/auth/me'),
  );
  unawaited(VerificationGate.instance.refresh());
  runApp(const _DevApp());
}

const _fontFamily = 'Instrument Sans';

class _DevApp extends StatefulWidget {
  const _DevApp();

  @override
  State<_DevApp> createState() => _DevAppState();
}

class _DevAppState extends State<_DevApp> {
  final _theme = _DevThemeManager();

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeManager>.value(value: _theme),
        ChangeNotifierProvider.value(value: LocalizationService.instance),
      ],
      child: Consumer<ThemeManager>(
        builder: (context, theme, _) => MaterialApp(
          title: 'Wawat verification gate dev',
          navigatorKey: navigatorKey,
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            brightness: Brightness.light,
            fontFamily: _fontFamily,
            scaffoldBackgroundColor: Colors.white,
            useMaterial3: true,
          ),
          darkTheme: ThemeData(
            brightness: Brightness.dark,
            fontFamily: _fontFamily,
            scaffoldBackgroundColor: WawatDark.bg,
            canvasColor: WawatDark.bg,
            colorScheme: const ColorScheme.dark(
              primary: WawatDark.brand,
              surface: WawatDark.surface,
            ),
            useMaterial3: true,
          ),
          themeMode: theme.isDarkMode ? ThemeMode.dark : ThemeMode.light,
          home: _DevHome(onToggleTheme: _theme.toggle),
        ),
      ),
    );
  }
}

class _DevThemeManager extends ThemeManager {
  bool _dark = false;

  @override
  bool get isDarkMode => _dark;

  void toggle() {
    _dark = !_dark;
    notifyListeners();
  }
}

class _DevHome extends StatefulWidget {
  final VoidCallback onToggleTheme;

  const _DevHome({required this.onToggleTheme});

  @override
  State<_DevHome> createState() => _DevHomeState();
}

class _DevHomeState extends State<_DevHome> {
  static const _statuses = [
    VerificationStatus.none,
    VerificationStatus.pending,
    VerificationStatus.awaitingPayment,
    VerificationStatus.rejected,
    VerificationStatus.verified,
  ];

  @override
  void initState() {
    super.initState();
    _server.addListener(_refresh);
    VerificationGate.instance.addListener(_refresh);
  }

  @override
  void dispose() {
    _server.removeListener(_refresh);
    VerificationGate.instance.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  /// Сервер поменял состояние — приложение узнаёт о нём так же, как при
  /// возврате на передний план: перечитывает `me`.
  void _changeServer(VoidCallback change) {
    change();
    unawaited(VerificationGate.instance.refresh());
  }

  /// Три записи разом (как при быстром тапе по разным кнопкам) — шторка
  /// должна открыться одна.
  Future<void> _threeParallel() async {
    await Future.wait([
      _dio.post<Object?>('$baseUrl/listings', data: const {}),
      _dio.post<Object?>('$baseUrl/listing-quota/orders', data: const {}),
      _dio.post<Object?>('$baseUrl/users/9/conversation', data: const {}),
    ].map((request) => request.then<Object?>((r) => r, onError: (_) => null)));
  }

  void _precheck(VerificationHint hint, String what) {
    if (blockedByVerification(context, hint: hint)) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Правило не мешает: открылась бы $what')),
    );
  }

  void _push(Widget screen) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }

  void _openChat(String id) {
    _server.resetChat(id);
    _push(ChatConversationScreen(conversation: _server.conversation(id)));
  }

  @override
  Widget build(BuildContext context) {
    final gate = VerificationGate.instance;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = isDark ? WawatDark.textPrimary : const Color(0xFF0F172A);
    return Scaffold(
      backgroundColor: isDark ? WawatDark.bg : const Color(0xFFF4F6F9),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Text(
              'Правило верификации — демо',
              style: TextStyle(
                  color: fg, fontSize: 18, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              'Приложение видит: required=${gate.required}, '
              'status=${gate.status}',
              style: TextStyle(color: fg.withValues(alpha: 0.7), fontSize: 13),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilterChip(
                  label: Text(_server.ruleOn ? 'Правило ВКЛ' : 'Правило ВЫКЛ'),
                  selected: _server.ruleOn,
                  onSelected: (on) => _changeServer(() => _server.ruleOn = on),
                ),
                FilterChip(
                  label: const Text('Активная сделка'),
                  selected: _server.activeDeal,
                  onSelected: (on) =>
                      _changeServer(() => _server.activeDeal = on),
                ),
                FilterChip(
                  label: const Text('Тёмная'),
                  selected: isDark,
                  onSelected: (_) => widget.onToggleTheme(),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final status in _statuses)
                  ChoiceChip(
                    label: Text(status),
                    selected: _server.status == status,
                    onSelected: (_) =>
                        _changeServer(() => _server.status = status),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            _DevButton('Шторка: три 403 разом', _threeParallel),
            _DevButton('«+» Создать объявление (предпроверка)',
                () => _precheck(VerificationHint.listing, 'форма объявления')),
            _DevButton('«Təklif göndər» (предпроверка)',
                () => _precheck(VerificationHint.proposal, 'форма предложения')),
            _DevButton('Чат: сервер запретил писать', () => _openChat('C1')),
            _DevButton('Чат: 403 на отправку', () => _openChat('C2')),
            _DevButton('Чат: предложения, вторая сторона не верифицирована',
                () => _openChat('C3')),
            _DevButton('Сделка: отвечаю я', () {
              _push(DealDetailScreen(shipmentId: 'S1'));
            }),
            _DevButton('Сделка: жду ответа', () {
              _push(DealDetailScreen(shipmentId: 'S2'));
            }),
            _DevButton('Профиль', () {
              _push(const Scaffold(body: ProfileTabScreen()));
            }),
            const SizedBox(height: 10),
            Text(
              'Запросы: ${_server.journal.length} • последний: '
              '${_server.journal.isEmpty ? '—' : _server.journal.last}',
              style: TextStyle(color: fg.withValues(alpha: 0.6), fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

class _DevButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _DevButton(this.label, this.onTap);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SizedBox(
        height: 44,
        child: OutlinedButton(
          onPressed: onTap,
          style: OutlinedButton.styleFrom(
            alignment: Alignment.centerLeft,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: Text(label, style: const TextStyle(fontSize: 14)),
        ),
      ),
    );
  }
}

/// Сервер по заданию «Правило верификации».
class _FakeServer extends ChangeNotifier implements HttpClientAdapter {
  bool ruleOn = true;
  String status = VerificationStatus.none;

  /// Разговор с активной сделкой — исключение: писать можно.
  bool activeDeal = false;

  final List<String> journal = [];
  final Map<String, List<Map<String, dynamic>>> _messages = {};

  /// Чат «403 на отправку»: первый ответ со списком — до включения
  /// правила (полей нет), отправка уже упирается в 403.
  final Set<String> _staleChats = {};
  int _nextId = 1;

  bool get _blocked => ruleOn && status != VerificationStatus.verified;

  void resetChat(String id) {
    _messages[id] = _seedMessages(id);
    if (id == 'C2') {
      _staleChats.add(id);
    } else {
      _staleChats.remove(id);
    }
  }

  Conversation conversation(String id) =>
      Conversation.fromJson(_conversationJson(id, initial: true));

  Map<String, dynamic> _conversationJson(String id, {bool initial = false}) {
    final base = <String, dynamic>{
      'id': id,
      'other_user': {'id': 9, 'name': 'Aysel Məmmədova'},
      'unread_count': 0,
    };
    if (!ruleOn || (initial && _staleChats.contains(id))) return base;
    if (id == 'C3') {
      return {...base, 'can_send_message': true, 'send_block_reason': null};
    }
    final canSend = !_blocked || activeDeal;
    return {
      ...base,
      'can_send_message': canSend,
      'send_block_reason': canSend ? null : 'verification_required',
    };
  }

  Map<String, dynamic> _me() => {
        'data': {
          'id': 'U7',
          'username': 'tahir',
          'full_name': 'Tahir Quliyev',
          'is_verified': status == VerificationStatus.verified,
          if (ruleOn) ...{
            'verification_required': _blocked,
            'verification_status': status,
          },
        },
      };

  Map<String, dynamic> _message(
    String? body, {
    required bool mine,
    Map<String, dynamic>? card,
    Duration ago = Duration.zero,
  }) =>
      {
        'id': 'msg-${_nextId++}',
        'type': card == null ? 'text' : 'system_card',
        'body': body,
        'is_mine': mine,
        if (card != null) 'card': card,
        'created_at':
            DateTime.now().subtract(ago).toUtc().toIso8601String(),
      };

  static const _decline = {
    'key': 'decline',
    'label': 'İmtina et',
    'endpoint': 'decline',
    'style': 'secondary',
    'confirm': true,
  };

  Map<String, dynamic> _shipment(String id) {
    final awaitingMe = id == 'S1';
    return {
      'id': id,
      'status': 'proposal_pending',
      'status_label': 'Təklif gözləyir',
      'is_awaiting_me': awaitingMe,
      'awaiting_counterparty_verification': true,
      'available_actions': awaitingMe ? ['decline'] : <String>[],
      'actions': awaitingMe ? [_decline] : const <Object>[],
      'package_type_code': 'documents',
      'weight_kg': 1.5,
      'price_total': 25,
      'my_role': awaitingMe ? 'carrier' : 'sender',
      'conversation_id': 'C3',
      'city_from': 'Bakı',
      'city_to': 'İstanbul',
      'travel_date': '2026-11-21',
      'sender': {'id': awaitingMe ? 9 : 7, 'fullname': 'Aysel Məmmədova'},
      'carrier': {'id': awaitingMe ? 7 : 9, 'fullname': 'Tahir Quliyev'},
      'created_at': DateTime.now().toUtc().toIso8601String(),
    };
  }

  Map<String, dynamic> _proposalCard(String shipmentId) {
    final awaitingMe = shipmentId == 'S1';
    return {
      'type': 'proposal',
      'label': 'Yeni təklif',
      'is_interactive': true,
      'shipment_id': shipmentId,
      'shipment_status': 'proposal_pending',
      'awaiting_counterparty_verification': true,
      'is_awaiting_me': awaitingMe,
      'actions': awaitingMe ? [_decline] : const <Object>[],
      'payload': {
        'price_total': 25,
        'weight_kg': 1.5,
        'package_type_code': 'documents',
        'city_from': 'Bakı',
        'city_to': 'İstanbul',
      },
    };
  }

  List<Map<String, dynamic>> _seedMessages(String id) {
    final hello = _message('Salam! Bağlamanı götürə bilərsən?',
        mine: false, ago: const Duration(minutes: 9));
    if (id != 'C3') return [hello];
    return [
      hello,
      _message(null,
          mine: false,
          card: _proposalCard('S1'),
          ago: const Duration(minutes: 8)),
      _message('Mənim də bir bağlamam var.',
          mine: true, ago: const Duration(minutes: 3)),
      _message(null,
          mine: true,
          card: _proposalCard('S2'),
          ago: const Duration(minutes: 2)),
    ];
  }

  ResponseBody _verificationRequired() => _json(
        {
          'message': 'Mesaj yazmaq, elan paylaşmaq və təklif göndərmək üçün '
              'hesabınızı təsdiqləyin: Profil → Verifikasiya.',
          'code': 'VERIFICATION_REQUIRED',
          'verification_status': status,
        },
        status: 403,
      );

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final method = options.method.toUpperCase();
    final path = options.uri.path.replaceFirst('/api/v1', '');
    journal.add('$method $path');
    notifyListeners();
    await Future<void>.delayed(const Duration(milliseconds: 150));

    final parts = path.split('/').where((p) => p.isNotEmpty).toList();
    if (method == 'GET' && path == '/auth/me') return _json(_me());

    if (parts.length >= 3 && parts[0] == 'conversations') {
      final id = parts[1];
      final list = _messages[id] ??= _seedMessages(id);
      if (method == 'GET' && parts[2] == 'messages') {
        final stale = _staleChats.contains(id);
        return _json({
          'data': list.reversed.toList(),
          'meta': {
            'current_page': 1,
            'last_page': 1,
            'conversation': stale
                ? _conversationJson(id, initial: true)
                : _conversationJson(id),
          },
        });
      }
      if (method == 'POST' && parts[2] == 'messages') {
        if (_blocked && !activeDeal && id != 'C3') {
          _staleChats.remove(id);
          return _verificationRequired();
        }
        final sent = options.data;
        final message = _message(
          sent is Map ? sent['body']?.toString() : null,
          mine: true,
        );
        list.add(message);
        return _json({'data': message}, status: 201);
      }
      if (method == 'POST' && parts[2] == 'typing') {
        return ResponseBody.fromString('', 204);
      }
      return _json(const {'data': null});
    }

    if (parts.length >= 2 && parts[0] == 'shipments' && parts[1] != 'mine') {
      if (method == 'GET' && parts.length == 2) {
        return _json({'data': _shipment(parts[1])});
      }
      if (method == 'POST' && parts.length == 3) {
        if (parts[2] == 'accept') {
          return _json({
            'message': 'Qarşı tərəf hələ verifikasiyadan keçməyib. '
                'Sövdələşmə yalnız verifikasiyalı istifadəçilər arasında '
                'mümkündür.',
            'code': 'COUNTERPARTY_NOT_VERIFIED',
          }, status: 409);
        }
        return _json({'message': 'Təklif rədd edildi.'});
      }
    }

    final gated = method != 'GET' &&
        (path == '/listings' ||
            path.startsWith('/listing-quota/orders') ||
            (parts.length == 3 &&
                parts[0] == 'users' &&
                (parts[2] == 'conversation' || parts[2] == 'proposals')) ||
            (parts.length == 3 &&
                parts[0] == 'listings' &&
                {'proposals', 'repost', 'resume'}.contains(parts[2])));
    if (gated && _blocked) return _verificationRequired();
    return _json(const <String, dynamic>{});
  }

  static ResponseBody _json(Map<String, dynamic> body, {int status = 200}) =>
      ResponseBody.fromString(
        jsonEncode(body),
        status,
        headers: {
          'content-type': ['application/json'],
        },
      );

  @override
  void close({bool force = false}) {}
}

class _FakeRealtime implements ChatRealtime {
  @override
  bool get isConnected => true;

  @override
  Future<void> join(
    String token,
    String conversationId,
    ChatRealtimeHandlers handlers,
  ) async {}

  @override
  Future<void> leave(
    String conversationId,
    ChatRealtimeHandlers handlers,
  ) async {}
}

class _DevSession implements CacheManager {
  @override
  Future<String?> getToken() async => 'dev';

  @override
  Future<String?> getAccessToken() async => 'dev';

  @override
  Future<int?> getUserId() async => 7;

  @override
  Future<Locale?> getLocaleAsync() async => const Locale('az');

  @override
  Locale? getLocale() => const Locale('az');

  @override
  Stream<User?> get userDetails => const Stream.empty();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _DevRepository implements AuthRepository {
  @override
  Future<ContentResponse> getContent({String? group, String? lang}) async =>
      ContentResponse();

  @override
  Future<bool> isLogged() async => true;

  @override
  Stream<User> get userDetails => const Stream.empty();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
