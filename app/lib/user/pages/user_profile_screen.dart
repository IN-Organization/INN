import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/auth_service.dart';
import 'package:app/services/friend_service.dart';
import 'package:app/services/plan_service.dart';
import 'package:app/app_colors.dart';
import 'package:app/user/pages/profile/my_friends_screen.dart';
import 'package:app/user/pages/profile/settings_screen.dart';
import 'package:app/user/pages/my_reservations_screen.dart';

class UserProfileScreen extends StatefulWidget {
  final AppUser user;

  const UserProfileScreen({Key? key, required this.user}) : super(key: key);

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  final AuthService _authService = AuthService();
  final FriendService _friendService = FriendService();
  final PlanService _planService = PlanService();

  int _friendsCount = 0;
  int _plansCount = 0;
  StreamSubscription<List<String>>? _friendsSub;

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    _friendsSub =
        _friendService.getFriendsStream(widget.user.uid).listen((friends) {
      if (mounted) setState(() => _friendsCount = friends.length);
    });
    try {
      final count =
          await _planService.getHostedPlansCountForUser(widget.user.uid);
      if (mounted) setState(() => _plansCount = count);
    } catch (_) {}
  }

  @override
  void dispose() {
    _friendsSub?.cancel();
    super.dispose();
  }

  String _formatCount(int count) {
    if (count >= 1000) return '${(count / 1000).toStringAsFixed(1)}K';
    return count.toString();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final secondaryTextColor =
        isDark ? Colors.grey.shade400 : Colors.grey.shade600;
    final cardBg = Colors.white;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            _loadStats();
          },
          child: SingleChildScrollView(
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
                      onTap: () {
                        HapticFeedback.lightImpact();
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => SettingsScreen(user: widget.user),
                          ),
                        );
                      },
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.settings_rounded,
                          size: 22,
                          color: secondaryTextColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 28),

              // ── Profile Header Card ──
              _buildProfileHeader(
                  isDark, textColor, secondaryTextColor, cardBg),

              const SizedBox(height: 24),

              // ── My reservations ──
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'My reservations',
                      style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: textColor),
                    ),
                    GestureDetector(
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => MyReservationsScreen(
                              user: widget.user,
                            ),
                          ),
                        );
                      },
                      child: Text(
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
              const SizedBox(height: 24),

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
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => MyFriendsScreen(user: widget.user),
                          ),
                        );
                      },
                      child: Text(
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
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  reverse: true,
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  itemCount: 4,
                  separatorBuilder: (_, __) => const SizedBox(width: 20),
                  itemBuilder: (context, index) {
                    final List<Map<String, String>> friends = [
                      {
                        'name': 'Zeyad',
                        'image':
                            'https://randomuser.me/api/portraits/men/1.jpg',
                      },
                      {
                        'name': 'Ahmad Muham...',
                        'image':
                            'https://randomuser.me/api/portraits/men/2.jpg',
                      },
                      {
                        'name': 'Faris Sharara',
                        'image':
                            'https://randomuser.me/api/portraits/men/3.jpg',
                      },
                      {
                        'name': 'Marwan Hassan',
                        'image':
                            'https://randomuser.me/api/portraits/men/4.jpg',
                      },
                    ];
                    final friend = friends[index];
                    return Column(
                      children: [
                        CircleAvatar(
                          radius: 38,
                          backgroundImage: NetworkImage(friend['image']!),
                          onBackgroundImageError: (friend['image'] != null)
                              ? (exception, stackTrace) {}
                              : null,
                        ),
                        const SizedBox(height: 6),
                        SizedBox(
                          width: 76,
                          child: Text(
                            friend['name']!,
                            style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: textColor),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),

              const SizedBox(height: 28),

              // ── Latest Plans Section ──
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  'Latest Plans Joined',
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: textColor),
                ),
              ),

              const SizedBox(height: 12),

              SizedBox(
                height: 240,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  itemCount: _mockPlans.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 14),
                  itemBuilder: (context, index) {
                    final plan = _mockPlans[index];
                    return _buildPlanCard(plan, textColor, secondaryTextColor);
                  },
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

  // ─── Plan Card ───
  static const List<Map<String, dynamic>> _mockPlans = [
    {
      'title': 'Weekend Brunch',
      'host': 'Faris Sharara',
      'date': 'Sat, Mar 1',
      'image':
          'https://images.unsplash.com/photo-1555396273-367ea4eb4db5?w=400',
      'tags': ['Food', 'Social'],
    },
    {
      'title': 'City Hike',
      'host': 'Ahmad M.',
      'date': 'Sun, Mar 2',
      'image':
          'https://images.unsplash.com/photo-1551632811-561732d1e306?w=400',
      'tags': ['Outdoors', 'Active'],
    },
    {
      'title': 'Movie Night',
      'host': 'She Ma',
      'date': 'Fri, Feb 28',
      'image':
          'https://images.unsplash.com/photo-1489599849927-2ee91cede3ba?w=400',
      'tags': ['Entertainment'],
    },
  ];

  Widget _buildPlanCard(
      Map<String, dynamic> plan, Color textColor, Color secondaryTextColor) {
    return Container(
      width: 220,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Image
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            child: Image.network(
              plan['image'] as String,
              height: 120,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                height: 120,
                color: innGreen.withOpacity(0.15),
                child: Icon(Icons.image_rounded,
                    size: 40, color: innGreen.withOpacity(0.5)),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  plan['title'] as String,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Icon(Icons.calendar_today_rounded,
                        size: 12, color: secondaryTextColor),
                    const SizedBox(width: 4),
                    Text(
                      plan['date'] as String,
                      style: TextStyle(
                          fontSize: 12,
                          color: secondaryTextColor,
                          fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Icon(Icons.person_outline_rounded,
                        size: 12, color: secondaryTextColor),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        plan['host'] as String,
                        style: TextStyle(
                            fontSize: 12,
                            color: secondaryTextColor,
                            fontWeight: FontWeight.w500),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 5,
                  runSpacing: 4,
                  children: (plan['tags'] as List<String>)
                      .map((tag) => Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: innGreen.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              tag,
                              style: TextStyle(
                                fontSize: 11,
                                color: innGreen,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ))
                      .toList(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─── Profile Header ───
  Widget _buildProfileHeader(
      bool isDark, Color textColor, Color secondaryTextColor, Color cardBg) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // ── Avatar with camera icon at bottom-left ──
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 104,
                  height: 104,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: innGreen,
                  ),
                  child: widget.user.profilePhotoUrl != null &&
                          widget.user.profilePhotoUrl!.isNotEmpty
                      ? ClipOval(
                          child: Image.network(
                            widget.user.profilePhotoUrl!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Center(
                              child: Text(
                                _getInitials(widget.user.name),
                                style: const TextStyle(
                                  fontSize: 32,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        )
                      : Center(
                          child: Text(
                            _getInitials(widget.user.name),
                            style: const TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                ),
                // Camera button – bottom-left
                Positioned(
                  bottom: 0,
                  left: 0,
                  child: GestureDetector(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      // TODO: Pick profile image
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

            const SizedBox(width: 20),

            // ── Name / username / stats ──
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          widget.user.name,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: textColor,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (widget.user.isVerified) ...[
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
                    '@${widget.user.username}',
                    style: TextStyle(
                      fontSize: 14,
                      color: secondaryTextColor,
                      fontWeight: FontWeight.w500,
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
                        TextSpan(
                          text: ' · ',
                          style: TextStyle(color: secondaryTextColor),
                        ),
                        TextSpan(text: _formatCount(_plansCount)),
                        TextSpan(
                          text: ' plans',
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
            ),
          ],
        ),
      ),
    );
  }

  // ─── Helpers ───
  String _getInitials(String name) {
    if (name.isEmpty) return '?';
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return parts[0][0].toUpperCase();
  }
}
