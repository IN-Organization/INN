import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import 'package:app/app_colors.dart';
import 'package:app/models/public_activity_participant.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/api_client.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/user/pages/public_activity_detail_screen.dart';
import 'package:app/user/utils/public_activity_joined_presentation.dart';
import 'package:app/user/utils/public_activity_listing_utils.dart';
import 'package:app/user/widgets/public_activity_card_cover.dart';
import 'package:app/user/widgets/public_activity_joined_footer.dart';

/// Public activity listing card for horizontal carousels (joined row, title, date, vendor, join).
class PublicActivityFeedCard extends StatefulWidget {
  static const double _vendorLogoSize = 28;

  /// Joined-people row height (avatars); text column may be taller — see [headerRowHeight].
  static const double _joinedAvatarSize = 28;

  static double _coverImageHeight(bool edgeToEdge) => edgeToEdge
      ? PublicActivityCardCover.profileHeight
      : PublicActivityCardCover.defaultHeight;
  static const double _coverToBodyGap = 16;
  static const double _titleToDateGap = 4;
  static const double _dateToVendorGap = 8;
  static const double _vendorNameFontSize = 13;
  static const double _vendorNameLineHeight = 1.25;
  static const double _joinedNamesFontSize = 12;
  static const double _joinedNamesLineHeight = 1.25;

  static double headerRowHeight({TextScaler textScaler = TextScaler.noScaling}) {
    final joinedLine =
        textScaler.scale(_joinedNamesFontSize * _joinedNamesLineHeight);
    return joinedLine > _joinedAvatarSize ? joinedLine : _joinedAvatarSize;
  }

  static double _vendorRowHeight({TextScaler textScaler = TextScaler.noScaling}) {
    final nameLine =
        textScaler.scale(_vendorNameFontSize * _vendorNameLineHeight);
    return nameLine > _vendorLogoSize ? nameLine : _vendorLogoSize;
  }

  final Map<String, dynamic> listing;
  final AppUser currentUser;
  final bool showJoinButton;
  /// When true, prefixes the schedule with Starts at / Started at / Ended at (profile lists).
  final bool showListingStatus;

  /// Profile list: inset width with [profileCardBorderRadius] corners.
  final bool edgeToEdge;

  /// When set, replaces default navigation to [PublicActivityDetailScreen].
  final void Function(BuildContext context, Map<String, dynamic> listing)?
      onOpenListing;

  static const double profileCardBorderRadius = 10;

  const PublicActivityFeedCard({
    super.key,
    required this.listing,
    required this.currentUser,
    this.showJoinButton = true,
    this.showListingStatus = false,
    this.edgeToEdge = false,
    this.onOpenListing,
  });

  @override
  State<PublicActivityFeedCard> createState() => _PublicActivityFeedCardState();

  static String _str(Map<String, dynamic> m, List<String> keys) {
    for (final k in keys) {
      final o = m[k];
      if (o == null) continue;
      final s = o.toString().trim();
      if (s.isNotEmpty) return s;
    }
    return '';
  }

  static int _joinedCount(Map<String, dynamic> listing) {
    final v = listing['joinedCount'] ?? listing['joined_count'];
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(v?.toString() ?? '') ?? 0;
  }

  static bool isListingHost(Map<String, dynamic> listing, AppUser user) {
    final hostUserId = _str(listing, ['hostUserId', 'host_user_id']);
    if (hostUserId.isNotEmpty) return user.uid == hostUserId;
    final vendorId = _str(listing, ['vendorId', 'vendor_id']);
    return vendorId.isNotEmpty && user.uid == vendorId;
  }

  static String listingId(Map<String, dynamic> listing) =>
      _str(listing, ['id', 'listingId', 'listing_id']);

  static bool isActiveOpenListing(Map<String, dynamic> listing) =>
      PublicActivityListingUtils.isActiveOpenListing(listing);

  static String formatCardTime(DateTime local) {
    final h12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final mins = local.minute.toString().padLeft(2, '0');
    final period = local.hour >= 12 ? 'pm' : 'am';
    return '$h12:$mins$period';
  }

