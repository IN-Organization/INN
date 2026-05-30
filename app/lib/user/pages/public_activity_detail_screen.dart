import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:app/app_colors.dart';
import 'package:app/models/public_activity_participant.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/api_client.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/user/pages/public_activity_chat_screen.dart';
import 'package:app/services/plan_service.dart';
import 'package:app/user/utils/public_activity_joined_presentation.dart';
import 'package:app/user/widgets/plan_vendor_row.dart';
import 'package:app/user/widgets/public_activity_card_cover.dart';
import 'package:app/user/widgets/public_activity_ticket_sheet.dart';
import 'package:app/user/widgets/split_payment_section.dart';
import 'package:app/user/widgets/who_is_in_participants_ui.dart';
import 'package:app/user/utils/public_activity_listing_utils.dart';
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
  String? _myJoinRequestId;
  bool _hostJoinLoading = false;
  List<Map<String, dynamic>> _hostJoinRequests = const [];
  final Set<String> _hostJoinActing = <String>{};
  bool _listingIsPublic = false;
  bool _publicToggleBusy = false;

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

  String get _listingId => _str(['id', 'listingId', 'listing_id']);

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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadListingForViewer();
      _loadMyJoinRequestStatus();
      _loadHostJoinRequests();
    });
  }

  Future<void> _loadListingForViewer() async {
    final id = _listingId;
    final bookingId = _str(['bookingId', 'booking_id']);

    if (id.isNotEmpty) {
      try {
        final row = await _api.getPublicActivityByIdForViewer(id);
        if (!mounted) return;
        if (row != null) {
          setState(() {
            _listing.addAll(row);
            _listingIsPublic = _str(['status']).toLowerCase() == 'open';
            final raw = row['joinRequests'];
            if (_isHost && raw is List) {
              _hostJoinRequests = raw
                  .whereType<Map>()
                  .map((e) => Map<String, dynamic>.from(e))
                  .toList(growable: false);
              _hostJoinLoading = false;
            }
          });
          return;
        }
      } catch (_) {
        if (!mounted) return;
      }
    }

    if (bookingId.isEmpty || !_isHost || !mounted) return;

    try {
      final res = await _api.getBookingPublicActivity(bookingId);
      if (!mounted) return;
      setState(() {
        _listingIsPublic = res['isPublic'] == true;
        _listing['status'] = _listingIsPublic ? 'open' : 'closed';
        final listingRow = res['listing'];
        if (listingRow is Map) {
          _listing.addAll(Map<String, dynamic>.from(listingRow));
          _listing['bookingId'] = bookingId;
          _listing['booking_id'] = bookingId;
        }
        final raw = res['joinRequests'];
        if (raw is List) {
          _hostJoinRequests = raw
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList(growable: false);
        }
        _hostJoinLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _hostJoinLoading = false);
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
      );
      if (!mounted) return;
      setState(() {
        _listingIsPublic = value;
        _listing['status'] = value ? 'open' : 'closed';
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
    if (!_isHost || !mounted) return;
    setState(() => _hostJoinLoading = true);
    try {
      final id = _listingId;
      var requests = const <Map<String, dynamic>>[];

      if (id.isNotEmpty) {
        final row = await _api.getPublicActivityByIdForViewer(id);
        final raw = row?['joinRequests'];
        if (raw is List) {
          requests = raw
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList(growable: false);
        }
      }

      if (requests.isEmpty) {
        final bookingId = _str(['bookingId', 'booking_id']);
        if (bookingId.isNotEmpty) {
          try {
            final byBooking = await _api.getBookingPublicActivity(bookingId);
            final rawBooking = byBooking['joinRequests'];
            if (rawBooking is List) {
              requests = rawBooking
                  .whereType<Map>()
                  .map((e) => Map<String, dynamic>.from(e))
                  .toList(growable: false);
            }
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
        _myJoinRequestId = row == null
            ? null
            : (row['id'] ?? row['requestId'] ?? row['request_id'])
                ?.toString()
                .trim();
      });
      if (!wasAccepted && nowAccepted) {
        PlanService.notifyActivityBookingsChanged();
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _joinStateLoading = false;
        _myJoinRequestStatus = null;
        _myJoinRequestId = null;
      });
    }
  }

  bool _isJoinedStatus(String? status) =>
      status == 'accepted' || status == 'approved';

  String _joinButtonLabel() {
    switch (_myJoinRequestStatus) {
      case 'pending':
        return 'Requested';
      case 'accepted':
      case 'approved':
        return 'Leave';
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

  PublicActivityParticipant? _hostParticipant(
    List<PublicActivityParticipant> participants,
  ) {
    final effectiveHostId = PublicActivityJoinedPresentation.effectiveHostUserId(
      listingHostUserId: _hostUserId,
      participants: participants,
    );
    for (final p in participants) {
      if (effectiveHostId.isNotEmpty && p.userId?.trim() == effectiveHostId) {
        return p;
      }
      if ((p.participantKind ?? '').toLowerCase() == 'host') return p;
    }

    final hostName = _str(['hostDisplayName', 'host_display_name']);
    final hostPhoto = _str(['hostProfilePhotoUrl', 'host_profile_photo_url']);
    if (effectiveHostId.isNotEmpty ||
        hostName.isNotEmpty ||
        hostPhoto.isNotEmpty) {
      return PublicActivityParticipant(
        userId: effectiveHostId.isNotEmpty ? effectiveHostId : null,
        profilePhotoUrl: hostPhoto.isNotEmpty ? hostPhoto : null,
        participantKind: 'host',
        displayName: hostName.isNotEmpty ? hostName : 'Host',
      );
    }

    if (participants.isNotEmpty && effectiveHostId.isEmpty) {
      return participants.first;
    }
    return null;
  }

  List<PublicActivityParticipant> _peopleWithoutHost({
    required List<PublicActivityParticipant> participants,
    required PublicActivityParticipant? host,
  }) {
    if (host == null) return participants;
    final hostUid = host.userId?.trim() ?? '';
    final hostKey = PublicActivityParticipant.identityKey(host);
    return participants.where((p) {
      final uid = p.userId?.trim() ?? '';
      if (hostUid.isNotEmpty && uid == hostUid) return false;
      if (hostKey.isNotEmpty &&
          PublicActivityParticipant.identityKey(p) == hostKey) {
        return false;
      }
      if (hostUid.isEmpty && (p.participantKind ?? '').toLowerCase() == 'host') {
        return false;
      }
      return true;
    }).toList();
  }

  String _hostDisplayName(PublicActivityParticipant host) {
    final name = (host.displayName ?? host.username ?? '').trim();
    if (name.isNotEmpty) return name;
    return 'Host';
  }

  Future<void> _withdrawFromActivity() async {
    final id = _listingId;
    if (id.isEmpty) return;
    final wasJoined = _isJoinedStatus(_myJoinRequestStatus);
    setState(() => _submitting = true);
    try {
      await _api.cancelPublicActivityJoinRequest(
        listingId: id,
        requestId: _myJoinRequestId,
      );
      if (!mounted) return;
      setState(() {
        _myJoinRequestStatus = null;
        _myJoinRequestId = null;
      });
      if (wasJoined) {
        PlanService.notifyActivityBookingsChanged();
        await _loadListingForViewer();
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            wasJoined
                ? 'You left this activity.'
                : 'Join request removed.',
          ),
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

  Future<void> _onJoinButtonPressed() async {
    if (_submitting || _joinStateLoading) return;
    if (_myJoinRequestStatus == 'pending' ||
        _isJoinedStatus(_myJoinRequestStatus)) {
      HapticFeedback.lightImpact();
      await _withdrawFromActivity();
      return;
    }
    if (_myJoinRequestStatus != null) return;
    HapticFeedback.lightImpact();
    await _requestJoin();
  }

  Future<void> _requestJoin() async {
    final id = _listingId;
    if (id.isEmpty) return;
    setState(() => _submitting = true);
    try {
      final row = await _api.createPublicActivityJoinRequest(id);
      if (!mounted) return;
      setState(() {
        _myJoinRequestStatus = 'pending';
        _myJoinRequestId =
            (row['id'] ?? row['requestId'] ?? row['request_id'])
                ?.toString()
                .trim();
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

  Future<void> _onHostJoinDecision(String requestId, String status) async {
    final rid = requestId.trim();
    if (rid.isEmpty || _hostJoinActing.contains(rid)) return;
    setState(() => _hostJoinActing.add(rid));
    try {
      await _api.patchPublicActivityJoinRequest(rid, status);
      if (!mounted) return;
      if (status == 'accepted') {
        PlanService.notifyActivityBookingsChanged();
        await _loadListingForViewer();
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

  bool get _canOpenTicket =>
      _isHost ||
      _myJoinRequestStatus == 'accepted' ||
      _myJoinRequestStatus == 'approved';

  bool get _listingStillActive =>
      PublicActivityListingUtils.isScheduleStillActive(_listing);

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
          listing: Map<String, dynamic>.from(_listing),
        ),
      ),
    );
  }

  Future<void> _openTicketBottomSheet() async {
    if (!_canOpenTicket) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You can access the ticket after request approval.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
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
    final title = _str(['title']);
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
    final hostParticipant = _hostParticipant(joined);
    final people = _peopleWithoutHost(
      participants: joined,
      host: hostParticipant,
    );
    final listingIdForKeys = _listingId;
    final vendorProfile =
        _str(['vendorProfilePhotoUrl', 'vendor_profile_photo_url']);
    final vendorCover =
        _str(['vendorCoverPhotoUrl', 'vendor_cover_photo_url']);
    final vendorLogoUrl =
        vendorProfile.isNotEmpty ? vendorProfile : vendorCover;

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
                          color: _canOpenTicket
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
          PublicActivityCardCover(
            logoUrl: vendorLogoUrl.isNotEmpty ? vendorLogoUrl : null,
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                24,
                16,
                24,
                24 + (isHost && _bookingId.isNotEmpty ? 120 : 0),
              ),
              children: [
                Text(
                  title.isNotEmpty ? title : 'Activity',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (timeLine.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    timeLine,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.25,
                      color: tcSub,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
                if (hostParticipant != null) ...[
                  SizedBox(height: timeLine.isNotEmpty ? 8 : 6),
                  PublicActivityHostedByRow(
                    host: hostParticipant,
                    hostLabel: _hostDisplayName(hostParticipant),
                    listingId: listingIdForKeys.isNotEmpty
                        ? listingIdForKeys
                        : 'activity',
                    textColor: tcMain,
                    sub: tcSub,
                    viewer: widget.user,
                    profileHostContext: context,
                  ),
                ],
                const SizedBox(height: 40),
                PlanVendorRow(
                  vendorId: _vendorId,
                  isDark: isDark,
                  textColor: tcMain,
                  sub: tcSub,
                  showScheduleIcon: false,
                  profileViewer: widget.user,
                ),
                const SizedBox(height: 24),
                Text(
                  'Joined people',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: tcMain,
                  ),
                ),
                const SizedBox(height: 12),
                if (people.isEmpty &&
                    (!isHost || _hostJoinRequests.isEmpty))
                  Text(
                    'No one has joined yet.',
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.35,
                      color: tcSub,
                    ),
                  )
                else
                  PublicActivityPeopleList(
                    joined: people,
                    joinRequests: isHost ? _hostJoinRequests : const [],
                    listingId: listingIdForKeys.isNotEmpty
                        ? listingIdForKeys
                        : 'activity',
                    isDark: theme.brightness == Brightness.dark,
                    textColor: tcMain,
                    sub: tcSub,
                    viewer: widget.user,
                    profileHostContext: context,
                    actingRequestIds: _hostJoinActing,
                    onJoinDecision: isHost ? _onHostJoinDecision : null,
                    showViewerWhenEmpty: false,
                  ),
                if (listingIdForKeys.isNotEmpty &&
                    joined.length > 1 &&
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
                                _listingStillActive
                                    ? (_listingIsPublic
                                        ? 'Listed in public activities. Turn off to stop new join requests.'
                                        : 'Turn on to let others find this activity and send join requests.')
                                    : 'This activity has ended',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: tcSub,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (_listingStillActive) ...[
                          const SizedBox(width: 12),
                          InnSettingsSwitch(
                            value: _listingIsPublic,
                            onChanged: _publicToggleBusy
                                ? null
                                : _onListingPublicToggleRequested,
                          ),
                        ],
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
                child: Builder(
                  builder: (context) {
                    final isPending = _myJoinRequestStatus == 'pending';
                    final isRejected = _myJoinRequestStatus == 'rejected';
                    final isDark =
                        Theme.of(context).brightness == Brightness.dark;
                    final requestedGray = isDark
                        ? Colors.grey.shade700
                        : Colors.grey.shade400;
                    final useGrayButton = isPending || isRejected;

                    return CustomButton(
                      text: _joinButtonLabel(),
                      onPressed: _onJoinButtonPressed,
                      isLoading: _submitting || _joinStateLoading,
                      enabled: !_joinStateLoading &&
                          !_submitting &&
                          (_myJoinRequestStatus == null ||
                              isPending ||
                              _isJoinedStatus(_myJoinRequestStatus)),
                      backgroundColor:
                          useGrayButton ? requestedGray : innGreen,
                      disabledBackgroundColor:
                          useGrayButton ? requestedGray : null,
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}
