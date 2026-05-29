import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import 'package:app/app_colors.dart';
import 'package:app/models/public_activity_participant.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/api_client.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/user/pages/public_activity_detail_screen.dart';
import 'package:app/user/utils/public_activity_display_title.dart';
import 'package:app/user/widgets/public_activity_joined_footer.dart';

/// Public activity listing card for horizontal carousels (joined row, title, vendor, join).
class PublicActivityFeedCard extends StatefulWidget {
  /// Vendor logo at the start of the joined avatar stack.
  static const double _vendorLogoSize = 28;

  /// Joined-people row height (avatars); text column may be taller — see [headerRowHeight].
  static const double _joinedAvatarSize = 28;

  static const double _joinedTopPad = 10;
  static const double _joinedSectionBottomGap = 20;

  static const double _bodyTopPad = 16;
  static const double _titleToDateGap = 4;
  static const double _vendorNameFontSize = 13;
  static const double _vendorNameLineHeight = 1.25;
  static const double _vendorNameToJoinedTextGap = 2;
  static const double _joinedNamesFontSize = 12;
  static const double _joinedNamesLineHeight = 1.25;

  static double headerRowHeight({TextScaler textScaler = TextScaler.noScaling}) {
    final vendorLine =
        textScaler.scale(_vendorNameFontSize * _vendorNameLineHeight);
    final joinedLine =
        textScaler.scale(_joinedNamesFontSize * _joinedNamesLineHeight);
    final textColumn =
        vendorLine + _vendorNameToJoinedTextGap + joinedLine;
    return textColumn > _joinedAvatarSize ? textColumn : _joinedAvatarSize;
  }

  final Map<String, dynamic> listing;
  final AppUser currentUser;
  final bool showJoinButton;

