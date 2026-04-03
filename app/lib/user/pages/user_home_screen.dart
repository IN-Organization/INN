import 'package:url_launcher/url_launcher.dart';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:app/models/user_model.dart';
import 'package:app/models/plan_models.dart';
import 'package:app/app_colors.dart';
import 'package:app/services/plan_service.dart';
import 'package:app/services/friend_service.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/user/pages/user_plans_screen.dart';
import 'package:app/user/pages/user_profile_screen.dart';
import 'package:app/user/pages/user_community_coming_soon_screen.dart';
import 'package:app/user/pages/user_notifications_screen.dart';
import 'package:app/user/pages/user_favorite_plans_screen.dart';
import 'package:app/widgets/inn_skeleton.dart';
import 'package:app/user/widgets/plan_feed_card.dart';
import 'package:app/user/widgets/public_activities_strip.dart';

class UserHomeScreen extends StatefulWidget {
  final AppUser user;

  const UserHomeScreen({Key? key, required this.user}) : super(key: key);

  @override
  State<UserHomeScreen> createState() => _UserHomeScreenState();
}

class _UserHomeScreenState extends State<UserHomeScreen> {
  int _currentIndex = 0;

  static const double _navIconPaddingTop = 8;
  static const double _navIconPaddingBottom = 8;
  static const double _profileNavAvatarSize = 30;

