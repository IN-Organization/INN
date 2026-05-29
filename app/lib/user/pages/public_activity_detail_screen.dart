import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:app/app_colors.dart';
import 'package:app/models/public_activity_participant.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/api_client.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/user/pages/public_activity_chat_screen.dart';
import 'package:app/user/utils/public_activity_display_title.dart';
import 'package:app/services/plan_service.dart';
import 'package:app/user/widgets/plan_vendor_row.dart';
import 'package:app/user/widgets/public_activity_ticket_sheet.dart';
import 'package:app/user/widgets/split_payment_section.dart';
import 'package:app/user/widgets/who_is_in_participants_ui.dart';
import 'package:app/widgets/auth_widgets.dart';
import 'package:app/widgets/inn_settings_switch.dart';

/// Detail for a row from [InnApiService.listPublicActivities].
class PublicActivityDetailScreen extends StatefulWidget {
  final AppUser user;
  final Map<String, dynamic> listing;

  const PublicActivityDetailScreen({
    super.key,
    required this.user,
    required this.listing,
  });

  @override
  State<PublicActivityDetailScreen> createState() =>
      _PublicActivityDetailScreenState();
}

class _PublicActivityDetailScreenState extends State<PublicActivityDetailScreen> {
  final InnApiService _api = InnApiService();
  late Map<String, dynamic> _listing;
  bool _submitting = false;
  /// True until we resolve whether the user already has a join request for this listing.
  bool _joinStateLoading = true;
  /// `pending` | `accepted` | `rejected`, or null if none / still loading initial state.
  String? _myJoinRequestStatus;
  bool _hostJoinLoading = false;
  List<Map<String, dynamic>> _hostJoinRequests = const [];
  final Set<String> _hostJoinActing = <String>{};
  bool _listingIsPublic = false;
  bool _publicToggleBusy = false;
  late final TextEditingController _postTitleController;
  bool _postTitleSaveBusy = false;

  String _str(List<String> keys) {
    final m = _listing;
    for (final k in keys) {
      final o = m[k];
      if (o == null) continue;
      final s = o.toString().trim();
      if (s.isNotEmpty) return s;
    }
    return '';
  }

  DateTime? _parseDt(List<String> keys) {
    final s = _str(keys);
    if (s.isEmpty) return null;
    return DateTime.tryParse(s);
  }

  String get _listingId => _str(['id']);

  String get _vendorId => _str(['vendorId', 'vendor_id']);

  String get _hostUserId => _str(['hostUserId', 'host_user_id']);
  String get _bookingId => _str(['bookingId', 'booking_id']);

  bool get _isHost =>
      _hostUserId.isNotEmpty
          ? widget.user.uid == _hostUserId
          : widget.user.uid == _vendorId;

