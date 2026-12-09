import 'package:flutter_test/flutter_test.dart';
import 'package:reachly_app/core/gateways/gateway_models.dart';
import 'package:reachly_app/core/gateways/mock_gateways.dart';

void main() {
  test('MockAuthGateway restores and clears session', () async {
    final MockAuthGateway auth = MockAuthGateway();
    expect((await auth.restoreSession())?.id, 'u_self');
    await auth.logout();
    expect(auth.currentUser, isNull);
  });

  test('MockImGateway sends text and updates conversation', () async {
    final MockImGateway im = MockImGateway();
    final ConversationSummary conversation =
        await im.ensureConversation('u_10001');

    final ChatMessage message =
        await im.sendText(conversation.id, 'Hello from mock');

    expect(message.type, MessageType.text);
    expect(message.status, MessageStatus.sent);

    final List<ChatMessage> messages =
        await im.fetchMessages(conversation.id);
    expect(messages.last.text, 'Hello from mock');

    final List<ConversationSummary> list = await im.fetchConversations();
    expect(
      list.firstWhere((ConversationSummary c) => c.id == conversation.id)
          .lastMessage,
      'Hello from mock',
    );
  });

  test('MockCallGateway moves call through accept and hang up', () async {
    final MockCallGateway call = MockCallGateway();
    final CallInvite invite = await call.startCall('u_10002');
    expect(invite.status, CallStatus.ringing);
    await call.accept(invite.id);
    await call.hangUp(invite.id);
  });
}
