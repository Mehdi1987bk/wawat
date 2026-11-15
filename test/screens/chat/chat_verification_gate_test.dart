import 'package:buking/data/network/response/chat_response.dart';
import 'package:buking/screens/chat/bloc/chat_conversation_bloc.dart';
import 'package:dio/dio.dart';
// ignore: depend_on_referenced_packages
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_chat_server.dart';

const _ms = Duration(milliseconds: 1);
const _s = Duration(seconds: 1);

const _getMessages = 'GET /conversations/{id}/messages';
const _postMessage = 'POST /conversations/{id}/messages';
const _typing = 'POST /conversations/{id}/typing';

final _seed = Conversation.fromJson({
  'id': '01CONVERSATION',
  'other_user': {'id': 9, 'username': 'aysel'},
  'unread_count': 0,
});

ResponseBody _verificationRequired() => FakeChatServer.json(
      {
        'message': 'Hesabınızı təsdiqləyin.',
        'code': 'VERIFICATION_REQUIRED',
        'verification_status': 'none',
      },
      status: 403,
    );

class _Chat {
  _Chat(this.async) {
    server = FakeChatServer(clock: _now);
    bloc = ChatConversationBloc(
      chatApi: server.api(),
      realtime: FakeRealtime(),
      cacheManager: FakeSession(),
      clock: _now,
    );
    bloc.messagesStream.listen((value) => messages = value, onError: (_) {});
    bloc.sendErrorsStream.listen(errors.add);
    bloc.conversationHeaderStream.listen((value) => conversation = value);
  }

  static final _start = DateTime(2026, 11, 15, 12);

  final FakeAsync async;
  late final FakeChatServer server;
  late final ChatConversationBloc bloc;
  List<ChatMessage> messages = const [];
  Conversation? conversation;
  final errors = <Object>[];

  DateTime _now() => _start.add(async.elapsed);

  /// Сервер кладёт разговор в `meta.conversation` ответа со списком.
  void conversationMeta(Map<String, dynamic> fields) {
    server.answer = (route) {
      if (route != _getMessages) return null;
      return FakeChatServer.json({
        'data': server.messages.reversed.toList(),
        'meta': {
          'current_page': 1,
          'last_page': 1,
          'conversation': {
            'id': '01CONVERSATION',
            'other_user': {'id': 9, 'username': 'aysel'},
            'unread_count': 0,
            ...fields,
          },
        },
      });
    };
  }

  void open() {
    bloc
        .initChat('01CONVERSATION', seed: _seed)
        .then((_) => bloc.loadMessages());
    async.elapse(_ms * 10);
  }

  void type(String text) {
    for (var i = 0; i < 10; i++) {
      bloc.onComposerChanged('$text $i');
      async.elapse(_ms * 100);
    }
  }

  void close() {
    bloc.dispose();
    async.elapse(_s);
  }
}

