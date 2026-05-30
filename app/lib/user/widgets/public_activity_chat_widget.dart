import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:app/app_colors.dart';
import 'package:app/models/chat_message.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/plan_chat_service.dart' show TypingUser;
import 'package:app/services/public_activity_chat_service.dart';

const double _kPublicChatHeaderHeight = 44.0;
const double _kPublicChatExpandedHeight = 420.0;
const double _kPublicChatInputBarHeight = 54.0;

class PublicActivityChatWidget extends StatefulWidget {
  final String listingId;
  final AppUser currentUser;
  final Color textColor;
  final Color subColor;
  final bool isDark;
  final bool showHeader;
  final double expandedHeight;
  final bool transparentContainer;

  const PublicActivityChatWidget({
    super.key,
    required this.listingId,
    required this.currentUser,
    required this.textColor,
    required this.subColor,
    required this.isDark,
    this.showHeader = true,
    this.expandedHeight = _kPublicChatExpandedHeight,
    this.transparentContainer = false,
  });

  @override
  State<PublicActivityChatWidget> createState() => _PublicActivityChatWidgetState();
}

class _PublicActivityChatWidgetState extends State<PublicActivityChatWidget>
    with SingleTickerProviderStateMixin {
  late final PublicActivityChatService _chat;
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

  late final AnimationController _dotAnim;

  @override
  void initState() {
    super.initState();
    _dotAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat();
    _chat = PublicActivityChatService(
      listingId: widget.listingId,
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

    final optimistic = ChatMessage(
      id: 'pending_${DateTime.now().millisecondsSinceEpoch}',
      planId: widget.listingId,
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
    final surfaceColor = widget.transparentContainer
        ? Colors.transparent
        : (isDark ? const Color(0xFF1A1E22) : const Color(0xFFF7F8FA));
    const myBubbleColor = innGreen;
    final theirBubbleColor = isDark ? const Color(0xFF2C3036) : Colors.white;
    final theirBubbleBorder = isDark ? Colors.transparent : borderColor;

    final isExpanded = widget.showHeader ? _expanded : true;
    final fillsAvailableHeight =
        !widget.showHeader && widget.transparentContainer;

    Widget chatSurface = Container(
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: widget.transparentContainer
            ? BorderRadius.zero
            : BorderRadius.circular(16),
        border: widget.transparentContainer
            ? null
            : Border.all(color: borderColor),
      ),
      clipBehavior:
          widget.transparentContainer ? Clip.none : Clip.antiAlias,
      child: Column(
        children: [
          Expanded(
            child: _buildMessageList(
              isDark,
              theirBubbleColor,
              theirBubbleBorder,
              myBubbleColor,
            ),
          ),
          if (_typingUsers.isNotEmpty)
            _PublicTypingIndicator(
              users: _typingUsers,
              subColor: widget.subColor,
              dotAnim: _dotAnim,
              isDark: isDark,
            ),
          if (!_forbidden)
            _PublicInputBar(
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
    );

    if (!fillsAvailableHeight) {
      chatSurface = SizedBox(
        height: widget.expandedHeight,
        child: chatSurface,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.showHeader)
          GestureDetector(
            onTap: () => setState(() => _expanded = !_expanded),
            behavior: HitTestBehavior.opaque,
            child: SizedBox(
              height: _kPublicChatHeaderHeight,
              child: Row(
                children: [
                  const Icon(Icons.chat_bubble_outline_rounded, size: 16, color: innGreen),
                  const SizedBox(width: 8),
                  Text(
                    'Activity Chat',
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
        if (isExpanded)
          fillsAvailableHeight ? Expanded(child: chatSurface) : chatSurface,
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
          child: CircularProgressIndicator(strokeWidth: 2, color: innGreen),
        ),
      );
    }
    if (_forbidden) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Only host and approved joiners can use activity chat.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: widget.subColor, height: 1.4),
          ),
        ),
      );
    }
    if (_messages.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'No messages yet.\nStart the activity conversation!',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: widget.subColor, height: 1.4),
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
        return _PublicChatBubble(
          message: msg,
          isMe: isMe,
          showHeader: showHeader,
          myBubbleColor: myBubble,
          theirBubbleColor: theirBubble,
          theirBubbleBorder: theirBubbleBorder,
          textColor: widget.textColor,
          subColor: widget.subColor,
        );
      },
    );
  }
}

class _PublicChatBubble extends StatelessWidget {
  final ChatMessage message;
  final bool isMe;
  final bool showHeader;
  final Color myBubbleColor;
  final Color theirBubbleColor;
  final Color theirBubbleBorder;
  final Color textColor;
  final Color subColor;

