import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/auth_service.dart';
import 'package:app/services/friend_service.dart';
import 'package:app/services/storage_service.dart';
import 'package:app/app_colors.dart';
import 'package:app/user/pages/profile/settings_screen.dart';
import 'package:app/user/pages/profile/friends_list_screen.dart';
import 'package:app/user/widgets/active_tickets_entry_card.dart';
import 'package:app/user/widgets/profile_past_reservations_section.dart';

class UserProfileScreen extends StatefulWidget {
  final AppUser user;

  /// Notifies [UserHomeScreen] (bottom nav) when the profile photo URL changes;
  /// auth [StreamBuilder] does not re-emit after PATCH, so the shell must update locally.
  final ValueChanged<String>? onProfilePhotoUrlChanged;

  const UserProfileScreen({
    super.key,
    required this.user,
    this.onProfilePhotoUrlChanged,
  });

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  final FriendService _friendService = FriendService();
  final AuthService _authService = AuthService();
  final StorageService _storageService = StorageService();

  AppUser? _userOverride;

  AppUser get _displayUser => _userOverride ?? widget.user;

  int _friendsCount = 0;
  String? _profilePhotoOverride;
  bool _profileUploading = false;
  /// Blocks a second picker open before the first [setState] runs (rapid double-tap).
  bool _profilePhotoPickBusy = false;
  List<String> _friendUids = [];
  bool _loadingFriends = true;
  final GlobalKey<ProfilePastReservationsSectionState> _pastReservationsKey =
      GlobalKey<ProfilePastReservationsSectionState>();

  @override
  void initState() {
    super.initState();
    final cached = FriendService.cachedFriendIds;
    if (cached != null) {
      _friendUids = cached;
      _friendsCount = cached.length;
      _loadingFriends = false;
    }
    _loadFriendsStrip();
  }

  Future<void> _loadFriendsStrip() async {
    if (FriendService.cachedFriendIds == null && mounted) {
      setState(() => _loadingFriends = true);
    }
    try {
      final uids = await _friendService.getFriends();
      if (mounted) {
        setState(() {
          _friendUids = uids;
          _friendsCount = uids.length;
          _loadingFriends = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loadingFriends = false;
        });
      }
    }
  }

  Future<void> _refreshAll() async {
    FriendService.invalidateFriendsListCache();
    await _loadFriendsStrip();
    await _pastReservationsKey.currentState?.reload();
  }

