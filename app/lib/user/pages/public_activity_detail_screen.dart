import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:app/app_colors.dart';
import 'package:app/models/public_activity_participant.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/api_client.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/user/widgets/plan_vendor_row.dart';
import 'package:app/widgets/auth_widgets.dart';
import 'package:app/widgets/inn_profile_photo.dart';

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
  bool _submitting = false;
  /// True until we resolve whether the user already has a join request for this listing.
  bool _joinStateLoading = true;
  /// `pending` | `accepted` | `rejected`, or null if none / still loading initial state.
  String? _myJoinRequestStatus;

  String _str(List<String> keys) {
    final m = widget.listing;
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

  bool get _isHost =>
      _hostUserId.isNotEmpty
          ? widget.user.uid == _hostUserId
          : widget.user.uid == _vendorId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadMyJoinRequestStatus();
    });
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
      setState(() {
        _joinStateLoading = false;
        _myJoinRequestStatus =
            (st == null || st.isEmpty) ? null : st;
      });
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
      widget.listing,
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
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Request sent. The host will review it.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      Navigator.of(context).pop(true);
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
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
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
                  const SizedBox(width: 56),
                ],
              ),
            ),
          ),
        ),
      ),
      backgroundColor: isDark ? theme.scaffoldBackgroundColor : Colors.white,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              children: [
                Text(
                  title.isNotEmpty ? title : 'Activity',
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
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < joined.length; i++) ...[
                        if (i > 0) const SizedBox(height: 24),
                        _JoinedPersonTile(
                          listingId: listingIdForKeys,
                          rowIndex: i,
                          participant: joined[i],
                          tcMain: tcMain,
                          tcSub: tcSub,
                        ),
                      ],
                    ],
                  ),
              ],
            ),
          ),
          if (isHost)
            SafeArea(
              top: false,
              minimum: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
                child: Text(
                  'This is your public listing.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: cs.onSurfaceVariant,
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

class _JoinedPersonTile extends StatelessWidget {
  final String listingId;
  final int rowIndex;
  final PublicActivityParticipant participant;
  final Color tcMain;
  final Color tcSub;

  const _JoinedPersonTile({
    required this.listingId,
    required this.rowIndex,
    required this.participant,
    required this.tcMain,
    required this.tcSub,
  });

  String _primaryLine() {
    final d = participant.displayName?.trim() ?? '';
    if (d.isNotEmpty) return d;
    final u = participant.username?.trim() ?? '';
    if (u.isNotEmpty) return u;
    return 'Member';
  }

  String _usernameLabel() {
    final raw = participant.username?.trim() ?? '';
    if (raw.isEmpty) return '';
    return raw.startsWith('@') ? raw : '@$raw';
  }

  @override
  Widget build(BuildContext context) {
    final usernameLabel = _usernameLabel();
    final avatarKey =
        participant.avatarIdentityKey(listingId, rowIndex);

    /// Avatar | column: display name, then @username underneath the display name.
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        InnProfilePhoto(
          key: ValueKey<String>('detail_$avatarKey'),
          cacheNamespace: avatarKey,
          profilePhotoUrl: participant.profilePhotoUrl,
          radius: 28,
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _primaryLine(),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  height: 1.25,
                  color: tcMain,
                ),
              ),
              if (usernameLabel.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  usernameLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: tcSub, height: 1.2),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