  static String formatCardDate(DateTime local) =>
      DateFormat('EEE d MMM').format(local);

  /// Profile list schedule line: Starts at / Started at / Ended at (no Active/Past badge).
  static String? profileScheduleLine(Map<String, dynamic> listing) {
    final isPast = !isActiveOpenListing(listing);
    if (isPast) {
      final end = PublicActivityListingUtils.scheduledEnd(listing);
      if (end == null) return null;
      return 'Ended at ${formatCardTime(end)} ${formatCardDate(end)}';
    }
    final startRaw = listing['scheduledStart'] ?? listing['scheduled_start'];
    DateTime? start;
    if (startRaw is DateTime) {
      start = startRaw.toLocal();
    } else if (startRaw is String) {
      start = DateTime.tryParse(startRaw)?.toLocal();
    }
    if (start == null) return null;
    final prefix = start.isAfter(DateTime.now()) ? 'Starts at' : 'Started at';
    return '$prefix ${formatCardDate(start)} at ${formatCardTime(start)}';
  }

  /// Full-width card in horizontal feeds (screen minus horizontal inset).
  static double feedCardWidth(
    BuildContext context, {
    double horizontalPadding = 24,
  }) {
    return MediaQuery.sizeOf(context).width - (horizontalPadding * 2);
  }

  /// Height for the home/activities horizontal carousel.
  static double tightCarouselHeight({
    TextScaler textScaler = TextScaler.noScaling,
    bool includeJoinButton = true,
    bool profileEdgeToEdge = false,
  }) {
    const joinedTopPad = 10.0;
    const joinedBottomPad = 10.0;
    const footerBottomPad = 12.0;
    const joinButtonTopGap = 8.0;
    const joinButtonHeight = 32.0;
    const joinButtonBottomPad = 16.0;
    final headerRowH = headerRowHeight(textScaler: textScaler);

    const titleFontSize = 24.0;
    const titleLineHeight = 1.2;
    final offeringTitleH = textScaler.scale(titleFontSize * titleLineHeight) * 2;

    const metaFontSize = 13.0;
    const metaLineHeight = 1.25;
    final dateLineH = textScaler.scale(metaFontSize * metaLineHeight);
    final vendorRowH = _vendorRowHeight(textScaler: textScaler);

    final joinArea = includeJoinButton
        ? joinButtonTopGap + joinButtonHeight + joinButtonBottomPad
        : footerBottomPad;

    return joinedTopPad +
        headerRowH +
        joinedBottomPad +
        _coverImageHeight(profileEdgeToEdge) +
        _coverToBodyGap +
        offeringTitleH +
        _titleToDateGap +
        dateLineH +
        _dateToVendorGap +
        vendorRowH +
        joinArea;
  }
}

class _PublicActivityFeedCardState extends State<PublicActivityFeedCard> {
  String? _joinRequestStatus;

  bool get _viewerJoinAccepted =>
      _joinRequestStatus == 'accepted' || _joinRequestStatus == 'approved';

  void _onJoinStatusChanged(String? status) {
    if (_joinRequestStatus == status) return;
    setState(() => _joinRequestStatus = status);
  }

