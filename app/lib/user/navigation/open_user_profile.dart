import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:app/models/public_activity_participant.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/friend_service.dart';
import 'package:app/user/pages/profile/friend_profile_screen.dart';

/// Opens any user's profile (photo, friends count when allowed, public activities).
class UserProfileNavigation {
  UserProfileNavigation._();

  static AppUser placeholderFromParticipant(PublicActivityParticipant p) {
    final uid = p.userId?.trim() ?? '';
    var username = p.username?.trim() ?? '';
    if (username.startsWith('@')) {
      username = username.substring(1);
    }
    return AppUser(
      uid: uid,
      name: p.displayName?.trim() ?? '',
      username: username,
      email: '',
      phoneNumber: '',
      userType: 'user',
      createdAt: DateTime.fromMillisecondsSinceEpoch(0),
      profilePhotoUrl: p.profilePhotoUrl,
    );
  }

  static AppUser _resolveProfileUser({
    required String uid,
    AppUser? profileUser,
    PublicActivityParticipant? participant,
  }) {
    if (profileUser != null && profileUser.uid.trim() == uid) {
      return profileUser;
    }
    if (participant != null && (participant.userId?.trim() ?? '') == uid) {
      return placeholderFromParticipant(participant);
    }
    return AppUser(
      uid: uid,
      name: profileUser?.name ?? '',
      username: profileUser?.username ?? '',
      email: '',
      phoneNumber: '',
      userType: 'user',
      createdAt: DateTime.fromMillisecondsSinceEpoch(0),
      profilePhotoUrl: profileUser?.profilePhotoUrl ?? participant?.profilePhotoUrl,
    );
  }

  /// Push the profile screen. Requires a [userId] or [profileUser].
  static Future<void> open(
    BuildContext context, {
    required AppUser viewer,
    String? userId,
    AppUser? profileUser,
    PublicActivityParticipant? participant,
  }) async {
    final uid = (userId ?? profileUser?.uid ?? participant?.userId ?? '').trim();
    if (uid.isEmpty) return;

    FriendService.invalidateUserProfileCache(uid);

    HapticFeedback.lightImpact();
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FriendProfileScreen(
          viewer: viewer,
          profileUser: _resolveProfileUser(
            uid: uid,
            profileUser: profileUser,
            participant: participant,
          ),
        ),
      ),
    );
  }

  /// Close a dialog/sheet then open the profile using the caller's [hostContext].
  static Future<void> openFromOverlay(
    BuildContext overlayContext, {
    required BuildContext hostContext,
    required AppUser viewer,
    String? userId,
    AppUser? profileUser,
    PublicActivityParticipant? participant,
  }) async {
    Navigator.of(overlayContext).pop();
    if (!hostContext.mounted) return;
    await open(
      hostContext,
      viewer: viewer,
      userId: userId,
      profileUser: profileUser,
      participant: participant,
    );
  }
}
