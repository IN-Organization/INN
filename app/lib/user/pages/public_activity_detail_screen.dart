import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:app/app_colors.dart';
import 'package:app/models/public_activity_participant.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/api_client.dart';
import 'package:app/services/favorites_service.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/user/widgets/detail_favorite_button.dart';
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
  List<Map<String, dynamic>> _hostJoinRequests = const [];
  final Set<String> _hostJoinActing = <String>{};
  bool _listingIsPublic = false;
  bool _publicToggleBusy = false;
  /// Bumped on each listing refresh so stale async responses cannot overwrite state.
  int _listingLoadGeneration = 0;
  bool _listingRefreshing = false;
  bool _listingRefreshFailed = false;
  bool _isFavorite = false;
  bool _favoriteBusy = false;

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

  String get _favoriteKey => FavoritesService.activityFavoriteKey(_listing);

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
    _listingRefreshing = _shouldRefreshListingFromServer;
    _seedVendorMemoFromListing();
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrap());
    _loadFavoriteState();
  }

  Future<void> _loadFavoriteState() async {
    final key = _favoriteKey;
    if (key.isEmpty) return;
    final saved = await FavoritesService.instance.isActivityFavorite(
      widget.user.uid,
      key,
    );
    if (!mounted) return;
    setState(() => _isFavorite = saved);
  }

  Future<void> _toggleFavorite() async {
    if (_favoriteKey.isEmpty || _favoriteBusy) return;
    setState(() => _favoriteBusy = true);
    final nowFavorite = await FavoritesService.instance.toggleActivityFavorite(
      uid: widget.user.uid,
      listing: _listing,
    );
    if (!mounted) return;
    setState(() {
      _isFavorite = nowFavorite;
      _favoriteBusy = false;
    });
  }

  void _seedVendorMemoFromListing() {
    final id = _vendorId;
    final snap = _listingVendorSnapshot();
    if (id.isNotEmpty && snap != null) {
      InnApiService.seedVendorByIdMemo(id, snap);
    }
  }

  Map<String, dynamic>? _listingVendorSnapshot() {
    final name = _str(['vendorBusinessName', 'vendor_business_name']);
    final photo = _str(['vendorProfilePhotoUrl', 'vendor_profile_photo_url']);
    final cover = _str(['vendorCoverPhotoUrl', 'vendor_cover_photo_url']);
    final location = _str(['vendorLocation', 'vendor_location']);
    final locationLink = _str(['vendorLocationLink', 'vendor_location_link']);
    final avg = _listing['vendorAverageRating'] ?? _listing['vendor_average_rating'];
    final count = _listing['vendorRatingCount'] ?? _listing['vendor_rating_count'];
    if (name.isEmpty && photo.isEmpty && cover.isEmpty && location.isEmpty) {
      return null;
    }
    return {
      if (name.isNotEmpty) ...{
        'businessName': name,
        'business_name': name,
        'name': name,
      },
      if (photo.isNotEmpty) ...{
        'profilePhotoUrl': photo,
        'profile_photo_url': photo,
      },
      if (cover.isNotEmpty) ...{
        'coverPhotoUrl': cover,
        'cover_photo_url': cover,
      },
      if (location.isNotEmpty) 'location': location,
      if (locationLink.isNotEmpty) ...{
        'locationLink': locationLink,
        'location_link': locationLink,
      },
      if (avg != null) ...{
        'averageRating': avg,
        'average_rating': avg,
      },
      if (count != null) ...{
        'ratingCount': count,
        'rating_count': count,
      },
    };
  }

  void _mergeNonEmptyListingFields(Map<String, dynamic> payload) {
    for (final entry in payload.entries) {
      if (entry.key == 'joinRequests') continue;
      final value = entry.value;
      if (value == null) continue;
      if (value is String && value.trim().isEmpty) continue;
      _listing[entry.key] = value;
    }
  }

  bool get _shouldRefreshListingFromServer =>
      _listingId.isNotEmpty || (_isHost && _bookingId.isNotEmpty);

  Future<void> _bootstrap() async {
    final listingFuture = _loadListingForViewer();
    if (_isHost) {
      await listingFuture;
      return;
    }
    await Future.wait<void>([
      listingFuture,
      _loadMyJoinRequestStatus(bypassCache: true),
    ]);
  }

  Future<void> _retryListingRefresh() async {
    if (_listingRefreshing) return;
    if (!_isHost) {
      await Future.wait<void>([
        _loadListingForViewer(),
        _loadMyJoinRequestStatus(bypassCache: true),
      ]);
      return;
    }
    await _loadListingForViewer();
  }

  List<Map<String, dynamic>> _parseJoinRequests(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList(growable: false);
  }

  void _applyListingPayload(
    Map<String, dynamic> payload, {
    String? bookingIdOverride,
  }) {
    _mergeNonEmptyListingFields(payload);
    _listingIsPublic = _str(['status']).toLowerCase() == 'open';
    final bid = bookingIdOverride ?? _str(['bookingId', 'booking_id']);
    if (bid.isNotEmpty) {
      _listing['bookingId'] = bid;
      _listing['booking_id'] = bid;
    }
    if (_isHost) {
      _hostJoinRequests = _parseJoinRequests(payload['joinRequests']);
    }
    final ticketFlag = payload['ticketAvailable'] ?? payload['ticket_available'];
    if (ticketFlag is bool) {
      _listing['ticketAvailable'] = ticketFlag;
      _listing['ticket_available'] = ticketFlag;
    } else if (_bookingId.isNotEmpty) {
      _listing['ticketAvailable'] = true;
      _listing['ticket_available'] = true;
    }
    _seedVendorMemoFromListing();
  }

  Future<void> _loadListingForViewer() async {
    final generation = ++_listingLoadGeneration;
    final shouldTrack = _shouldRefreshListingFromServer;
    if (shouldTrack && mounted) {
      setState(() {
        _listingRefreshing = true;
        _listingRefreshFailed = false;
      });
    }

    var refreshed = false;
    final id = _listingId;
    final bookingId = _str(['bookingId', 'booking_id']);

    if (id.isNotEmpty) {
      try {
        final row = await _api.getPublicActivityByIdForViewer(id);
        if (!mounted || generation != _listingLoadGeneration) return;
        if (row != null) {
          refreshed = true;
          setState(() {
            _applyListingPayload(row);
            _listingRefreshing = false;
            _listingRefreshFailed = false;
          });
          return;
        }
      } catch (_) {
        if (!mounted || generation != _listingLoadGeneration) return;
      }
    }

    if (bookingId.isNotEmpty && _isHost) {
      try {
        final res = await _api.getBookingPublicActivity(bookingId);
        if (!mounted || generation != _listingLoadGeneration) return;
        refreshed = true;
        setState(() {
          _listingIsPublic = res['isPublic'] == true;
          _listing['status'] = _listingIsPublic ? 'open' : 'closed';
          final listingRow = res['listing'];
          if (listingRow is Map) {
            _applyListingPayload(
              Map<String, dynamic>.from(listingRow),
              bookingIdOverride: bookingId,
            );
          }
          _hostJoinRequests = _parseJoinRequests(res['joinRequests']);
          _listingRefreshing = false;
          _listingRefreshFailed = false;
        });
        return;
      } catch (_) {
        if (!mounted || generation != _listingLoadGeneration) return;
      }
    }

    if (!mounted || generation != _listingLoadGeneration) return;
    if (!shouldTrack) return;
    setState(() {
      _listingRefreshing = false;
      _listingRefreshFailed = !refreshed;
    });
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
          _applyListingPayload(
            Map<String, dynamic>.from(listingRow),
            bookingIdOverride: bid,
          );
        }
        _publicToggleBusy = false;
      });
      PlanService.notifyActivityBookingsChanged();
      if (value) {
        await _loadListingForViewer();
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

  Future<void> _loadMyJoinRequestStatus({bool bypassCache = false}) async {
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
      final row = await _api.getMyPublicActivityJoinRequest(
        id,
        bypassCache: bypassCache,
      );
      if (!mounted) return;
      final st = row == null
          ? null
          : (row['status'] ?? '').toString().trim().toLowerCase();
      final wasAccepted = _isJoinedStatus(_myJoinRequestStatus);
      final nowAccepted = _isJoinedStatus(st);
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
        await _loadListingForViewer();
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
      case 'declined':
        return 'Request again';
      default:
        return 'Request to join';
    }
  }

  bool _isRejectedStatus(String? status) {
    final s = status?.toLowerCase();
    return s == 'rejected' || s == 'declined';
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
    if (_myJoinRequestStatus != null && !_isRejectedStatus(_myJoinRequestStatus)) {
      return;
    }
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
      PlanService.notifyActivityBookingsChanged();
      await _loadListingForViewer();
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

  bool get _canAccessMemberFeatures =>
      _isHost || _isJoinedStatus(_myJoinRequestStatus);

  /// Check-in QR — every paid direct reservation has a booking id; listing links on pay.
  bool get _ticketAvailable {
    if (_isHost && _bookingId.isNotEmpty) return true;
    final flag = _listing['ticketAvailable'] ?? _listing['ticket_available'];
    if (flag is bool) return flag;
    return _isJoinedStatus(_myJoinRequestStatus) && _listingId.isNotEmpty;
  }

  bool get _canOpenTicket =>
      _canAccessMemberFeatures &&
      !_listingRefreshing &&
      _ticketAvailable &&
      (_listingId.isNotEmpty || (_isHost && _bookingId.isNotEmpty));

  bool get _listingStillActive =>
      PublicActivityListingUtils.isScheduleStillActive(_listing);

  Future<void> _openChatScreen() async {
    if (!_canAccessMemberFeatures) {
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
    if (!_canAccessMemberFeatures) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Check-in QR unlocks after the host approves your join request.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    if (_listingId.isEmpty && !(_isHost && _bookingId.isNotEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Activity is still loading. Pull to refresh, then open Check-in.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    if (!_ticketAvailable) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isHost
                ? 'Complete payment to get your check-in QR.'
                : 'Check-in QR is not ready yet. The host must finish their reservation first.',
          ),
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
    final canAccessMemberFeatures = _canAccessMemberFeatures;
    final canOpenTicket = _canOpenTicket;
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
                      if (_favoriteKey.isNotEmpty)
                        DetailFavoriteButton(
                          isFavorite: _isFavorite,
                          enabled: !_favoriteBusy,
                          onPressed: _toggleFavorite,
                          iconColor: appBarIconColor,
                          iconSize: 22,
                        ),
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
                          color: canAccessMemberFeatures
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
                        tooltip: canOpenTicket
                            ? 'Check-in QR'
                            : (canAccessMemberFeatures
                                ? 'Check-in QR not ready yet'
                                : 'Check-in after approval'),
                        onPressed: _openTicketBottomSheet,
                        icon: Icon(
                          Icons.confirmation_number_outlined,
                          size: 20,
                          color: canOpenTicket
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
            child: RefreshIndicator(
              onRefresh: _retryListingRefresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  24,
                  16,
                  24,
                  24 + (isHost && _bookingId.isNotEmpty ? 120 : 0),
                ),
                children: [
                  if (_listingRefreshFailed) ...[
                    _ListingRefreshFailedBanner(
                      isDark: isDark,
                      onRetry: _retryListingRefresh,
                      retrying: _listingRefreshing,
                    ),
                    const SizedBox(height: 16),
                  ],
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
                  vendorFallback: _listingVendorSnapshot(),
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
                if (isHost && _listing['joinRequestsTruncated'] == true) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      'Showing the 50 most recent join requests.',
                      style: TextStyle(fontSize: 12, height: 1.35, color: tcSub),
                    ),
                  ),
                ],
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
                    (isHost || canAccessMemberFeatures) &&
                    !_listingRefreshFailed) ...[
                  const SizedBox(height: 24),
                  SplitPaymentSection(
                    kind: SplitPaymentEntityKind.publicActivity,
                    entityId: listingIdForKeys,
                    isHost: isHost,
                    user: widget.user,
                    textColor: tcMain,
                    subColor: tcSub,
                    deferInitialLoad: _listingRefreshing,
                  ),
                ],
                ],
              ),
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
                                _listingStillActive
                                    ? 'Show in public activities'
                                    : PublicActivityListingUtils.visibilityLabel(
                                        _listing,
                                        joinRequests: _hostJoinRequests,
                                      ),
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: _listingStillActive
                                      ? tcMain
                                      : tcSub,
                                ),
                              ),
                              if (_listingStillActive) ...[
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
                            ],
                          ),
                        ),
                        if (_listingStillActive) ...[
                          const SizedBox(width: 12),
                          Semantics(
                            label: 'Show in public activities',
                            toggled: _listingIsPublic,
                            enabled: !_publicToggleBusy,
                            child: InnSettingsSwitch(
                              value: _listingIsPublic,
                              onChanged: _publicToggleBusy
                                  ? null
                                  : _onListingPublicToggleRequested,
                            ),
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
                    final isDark =
                        Theme.of(context).brightness == Brightness.dark;
                    final requestedGray = isDark
                        ? Colors.grey.shade700
                        : Colors.grey.shade400;
                    final useGrayButton = isPending;

                    return CustomButton(
                      text: _joinButtonLabel(),
                      onPressed: _onJoinButtonPressed,
                      isLoading: _submitting || _joinStateLoading,
                      enabled: !_joinStateLoading &&
                          !_submitting &&
                          (_myJoinRequestStatus == null ||
                              isPending ||
                              _isJoinedStatus(_myJoinRequestStatus) ||
                              _isRejectedStatus(_myJoinRequestStatus)),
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

class _ListingRefreshFailedBanner extends StatelessWidget {
  final bool isDark;
  final VoidCallback onRetry;
  final bool retrying;

  const _ListingRefreshFailedBanner({
    required this.isDark,
    required this.onRetry,
    required this.retrying,
  });

  @override
  Widget build(BuildContext context) {
    final bg = isDark ? const Color(0xFF2A2118) : const Color(0xFFFFF4E5);
    final fg = isDark ? const Color(0xFFFFE0B2) : const Color(0xFF7A4F01);
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.cloud_off_outlined, size: 20, color: fg),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Could not refresh activity details. Showing saved info.',
                style: TextStyle(fontSize: 13, height: 1.35, color: fg),
              ),
            ),
            TextButton(
              onPressed: retrying ? null : onRetry,
              child: retrying
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: fg),
                    )
                  : Text('Retry', style: TextStyle(color: fg)),
            ),
          ],
        ),
      ),
    );
  }
}