  @override
  Widget build(BuildContext context) {
    final listing = widget.listing;
    final currentUser = widget.currentUser;
    final showJoinButton = widget.showJoinButton;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final title = PublicActivityFeedCard._str(listing, ['title']).trim();
    final vendor = PublicActivityFeedCard._str(listing,
        ['vendorBusinessName', 'vendor_business_name']).trim();
    final offering =
        PublicActivityFeedCard._str(listing, ['offeringName', 'offering_name']).trim();
    final cover = PublicActivityFeedCard._str(listing,
        ['vendorCoverPhotoUrl', 'vendor_cover_photo_url']).trim();
    final profile = PublicActivityFeedCard._str(listing,
        ['vendorProfilePhotoUrl', 'vendor_profile_photo_url']).trim();
    /// Prefer profile for square logo; fall back to cover if needed.
    final vendorLogoUrl =
        profile.isNotEmpty ? profile : cover;

    final startRaw = listing['scheduledStart'] ?? listing['scheduled_start'];
    DateTime? start;
    if (startRaw is DateTime) {
      start = startRaw.toLocal();
    } else if (startRaw is String) {
      start = DateTime.tryParse(startRaw)?.toLocal();
    }

    final headline = offering.isNotEmpty
        ? offering
        : (title.isNotEmpty ? title : 'Activity');

    final joinedCount = PublicActivityFeedCard._joinedCount(listing);
    final listingKey =
        PublicActivityFeedCard._str(listing, ['id', 'listingId', 'listing_id']).trim();
    final participants = PublicActivityParticipant.fromListingMap(
      listing,
      vendorProfileUrl: profile,
      vendorCoverUrl: cover,
    );
    /// Card body typography and vendor logo fallback.
    final bodyLarge = theme.textTheme.bodyLarge?.color ??
        (isDark ? Colors.white : Colors.black87);
    final secondaryColor =
        isDark ? Colors.grey.shade400 : Colors.grey.shade600;
    final subtitleScheduleStyle = TextStyle(
      fontSize: 13,
      height: 1.25,
      color: innGreen,
      fontWeight: FontWeight.w600,
    );

    void openDetail() {
      HapticFeedback.lightImpact();
      if (widget.onOpenListing != null) {
        widget.onOpenListing!(context, Map<String, dynamic>.from(listing));
        return;
      }
      Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(
          builder: (_) => PublicActivityDetailScreen(
            user: currentUser,
            listing: Map<String, dynamic>.from(listing),
          ),
        ),
      );
    }

    const bodyLeftPad = 16.0;
    const footerBottomPad = 12.0;
    const joinedTopPad = 10.0;
    const joinedBottomPad = 10.0;
    final isHost = PublicActivityFeedCard.isListingHost(listing, currentUser);
    final hostUserId = PublicActivityJoinedPresentation.effectiveHostUserId(
      listingHostUserId:
          PublicActivityFeedCard._str(listing, ['hostUserId', 'host_user_id']),
      participants: participants,
    );
    final showJoinedRow = joinedCount > 0 || participants.isNotEmpty;
    final showJoin = showJoinButton && !isHost && PublicActivityFeedCard.isActiveOpenListing(listing);
    final isPastListing = widget.showListingStatus &&
        !PublicActivityFeedCard.isActiveOpenListing(listing);
    final vendorLogo = vendor.isNotEmpty
        ? PublicActivityVenueLogo(
            imageUrl: vendorLogoUrl.isNotEmpty ? vendorLogoUrl : null,
            size: PublicActivityFeedCard._vendorLogoSize,
          )
        : null;
    final String? scheduleText = widget.showListingStatus
        ? PublicActivityFeedCard.profileScheduleLine(listing)
        : start != null
            ? '${PublicActivityFeedCard.formatCardDate(start)} at ${PublicActivityFeedCard.formatCardTime(start)}'
            : null;

    final radius = widget.edgeToEdge
        ? BorderRadius.circular(PublicActivityFeedCard.profileCardBorderRadius)
        : BorderRadius.circular(12);