  const _PublicChatBubble({
    required this.message,
    required this.isMe,
    required this.showHeader,
    required this.myBubbleColor,
    required this.theirBubbleColor,
    required this.theirBubbleBorder,
    required this.textColor,
    required this.subColor,
  });

  @override
  Widget build(BuildContext context) {
    final timeStr = DateFormat('h:mm a').format(message.createdAt.toLocal());
    return Padding(
      padding: EdgeInsets.only(bottom: 4, top: showHeader ? 10 : 2),
      child: Row(
        mainAxisAlignment: isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isMe) ...[
            _PublicAvatar(
              avatarUrl: message.senderAvatarUrl,
              size: 28,
              show: showHeader,
            ),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Column(
              crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                if (showHeader)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3, left: 2, right: 2),
                    child: isMe
                        ? Align(
                            alignment: Alignment.centerRight,
                            child: Text(
                              timeStr,
                              style: TextStyle(fontSize: 10, color: subColor),
                            ),
                          )
                        : Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                message.displayName,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w400,
                                  color: textColor,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                timeStr,
                                style: TextStyle(fontSize: 10, color: subColor),
                              ),
                            ],
                          ),
                  ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: isMe ? myBubbleColor : theirBubbleColor,
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(16),
                      topRight: const Radius.circular(16),
                      bottomLeft: Radius.circular(isMe ? 16 : 4),
                      bottomRight: Radius.circular(isMe ? 4 : 16),
                    ),
                    border: isMe ? null : Border.all(color: theirBubbleBorder, width: 0.5),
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
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PublicAvatar extends StatelessWidget {
  final String? avatarUrl;
  final double size;
  final bool show;

  const _PublicAvatar({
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
        decoration: const BoxDecoration(color: innGreen, shape: BoxShape.circle),
        child: const Center(
          child: Icon(Icons.person_rounded, size: 16, color: Colors.white),
        ),
      );
}

class _PublicTypingIndicator extends StatelessWidget {
  final List<TypingUser> users;
  final Color subColor;
  final AnimationController dotAnim;
  final bool isDark;

  const _PublicTypingIndicator({
    required this.users,
    required this.subColor,
    required this.dotAnim,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      color: isDark
          ? Colors.white.withValues(alpha: 0.04)
          : Colors.black.withValues(alpha: 0.03),
      child: Row(
        children: [
          _PublicThreeDots(anim: dotAnim, color: subColor),
          const SizedBox(width: 8),
          Text(
            'Someone is typing',
            style: TextStyle(fontSize: 12, color: subColor),
          ),
        ],
      ),
    );
  }
}

class _PublicThreeDots extends StatelessWidget {
  final AnimationController anim;
  final Color color;

  const _PublicThreeDots({required this.anim, required this.color});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: anim,
      builder: (_, __) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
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
    if (t < 0.5) return (t * 2).clamp(0.0, 1.0);
    return ((1.0 - t) * 2).clamp(0.0, 1.0);
  }
}

class _PublicInputBar extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool sending;
  final bool isDark;
  final Color subColor;
  final ValueChanged<String> onChanged;
  final VoidCallback onSend;

  const _PublicInputBar({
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
    final fieldBg = isDark
        ? Colors.white.withValues(alpha: 0.07)
        : Colors.black.withValues(alpha: 0.04);
    return Container(
      height: _kPublicChatInputBarHeight,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: fieldBg,
          borderRadius: BorderRadius.circular(27),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  focusNode: focusNode,
                  onChanged: onChanged,
                  onSubmitted: (_) => onSend(),
                  maxLines: 1,
                  textInputAction: TextInputAction.send,
                  style: const TextStyle(fontSize: 14),
                  decoration: InputDecoration(
                    hintText: 'Message activity joiners…',
                    hintStyle: TextStyle(fontSize: 13, color: subColor),
                    contentPadding: EdgeInsets.zero,
                    border: InputBorder.none,
                    isDense: true,
                    isCollapsed: true,
                  ),
                ),
              ),
              SizedBox(
                width: 36,
                height: 36,
                child: sending
                    ? const Padding(
                        padding: EdgeInsets.all(8),
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: innGreen,
                        ),
                      )
                    : GestureDetector(
                        onTap: onSend,
                        child: Container(
                          decoration: const BoxDecoration(
                            color: innGreen,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.arrow_upward_rounded,
                            size: 18,
                            color: Colors.white,
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

