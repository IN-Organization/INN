import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/api_client.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/services/friend_service.dart';
import 'package:app/user/pages/hosted_plan_detail_screen.dart';
import 'package:app/user/pages/public_activity_detail_screen.dart';
import 'package:app/user/notifications_local_store.dart';
import 'package:app/user/user_notification_provider.dart';

class UserNotificationsScreen extends StatefulWidget {
  final AppUser user;
  /// Separate cache keys when the same device switches between user and vendor accounts.
  final String storageScope;
  /// When set, booking notifications for vendors open the schedule tab instead of user flows.
  final VoidCallback? onVendorBookingTap;

  const UserNotificationsScreen({
    super.key,
    required this.user,
    this.storageScope = 'user',
    this.onVendorBookingTap,
  });

  @override
  State<UserNotificationsScreen> createState() => _UserNotificationsScreenState();
}

class _UserNotificationsScreenState extends State<UserNotificationsScreen> {
  final InnApiService _api = InnApiService();
  final FriendService _friendService = FriendService();
  final ScrollController _scrollController = ScrollController();

  List<Map<String, dynamic>> _rows = [];
  InnNotificationCursor? _nextCursor;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _bootstrap();
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients || _loadingMore || _nextCursor == null) {
      return;
    }
    final pos = _scrollController.position;
    if (pos.pixels > pos.maxScrollExtent - 320) {
      _loadMore();
    }
  }

  Future<void> _bootstrap() async {
    final cached = await NotificationsLocalStore.loadItems(scope: widget.storageScope);
    if (cached.isNotEmpty && mounted) {
      setState(() {
        _rows = cached;
        _loading = false;
      });
    } else if (mounted) {
      setState(() {
        _loading = true;
      });
    }
    await _refreshFromNetwork();
  }

  Future<void> _refreshFromNetwork() async {
    if (!mounted) return;
    setState(() {
      _error = null;
      if (_rows.isEmpty) _loading = true;
    });
    try {
      final anchor = await NotificationsLocalStore.loadAnchor(scope: widget.storageScope);
      if (anchor.created != null &&
          anchor.id != null &&
          anchor.created!.isNotEmpty &&
          anchor.id!.isNotEmpty) {
        final syncItems = await _api.syncNotifications(
          afterCreatedAt: anchor.created!,
          afterId: anchor.id!,
        );
        _rows = NotificationsLocalStore.mergeById(_rows, syncItems);
      }

      final page = await _api.getNotificationsPage(limit: 20);
      _rows = NotificationsLocalStore.mergeById(_rows, page.items);
      _nextCursor = page.nextCursor;
      await NotificationsLocalStore.saveItemsAndAnchor(_rows, scope: widget.storageScope);
      if (!mounted) return;
      context.read<UserNotificationProvider>().setUnreadCount(page.unreadCount);
      setState(() {
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toUserMessage();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<Map<String, dynamic>?> _tryFindListingInFeed(
    String listingId,
  ) async {
    try {
      final list = await _api.listPublicActivities();
      for (final m in list) {
        if (m['id']?.toString() == listingId) {
          return m;
        }
      }
    } catch (_) {
      /* ignore */
    }
    return null;
  }

  Future<void> _loadMore() async {
    if (_loadingMore || _nextCursor == null) return;
    setState(() => _loadingMore = true);
    try {
      final c = _nextCursor!;
      final page = await _api.getNotificationsPage(
        limit: 20,
        cursorCreatedAt: c.createdAt,
        cursorId: c.id,
      );
      _rows = NotificationsLocalStore.mergeById(_rows, page.items);
      _nextCursor = page.nextCursor;
      await NotificationsLocalStore.saveItemsAndAnchor(_rows, scope: widget.storageScope);
      if (!mounted) return;
      setState(() {
        _loadingMore = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingMore = false);
    }
  }

  int _localUnreadCount() {
    var n = 0;
    for (final m in _rows) {
      final readAt = m['readAt'] ?? m['read_at'];
      if (readAt == null) n++;
    }
    return n;
  }

  Future<void> _markAllAsRead() async {
    try {
      await _api.markAllNotificationsRead();
      if (!mounted) return;
      setState(() {
        for (final m in _rows) {
          m['readAt'] = DateTime.now().toUtc().toIso8601String();
        }
      });
      await NotificationsLocalStore.saveItemsAndAnchor(_rows, scope: widget.storageScope);
      if (!mounted) return;
      context.read<UserNotificationProvider>().setUnreadCount(0);
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toUserMessage())),
      );
    }
  }

  Future<void> _markAsRead(String notificationId) async {
    try {
      await _api.markNotificationRead(notificationId);
      if (!mounted) return;
      setState(() {
        for (final m in _rows) {
          if (m['id'] == notificationId) {
            m['readAt'] = DateTime.now().toUtc().toIso8601String();
          }
        }
      });
      await NotificationsLocalStore.saveItemsAndAnchor(_rows, scope: widget.storageScope);
      if (!mounted) return;
      context.read<UserNotificationProvider>().setUnreadCount(_localUnreadCount());
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toUserMessage())),
      );
    }
  }

  String _getTimeAgo(DateTime timestamp) {
    final difference = DateTime.now().difference(timestamp);
    if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m ago';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}h ago';
    } else if (difference.inDays < 7) {
      return '${difference.inDays}d ago';
    } else {
      return '${(difference.inDays / 7).floor()}w ago';
    }
  }

  IconData _getNotificationIcon(NotificationType type) {
    switch (type) {
      case NotificationType.planInvite:
        return Icons.event_available_rounded;
      case NotificationType.planUpdate:
        return Icons.update_rounded;
      case NotificationType.planReminder:
        return Icons.alarm_rounded;
      case NotificationType.friendRequest:
        return Icons.person_add_rounded;
      case NotificationType.planCancelled:
        return Icons.event_busy_rounded;
      case NotificationType.splitPayment:
        return Icons.payments_rounded;
      case NotificationType.vendorBookingCreated:
        return Icons.event_available_rounded;
      case NotificationType.vendorBookingCancelled:
        return Icons.event_busy_rounded;
    }
  }

  Color _getNotificationColor(NotificationType type) {
    switch (type) {
      case NotificationType.planInvite:
        return innGreen;
      case NotificationType.planUpdate:
        return Colors.blue;
      case NotificationType.planReminder:
        return Colors.orange;
      case NotificationType.friendRequest:
        return Colors.purple;
      case NotificationType.planCancelled:
        return Colors.red;
      case NotificationType.splitPayment:
        return Colors.teal;
      case NotificationType.vendorBookingCreated:
        return innGreen;
      case NotificationType.vendorBookingCancelled:
        return Colors.red;
    }
  }

  String? _friendRequestProfilePhotoUrl(NotificationItem notification) {
    if (notification.type != NotificationType.friendRequest) return null;
    final meta = notification.metadata;
    if (meta == null) return null;
    for (final key in const [
      'requesterProfilePhotoUrl',
      'requester_profile_photo_url',
      'senderProfilePhotoUrl',
      'sender_profile_photo_url',
      'profilePhotoUrl',
      'profile_photo_url',
      'photoUrl',
      'photo_url',
      'avatarUrl',
      'avatar_url',
    ]) {
      final raw = meta[key];
      final url = raw?.toString().trim() ?? '';
      if (url.isNotEmpty && url != 'null') return url;
    }
    return null;
  }

  String? _friendRequestRequesterUid(
    NotificationItem notification,
    Map<String, dynamic> row,
  ) {
    if (notification.type != NotificationType.friendRequest) return null;
    final meta = notification.metadata;
    final candidates = <dynamic>[
      meta?['requesterUid'],
      meta?['requester_uid'],
      meta?['senderUid'],
      meta?['sender_uid'],
      meta?['fromUserId'],
      meta?['from_user_id'],
      meta?['senderId'],
      meta?['sender_id'],
      row['requesterUid'],
      row['requester_uid'],
      row['senderUid'],
      row['sender_uid'],
      row['fromUserId'],
      row['from_user_id'],
      row['senderId'],
      row['sender_id'],
    ];
    for (final raw in candidates) {
      final uid = raw?.toString().trim() ?? '';
      if (uid.isNotEmpty && uid != 'null') return uid;
    }
    return null;
  }

  Widget _notificationLeading(
    NotificationItem notification,
    Map<String, dynamic> row,
  ) {
    final iconColor = _getNotificationColor(notification.type);
    final fallback = Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: iconColor.withOpacity(0.1),
        shape: BoxShape.circle,
      ),
      child: Icon(
        _getNotificationIcon(notification.type),
        color: iconColor,
        size: 22,
      ),
    );

    if (notification.type != NotificationType.friendRequest) return fallback;

    final directUrl = _friendRequestProfilePhotoUrl(notification);
    if (directUrl != null) {
      return ClipOval(
        child: Image.network(
          directUrl,
          width: 44,
          height: 44,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => fallback,
        ),
      );
    }

    final requesterUid = _friendRequestRequesterUid(notification, row);
    if (requesterUid == null || requesterUid.isEmpty) return fallback;

    return FutureBuilder<AppUser?>(
      future: _friendService.getUserByUidMemo(requesterUid),
      builder: (context, snap) {
        final url = snap.data?.profilePhotoUrl?.trim() ?? '';
        if (url.isEmpty) return fallback;
        return ClipOval(
          child: Image.network(
            url,
            width: 44,
            height: 44,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => fallback,
          ),
        );
      },
    );
  }

  DateTime _startOfDay(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  String _sectionLabelForTimestamp(DateTime timestamp) {
    final now = DateTime.now();
    final todayStart = _startOfDay(now);
    final yesterdayStart = todayStart.subtract(const Duration(days: 1));
    final sevenDaysStart = todayStart.subtract(const Duration(days: 7));
    final thirtyDaysStart = todayStart.subtract(const Duration(days: 30));
    final tsDay = _startOfDay(timestamp);

    if (!tsDay.isBefore(todayStart)) return 'Today';
    if (tsDay == yesterdayStart) return 'Yesterday';
    if (tsDay.isAfter(sevenDaysStart) && tsDay.isBefore(yesterdayStart)) {
      return 'Last 7 days';
    }
    if (tsDay.isAfter(thirtyDaysStart) && tsDay.isBefore(sevenDaysStart)) {
      return 'Last 30 days';
    }
    // Keep older notifications visible under the oldest bucket.
    return 'Last 30 days';
  }

  List<_NotificationListEntry> _buildSectionedEntries() {
    final entries = <_NotificationListEntry>[];
    String? lastSection;
    for (final row in _rows) {
      final notification = NotificationItem.fromApi(row);
      final section = _sectionLabelForTimestamp(notification.timestamp);
      if (section != lastSection) {
        entries.add(_NotificationListEntry.header(section));
        lastSection = section;
      }
      entries.add(_NotificationListEntry.item(row));
    }
    return entries;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final secondaryTextColor =
        isDark ? Colors.grey.shade400 : Colors.grey.shade600;
    final unreadCount = _localUnreadCount();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_rounded, color: textColor),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Notifications',
          style: TextStyle(
            color: textColor,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          if (!_loading && unreadCount > 0)
            TextButton(
              onPressed: _markAllAsRead,
              child: const Text(
                'Mark all read',
                style: TextStyle(
                  color: innGreen,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: secondaryTextColor),
                        ),
                        const SizedBox(height: 16),
                        TextButton(
                          onPressed: _bootstrap,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : _rows.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.notifications_none_rounded,
                            size: 80,
                            color: secondaryTextColor.withOpacity(0.5),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'No notifications yet',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: textColor,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            "We'll notify you when something arrives",
                            style: TextStyle(
                              fontSize: 14,
                              color: secondaryTextColor,
                            ),
                          ),
                        ],
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _refreshFromNetwork,
                      child: Builder(
                        builder: (context) {
                          final entries = _buildSectionedEntries();
                          return ListView.builder(
                            controller: _scrollController,
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            itemCount: entries.length + (_loadingMore ? 1 : 0),
                            itemBuilder: (context, index) {
                              if (index >= entries.length) {
                                return const Padding(
                                  padding: EdgeInsets.all(16),
                                  child: Center(
                                    child: SizedBox(
                                      width: 24,
                                      height: 24,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2),
                                    ),
                                  ),
                                );
                              }
                              final entry = entries[index];
                              if (entry.isHeader) {
                                return Padding(
                                  padding:
                                      const EdgeInsets.fromLTRB(20, 14, 20, 8),
                                  child: Text(
                                    entry.header!,
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w600,
                                      color: isDark ? Colors.white : Colors.black,
                                    ),
                                  ),
                                );
                              }

                              final row = entry.row!;
                              final notification = NotificationItem.fromApi(row);
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 20),
                                child: Dismissible(
                            key: Key(notification.id),
                            direction: DismissDirection.endToStart,
                            confirmDismiss: (_) async {
                              try {
                                await _api.clearNotification(notification.id);
                                return true;
                              } catch (e) {
                                if (context.mounted) {
                                  final msg = e is ApiException
                                      ? e.toUserMessage()
                                      : 'Clear failed: $e';
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text(msg)),
                                  );
                                }
                                return false;
                              }
                            },
                            onDismissed: (_) {
                              final wasUnread = !notification.isRead;
                              setState(() {
                                _rows.removeWhere((m) => m['id'] == notification.id);
                              });
                              NotificationsLocalStore.saveItemsAndAnchor(
                                _rows,
                                scope: widget.storageScope,
                              );
                              if (wasUnread && context.mounted) {
                                context
                                    .read<UserNotificationProvider>()
                                    .setUnreadCount(_localUnreadCount());
                              }
                            },
                            background: Container(
                              alignment: Alignment.centerRight,
                              padding: const EdgeInsets.only(right: 20),
                              color: Colors.red,
                              child: const Icon(
                                Icons.clear_all_rounded,
                                color: Colors.white,
                                size: 28,
                              ),
                            ),
                            child: InkWell(
                              onTap: () async {
                                if (!notification.isRead) {
                                  await _markAsRead(notification.id);
                                }
                                if (!context.mounted) return;
                                if (notification.type ==
                                        NotificationType.vendorBookingCreated ||
                                    notification.type ==
                                        NotificationType.vendorBookingCancelled) {
                                  widget.onVendorBookingTap?.call();
                                  if (widget.onVendorBookingTap != null) {
                                    Navigator.pop(context);
                                  }
                                  return;
                                }
                                final meta = notification.metadata;
                                if (meta == null) return;
                                final planId = _metaIdString(meta, const [
                                  'planId',
                                  'plan_id',
                                ]);
                                final listingId = _metaIdString(meta, const [
                                  'listingId',
                                  'listing_id',
                                ]);

                                if (notification.type ==
                                        NotificationType.planInvite &&
                                    planId != null) {
                                  await Navigator.of(context).push<void>(
                                    MaterialPageRoute<void>(
                                      builder: (_) => HostedPlanDetailScreen(
                                        user: widget.user,
                                        hostedPlanId: planId,
                                      ),
                                    ),
                                  );
                                  return;
                                }

                                if (notification.type ==
                                    NotificationType.splitPayment) {
                                  if (planId != null) {
                                    await Navigator.of(context).push<void>(
                                      MaterialPageRoute<void>(
                                        builder: (_) =>
                                            HostedPlanDetailScreen(
                                          user: widget.user,
                                          hostedPlanId: planId,
                                        ),
                                      ),
                                    );
                                    return;
                                  }
                                  if (listingId != null) {
                                    Map<String, dynamic>? listingMap =
                                        await _api.getPublicActivityByIdForViewer(
                                      listingId,
                                    );
                                    listingMap ??= await _tryFindListingInFeed(
                                      listingId,
                                    );
                                    if (!context.mounted) return;
                                    if (listingMap == null) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Could not open this activity.',
                                          ),
                                        ),
                                      );
                                      return;
                                    }
                                    final resolvedListing = listingMap;
                                    await Navigator.of(context).push<void>(
                                      MaterialPageRoute<void>(
                                        builder: (_) =>
                                            PublicActivityDetailScreen(
                                          user: widget.user,
                                          listing: Map<String, dynamic>.from(
                                            resolvedListing,
                                          ),
                                        ),
                                      ),
                                    );
                                  }
                                }
                              },
                              child: Container(
                                decoration: BoxDecoration(
                                  color: notification.isRead
                                      ? Colors.transparent
                                      : innGreen.withOpacity(0.05),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 16,
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _notificationLeading(notification, row),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  notification.title,
                                                  style: TextStyle(
                                                    fontSize: 15,
                                                    fontWeight: notification.isRead
                                                        ? FontWeight.w600
                                                        : FontWeight.w700,
                                                    color: textColor,
                                                  ),
                                                ),
                                              ),
                                              if (!notification.isRead)
                                                Container(
                                                  width: 8,
                                                  height: 8,
                                                  decoration: const BoxDecoration(
                                                    color: innGreen,
                                                    shape: BoxShape.circle,
                                                  ),
                                                ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            notification.message,
                                            style: TextStyle(
                                              fontSize: 14,
                                              color: secondaryTextColor,
                                              height: 1.4,
                                            ),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            _getTimeAgo(notification.timestamp),
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: secondaryTextColor
                                                  .withOpacity(0.7),
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                              );
                            },
                          );
                        },
                      ),
                    ),
    );
  }
}

