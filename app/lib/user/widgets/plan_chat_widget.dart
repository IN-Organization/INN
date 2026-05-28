import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:app/app_colors.dart';
import 'package:app/models/chat_message.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/plan_chat_service.dart';

const double _kChatHeaderHeight = 44.0;
const double _kChatExpandedHeight = 420.0;
const double _kInputBarHeight = 52.0;

/// Embedded plan chat section.
///
/// Drop this widget inside a scrolling column as the last section before
/// the bottom padding.  It manages its own height and is keyboard-aware via
/// [MediaQuery.viewInsetsOf].
class PlanChatWidget extends StatefulWidget {
  final String planId;
  final AppUser currentUser;
  final Color textColor;
  final Color subColor;
  final bool isDark;

  const PlanChatWidget({
    super.key,
    required this.planId,
    required this.currentUser,
    required this.textColor,
    required this.subColor,
    required this.isDark,
  });

  @override
  State<PlanChatWidget> createState() => _PlanChatWidgetState();
}

class _PlanChatWidgetState extends State<PlanChatWidget>
    with SingleTickerProviderStateMixin {
  late final PlanChatService _chat;
  final _messages = <ChatMessage>[];
  final _scrollController = ScrollController();
  final _inputController = TextEditingController();
  final _inputFocus = FocusNode();

  List<TypingUser> _typingUsers = [];

  StreamSubscription<ChatMessage>? _msgSub;
  StreamSubscription<List<TypingUser>>? _typingSub;

  bool _loading = true;
  bool _forbidden = false;
  bool _sending = false;
  bool _expanded = true;

  // Typing animation controller (3-dot bounce)
  late final AnimationController _dotAnim;

  @override
  void initState() {
    super.initState();

    _dotAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat();

    _chat = PlanChatService(
      planId: widget.planId,
      currentUserUid: widget.currentUser.uid,
    );

    _init();
  }

  Future<void> _init() async {
    await _loadMessages();
    await _chat.connect();
    _msgSub = _chat.messageStream.listen((msg) {
      if (!mounted) return;
      setState(() => _messages.add(msg));
      _scrollToBottom();
    });
    _typingSub = _chat.typingStream.listen((users) {
      if (!mounted) return;
      setState(() => _typingUsers = users);
    });
  }

  Future<void> _loadMessages() async {
    if (!mounted) return;
    setState(() => _loading = true);
    try {
      final msgs = await _chat.getMessages();
      if (!mounted) return;
      setState(() {
        _messages
          ..clear()
          ..addAll(msgs);
        _loading = false;
        _forbidden = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
    } catch (e) {
      if (!mounted) return;
      final isForbidden = e.toString().contains('403') ||
          e.toString().contains('FORBIDDEN') ||
          e.toString().contains('NOT_FOUND');
      setState(() {
        _loading = false;
        _forbidden = isForbidden;
      });
    }
  }

  void _scrollToBottom() {
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      _scrollController.position.maxScrollExtent,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  Future<void> _send() async {
    final text = _inputController.text.trim();
    if (text.isEmpty || _sending) return;
    _inputController.clear();
    _chat.stopTyping();

    // Optimistic insert
    final optimistic = ChatMessage(
      id: 'pending_${DateTime.now().millisecondsSinceEpoch}',
      planId: widget.planId,
      senderUid: widget.currentUser.uid,
      senderUsername: widget.currentUser.username,
      senderDisplayName: widget.currentUser.name,
      senderAvatarUrl: widget.currentUser.profilePhotoUrl,
      text: text,
      createdAt: DateTime.now(),
    );

    setState(() {
      _messages.add(optimistic);
      _sending = true;
    });
    _scrollToBottom();

    try {
      final confirmed = await _chat.sendMessage(text);
      if (!mounted) return;
      setState(() {
        final idx = _messages.indexWhere((m) => m.id == optimistic.id);
        if (idx != -1) _messages[idx] = confirmed;
        _sending = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _messages.removeWhere((m) => m.id == optimistic.id);
        _sending = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not send message: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _onInputChanged(String value) {
    if (value.trim().isEmpty) {
      _chat.stopTyping();
    } else {
      _chat.sendTyping();
    }
  }

  @override
  void dispose() {
    _msgSub?.cancel();
    _typingSub?.cancel();
    _chat.dispose();
    _scrollController.dispose();
    _inputController.dispose();
    _inputFocus.dispose();
    _dotAnim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.1)
        : Colors.black.withValues(alpha: 0.07);
    final surfaceColor = isDark ? const Color(0xFF1A1E22) : const Color(0xFFF7F8FA);
    const myBubbleColor = innGreen;
    final theirBubbleColor = isDark ? const Color(0xFF2C3036) : Colors.white;
    final theirBubbleBorder = isDark ? Colors.transparent : borderColor;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Section header row (tap to collapse/expand)
        GestureDetector(
          onTap: () => setState(() => _expanded = !_expanded),
          behavior: HitTestBehavior.opaque,
          child: SizedBox(
            height: _kChatHeaderHeight,
            child: Row(
              children: [
                const Icon(Icons.chat_bubble_outline_rounded,
                    size: 16, color: innGreen),
                const SizedBox(width: 8),
                Text(
                  'Plan Chat',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: widget.textColor,
                  ),
                ),
                const Spacer(),
                Icon(
                  _expanded
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  size: 20,
                  color: widget.subColor,
                ),
              ],
            ),
          ),
        ),

        if (_expanded) ...[
          Container(
            height: _kChatExpandedHeight,
            decoration: BoxDecoration(
              color: surfaceColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                // Message list
                Expanded(child: _buildMessageList(isDark, theirBubbleColor,
                    theirBubbleBorder, myBubbleColor)),
                // Typing indicator
                if (_typingUsers.isNotEmpty)
                  _TypingIndicator(
                    users: _typingUsers,
                    subColor: widget.subColor,
                    dotAnim: _dotAnim,
                    isDark: isDark,
                  ),
                // Input bar
                if (!_forbidden)
                  _InputBar(
                    controller: _inputController,
                    focusNode: _inputFocus,
                    sending: _sending,
                    isDark: isDark,
                    subColor: widget.subColor,
                    onChanged: _onInputChanged,
                    onSend: _send,
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildMessageList(
    bool isDark,
    Color theirBubble,
    Color theirBubbleBorder,
    Color myBubble,
  ) {
    if (_loading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: innGreen,
          ),
        ),
      );
    }

    if (_forbidden) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.lock_outline_rounded,
                  size: 32, color: widget.subColor),
              const SizedBox(height: 10),
              Text(
                'Only accepted participants\ncan view the plan chat.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: widget.subColor,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_messages.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'No messages yet.\nSay something to the group!',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: widget.subColor,
              height: 1.4,
            ),
          ),
        ),
      );
    }

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      itemCount: _messages.length,
      itemBuilder: (_, i) {
        final msg = _messages[i];
        final isMe = msg.senderUid == widget.currentUser.uid;
        final prevMsg = i > 0 ? _messages[i - 1] : null;
        final showHeader = prevMsg == null ||
            prevMsg.senderUid != msg.senderUid ||
            msg.createdAt.difference(prevMsg.createdAt).inMinutes >= 5;

        return _ChatBubble(
          message: msg,
          isMe: isMe,
          showHeader: showHeader,
          isDark: isDark,
          myBubbleColor: myBubble,
          theirBubbleColor: theirBubble,
          theirBubbleBorder: theirBubbleBorder,
          subColor: widget.subColor,
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Chat bubble
// ---------------------------------------------------------------------------

class _ChatBubble extends StatelessWidget {
  final ChatMessage message;
  final bool isMe;
  final bool showHeader;
  final bool isDark;
  final Color myBubbleColor;
  final Color theirBubbleColor;
  final Color theirBubbleBorder;
  final Color subColor;

  const _ChatBubble({
    required this.message,
    required this.isMe,
    required this.showHeader,
    required this.isDark,
    required this.myBubbleColor,
    required this.theirBubbleColor,
    required this.theirBubbleBorder,
    required this.subColor,
  });

  @override
  Widget build(BuildContext context) {
    final timeStr = DateFormat('h:mm a').format(message.createdAt.toLocal());

    return Padding(
      padding: EdgeInsets.only(
        bottom: 4,
        top: showHeader ? 10 : 2,
      ),
      child: Row(
        mainAxisAlignment:
            isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isMe) ...[
            _Avatar(
              avatarUrl: message.senderAvatarUrl,
              size: 28,
              show: showHeader,
            ),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Column(
              crossAxisAlignment:
                  isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                if (showHeader && !isMe)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3, left: 2),
                    child: Text(
                      message.displayName,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: subColor,
                      ),
                    ),
                  ),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: isMe ? myBubbleColor : theirBubbleColor,
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(16),
                      topRight: const Radius.circular(16),
                      bottomLeft: Radius.circular(isMe ? 16 : 4),
                      bottomRight: Radius.circular(isMe ? 4 : 16),
                    ),
                    border: isMe
                        ? null
                        : Border.all(color: theirBubbleBorder, width: 0.5),
                  ),
                  child: Text(
                    message.text,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.35,
                      color: isMe ? Colors.white : null,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 2, left: 2, right: 2),
                  child: Text(
                    timeStr,
                    style: TextStyle(fontSize: 10, color: subColor),
                  ),
                ),
              ],
            ),
          ),
          if (isMe) const SizedBox(width: 4),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Avatar
// ---------------------------------------------------------------------------

class _Avatar extends StatelessWidget {
  final String? avatarUrl;
  final double size;
  final bool show;

  const _Avatar({
    required this.avatarUrl,
    required this.size,
    required this.show,
  });

  @override
  Widget build(BuildContext context) {
    if (!show) return SizedBox(width: size);
    final url = avatarUrl;
    if (url != null && url.isNotEmpty) {
      return ClipOval(
        child: CachedNetworkImage(
          imageUrl: url,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorWidget: (_, __, ___) => _placeholder(size),
        ),
      );
    }
    return _placeholder(size);
  }

  Widget _placeholder(double size) => Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(
          color: innGreen,
          shape: BoxShape.circle,
        ),
        child: const Center(
          child: Icon(Icons.person_rounded, size: 16, color: Colors.white),
        ),
      );
}

// ---------------------------------------------------------------------------
// Typing indicator
// ---------------------------------------------------------------------------

class _TypingIndicator extends StatelessWidget {
  final List<TypingUser> users;
  final Color subColor;
  final AnimationController dotAnim;
  final bool isDark;

  const _TypingIndicator({
    required this.users,
    required this.subColor,
    required this.dotAnim,
    required this.isDark,
  });

  String get _label {
    if (users.isEmpty) return '';
    final names = users
        .take(2)
        .map((u) => u.displayName?.isNotEmpty == true
            ? u.displayName!.split(' ').first
            : 'Someone')
        .toList();
    final base = names.join(' & ');
    return users.length > 2
        ? '$base +${users.length - 2} ${users.length == 3 ? 'is' : 'are'} typing'
        : '$base ${users.length == 1 ? 'is' : 'are'} typing';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      color: isDark
          ? Colors.white.withValues(alpha: 0.04)
          : Colors.black.withValues(alpha: 0.03),
      child: Row(
        children: [
          _ThreeDots(anim: dotAnim, color: subColor),
          const SizedBox(width: 8),
          Text(
            _label,
            style: TextStyle(fontSize: 12, color: subColor),
          ),
        ],
      ),
    );
  }
}