  @override
  void initState() {
    super.initState();
    _listing = Map<String, dynamic>.from(widget.listing);
    _listingIsPublic = _str(['status']).toLowerCase() == 'open';
    _postTitleController = TextEditingController(
      text: PublicActivityDisplayTitle.fromListing(_listing),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadMyJoinRequestStatus();
      _loadHostJoinRequests();
    });
  }

  @override
  void dispose() {
    _postTitleController.dispose();
    super.dispose();
  }

  String _resolvedPostTitle() {
    final custom = _postTitleController.text.trim();
    if (custom.isNotEmpty) return custom;
    return PublicActivityDisplayTitle.offeringDefault(_listing);
  }

  Future<void> _savePostTitle() async {
    final listingId = _listingId;
    if (listingId.isEmpty || _postTitleSaveBusy) return;
    final title = _resolvedPostTitle();
    if (title.isEmpty) return;
    setState(() => _postTitleSaveBusy = true);
    try {
      if (_listingIsPublic) {
        final updated = await _api.patchPublicActivityListingTitle(
          listingId: listingId,
          title: title,
        );
        if (!mounted) return;
        setState(() {
          _listing['title'] = updated['title'] ?? title;
        });
      } else {
        setState(() => _listing['title'] = title);
      }
      PlanService.notifyActivityBookingsChanged();
    } catch (e) {
      if (!mounted) return;
      final msg = e is ApiException ? e.toUserMessage() : e.toString();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
      );
    } finally {
      if (mounted) setState(() => _postTitleSaveBusy = false);
    }
  }

  Future<bool> _confirmListingPublicToggle(bool turningOn) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        return AlertDialog(
          title: Text(
            turningOn ? 'List as public activity?' : 'Stop public listing?',
          ),
          content: Text(
            turningOn
                ? 'Others will be able to find this activity and send join requests.'
                : 'This activity will be removed from public listings. Existing joiners keep access until the visit ends.',
            style: theme.textTheme.bodyMedium,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: innGreen,
                foregroundColor: Colors.white,
              ),
              child: Text(turningOn ? 'Turn on' : 'Turn off'),
            ),
          ],
        );
      },
    );
    return confirmed == true;
  }

  Future<void> _onListingPublicToggleRequested(bool value) async {
    if (value == _listingIsPublic || _publicToggleBusy) return;
    final ok = await _confirmListingPublicToggle(value);
    if (!ok || !mounted) return;
    await _onListingPublicToggle(value);
  }

  Future<void> _onListingPublicToggle(bool value) async {
    final bid = _bookingId;
    if (bid.isEmpty || _publicToggleBusy) return;
    setState(() => _publicToggleBusy = true);
    try {
      final res = await _api.patchBookingPublicActivityVisibility(
        bookingId: bid,
        isPublic: value,
        title: value ? _resolvedPostTitle() : null,
      );
      if (!mounted) return;
      setState(() {
        _listingIsPublic = value;
        _listing['status'] = value ? 'open' : 'closed';
        _listing['title'] = _resolvedPostTitle();
        final listingRow = res['listing'];
        if (listingRow is Map) {
          _listing.addAll(Map<String, dynamic>.from(listingRow));
          _listing['bookingId'] = bid;
          _listing['booking_id'] = bid;
        }
        _publicToggleBusy = false;
      });
      PlanService.notifyActivityBookingsChanged();
      if (value && _listingId.isNotEmpty) {
        await _loadHostJoinRequests();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _publicToggleBusy = false);
      final msg = e is ApiException ? e.toUserMessage() : e.toString();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
      );
    }
  }

  Future<void> _loadHostJoinRequests() async {
    if (!_isHost) return;
    final id = _listingId;
    if (id.isEmpty || !mounted) return;
    setState(() => _hostJoinLoading = true);
    try {
      final row = await _api.getPublicActivityByIdForViewer(id);
      final raw = row?['joinRequests'];
      var requests = raw is List
          ? raw
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList(growable: false)
          : const <Map<String, dynamic>>[];
      if (requests.isEmpty) {
        final bookingId = _str(['bookingId', 'booking_id']);
        if (bookingId.isNotEmpty) {
          try {
            final byBooking = await _api.getBookingPublicActivity(bookingId);
            final rawBooking = byBooking['joinRequests'];
            requests = rawBooking is List
                ? rawBooking
                    .whereType<Map>()
                    .map((e) => Map<String, dynamic>.from(e))
                    .toList(growable: false)
                : requests;
          } catch (_) {
            // Keep the primary endpoint result; fallback is best-effort.
          }
        }
      }
      if (!mounted) return;
      setState(() {
        _hostJoinRequests = requests;
        _hostJoinLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _hostJoinLoading = false;
        _hostJoinRequests = const [];
      });
    }
  }

  Future<void> _loadMyJoinRequestStatus() async {
    if (_isHost) {
      if (mounted) setState(() => _joinStateLoading = false);
      return;
    }
    final id = _listingId;
    if (id.isEmpty) {
      if (mounted) setState(() => _joinStateLoading = false);
      return;
    }
    if (!mounted) return;
    setState(() => _joinStateLoading = true);
    try {
      final row = await _api.getMyPublicActivityJoinRequest(id);
      if (!mounted) return;
      final st = row == null
          ? null
          : (row['status'] ?? '').toString().trim().toLowerCase();
      final wasAccepted = _myJoinRequestStatus == 'accepted' ||
          _myJoinRequestStatus == 'approved';
      final nowAccepted = st == 'accepted' || st == 'approved';
      setState(() {
        _joinStateLoading = false;
        _myJoinRequestStatus =
            (st == null || st.isEmpty) ? null : st;
      });
      if (!wasAccepted && nowAccepted) {
        PlanService.notifyActivityBookingsChanged();
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _joinStateLoading = false;
        _myJoinRequestStatus = null;
      });
    }
  }

  String _joinButtonLabel() {
    switch (_myJoinRequestStatus) {
      case 'pending':
        return 'Request sent';
      case 'accepted':
        return "You're in";
      case 'rejected':
        return 'Request declined';
      default:
        return 'Request to join';
    }
  }

  List<PublicActivityParticipant> _joinedParticipants() {
    return PublicActivityParticipant.fromListingMap(
      _listing,
      vendorProfileUrl: _str(['vendorProfilePhotoUrl', 'vendor_profile_photo_url']),
      vendorCoverUrl: _str(['vendorCoverPhotoUrl', 'vendor_cover_photo_url']),
    );
  }

  Future<void> _requestJoin() async {
    final id = _listingId;
    if (id.isEmpty) return;
    setState(() => _submitting = true);
    try {
      await _api.createPublicActivityJoinRequest(id);
      if (!mounted) return;
      setState(() {
        _myJoinRequestStatus = 'pending';
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Request sent. The host will review it.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      final msg = e is ApiException ? e.toUserMessage() : e.toString();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  static String _joinReqStr(Map<String, dynamic> m, List<String> keys) {
    for (final k in keys) {
      final o = m[k];
      if (o == null) continue;
      final s = o.toString().trim();
      if (s.isNotEmpty) return s;
    }
    return '';
  }

  Future<void> _onHostJoinDecision(String requestId, String status) async {
    final rid = requestId.trim();
    if (rid.isEmpty || _hostJoinActing.contains(rid)) return;
    setState(() => _hostJoinActing.add(rid));
    try {
      await _api.patchPublicActivityJoinRequest(rid, status);
      if (!mounted) return;
      if (status == 'accepted') {
        PlanService.notifyActivityBookingsChanged();
      }
      await _loadHostJoinRequests();
    } catch (e) {
      if (!mounted) return;
      final msg = e is ApiException ? e.toUserMessage() : e.toString();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
      );
    } finally {
      if (mounted) setState(() => _hostJoinActing.remove(rid));
    }
  }

  bool get _canOpenChat =>
      _isHost ||
      _myJoinRequestStatus == 'accepted' ||
      _myJoinRequestStatus == 'approved';

  Future<void> _openChatScreen() async {
    if (!_canOpenChat) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You can access chat after request approval.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    final id = _listingId;
    if (id.isEmpty) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PublicActivityChatScreen(
          user: widget.user,
          listingId: id,
        ),
      ),
    );
  }

  Future<void> _openTicketBottomSheet() async {
    await showPublicActivityTicketBottomSheet(
      context: context,
      user: widget.user,
      listing: _listing,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final displayTitle = PublicActivityDisplayTitle.fromListing(_listing);
    final start = _parseDt(['scheduledStart', 'scheduled_start']);
    final end = _parseDt(['scheduledEnd', 'scheduled_end']);
    final fmt = DateFormat('EEE, MMM d · h:mm a');
    String timeLine = '';
    if (start != null) {
      timeLine = fmt.format(start.toLocal());
      if (end != null) {
        timeLine += ' – ${DateFormat('h:mm a').format(end.toLocal())}';
      }
    }
    final isHost = _isHost;

    final tcMain = isDark ? const Color(0xFFE8EAED) : const Color(0xFF141414);
    final tcSub = isDark ? const Color(0xFF9AA0A6) : const Color(0xFF666666);
    final appBarIconColor =
        theme.textTheme.bodyLarge?.color ?? (isDark ? tcMain : Colors.black87);

    final joined = _joinedParticipants();
    final listingIdForKeys = _listingId;

    final barTitleStyle = theme.textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w700,
      color: tcMain,
    );

    return Scaffold(
      appBar: AppBar(
        backgroundColor: isDark ? Colors.transparent : Colors.white,
        elevation: 0,
        toolbarHeight: 100,
        automaticallyImplyLeading: false,
        title: const SizedBox.shrink(),
        flexibleSpace: SizedBox(
          height: 100,
          child: Padding(
            padding: const EdgeInsets.only(top: 44),
            child: SizedBox(
              height: 48,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 48,
                      ),
                      icon: Icon(
                        Icons.chevron_left_rounded,
                        color: appBarIconColor,
                        size: 32,
                      ),
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      'Public activity',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: barTitleStyle,
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 40,
                          minHeight: 40,
                        ),
                        tooltip: 'Activity chat',
                        onPressed: _openChatScreen,
                        icon: Icon(
                          Icons.chat_bubble_outline_rounded,
                          size: 20,
                          color: _canOpenChat
                              ? appBarIconColor
                              : appBarIconColor.withValues(alpha: 0.45),
                        ),
                      ),
                      const SizedBox(width: 6),
                      IconButton(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 40,
                          minHeight: 40,
                        ),
                        tooltip: 'Ticket',
                        onPressed: _openTicketBottomSheet,
                        icon: Icon(
                          Icons.confirmation_number_outlined,
                          size: 20,
                          color: _bookingId.isNotEmpty
                              ? appBarIconColor
                              : appBarIconColor.withValues(alpha: 0.45),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                24,
                8,
                24,
                24 + (isHost && _bookingId.isNotEmpty ? 120 : 0),
              ),
              children: [
                if (isHost && _bookingId.isNotEmpty)
                  TextField(
                    controller: _postTitleController,
                    enabled: !_postTitleSaveBusy && !_publicToggleBusy,
                    maxLines: 3,
                    minLines: 1,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Activity post',
                      hintText: PublicActivityDisplayTitle.offeringDefault(_listing),
                      helperText:
                          'Offering name is the default. Edit this to show your own post.',
                      helperMaxLines: 2,
                      border: InputBorder.none,
                      filled: false,
                      contentPadding: EdgeInsets.zero,
                    ),
                    onEditingComplete: _savePostTitle,
                    onTapOutside: (_) => _savePostTitle(),
                  )
                else
                  Text(
                    displayTitle,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                const SizedBox(height: 24),
                PlanVendorRow(
                  vendorId: _vendorId,
                  isDark: isDark,
                  textColor: tcMain,
                  sub: tcSub,
                  activityScheduleLine: timeLine.isNotEmpty ? timeLine : null,
                  showScheduleIcon: false,
                ),
                const SizedBox(height: 24),
                Text(
                  'Joined',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: tcMain,
                  ),
                ),
                const SizedBox(height: 12),
                if (joined.isEmpty)
                  Text(
                    'No one has joined yet.',
                    style: theme.textTheme.bodyMedium?.copyWith(color: tcSub),
                  )
                else
                  WhoIsInActivityAvatarStrip(
                    participants: joined,
                    listingId: listingIdForKeys.isNotEmpty
                        ? listingIdForKeys
                        : 'activity',
                    isDark: theme.brightness == Brightness.dark,
                    onTap: () {
                      final id = listingIdForKeys.isNotEmpty
                          ? listingIdForKeys
                          : 'activity';
                      showActivityWhoIsInDialog(
                        context,
                        title: 'Joined',
                        listingId: id,
                        participants: joined,
                        currentUserUid: widget.user.uid,
                        textColor: tcMain,
                        sub: tcSub,
                        splitConfig: id != 'activity'
                            ? WhoIsInSplitDialogConfig(
                                kind: SplitPaymentEntityKind.publicActivity,
                                entityId: id,
                                hostCanMarkPaid: isHost,
                              )
                            : null,
                      );
                    },
                  ),
                if (isHost) ...[
                  const SizedBox(height: 24),
                  Text(
                    'Join requests',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: tcMain,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_hostJoinLoading)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: CircularProgressIndicator(color: innGreen),
                      ),
                    )
                  else if (_hostJoinRequests.isEmpty)
                    Text(
                      'No join requests yet.',
                      style: theme.textTheme.bodyMedium?.copyWith(color: tcSub),
                    )
                  else
                    ..._hostJoinRequests.map((r) {
                      final requestId = _joinReqStr(r, ['id']);
                      final pending =
                          _joinReqStr(r, ['status']).toLowerCase() == 'pending';
                      final approved = _joinReqStr(r, ['status']).toLowerCase() == 'accepted' ||
                          _joinReqStr(r, ['status']).toLowerCase() == 'approved';
                      final acting = _hostJoinActing.contains(requestId);
                      final name = _joinReqStr(r, [
                        'requesterFullName',
                        'requester_full_name',
                        'requesterUsername',
                        'requester_username',
                      ]);
                      final username = _joinReqStr(r, [
                        'requesterUsername',
                        'requester_username',
                      ]);
                      final photo = _joinReqStr(r, [
                        'requesterProfilePhotoUrl',
                        'requester_profile_photo_url',
                      ]);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF1E2226) : Colors.white,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 22,
                                backgroundColor: innGreen.withValues(alpha: 0.2),
                                backgroundImage:
                                    photo.isNotEmpty ? NetworkImage(photo) : null,
                                child: photo.isEmpty
                                    ? const Icon(Icons.person, color: innGreen)
                                    : null,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name.isNotEmpty ? name : 'Member',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: tcMain,
                                      ),
                                    ),
                                    if (username.isNotEmpty)
                                      Text(
                                        username,
                                        style: TextStyle(fontSize: 12, color: tcSub),
                                      ),
                                  ],
                                ),
                              ),
                              if (pending) ...[
                                IconButton(
                                  onPressed: acting
                                      ? null
                                      : () => _onHostJoinDecision(
                                            requestId,
                                            'accepted',
                                          ),
                                  icon: const Icon(
                                    Icons.check_rounded,
                                    color: innGreen,
                                  ),
                                ),
                                IconButton(
                                  onPressed: acting
                                      ? null
                                      : () => _onHostJoinDecision(
                                            requestId,
                                            'rejected',
                                          ),
                                  icon: Icon(
                                    Icons.close_rounded,
                                    color: tcSub,
                                  ),
                                ),
                              ] else
                                Text(
                                  approved ? 'Approved' : 'Rejected',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: approved ? innGreen : tcSub,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    }),
                ],
                if (listingIdForKeys.isNotEmpty &&
                    (isHost ||
                        _myJoinRequestStatus == 'accepted' ||
                        _myJoinRequestStatus == 'approved')) ...[
                  const SizedBox(height: 24),
                  SplitPaymentSection(
                    kind: SplitPaymentEntityKind.publicActivity,
                    entityId: listingIdForKeys,
                    isHost: isHost,
                    user: widget.user,
                    textColor: tcMain,
                    subColor: tcSub,
                  ),
                ],
              ],
            ),
          ),
          if (isHost && _bookingId.isNotEmpty)
            SafeArea(
              top: false,
              minimum: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
                child: Material(
                  color: isDark ? const Color(0xFF1E2226) : Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Show in public activities',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: tcMain,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _listingIsPublic
                                    ? 'Listed in public activities. Turn off to stop new join requests.'
                                    : 'Turn on to let others find this activity and send join requests.',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: tcSub,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        InnSettingsSwitch(
                          value: _listingIsPublic,
                          onChanged: _publicToggleBusy
                              ? null
                              : _onListingPublicToggleRequested,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          if (!isHost)
            SafeArea(
              top: false,
              minimum: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                child: CustomButton(
                  text: _joinButtonLabel(),
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    _requestJoin();
                  },
                  isLoading: _submitting || _joinStateLoading,
                  enabled:
                      !_joinStateLoading &&
                      _myJoinRequestStatus == null &&
                      !_submitting,
                  backgroundColor: innGreen,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