class _NotificationListEntry {
  final String? header;
  final Map<String, dynamic>? row;

  const _NotificationListEntry.header(this.header) : row = null;
  const _NotificationListEntry.item(this.row) : header = null;

  bool get isHeader => header != null;
}

NotificationType _notificationTypeFromApi(String? raw) {
  switch (raw) {
    case 'friend_request':
      return NotificationType.friendRequest;
    case 'plan_invite':
      return NotificationType.planInvite;
    case 'plan_reminder':
      return NotificationType.planReminder;
    case 'plan_update':
      return NotificationType.planUpdate;
    case 'plan_cancelled':
      return NotificationType.planCancelled;
    case 'split_payment_reminder':
    case 'split_payment_owed':
      return NotificationType.splitPayment;
    case 'vendor_booking_created':
      return NotificationType.vendorBookingCreated;
    case 'vendor_booking_cancelled':
      return NotificationType.vendorBookingCancelled;
    default:
      return NotificationType.planUpdate;
  }
}

class NotificationItem {
  final String id;
  final NotificationType type;
  final String title;
  final String message;
  final DateTime timestamp;
  final Map<String, dynamic>? metadata;
  bool isRead;

  NotificationItem({
    required this.id,
    required this.type,
    required this.title,
    required this.message,
    required this.timestamp,
    required this.isRead,
    this.metadata,
  });