void main() {
  group('правило верификации в чате', () {
    test('403 на отправку: пузырь убран, без «Повторить», вместо поля — плашка',
        () {
      fakeAsync((async) {
        final chat = _Chat(async)..open();
        final loadsBefore = chat.server.count(_getMessages);
        chat.server.answer = (route) =>
            route == _postMessage ? _verificationRequired() : null;

        chat.bloc.sendMessage('salam', null);
        async.elapse(_s);

        expect(chat.server.count(_postMessage), 1);
        expect(chat.messages, isEmpty, reason: 'оптимистичный пузырь убран');
        expect(chat.errors, isEmpty, reason: 'тост ошибки не показывается');
        expect(chat.conversation?.isVerificationBlocked, isTrue);
        expect(chat.bloc.canSendMessage, isFalse);
        expect(chat.server.count(_getMessages), loadsBefore + 1,
            reason: 'разговор перечитан');
        chat.close();
      });
    });

    test('сервер запретил писать — «печатает…» не уходит', () {
      fakeAsync((async) {
        final chat = _Chat(async);
        chat.conversationMeta({
          'can_send_message': false,
          'send_block_reason': 'verification_required',
        });
        chat.open();

        chat.type('salam');
        async.elapse(_s * 5);

        expect(chat.conversation?.isVerificationBlocked, isTrue);
        expect(chat.server.count(_typing), 0);
        chat.close();
      });
    });

    test('причина blocked — это не плашка верификации', () {
      fakeAsync((async) {
        final chat = _Chat(async);
        chat.conversationMeta({
          'can_send_message': false,
          'send_block_reason': 'blocked',
        });
        chat.open();

        expect(chat.conversation?.isVerificationBlocked, isFalse);
        expect(chat.conversation?.isSendBlocked, isTrue);
        chat.close();
      });
    });

    test('правило выключено (полей нет) — всё как раньше', () {
      fakeAsync((async) {
        final chat = _Chat(async);
        chat.conversationMeta(const {});
        chat.open();

        chat.type('salam');
        chat.bloc.sendMessage('salam', null);
        async.elapse(_s);

        expect(chat.conversation?.canSendMessage, isTrue);
        expect(chat.server.count(_typing), greaterThan(0));
        expect(chat.server.count(_postMessage), 1);
        expect(chat.messages.single.deliveryStatus,
            ChatMessageDeliveryStatus.sent);
        chat.close();
      });
    });

    test('409 на accept: ошибка наружу, карточка перечитывается', () {
      fakeAsync((async) {
        final chat = _Chat(async)..open();
        final loadsBefore = chat.server.count(_getMessages);
        chat.server.answer = (route) => route.endsWith('/accept')
            ? FakeChatServer.json(
                {
                  'message': 'Qarşı tərəf hələ verifikasiyadan keçməyib.',
                  'code': 'COUNTERPARTY_NOT_VERIFIED',
                },
                status: 409,
              )
            : null;

        Object? failure;
        chat.bloc
            .runShipmentAction('SHIP1', 'accept')
            .catchError((Object e) {
          failure = e;
          return null;
        });
        async.elapse(_s);

        expect(failure, isA<DioException>());
        expect(chat.server.count(_getMessages), loadsBefore + 1);
        chat.close();
      });
    });
  });

  group('поля в моделях', () {
    test('карточка предложения: awaiting_counterparty_verification', () {
      final card = ChatCard.fromJson({
        'type': 'proposal',
        'label': 'Təklif',
        'shipment_id': 'S1',
        'shipment_status': 'proposal_pending',
        'awaiting_counterparty_verification': true,
        'is_awaiting_me': true,
        'actions': [
          {'key': 'decline', 'label': 'İmtina', 'endpoint': 'decline'},
        ],
      });
      expect(card.awaitingCounterpartyVerification, isTrue);
      expect(card.isAwaitingMe, isTrue);
      final bare = card.withoutActions();
      expect(bare.awaitingCounterpartyVerification, isTrue);
      expect(bare.isAwaitingMe, isTrue);
    });

    test('флаг может прийти внутри payload', () {
      final card = ChatCard.fromJson({
        'type': 'proposal',
        'payload': {'awaiting_counterparty_verification': 1},
      });
      expect(card.awaitingCounterpartyVerification, isTrue);
      expect(card.isAwaitingMe, isNull);
    });

    test('сделка: awaiting_counterparty_verification', () {
      final shipment = ShipmentData.fromJson({
        'id': 'S1',
        'status': 'proposal_pending',
        'awaiting_counterparty_verification': true,
      });
      expect(shipment.awaitingCounterpartyVerification, isTrue);
      expect(
        ShipmentData.fromJson({'id': 'S1'}).awaitingCounterpartyVerification,
        isFalse,
      );
    });

    test('разговор без полей — писать можно', () {
      expect(_seed.canSendMessage, isTrue);
      expect(_seed.sendBlockReason, isNull);
      final locked = _seed.withSendBlock(Conversation.blockReasonVerification);
      expect(locked.isVerificationBlocked, isTrue);
      expect(locked.id, _seed.id);
    });
  });
}
