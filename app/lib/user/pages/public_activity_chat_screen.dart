import 'package:flutter/material.dart';

import 'package:app/app_colors.dart';
import 'package:app/models/public_activity_participant.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/user/navigation/open_user_profile.dart';
import 'package:app/user/utils/public_activity_joined_presentation.dart';
import 'package:app/user/widgets/public_activity_chat_widget.dart';
import 'package:app/widgets/inn_profile_photo.dart';

class PublicActivityChatScreen extends StatefulWidget {
  final AppUser user;
  final String listingId;
  final Map<String, dynamic>? listing;

  const PublicActivityChatScreen({
    super.key,
    required this.user,
    required this.listingId,
    this.listing,
  });

  @override
  State<PublicActivityChatScreen> createState() => _PublicActivityChatScreenState();
}

class _PublicActivityChatScreenState extends State<PublicActivityChatScreen> {
  final InnApiService _api = InnApiService();
  Map<String, dynamic>? _listing;
  bool _listingLoading = false;

  @override
  void initState() {
    super.initState();
    _listing = widget.listing != null
        ? Map<String, dynamic>.from(widget.listing!)
        : null;
    if (_listing == null) {
      _loadListing();
    }
  }

  Future<void> _loadListing() async {
    setState(() => _listingLoading = true);
    try {
      final row = await _api.getPublicActivityByIdForViewer(widget.listingId);
      if (!mounted) return;
      setState(() {
        if (row != null) _listing = row;
        _listingLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _listingLoading = false);
    }
  }

  String _str(Map<String, dynamic>? m, List<String> keys) {
    if (m == null) return '';
    for (final k in keys) {
      final o = m[k];
      if (o == null) continue;
      final s = o.toString().trim();
      if (s.isNotEmpty) return s;
    }
    return '';
  }

  String get _activityTitle {
    final m = _listing;
    if (m == null) return 'Activity chat';
    final offering = _str(m, ['offeringName', 'offering_name']);
    final title = _str(m, ['title']);
    if (offering.isNotEmpty) return offering;
    if (title.isNotEmpty) return title;
    return 'Activity chat';
  }

  List<PublicActivityParticipant> get _headerParticipants {
    final m = _listing;
    if (m == null) return const [];

    final vendorProfile =
        _str(m, ['vendorProfilePhotoUrl', 'vendor_profile_photo_url']);
    final vendorCover =
        _str(m, ['vendorCoverPhotoUrl', 'vendor_cover_photo_url']);

    final all = PublicActivityParticipant.dedupeParticipants(
      PublicActivityParticipant.fromListingMap(
        m,
        vendorProfileUrl: vendorProfile,
        vendorCoverUrl: vendorCover,
      ),
    );
    if (all.isEmpty) return const [];

    final hostUserId = PublicActivityJoinedPresentation.effectiveHostUserId(
      listingHostUserId: _str(m, ['hostUserId', 'host_user_id']),
      participants: all,
    );

    return PublicActivityJoinedPresentation.participantsForAvatarStack(
      participants: all,
      currentUserId: widget.user.uid,
      hostUserId: hostUserId,
      friendIds: const {},
      max: all.length,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final subColor = isDark ? Colors.grey.shade400 : Colors.grey.shade600;
    final participants = _headerParticipants;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Activity chat',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PublicActivityChatPeopleHeader(
            activityTitle: _activityTitle,
            participants: participants,
            listingId: widget.listingId,
            viewer: widget.user,
            isDark: isDark,
            textColor: textColor,
            loading: _listingLoading && _listing == null,
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
              child: PublicActivityChatWidget(
                listingId: widget.listingId,
                currentUser: widget.user,
                textColor: textColor,
                subColor: subColor,
                isDark: isDark,
                showHeader: false,
                transparentContainer: true,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PublicActivityChatPeopleHeader extends StatelessWidget {
  static const double _avatarSize = 36;
  static const double _avatarStep = 26;

  final String activityTitle;
  final List<PublicActivityParticipant> participants;
  final String listingId;
  final AppUser viewer;
  final bool isDark;
  final Color textColor;
  final bool loading;

  const _PublicActivityChatPeopleHeader({
    required this.activityTitle,
    required this.participants,
    required this.listingId,
    required this.viewer,
    required this.isDark,
    required this.textColor,
    required this.loading,
  });

  double _stackWidth(int count) {
    if (count <= 0) return 0;
    if (count == 1) return _avatarSize;
    return _avatarSize + (count - 1) * _avatarStep;
  }

  void _openProfile(BuildContext context, PublicActivityParticipant participant) {
    final uid = participant.userId?.trim() ?? '';
    if (uid.isEmpty) return;
    UserProfileNavigation.open(
      context,
      viewer: viewer,
      participant: participant,
    );
  }

  @override
  Widget build(BuildContext context) {
    final ringColor = isDark ? Theme.of(context).scaffoldBackgroundColor : Colors.white;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.06);

    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: borderColor)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            activityTitle,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              height: 1.25,
              color: textColor,
            ),
          ),
          if (loading) ...[
            const SizedBox(height: 14),
            const SizedBox(
              height: 24,
              width: 24,
              child: CircularProgressIndicator(strokeWidth: 2, color: innGreen),
            ),
          ] else if (participants.isNotEmpty) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: _avatarSize,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final stackWidth = _stackWidth(participants.length);
                  final needsScroll = stackWidth > constraints.maxWidth;

                  Widget stack = SizedBox(
                    width: stackWidth,
                    height: _avatarSize,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        for (var i = 0; i < participants.length; i++)
                          Positioned(
                            left: i * _avatarStep,
                            child: GestureDetector(
                              onTap: () => _openProfile(context, participants[i]),
                              child: Container(
                                width: _avatarSize,
                                height: _avatarSize,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(color: ringColor, width: 2),
                                ),
                                child: InnProfilePhoto(
                                  key: ValueKey<String>(
                                    participants[i].avatarIdentityKey(
                                      listingId,
                                      i,
                                    ),
                                  ),
                                  cacheNamespace:
                                      'chat_hdr_${listingId}_${participants[i].userId ?? i}',
                                  profilePhotoUrl: participants[i].profilePhotoUrl,
                                  radius: (_avatarSize - 4) / 2,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  );

                  if (needsScroll) {
                    stack = SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Center(child: stack),
                    );
                  } else {
                    stack = Center(child: stack);
                  }

                  return stack;
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}
