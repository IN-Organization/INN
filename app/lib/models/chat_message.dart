class ChatMessage {
  final String id;
  final String planId;
  final String senderUid;
  final String? senderUsername;
  final String? senderDisplayName;
  final String? senderAvatarUrl;
  final String text;
  final DateTime createdAt;

  const ChatMessage({
    required this.id,
    required this.planId,
    required this.senderUid,
    this.senderUsername,
    this.senderDisplayName,
    this.senderAvatarUrl,
    required this.text,
    required this.createdAt,
  });

  String get displayName =>
      senderDisplayName?.isNotEmpty == true
          ? senderDisplayName!
          : senderUsername?.isNotEmpty == true
              ? senderUsername!
              : 'Unknown';

  static ChatMessage fromMap(Map<String, dynamic> map) {
    return ChatMessage(
      id: _str(map['id']),
      planId: _str(map['planId'] ?? map['plan_id']),
      senderUid: _str(map['senderUid'] ?? map['sender_uid']),
      senderUsername: map['senderUsername'] as String? ??
          map['sender_username'] as String?,
      senderDisplayName: map['senderDisplayName'] as String? ??
          map['sender_display_name'] as String?,
      senderAvatarUrl: map['senderAvatarUrl'] as String? ??
          map['sender_avatar_url'] as String?,
      text: _str(map['text']),
      createdAt: _parseDate(map['createdAt'] ?? map['created_at']),
    );
  }

  static String _str(dynamic v, [String fallback = '']) {
    if (v == null) return fallback;
    return v.toString();
  }

  static DateTime _parseDate(dynamic v) {
    if (v == null) return DateTime.now();
    if (v is DateTime) return v;
    return DateTime.tryParse(v.toString()) ?? DateTime.now();
  }
}