    return Material(
      color: Colors.transparent,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: radius,
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showJoinedRow)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, joinedTopPad, 8, joinedBottomPad),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: openDetail,
                          child: PublicActivityJoinedFooter(
                            listingKey:
                                listingKey.isNotEmpty ? listingKey : title,
                            participants: participants,
                            joinedCount: joinedCount,
                            isDark: isDark,
                            currentUser: currentUser,
                            hostUserId: hostUserId,
                            isHost: isHost,
                            viewerJoinAccepted: _viewerJoinAccepted,
                            maxStackedAvatars: 3,
                          ),
                        ),
                      ),
                      _PublicActivityCardMoreButton(
                        iconColor: secondaryColor,
                        onViewDetails: openDetail,
                      ),
                    ],
                  ),
                ),
              InkWell(
                onTap: openDetail,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    widget.edgeToEdge
                        ? PublicActivityCardCover.profile(
                            logoUrl: vendorLogoUrl.isNotEmpty
                                ? vendorLogoUrl
                                : null,
                          )
                        : PublicActivityCardCover(
                            logoUrl: vendorLogoUrl.isNotEmpty
                                ? vendorLogoUrl
                                : null,
                          ),
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        bodyLeftPad,
                        PublicActivityFeedCard._coverToBodyGap,
                        16,
                        showJoin ? 0 : footerBottomPad,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(
                                  headline,
                                  style: TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.w700,
                                    color: bodyLarge,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (!showJoinedRow)
                                _PublicActivityCardMoreButton(
                                  iconColor: secondaryColor,
                                  onViewDetails: openDetail,
                                ),
                            ],
                          ),
                          if (scheduleText != null) ...[
                            const SizedBox(
                              height: PublicActivityFeedCard._titleToDateGap,
                            ),
                            Text(
                              scheduleText,
                              style: isPastListing
                                  ? subtitleScheduleStyle.copyWith(
                                      color: secondaryColor,
                                      fontWeight: FontWeight.w500,
                                    )
                                  : subtitleScheduleStyle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                          if (isPastListing) ...[
                            const SizedBox(height: 4),
                            Text(
                              PublicActivityListingUtils.visibilityLabel(
                                listing,
                              ),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: secondaryColor,
                              ),
                            ),
                          ],
                          if (vendor.isNotEmpty) ...[
                            SizedBox(
                              height: scheduleText != null || isPastListing
                                  ? PublicActivityFeedCard._dateToVendorGap
                                  : PublicActivityFeedCard._titleToDateGap,
                            ),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                if (vendorLogo != null) ...[
                                  vendorLogo,
                                  const SizedBox(width: 8),
                                ],
                                Expanded(
                                  child: Text(
                                    vendor,
                                    style: TextStyle(
                                      fontSize: PublicActivityFeedCard
                                          ._vendorNameFontSize,
                                      height: PublicActivityFeedCard
                                          ._vendorNameLineHeight,
                                      fontWeight: FontWeight.w700,
                                      color: bodyLarge,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (showJoin)
                PublicActivityCardJoinButton(
                  listing: listing,
                  currentUser: currentUser,
                  onJoinStatusChanged: _onJoinStatusChanged,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Three-dot menu on the joined-people row (far right).
class _PublicActivityCardMoreButton extends StatelessWidget {
  final Color iconColor;
  final VoidCallback onViewDetails;

  const _PublicActivityCardMoreButton({
    required this.iconColor,
    required this.onViewDetails,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: PublicActivityFeedCard._joinedAvatarSize,
      height: PublicActivityFeedCard._joinedAvatarSize,
      child: PopupMenuButton<String>(
        icon: Icon(Icons.more_horiz, color: iconColor, size: 22),
        padding: EdgeInsets.zero,
        splashRadius: 16,
        tooltip: '',
        offset: const Offset(0, 28),
        style: IconButton.styleFrom(
          minimumSize: Size.zero,
          maximumSize: const Size(28, 28),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          padding: EdgeInsets.zero,
          visualDensity: VisualDensity.compact,
        ),
        onSelected: (value) {
          if (value == 'view') {
            HapticFeedback.lightImpact();
            onViewDetails();
          }
        },
        itemBuilder: (context) => const [
          PopupMenuItem<String>(
            value: 'view',
            child: Text('View details'),
          ),
        ],
      ),
    );
  }
}

/// Compact join action for [PublicActivityFeedCard] (hidden for listing host).
class PublicActivityCardJoinButton extends StatefulWidget {
  final Map<String, dynamic> listing;
  final AppUser currentUser;
  final ValueChanged<String?>? onJoinStatusChanged;

  const PublicActivityCardJoinButton({
    super.key,
    required this.listing,
    required this.currentUser,
    this.onJoinStatusChanged,
  });

  @override
  State<PublicActivityCardJoinButton> createState() =>
      _PublicActivityCardJoinButtonState();
}

class _PublicActivityCardJoinButtonState
    extends State<PublicActivityCardJoinButton> {
  final InnApiService _api = InnApiService();
  bool _loading = true;
  bool _submitting = false;
  String? _joinRequestStatus;
  String? _joinRequestId;

  String get _listingId => PublicActivityFeedCard.listingId(widget.listing);

  @override
  void initState() {
    super.initState();
    _loadJoinRequestStatus();
  }

  Future<void> _loadJoinRequestStatus() async {
    final id = _listingId;
    if (id.isEmpty) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final row = await _api.getMyPublicActivityJoinRequest(id);
      if (!mounted) return;
      final status = row == null
          ? null
          : (row['status'] ?? '').toString().trim().toLowerCase();
      setState(() {
        _loading = false;
        _joinRequestStatus =
            (status == null || status.isEmpty) ? null : status;
        _joinRequestId = row == null
            ? null
            : (row['id'] ?? row['requestId'] ?? row['request_id'])
                ?.toString()
                .trim();
      });
      widget.onJoinStatusChanged?.call(_joinRequestStatus);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _joinRequestStatus = null;
        _joinRequestId = null;
      });
      widget.onJoinStatusChanged?.call(null);
    }
  }

  bool _isJoinedStatus(String? status) =>
      status == 'accepted' || status == 'approved';

  String _buttonLabel() {
    switch (_joinRequestStatus) {
      case 'pending':
        return 'Requested';
      case 'accepted':
      case 'approved':
        return 'Leave';
      case 'rejected':
      case 'declined':
        return 'Request again';
      default:
        return 'Join';
    }
  }

  Future<void> _withdrawFromActivity() async {
    final id = _listingId;
    if (id.isEmpty || _submitting || _loading) return;
    final wasJoined = _isJoinedStatus(_joinRequestStatus);
    HapticFeedback.lightImpact();
    setState(() => _submitting = true);
    try {
      await _api.cancelPublicActivityJoinRequest(
        listingId: id,
        requestId: _joinRequestId,
      );
      if (!mounted) return;
      setState(() {
        _joinRequestStatus = null;
        _joinRequestId = null;
      });
      widget.onJoinStatusChanged?.call(null);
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
    if (_joinRequestStatus == 'pending' || _isJoinedStatus(_joinRequestStatus)) {
      await _withdrawFromActivity();
      return;
    }
    await _requestJoin();
  }

  bool _isRejectedStatus(String? status) {
    final s = status?.toLowerCase();
    return s == 'rejected' || s == 'declined';
  }

  Future<void> _requestJoin() async {
    final id = _listingId;
    if (id.isEmpty || _submitting || _loading) return;
    if (_joinRequestStatus != null && !_isRejectedStatus(_joinRequestStatus)) {
      return;
    }
    HapticFeedback.lightImpact();
    setState(() => _submitting = true);
    try {
      final row = await _api.createPublicActivityJoinRequest(id);
      if (!mounted) return;
      setState(() {
        _joinRequestStatus = 'pending';
        _joinRequestId =
            (row['id'] ?? row['requestId'] ?? row['request_id'])
                ?.toString()
                .trim();
      });
      widget.onJoinStatusChanged?.call('pending');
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

  @override
  Widget build(BuildContext context) {
    final isPending = _joinRequestStatus == 'pending';
    final isJoined = _isJoinedStatus(_joinRequestStatus);
    final canAct = !_loading &&
        !_submitting &&
        (_joinRequestStatus == null ||
            isPending ||
            isJoined ||
            _isRejectedStatus(_joinRequestStatus));
    final busy = _loading || _submitting;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final requestedGray = isDark ? Colors.grey.shade700 : Colors.grey.shade400;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: SizedBox(
        width: double.infinity,
        height: 32,
        child: FilledButton(
          onPressed: canAct ? _onJoinButtonPressed : null,
          style: FilledButton.styleFrom(
            backgroundColor: isPending ? requestedGray : innGreen,
            disabledBackgroundColor:
                isPending ? requestedGray : innGreen.withValues(alpha: 0.35),
            foregroundColor: Colors.white,
            disabledForegroundColor: Colors.white.withValues(alpha: 0.92),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            textStyle: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(_buttonLabel()),
        ),
      ),
    );
  }
}