  @override
  void didUpdateWidget(covariant UserProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.user.uid != widget.user.uid) {
      _userOverride = null;
    }
  }

  @override
  void dispose() {
    super.dispose();
  }

  String _formatCount(int count) {
    if (count >= 1000) return '${(count / 1000).toStringAsFixed(1)}K';
    return count.toString();
  }

  String? get _profilePhotoToShow {
    final o = _profilePhotoOverride;
    if (o != null && o.isNotEmpty) return o;
    final u = _displayUser.profilePhotoUrl;
    if (u != null && u.isNotEmpty) return u;
    return null;
  }

  Future<void> _pickUserProfilePhoto() async {
    if (_profilePhotoPickBusy || _profileUploading) return;
    _profilePhotoPickBusy = true;
    setState(() => _profileUploading = true);
    try {
      final url =
          await _storageService.pickAndUploadUserProfile(_displayUser.uid);
      if (!mounted) return;
      if (url == null) {
        if (mounted) setState(() => _profileUploading = false);
        return;
      }
      await _authService.updateUserProfile(
        uid: _displayUser.uid,
        profilePhotoUrl: url,
      );
      if (!mounted) return;
      setState(() {
        _profilePhotoOverride = url;
        _profileUploading = false;
      });
      widget.onProfilePhotoUrlChanged?.call(url);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile photo updated')),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _profileUploading = false);
        final msg = '$e'.contains('permission-denied') ||
                '$e'.contains('object-not-found')
            ? 'Upload failed. Allow Storage write for users/{yourId}/ in Firebase rules.'
            : 'Could not update photo: $e';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg), duration: const Duration(seconds: 5)),
        );
      }
    } finally {
      _profilePhotoPickBusy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final secondaryTextColor =
        isDark ? Colors.grey.shade400 : Colors.grey.shade600;

    return Scaffold(
      primary: false,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refreshAll,
          child: SingleChildScrollView(
            primary: false,
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 35),

                // ── Top bar: title + settings icon ──
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Row(
                    children: [
                      Text(
                        'Profile',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          color: textColor,
                        ),
                      ),
                      const Spacer(),
                      GestureDetector(
                        onTap: () async {
                          HapticFeedback.lightImpact();
                          final updated =
                              await Navigator.of(context).push<AppUser?>(
                            MaterialPageRoute(
                              builder: (_) =>
                                  SettingsScreen(user: _displayUser),
                            ),
                          );
                          if (updated != null && mounted) {
                            setState(() => _userOverride = updated);
                            final p = updated.profilePhotoUrl?.trim();
                            if (p != null && p.isNotEmpty) {
                              widget.onProfilePhotoUrlChanged?.call(p);
                            }
                          }
                        },
                        child: Icon(
                          Icons.more_vert_rounded,
                          size: 26,
                          color: secondaryTextColor,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 28),

                // ── Profile header (no card panel) ──
                _buildProfileHeader(isDark, textColor, secondaryTextColor),

                const SizedBox(height: 24),

                // ── Active tickets quick access ──
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(
                    'Your active tickets',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: textColor,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: ActiveTicketsEntryCard(
                    user: _displayUser,
                    textColor: textColor,
                    secondaryTextColor: secondaryTextColor,
                  ),
                ),

                const SizedBox(height: 28),

                // ── Friends Section ──
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Friends',
                        style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: textColor),
                      ),
                      GestureDetector(
                        onTap: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  FriendsListScreen(user: _displayUser),
                            ),
                          );
                          if (mounted) await _loadFriendsStrip();
                        },
                        child: const Text(
                          'See all',
                          style: TextStyle(
                              fontSize: 15,
                              color: innGreen,
                              fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                SizedBox(
                  height: 110,
                  child: _loadingFriends && _friendUids.isEmpty
                      ? const Center(
                          child: SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: innGreen,
                            ),
                          ),
                        )
                      : _friendUids.isEmpty
                          ? Center(
                              child: Text(
                                'No friends yet',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: secondaryTextColor,
                                ),
                              ),
                            )
                          : ListView.separated(
                              primary: false,
                              scrollDirection: Axis.horizontal,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 24),
                              itemCount: _friendUids.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(width: 28),
                              itemBuilder: (context, index) {
                                final uid = _friendUids[index];
                                return FutureBuilder<AppUser?>(
                                  future: _friendService.getUserByUidMemo(uid),
                                  builder: (context, userSnap) {
                                    final friend = userSnap.data;
                                    if (friend == null) {
                                      return const SizedBox(
                                        width: 76,
                                        height: 76,
                                      );
                                    }
                                    return Column(
                                      children: [
                                        SizedBox(
                                          width: 76,
                                          height: 76,
                                          child: ClipOval(
                                            child: (friend.profilePhotoUrl !=
                                                        null &&
                                                    friend.profilePhotoUrl!
                                                        .isNotEmpty)
                                                ? Image.network(
                                                    friend.profilePhotoUrl!,
                                                    fit: BoxFit.cover,
                                                    errorBuilder:
                                                        (_, __, ___) =>
                                                            Image.asset(
                                                      'assets/no profile.jpg',
                                                      fit: BoxFit.cover,
                                                    ),
                                                  )
                                                : Image.asset(
                                                    'assets/no profile.jpg',
                                                    fit: BoxFit.cover,
                                                  ),
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        SizedBox(
                                          width: 76,
                                          child: Text(
                                            friend.name,
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w500,
                                              color: textColor,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            textAlign: TextAlign.center,
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                );
                              },
                            ),
                ),

                const SizedBox(height: 28),

                // ── Past reservations ──
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(
                    'Past tickets',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: textColor,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: ProfilePastReservationsSection(
                    key: _pastReservationsKey,
                    user: _displayUser,
                  ),
                ),
                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ─── Profile Header ───
  Widget _buildProfileHeader(
      bool isDark, Color textColor, Color secondaryTextColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        children: [
          // ── Avatar with camera icon at bottom-left ──
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 104,
                height: 104,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isDark ? Colors.transparent : innGreen,
                ),
                child: ClipOval(
                  child: _profilePhotoToShow != null
                      ? Image.network(
                          _profilePhotoToShow!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Image.asset(
                            'assets/no profile.jpg',
                            fit: BoxFit.cover,
                          ),
                        )
                      : Image.asset(
                          'assets/no profile.jpg',
                          fit: BoxFit.cover,
                        ),
                ),
              ),
              if (_profileUploading)
                Positioned.fill(
                  child: ClipOval(
                    child: Container(
                      color: Colors.black26,
                      alignment: Alignment.center,
                      child: const SizedBox(
                        width: 32,
                        height: 32,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              // Camera button – bottom-left
              Positioned(
                bottom: 0,
                left: 0,
                child: GestureDetector(
                  onTap: _profileUploading
                      ? null
                      : () {
                          HapticFeedback.lightImpact();
                          _pickUserProfilePhoto();
                        },
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF2A2A2A) : Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isDark
                            ? const Color(0xFF3A3A3A)
                            : Colors.grey.shade200,
                        width: 2.5,
                      ),
                    ),
                    child: Icon(
                      Icons.camera_alt_rounded,
                      size: 18,
                      color: isDark ? Colors.white70 : Colors.black87,
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          // ── Name / username / stats ──
          Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    _displayUser.name,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: textColor,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (_displayUser.isVerified) ...[
                    const SizedBox(width: 6),
                    const Icon(
                      Icons.verified_rounded,
                      color: innGreen,
                      size: 20,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 3),
              Text(
                _displayUser.username,
                style: TextStyle(
                  fontSize: 14,
                  color: secondaryTextColor,
                  fontWeight: FontWeight.w400,
                ),
              ),
              const SizedBox(height: 8),
              RichText(
                text: TextSpan(
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                  children: [
                    TextSpan(text: _formatCount(_friendsCount)),
                    TextSpan(
                      text: ' friends',
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        color: secondaryTextColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