class _ThreeDots extends StatelessWidget {
  final AnimationController anim;
  final Color color;

  const _ThreeDots({required this.anim, required this.color});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: anim,
      builder: (_, __) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            // Each dot lags by 0.2 cycles
            final delay = i * 0.2;
            final t = ((anim.value - delay) % 1.0 + 1.0) % 1.0;
            final scale = 0.6 + 0.7 * _bounce(t);
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 1.5),
              child: Transform.scale(
                scale: scale,
                child: Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.6 + 0.4 * _bounce(t)),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }

  static double _bounce(double t) {
    // Smooth half-sine pulse
    if (t < 0.5) return (t * 2).clamp(0.0, 1.0);
    return ((1.0 - t) * 2).clamp(0.0, 1.0);
  }
}

// ---------------------------------------------------------------------------
// Input bar
// ---------------------------------------------------------------------------

class _InputBar extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool sending;
  final bool isDark;
  final Color subColor;
  final ValueChanged<String> onChanged;
  final VoidCallback onSend;

  const _InputBar({
    required this.controller,
    required this.focusNode,
    required this.sending,
    required this.isDark,
    required this.subColor,
    required this.onChanged,
    required this.onSend,
  });

  @override
  Widget build(BuildContext context) {
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.black.withValues(alpha: 0.09);
    final fieldBg = isDark
        ? Colors.white.withValues(alpha: 0.07)
        : Colors.black.withValues(alpha: 0.04);

    return Container(
      height: _kInputBarHeight,
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: borderColor, width: 0.5)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      child: Row(
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: fieldBg,
                borderRadius: BorderRadius.circular(22),
              ),
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                onChanged: onChanged,
                onSubmitted: (_) => onSend(),
                maxLines: 1,
                textInputAction: TextInputAction.send,
                style: const TextStyle(fontSize: 14),
                decoration: InputDecoration(
                  hintText: 'Message the group…',
                  hintStyle: TextStyle(fontSize: 13, color: subColor),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 0),
                  border: InputBorder.none,
                  isDense: true,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 36,
            height: 36,
            child: sending
                ? const Padding(
                    padding: EdgeInsets.all(8),
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: innGreen),
                  )
                : GestureDetector(
                    onTap: onSend,
                    child: Container(
                      decoration: const BoxDecoration(
                        color: innGreen,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.arrow_upward_rounded,
                          size: 18, color: Colors.white),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