  factory NotificationItem.fromApi(Map<String, dynamic> m) {
    final created =
        m['createdAt'] as String? ?? m['created_at'] as String? ?? '';
    final readAt = m['readAt'] ?? m['read_at'];
    DateTime ts;
    try {
      ts = DateTime.parse(created).toLocal();
    } catch (_) {
      ts = DateTime.now();
    }
    Map<String, dynamic>? meta;
    final rawMeta = m['metadata'];
    if (rawMeta is Map) {
      meta = Map<String, dynamic>.from(rawMeta);
    }
    return NotificationItem(
      id: m['id'] as String,
      type: _notificationTypeFromApi(m['type'] as String?),
      title: (m['title'] as String?) ?? '',
      message: (m['message'] as String?) ?? '',
      timestamp: ts,
      isRead: readAt != null,
      metadata: meta,
    );
  }
}

enum NotificationType {
  planInvite,
  planUpdate,
  planReminder,
  friendRequest,
  planCancelled,
  splitPayment,
  vendorBookingCreated,
  vendorBookingCancelled,
}

/// Non-empty metadata id, or null if missing / JSON null.
String? _metaIdString(Map<String, dynamic> meta, List<String> keys) {
  for (final k in keys) {
    final v = meta[k];
    if (v == null) continue;
    final s = v.toString().trim();
    if (s.isEmpty || s == 'null') continue;
    return s;
  }
  return null;
}
