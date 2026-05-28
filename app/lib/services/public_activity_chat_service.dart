import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:socket_io_client/socket_io_client.dart' as sio;

import 'package:app/config/api_config.dart';
import 'package:app/models/chat_message.dart';
import 'package:app/services/api_client.dart';
import 'package:app/services/plan_chat_service.dart' show TypingUser;

class PublicActivityChatService {
  final String listingId;
  final String currentUserUid;

  PublicActivityChatService({
    required this.listingId,
    required this.currentUserUid,
  });

  final _client = ApiClient();

  Future<List<ChatMessage>> getMessages({String? before}) async {
    final token = await _client.getIdToken();
    if (token == null) throw Exception('Not authenticated');

    final query = before != null ? '?before=${Uri.encodeComponent(before)}' : '';
    final uri = Uri.parse(
      '$kInnApiBaseUrl/api/v1/public-activities/$listingId/chat/messages$query',
    );
    final res = await http.get(
      uri,
      headers: {'Authorization': 'Bearer $token'},
    );
    if (res.statusCode >= 400) {
      throw ApiException(
        statusCode: res.statusCode,
        code: 'REQUEST_FAILED',
        message: 'Failed to load activity chat messages',
      );
    }
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final raw = (body['data']?['messages'] ?? body['messages']) as List<dynamic>? ?? [];
    return raw.map((e) {
      final m = Map<String, dynamic>.from(e as Map);
      m['planId'] = m['listingId'] ?? m['listing_id'] ?? listingId;
      return ChatMessage.fromMap(m);
    }).toList();
  }

  Future<ChatMessage> sendMessage(String text) async {
    final token = await _client.getIdToken();
    if (token == null) throw Exception('Not authenticated');

    final uri = Uri.parse('$kInnApiBaseUrl/api/v1/public-activities/$listingId/chat/messages');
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
    msgRaw['planId'] = msgRaw['listingId'] ?? msgRaw['listing_id'] ?? listingId;
    return ChatMessage.fromMap(msgRaw);
  }

  sio.Socket? _socket;
  final _messageController = StreamController<ChatMessage>.broadcast();
  final _typingController = StreamController<List<TypingUser>>.broadcast();

  Stream<ChatMessage> get messageStream => _messageController.stream;
  Stream<List<TypingUser>> get typingStream => _typingController.stream;

  final List<TypingUser> _typingUsers = [];

  Future<void> connect() async {
    if (_socket != null) return;
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null) return;
    _socket = sio.io(
      '$kInnApiBaseUrl/chat',
      sio.OptionBuilder()
          .setPath('/socket.io')
          .setTransports(['websocket'])
          .enableAutoConnect()
          .setAuth({'token': token})
          .build(),
    );
    _socket!
      ..onConnect((_) {
        _socket!.emitWithAck('join_public_activity', listingId, ack: (res) {
          if (res is Map && res['ok'] != true) {
            debugPrint('[public chat] join rejected: ${res['error']}');
          }
        });
      })
      ..on('new_message', (data) {
        try {
          final map = data is Map
              ? Map<String, dynamic>.from(data)
              : Map<String, dynamic>.from(data as Map);
          final incomingListingId =
              (map['listingId'] ?? map['listing_id'] ?? '').toString().trim();
          if (incomingListingId != listingId) return;
          map['planId'] = incomingListingId;
          final msg = ChatMessage.fromMap(map);
          if (msg.senderUid != currentUserUid) {
            _messageController.add(msg);
          }
        } catch (_) {}
      })
      ..on('user_typing', (data) {
        final uid = (data is Map ? data : null)?['uid'] as String? ?? '';
        if (uid.isEmpty || uid == currentUserUid) return;
        final display = (data is Map ? data : null)?['displayName'] as String?;
        _updateTyping(uid, display, typing: true);
      })
      ..on('user_stop_typing', (data) {
        final uid = (data is Map ? data : null)?['uid'] as String? ?? '';
        if (uid.isEmpty) return;
        _updateTyping(uid, null, typing: false);
      });
  }

  void _updateTyping(String uid, String? displayName, {required bool typing}) {
    _typingUsers.removeWhere((u) => u.uid == uid);
    if (typing) _typingUsers.add(TypingUser(uid: uid, displayName: displayName));
    _typingController.add(List.unmodifiable(_typingUsers));
  }

  Timer? _typingDebounce;

  void sendTyping() {
    _socket?.emit('typing_public_activity', listingId);
    _typingDebounce?.cancel();
    _typingDebounce = Timer(const Duration(seconds: 3), stopTyping);
  }

  void stopTyping() {
    _typingDebounce?.cancel();
    _socket?.emit('stop_typing_public_activity', listingId);
  }

  void dispose() {
    _typingDebounce?.cancel();
    _socket?.emit('leave_public_activity', listingId);
    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
    _messageController.close();
    _typingController.close();
  }
}