  const PublicActivityFeedCard({
    super.key,
    required this.listing,
    required this.currentUser,
    this.showJoinButton = true,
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

  static String formatCardTime(DateTime local) {
    final h12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final mins = local.minute.toString().padLeft(2, '0');
    final period = local.hour >= 12 ? 'pm' : 'am';
    return '$h12:$mins$period';
  }

  static String formatCardDate(DateTime local) =>
      DateFormat('EEE d MMM').format(local);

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
  }) {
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

    final joinArea = includeJoinButton
        ? joinButtonTopGap + joinButtonHeight + joinButtonBottomPad
        : footerBottomPad;

    return _joinedTopPad +
        headerRowH +
        _joinedSectionBottomGap +
        offeringTitleH +
        _titleToDateGap +
        dateLineH +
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
    final cover = PublicActivityFeedCard._str(listing,
        ['vendorCoverPhotoUrl', 'vendor_cover_photo_url']).trim();
    final profile = PublicActivityFeedCard._str(listing,
        ['vendorProfilePhotoUrl', 'vendor_profile_photo_url']).trim();
    /// Prefer profile for square logo; fall back to cover if needed.
    final vendorLogoUrl =
        profile.isNotEmpty ? profile : cover;

    final startRaw = listing['scheduledStart'] ?? listing['scheduled_start'];
    DateTime? start;
    if (startRaw is String) start = DateTime.tryParse(startRaw)?.toLocal();

    final headline = PublicActivityDisplayTitle.fromListing(listing);

    final joinedCount = PublicActivityFeedCard._joinedCount(listing);
    final listingKey =
        PublicActivityFeedCard._str(listing, ['id', 'listingId', 'listing_id']).trim();
    final participants = PublicActivityParticipant.fromListingMap(
      listing,
      vendorProfileUrl: profile,
      vendorCoverUrl: cover,
    );
    if (kDebugMode) {
      debugPrint(
        '[PublicActivityFeedCard] listingId=$listingKey joined=$joinedCount '
        'participants=${participants.map((p) => '${p.userId}:${p.profilePhotoUrl}').join('|')}',
      );
    }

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
    const joinedTopPad = PublicActivityFeedCard._joinedTopPad;
    final isHost = PublicActivityFeedCard.isListingHost(listing, currentUser);
    final hostUserId =
        PublicActivityFeedCard._str(listing, ['hostUserId', 'host_user_id']);
    final showJoinedRow = joinedCount > 0 || participants.isNotEmpty;
    final showJoin = showJoinButton && !isHost;
    final showHeader = vendor.isNotEmpty || showJoinedRow;
    final vendorLogo = vendor.isNotEmpty
        ? _VendorLogoSquare(
            imageUrl: vendorLogoUrl.isNotEmpty ? vendorLogoUrl : null,
            size: PublicActivityFeedCard._vendorLogoSize,
          )
        : null;

    return Material(
      color: Colors.transparent,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(12),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showHeader)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    16,
                    joinedTopPad,
                    8,
                    PublicActivityFeedCard._joinedSectionBottomGap,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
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
                          vendorName: vendor.isNotEmpty ? vendor : null,
                          vendorLogo: vendorLogo,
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
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    bodyLeftPad,
                    showHeader ? 0 : PublicActivityFeedCard._bodyTopPad,
                    16,
                    showJoin ? 0 : footerBottomPad,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        headline,
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: bodyLarge,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (start != null) ...[
                        const SizedBox(
                          height: PublicActivityFeedCard._titleToDateGap,
                        ),
                        Text(
                          '${PublicActivityFeedCard.formatCardDate(start)} at ${PublicActivityFeedCard.formatCardTime(start)}',
                          style: subtitleScheduleStyle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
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
      });
      widget.onJoinStatusChanged?.call(_joinRequestStatus);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _joinRequestStatus = null;
      });
      widget.onJoinStatusChanged?.call(null);
    }
  }

  String _buttonLabel() {
    switch (_joinRequestStatus) {
      case 'pending':
        return 'Request sent';
      case 'accepted':
      case 'approved':
        return 'Joined';
      case 'rejected':
        return 'Declined';
      default:
        return 'Join';
    }
  }

  Future<void> _requestJoin() async {
    final id = _listingId;
    if (id.isEmpty || _submitting || _loading || _joinRequestStatus != null) {
      return;
    }
    HapticFeedback.lightImpact();
    setState(() => _submitting = true);
    try {
      await _api.createPublicActivityJoinRequest(id);
      if (!mounted) return;
      setState(() => _joinRequestStatus = 'pending');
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
    final enabled =
        !_loading && !_submitting && _joinRequestStatus == null;
    final busy = _loading || _submitting;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: SizedBox(
        width: double.infinity,
        height: 32,
        child: FilledButton(
          onPressed: enabled ? _requestJoin : null,
          style: FilledButton.styleFrom(
            backgroundColor: innGreen,
            disabledBackgroundColor: innGreen.withValues(alpha: 0.35),
            foregroundColor: Colors.white,
            disabledForegroundColor: Colors.white.withValues(alpha: 0.85),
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

/// Small square vendor logo for inline rows (e.g. next to vendor name).
class _VendorLogoSquare extends StatelessWidget {
  final String? imageUrl;
  final double size;

  const _VendorLogoSquare({
    required this.imageUrl,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final innerBg = isDark ? innDarkSurface : Theme.of(context).cardColor;
    final radius = size * 0.14;
    final mem = (size * MediaQuery.devicePixelRatioOf(context)).round().clamp(
          28,
          512,
        );

    Widget placeholderIcon() => Icon(
          Icons.storefront_rounded,
          color: innGreen.withValues(alpha: 0.9),
          size: size * 0.42,
        );

    return SizedBox(
      width: size,
      height: size,
      child: Material(
        color: Colors.transparent,
        elevation: size >= 32 ? 4 : 0,
        shadowColor: Colors.black.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(radius),
        clipBehavior: Clip.antiAlias,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: imageUrl == null || imageUrl!.isEmpty
              ? ColoredBox(
                  color: innerBg,
                  child: Center(child: placeholderIcon()),
                )
              : CachedNetworkImage(
                  imageUrl: imageUrl!,
                  fit: BoxFit.cover,
                  width: size,
                  height: size,
                  memCacheWidth: mem,
                  memCacheHeight: mem,
                  placeholder: (_, __) => ColoredBox(
                    color: innerBg,
                    child: Center(
                      child: SizedBox(
                        width: size * 0.55,
                        height: size * 0.55,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: innGreen.withValues(alpha: 0.45),
                        ),
                      ),
                    ),
                  ),
                  errorWidget: (_, __, ___) => ColoredBox(
                    color: innerBg,
                    child: Center(child: placeholderIcon()),
                  ),
                ),
        ),
      ),
    );
  }
}

