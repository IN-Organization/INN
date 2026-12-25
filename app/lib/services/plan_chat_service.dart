import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:socket_io_client/socket_io_client.dart' as sio;

import 'package:app/config/api_config.dart';
import 'package:app/models/chat_message.dart';
import 'package:app/services/api_client.dart';

class TypingUser {
  final String uid;
  final String? displayName;
  const TypingUser({required this.uid, this.displayName});
}

class PlanChatService {
  final String planId;
  final String currentUserUid;

  PlanChatService({required this.planId, required this.currentUserUid});

  // --- REST -----------------------------------------------------------

  final _client = ApiClient();

  Future<List<ChatMessage>> getMessages({String? before}) async {
    final token = await _client.getIdToken();
    if (token == null) throw Exception('Not authenticated');

    final query = before != null ? '?before=${Uri.encodeComponent(before)}' : '';
    final uri = Uri.parse('${kInnApiBaseUrl}/api/v1/plans/$planId/chat/messages$query');
    final res = await http.get(
      uri,
      headers: {'Authorization': 'Bearer $token'},
    );

    if (res.statusCode >= 400) {
      throw ApiException(
        statusCode: res.statusCode,
        code: 'REQUEST_FAILED',
        message: 'Failed to load chat messages',
      );
    }

    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final raw = (body['data']?['messages'] ?? body['messages']) as List<dynamic>? ?? [];
    return raw
        .map((e) => ChatMessage.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<ChatMessage> sendMessage(String text) async {
    final token = await _client.getIdToken();
    if (token == null) throw Exception('Not authenticated');

    final uri = Uri.parse('${kInnApiBaseUrl}/api/v1/plans/$planId/chat/messages');
    final res = await http.post(
      uri,
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'text': text}),
    );

    if (res.statusCode >= 400) {
      final body = jsonDecode(res.body) as Map<String, dynamic>? ?? {};
      final err = body['error'] as Map? ?? {};
      throw ApiException(
        statusCode: res.statusCode,
        code: (err['code'] as String?) ?? 'REQUEST_FAILED',
        message: (err['message'] as String?) ?? 'Failed to send message',
      );
    }

    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final msgRaw = (body['data']?['message'] ?? body['message']) as Map<String, dynamic>?;
    if (msgRaw == null) throw Exception('Unexpected response from server');
    return ChatMessage.fromMap(msgRaw);
  }

  // --- Socket.io real-time ------------------------------------------

  sio.Socket? _socket;
  final _messageController = StreamController<ChatMessage>.broadcast();
  final _typingController = StreamController<List<TypingUser>>.broadcast();

  Stream<ChatMessage> get messageStream => _messageController.stream;
  Stream<List<TypingUser>> get typingStream => _typingController.stream;

  final List<TypingUser> _typingUsers = [];

  bool get isConnected => _socket?.connected == true;

  Future<void> connect() async {
    if (_socket != null) return;

    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null) return;

    final namespaceUrl = '${kInnApiBaseUrl}/chat';

    _socket = sio.io(
      namespaceUrl,
      sio.OptionBuilder()
          .setPath('/socket.io')
          .setTransports(['websocket'])
          .enableAutoConnect()
          .setAuth({'token': token})
          .build(),
    );

    _socket!
      ..onConnect((_) {
        debugPrint('[chat] connected');
        _socket!.emitWithAck('join_plan', planId, ack: (res) {
          if (res is Map && res['ok'] != true) {
            debugPrint('[chat] join_plan rejected: ${res['error']}');
          }
        });
      })
      ..on('new_message', (data) {
        try {
          final map = data is Map
              ? Map<String, dynamic>.from(data)
              : Map<String, dynamic>.from(data as Map);
          final msg = ChatMessage.fromMap(map);
          // Avoid duplicate if we already added it locally via REST POST
          if (msg.senderUid != currentUserUid) {
            _messageController.add(msg);
          }
        } catch (e) {
          debugPrint('[chat] new_message parse error: $e');
        }
      })
      ..on('user_typing', (data) {
        final map = data as Map?;
        final uid = map?['uid'] as String? ?? '';
        if (uid.isEmpty || uid == currentUserUid) return;
        final display = map?['displayName'] as String?;
        _updateTyping(uid, display, typing: true);
      })
      ..on('user_stop_typing', (data) {
        final uid = (data as Map?)?['uid'] as String? ?? '';
        if (uid.isEmpty) return;
        _updateTyping(uid, null, typing: false);
      })
      ..onDisconnect((_) => debugPrint('[chat] disconnected'))
      ..onConnectError((e) => debugPrint('[chat] connect error: $e'));
  }

  void _updateTyping(String uid, String? displayName, {required bool typing}) {
    _typingUsers.removeWhere((u) => u.uid == uid);
    if (typing) _typingUsers.add(TypingUser(uid: uid, displayName: displayName));
    _typingController.add(List.unmodifiable(_typingUsers));
  }

  Timer? _typingDebounce;

  void sendTyping() {
    _socket?.emit('typing', planId);
    _typingDebounce?.cancel();
    _typingDebounce = Timer(const Duration(seconds: 3), stopTyping);
  }

  void stopTyping() {
    _typingDebounce?.cancel();
    _socket?.emit('stop_typing', planId);
  }

  void dispose() {
    _typingDebounce?.cancel();
    _socket?.emit('leave_plan', planId);
    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
    _messageController.close();
    _typingController.close();
  }
}