  Widget _profileNavIcon({required bool active}) {
    final url = widget.user.profilePhotoUrl;
    final hasPhoto = url != null && url.isNotEmpty;

    final color = active ? innGreen : Colors.grey;

    if (!hasPhoto) {
      return Padding(
        padding: const EdgeInsets.only(
          top: _navIconPaddingTop,
          bottom: _navIconPaddingBottom,
        ),
        child: ClipOval(
          child: Image.asset(
            'assets/no profile.jpg',
            width: _profileNavAvatarSize,
            height: _profileNavAvatarSize,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => SvgPicture.asset(
              'assets/fi-rr-user.svg',
              width: _profileNavAvatarSize,
              height: _profileNavAvatarSize,
              colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(
        top: _navIconPaddingTop,
        bottom: _navIconPaddingBottom,
      ),
      child: SizedBox(
        width: _profileNavAvatarSize,
        height: _profileNavAvatarSize,
        child: Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: color.withOpacity(active ? 1 : 0.35),
              width: active ? 2 : 1,
            ),
          ),
          child: ClipOval(
            child: Image.network(
              url,
              width: _profileNavAvatarSize,
              height: _profileNavAvatarSize,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Image.asset(
                'assets/no profile.jpg',
                width: _profileNavAvatarSize,
                height: _profileNavAvatarSize,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => SvgPicture.asset(
                  'assets/fi-rr-user.svg',
                  width: _profileNavAvatarSize,
                  height: _profileNavAvatarSize,
                  colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tabBody(int index) {
    switch (index) {
      case 0:
        return _HomeTab(user: widget.user);
      case 1:
        return UserPlansScreen(user: widget.user);
      case 2:
        return UserCommunityComingSoonScreen(user: widget.user);
      case 3:
        return UserProfileScreen(user: widget.user);
      default:
        return _HomeTab(user: widget.user);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final inactiveNav = cs.onSurface.withOpacity(0.55);
    return Scaffold(
      // Only mount the active tab so off-screen tabs don’t keep streams/timers
      // (e.g. My Plans polls GET /api/plans?hostUserId=… every 8s while subscribed).
      body: _tabBody(_currentIndex),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: Theme.of(context).brightness == Brightness.dark
                  ? const Color(0xFF2B2B2B)
                  : Colors.grey.shade300,
              width: 1,
            ),
          ),
        ),
        child: Theme(
          data: Theme.of(context).copyWith(
            splashColor: Colors.transparent,
            highlightColor: Colors.transparent,
          ),
          child: BottomNavigationBar(
            currentIndex: _currentIndex,
            onTap: (index) {
              setState(() {
                _currentIndex = index;
              });
            },
            type: BottomNavigationBarType.fixed,
            selectedItemColor: innGreen,
            unselectedItemColor: inactiveNav,
            selectedFontSize: 12,
            unselectedFontSize: 12,
            selectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600),
            unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500),
            backgroundColor: cs.surface,
            elevation: 0,
            enableFeedback: false,
            items: [
              BottomNavigationBarItem(
                icon: Padding(
                  padding: const EdgeInsets.only(
                    top: _navIconPaddingTop,
                    bottom: _navIconPaddingBottom,
                  ),
                  child: SvgPicture.asset(
                    'assets/home.svg',
                    width: 24,
                    height: 24,
                    colorFilter:
                        ColorFilter.mode(inactiveNav, BlendMode.srcIn),
                  ),
                ),
                activeIcon: Padding(
                  padding: const EdgeInsets.only(
                    top: _navIconPaddingTop,
                    bottom: _navIconPaddingBottom,
                  ),
                  child: SvgPicture.asset(
                    'assets/home.svg',
                    width: 24,
                    height: 24,
                    colorFilter:
                        const ColorFilter.mode(innGreen, BlendMode.srcIn),
                  ),
                ),
                label: 'Home',
              ),
              BottomNavigationBarItem(
                icon: Padding(
                  padding: const EdgeInsets.only(
                    top: _navIconPaddingTop,
                    bottom: _navIconPaddingBottom,
                  ),
                  child: SvgPicture.asset(
                    'assets/fi-rr-calendar.svg',
                    width: 24,
                    height: 24,
                    colorFilter:
                        ColorFilter.mode(inactiveNav, BlendMode.srcIn),
                  ),
                ),
                activeIcon: Padding(
                  padding: const EdgeInsets.only(
                    top: _navIconPaddingTop,
                    bottom: _navIconPaddingBottom,
                  ),
                  child: SvgPicture.asset(
                    'assets/fi-rr-calendar.svg',
                    width: 24,
                    height: 24,
                    colorFilter:
                        const ColorFilter.mode(innGreen, BlendMode.srcIn),
                  ),
                ),
                label: 'My Plans',
              ),
              BottomNavigationBarItem(
                icon: Padding(
                  padding: const EdgeInsets.only(
                    top: _navIconPaddingTop,
                    bottom: _navIconPaddingBottom,
                  ),
                  child: SvgPicture.asset(
                    'assets/fi-rr-flame.svg',
                    width: 24,
                    height: 24,
                    colorFilter:
                        ColorFilter.mode(inactiveNav, BlendMode.srcIn),
                  ),
                ),
                activeIcon: Padding(
                  padding: const EdgeInsets.only(
                    top: _navIconPaddingTop,
                    bottom: _navIconPaddingBottom,
                  ),
                  child: SvgPicture.asset(
                    'assets/fi-rr-flame.svg',
                    width: 24,
                    height: 24,
                    colorFilter:
                        const ColorFilter.mode(innGreen, BlendMode.srcIn),
                  ),
                ),
                label: 'Activities',
              ),
              BottomNavigationBarItem(
                icon: _profileNavIcon(active: false),
                activeIcon: _profileNavIcon(active: true),
                label: 'Profile',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeTab extends StatefulWidget {
  final AppUser user;

  const _HomeTab({required this.user});

  @override
  State<_HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<_HomeTab> {
  late Future<List<dynamic>> _curatedPlansFuture;
  late Future<List<dynamic>> _bannersFuture;

  @override
  void initState() {
    super.initState();
    _curatedPlansFuture = InnApiService().getCuratedPlans();
    // Slight stagger so the LAN backend isn’t hit by two heavy GETs in the same tick.
    _bannersFuture = Future.delayed(
      const Duration(milliseconds: 120),
      () => InnApiService().getBanners(),
    );
  }

  Future<void> _refreshData() async {
    setState(() {
      _curatedPlansFuture =
          InnApiService().getCuratedPlans(bypassCache: true);
      _bannersFuture = Future.delayed(
        const Duration(milliseconds: 120),
        () => InnApiService().getBanners(bypassCache: true),
      );
    });
    await Future.wait([_curatedPlansFuture, _bannersFuture]);
  }

  String _getNotificationCountText(int count) {
    if (count > 9) {
      return '+9';
    }
    return count.toString();
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    final screenWidth = MediaQuery.of(context).size.width;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final int notificationCount =
        12; // TODO: Replace with actual notification count

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refreshData,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 32),
                // Header with app logo and notification
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // App Logo
                      Image.asset(
                        'assets/Logo.png',
                        width: 98,
                        height: 45,
                        fit: BoxFit.contain,
                        alignment: Alignment.centerLeft,
                      ),
                      const Spacer(),
                      // Notification Icon with Badge
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          IconButton(
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            icon: SvgPicture.asset(
                              'assets/notification.svg',
                              width: 24,
                              height: 24,
                              colorFilter: ColorFilter.mode(
                                Theme.of(context).brightness == Brightness.dark
                                    ? Colors.white
                                    : Colors.black,
                                BlendMode.srcIn,
                              ),
                            ),
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) =>
                                      const UserNotificationsScreen(),
                                ),
                              );
                            },
                          ),
                          // Notification Badge
                          if (notificationCount > 0)
                            Positioned(
                              top: 2,
                              right: 2,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFA0226),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                constraints: const BoxConstraints(
                                  minWidth: 18,
                                  minHeight: 18,
                                ),
                                child: Text(
                                  _getNotificationCountText(notificationCount),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                // Banners - Dynamic from Backend
                FutureBuilder<List<dynamic>>(
                  future: _bannersFuture,
                  builder: (context, snap) {
                    if (snap.connectionState == ConnectionState.waiting &&
                        !snap.hasData) {
                      return const InnHomeBannersSkeleton();
                    }
                    if (snap.hasError) {
                      debugPrint('BANNER FETCH ERROR: ${snap.error}');
                      return Center(
                        child: Text(
                          'Error loading banners: ${snap.error}',
                          style:
                              const TextStyle(color: Colors.red, fontSize: 10),
                        ),
                      );
                    }
                    final banners = snap.data ?? [];
                    if (banners.isEmpty) {
                      debugPrint('BANNER FETCH: Result is empty');
                      return const SizedBox.shrink();
                    }

                    return SizedBox(
                      height: 180,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        itemCount: banners.length,
                        itemBuilder: (context, index) {
                          final b = banners[index] as Map<String, dynamic>;
                          final title = b['title'] as String? ?? '';
                          final imageUrl =
                              (b['imageUrl'] ?? b['image_url'] ?? '')
                                  .toString();
                          final linkUrl =
                              (b['linkUrl'] ?? b['link_url'] ?? '').toString();

                          return GestureDetector(
                            onTap: () async {
                              if (linkUrl.isNotEmpty) {
                                final uri = Uri.parse(linkUrl);
                                try {
                                  if (await canLaunchUrl(uri)) {
                                    await launchUrl(uri,
                                        mode: LaunchMode.externalApplication);
                                  }
                                } catch (e) {
                                  debugPrint(
                                      'Failed to launch banner link: $e');
                                }
                              }
                            },
                            child: Padding(
                              padding: EdgeInsets.only(
                                right: index < banners.length - 1 ? 12 : 0,
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(16),
                                child: Stack(
                                  children: [
                                    // Banner Image
                                    Container(
                                      width: screenWidth * 0.85,
                                      height: 180,
                                      child: PlanFeedImage(imageUrl: imageUrl),
                                    ),
                                    // Gradient Overlay (Subtle depth)
                                    Container(
                                      width: screenWidth * 0.85,
                                      height: 180,
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [
                                            Colors.transparent,
                                            Colors.black.withOpacity(0.2),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),
                const SizedBox(height: 52),
                // IN Plans Section
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'IN Plans',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: Theme.of(context).textTheme.bodyLarge?.color,
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                // IN Plans Horizontal Scroll (fetched from curated API)
                SizedBox(
                  height: 325,
                  child: FutureBuilder<List<dynamic>>(
                    future: _curatedPlansFuture,
                    builder: (context, snap) {
                      if (snap.connectionState == ConnectionState.waiting &&
                          !snap.hasData) {
                        return const InnCuratedPlansHorizontalSkeleton();
                      }
                      if (snap.hasError) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: Text(
                              'Couldn\'t load IN plans.',
                              style: TextStyle(
                                fontSize: 14,
                                color: isDark
                                    ? Colors.grey.shade400
                                    : Colors.grey.shade600,
                              ),
                            ),
                          ),
                        );
                      }
                      final plans = snap.data ?? [];
                      if (plans.isEmpty) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: Text(
                              'No IN plans yet.',
                              style: TextStyle(
                                fontSize: 14,
                                color: isDark
                                    ? Colors.grey.shade400
                                    : Colors.grey.shade600,
                              ),
                            ),
                          ),
                        );
                      }
                      return ListView.builder(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        itemCount: plans.length,
                        itemBuilder: (context, index) {
                          final p = plans[index] as Map<String, dynamic>;
                          final title = p['title'] as String? ?? '';
                          final description = p['description'] as String? ?? '';
                          final imageUrl = p['imageUrl'] as String? ??
                              p['image_url'] as String? ??
                              'https://via.placeholder.com/400x200';
                          final tags = (p['tags'] as List<dynamic>?)
                                  ?.map((e) => e.toString())
                                  .toList() ??
                              (p['category'] != null
                                  ? [p['category'].toString()]
                                  : <String>[]);
                          final rawActs = p['activities'] as List<dynamic>?;
                          final activities = rawActs != null
                              ? rawActs
                                  .map((e) =>
                                      Map<String, dynamic>.from(e as Map))
                                  .toList()
                              : <Map<String, dynamic>>[];
                          final location = p['location'] as String?;
                          final price =
                              (p['price'] is num) ? p['price'] as num? : null;
                          final capacity = (p['capacity'] is int)
                              ? p['capacity'] as int?
                              : ((p['capacity'] is num)
                                  ? (p['capacity'] as num).toInt()
                                  : null);
                          return Padding(
                            padding: EdgeInsets.only(
                                right: index < plans.length - 1 ? 16 : 0),
                            child: SizedBox(
                              width: MediaQuery.of(context).size.width * 0.75,
                              child: PlanFeedCard(
                                user: user,
                                imageUrl: imageUrl,
                                title: title,
                                description: description,
                                tags: tags,
                                isSaved: false,
                                heroTag: 'in_plan_$index',
                                hostUsername: 'IN',
                                hostImageUrl: 'assets/splash logo.png',
                                isInOfficial: true,
                                curatedActivityMaps:
                                    activities.isNotEmpty ? activities : null,
                                curatedLocation: location,
                                curatedPrice: price,
                                curatedCapacity: capacity,
                                onReturnFromDetail: _refreshData,
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
                const SizedBox(height: 32),
                PublicActivitiesMockStrip(user: user),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Empty state for Public Plans. Auto-seeds mock plans (as if by others) once per app run.
class _PublicPlansEmptyState extends StatefulWidget {
  final bool isDark;
  final VoidCallback? onAddTestPlans;

  const _PublicPlansEmptyState({
    required this.isDark,
    this.onAddTestPlans,
  });

  @override
  State<_PublicPlansEmptyState> createState() => _PublicPlansEmptyStateState();
}

class _PublicPlansEmptyStateState extends State<_PublicPlansEmptyState> {
  static bool _didAutoSeed = false;

  @override
  void initState() {
    super.initState();
    if (!_didAutoSeed) {
      _didAutoSeed = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        try {
          await PlanService().seedTestPublicPlans();
        } catch (_) {}
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'No public activities yet. Host one from My Plans, or add test activities.',
              style: TextStyle(
                fontSize: 14,
                color:
                    widget.isDark ? Colors.grey.shade400 : Colors.grey.shade600,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            TextButton.icon(
              onPressed: widget.onAddTestPlans,
              icon: const Icon(Icons.add_circle_outline,
                  size: 18, color: innGreen),
              label: const Text('Add test activities'),
              style: TextButton.styleFrom(
                foregroundColor: innGreen,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Wrapper widget that fetches host info for public plans
class _PublicPlanCardWithHost extends StatelessWidget {
  final AppUser user;
  final HostedPlan plan;
  final String heroTag;

  const _PublicPlanCardWithHost({
    required this.user,
    required this.plan,
    required this.heroTag,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AppUser?>(
      future: FriendService().getUserByUid(plan.hostUid),
      builder: (context, snapshot) {
        final hostUser = snapshot.data;
        final t = plan.template;

        // Mock participant images for demonstration (2-6 users who joined)
        final mockParticipants = _generateMockParticipants(plan.id.hashCode);

        return PlanFeedCard(
          user: user,
          hostedPlanId: plan.id,
          isHostView: false,
          imageUrl: t.imageUrl.isNotEmpty
              ? t.imageUrl
              : 'https://via.placeholder.com/400x200',
          title: t.title,
          description: t.description,
          tags: t.tags,
          isSaved: false,
          heroTag: heroTag,
          hostUsername: hostUser?.name ?? 'Creator',
          hostImageUrl: hostUser?.profilePhotoUrl,
          hostUid: plan.hostUid,
          mockParticipantImages: mockParticipants,
          openOnTap: false,
        );
      },
    );
  }

  /// Generate mock participant avatar URLs based on plan ID hash
  List<String?> _generateMockParticipants(int seed) {
    final random = seed % 10;
    final count = 2 + (random % 5); // 2-6 participants

    final mockAvatars = [
      'https://randomuser.me/api/portraits/men/1.jpg',
      'https://randomuser.me/api/portraits/women/2.jpg',
      'https://randomuser.me/api/portraits/men/3.jpg',
      'https://randomuser.me/api/portraits/women/4.jpg',
      'https://randomuser.me/api/portraits/men/5.jpg',
      'https://randomuser.me/api/portraits/women/6.jpg',
    ];

    return List.generate(count, (i) => mockAvatars[i % mockAvatars.length]);
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isSelected;

  const _FilterChip({
    required this.label,
    required this.icon,
    required this.isSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: isSelected ? innGreen : Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 20,
            color: isSelected
                ? Colors.white
                : (Theme.of(context).brightness == Brightness.dark
                    ? const Color(0xFF8B8B8B)
                    : Colors.grey.shade700),
          ),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: isSelected
                  ? Colors.white
                  : (Theme.of(context).brightness == Brightness.dark
                      ? const Color(0xFF8B8B8B)
                      : Colors.grey.shade800),
            ),
          ),
        ],
      ),
    );
  }
}
