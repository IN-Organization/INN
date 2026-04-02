import 'dart:convert';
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
import 'package:app/user/pages/plan_detail_screen.dart';
import 'package:app/user/pages/public_plan_detail_screen.dart';
import 'package:app/user/pages/hosted_plan_detail_screen.dart';
import 'package:app/user/pages/user_notifications_screen.dart';
import 'package:app/user/pages/user_favorite_plans_screen.dart';
import 'package:app/widgets/inn_skeleton.dart';

class UserHomeScreen extends StatefulWidget {
  final AppUser user;

  const UserHomeScreen({Key? key, required this.user}) : super(key: key);

  @override
  State<UserHomeScreen> createState() => _UserHomeScreenState();
}

class _UserHomeScreenState extends State<UserHomeScreen> {
  int _currentIndex = 0;
  late final List<Widget> _screens;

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

  @override
  void initState() {
    super.initState();
    _screens = [
      _HomeTab(user: widget.user),
      UserPlansScreen(user: widget.user),
      UserCommunityComingSoonScreen(user: widget.user),
      UserProfileScreen(user: widget.user),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final inactiveNav = cs.onSurface.withOpacity(0.55);
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: _screens,
      ),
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
                                      child: _PlanImage(imageUrl: imageUrl),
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
                              child: _PlanCard(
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
                const SizedBox(height: 56),
                // Public Plans Section (already hosted – join, not host)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Row(
                    children: [
                      Text(
                        'Public activities',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: Theme.of(context).textTheme.bodyLarge?.color,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: innGreen,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'Soon',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(
                    'Activities others are hosting.',
                    style: TextStyle(
                      fontSize: 13,
                      color:
                          isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                // Public Plans Horizontal Scroll (Mock Data)
                SizedBox(
                  height: 355,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    itemCount: 3,
                    itemBuilder: (context, index) {
                      final mockPublicPlans = [
                        {
                          'title': 'Beach day at JBR',
                          'description':
                              'Sun, sand and good vibes. Join us for a day at the beach.',
                          'tags': ['Outdoors', 'Beach', 'Food'],
                          'imageUrl':
                              'https://images.unsplash.com/photo-1507525428034-b723cf961d3e?w=800',
                          'hostName': 'Ahmed Taha',
                          'hostImage':
                              'https://randomuser.me/api/portraits/men/1.jpg',
                        },
                        {
                          'title': 'Downtown food crawl',
                          'description':
                              'Try the best bites in Downtown Dubai. Walking tour included.',
                          'tags': ['Food', 'Downtown', 'Walking'],
                          'imageUrl':
                              'https://images.unsplash.com/photo-1414235077428-338989a2e8c0?w=800',
                          'hostName': 'Sara Mohamed',
                          'hostImage':
                              'https://randomuser.me/api/portraits/women/2.jpg',
                        },
                        {
                          'title': 'Weekend brunch & pool',
                          'description':
                              'Chill brunch followed by pool time. Limited spots.',
                          'tags': ['Brunch', 'Pool', 'Weekend'],
                          'imageUrl':
                              'https://images.unsplash.com/photo-1555939594-58d7cb561ad1?w=800',
                          'hostName': 'Khaled Ali',
                          'hostImage':
                              'https://randomuser.me/api/portraits/men/3.jpg',
                        },
                      ];

                      final plan = mockPublicPlans[index];

                      // Generate mock participants (2-6 users)
                      final participantCount = 2 + (index * 2);
                      final mockParticipants = List.generate(
                        participantCount,
                        (i) =>
                            'https://randomuser.me/api/portraits/${i % 2 == 0 ? 'men' : 'women'}/${i + 10}.jpg',
                      );

                      return Padding(
                        padding: EdgeInsets.only(right: index < 2 ? 16 : 0),
                        child: SizedBox(
                          width: MediaQuery.of(context).size.width * 0.75,
                          child: _PlanCard(
                            user: user,
                            imageUrl: plan['imageUrl'] as String,
                            title: plan['title'] as String,
                            description: plan['description'] as String,
                            tags: plan['tags'] as List<String>,
                            isSaved: false,
                            heroTag: 'public_plan_$index',
                            hostUsername: plan['hostName'] as String,
                            hostImageUrl: plan['hostImage'] as String,
                            mockParticipantImages: mockParticipants,
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 24),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    children: [],
                  ),
                )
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

        return _PlanCard(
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

/// Image widget that supports both network URLs and base64 data URLs (from admin uploads).
class _PlanImage extends StatelessWidget {
  final String imageUrl;

  const _PlanImage({required this.imageUrl});

  @override
  Widget build(BuildContext context) {
    if (imageUrl.isEmpty) return _placeholder(context);
    if (imageUrl.startsWith('data:image')) {
      try {
        final base64 =
            imageUrl.contains(',') ? imageUrl.split(',').last : imageUrl;
        final bytes = base64Decode(base64);
        return Image.memory(
          bytes,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _placeholder(context),
        );
      } catch (_) {
        return _placeholder(context);
      }
    }
    return Image.network(
      imageUrl,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) => _placeholder(context),
    );
  }

  Widget _placeholder(BuildContext context) {
    return Container(
      color: Theme.of(context).brightness == Brightness.dark
          ? Colors.grey.shade800
          : Colors.grey.shade300,
      child: Icon(
        Icons.image_not_supported,
        size: 50,
        color: Colors.grey.shade500,
      ),
    );
  }
}

class _PlanCard extends StatefulWidget {
  final AppUser? user;
  final String? hostedPlanId;
  final bool isHostView;
  final String imageUrl;
  final String title;
  final String description;
  final List<String> tags;
  final bool isSaved;
  final bool isSoldOut;
  final String? hostUsername;
  final String? hostImageUrl;
  final String? hostUid;
  final String heroTag;
  final List<String?>? mockParticipantImages;
  final bool isInOfficial;
  final List<Map<String, dynamic>>? curatedActivityMaps;
  final String? curatedLocation;
  final num? curatedPrice;
  final int? curatedCapacity;
  final VoidCallback? onReturnFromDetail;

  const _PlanCard({
    this.user,
    this.hostedPlanId,
    this.isHostView = false,
    required this.imageUrl,
    required this.title,
    required this.description,
    required this.tags,
    required this.isSaved,
    this.isSoldOut = false,
    this.hostUsername,
    this.hostImageUrl,
    this.hostUid,
    required this.heroTag,
    this.mockParticipantImages,
    this.isInOfficial = false,
    this.curatedActivityMaps,
    this.curatedLocation,
    this.curatedPrice,
    this.curatedCapacity,
    this.onReturnFromDetail,
  });

  @override
  State<_PlanCard> createState() => _PlanCardState();
}

class _PlanCardState extends State<_PlanCard>
    with SingleTickerProviderStateMixin {
  late bool _isSaved;
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _isSaved = widget.isSaved;
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.95).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  void _toggleSave() {
    setState(() {
      _isSaved = !_isSaved;
    });
    // TODO: Save to backend
  }

  void _onCardTap() {
    _animationController.forward().then((_) {
      _animationController.reverse();
    });
    if (widget.hostedPlanId != null && widget.user != null) {
      if (widget.isHostView) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => HostedPlanDetailScreen(
              user: widget.user!,
              hostedPlanId: widget.hostedPlanId!,
            ),
          ),
        );
        return;
      }
      Navigator.of(context).push(
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 400),
          reverseTransitionDuration: const Duration(milliseconds: 350),
          pageBuilder: (context, animation, secondaryAnimation) {
            return PublicPlanDetailScreen(
              user: widget.user!,
              hostedPlanId: widget.hostedPlanId!,
            );
          },
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final curvedAnimation = CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
              reverseCurve: Curves.easeInCubic,
            );
            return FadeTransition(
              opacity: curvedAnimation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.05),
                  end: Offset.zero,
                ).animate(curvedAnimation),
                child: child,
              ),
            );
          },
        ),
      );
      return;
    }
    Navigator.of(context)
        .push(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 400),
        reverseTransitionDuration: const Duration(milliseconds: 350),
        pageBuilder: (context, animation, secondaryAnimation) {
          return PlanDetailScreen(
            user: widget.user,
            imageUrl: widget.imageUrl,
            title: widget.title,
            description: widget.description,
            tags: widget.tags,
            isSaved: _isSaved,
            hostUsername: widget.hostUsername,
            heroTag: widget.heroTag,
            activityMaps: widget.curatedActivityMaps,
            location: widget.curatedLocation,
            price: widget.curatedPrice,
            capacity: widget.curatedCapacity,
          );
        },
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final curvedAnimation = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
          return FadeTransition(
            opacity: curvedAnimation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.05),
                end: Offset.zero,
              ).animate(curvedAnimation),
              child: child,
            ),
          );
        },
      ),
    )
        .then((_) {
      widget.onReturnFromDetail?.call();
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return ScaleTransition(
      scale: _scaleAnimation,
      child: GestureDetector(
        onTap: widget.isSoldOut ? null : _onCardTap,
        child: Container(
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(isDark ? 0.2 : 0.05),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Image and Overlays Section
                Stack(
                  children: [
                    // Image (supports http/https and data:base64 URLs from admin)
                    AspectRatio(
                      aspectRatio: 16 / 9,
                      child: _PlanImage(
                        imageUrl: widget.imageUrl,
                      ),
                    ),
                    // Gradient Overlay
                    Positioned.fill(
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              Colors.black.withOpacity(0.4),
                            ],
                          ),
                        ),
                      ),
                    ),
                    // Sold Out Overlay
                    if (widget.isSoldOut)
                      Positioned.fill(
                        child: Container(
                          color: Colors.black.withOpacity(0.6),
                          child: Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 8),
                              decoration: BoxDecoration(
                                color: Colors.red,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Text(
                                'SOLD OUT',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.1,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                // Content Section
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Host Username / Creator (for Public Plans) - Above Title
                      if (widget.hostUsername != null) ...[
                        Row(
                          children: [
                            // Creator Avatar or Logo
                            if (widget.isInOfficial)
                              ClipRRect(
                                borderRadius: BorderRadius.circular(16),
                                child: Image.asset(
                                  widget.hostImageUrl ??
                                      'assets/splash logo.png',
                                  width: 32,
                                  height: 32,
                                  fit: BoxFit.cover,
                                ),
                              )
                            else
                              CircleAvatar(
                                radius: 16,
                                backgroundColor: Colors.grey.shade300,
                                backgroundImage: widget.hostImageUrl != null &&
                                        widget.hostImageUrl!.isNotEmpty
                                    ? NetworkImage(widget.hostImageUrl!)
                                    : null,
                                onBackgroundImageError:
                                    (widget.hostImageUrl != null)
                                        ? (exception, stackTrace) {
                                            // Silent fallback
                                          }
                                        : null,
                                child: widget.hostImageUrl == null ||
                                        widget.hostImageUrl!.isEmpty
                                    ? Icon(
                                        Icons.person,
                                        size: 16,
                                        color: Colors.grey.shade600,
                                      )
                                    : null,
                              ),
                            const SizedBox(width: 8),
                            // Creator Name with "by" prefix
                            Expanded(
                              child: Row(
                                children: [
                                  Text(
                                    widget.hostUsername!,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: isDark
                                          ? Colors.grey.shade400
                                          : Colors.grey.shade700,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  if (widget.isInOfficial) ...[
                                    const SizedBox(width: 4),
                                    const Icon(
                                      Icons.verified,
                                      size: 16,
                                      color: Colors.blue,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                      ],
                      // Title
                      Text(
                        widget.title,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Theme.of(context).textTheme.bodyLarge?.color,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      // Description
                      Text(
                        widget.description,
                        style: TextStyle(
                          fontSize: 13,
                          color: isDark
                              ? Colors.grey.shade400
                              : Colors.grey.shade600,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 10),
                      // Avatar Stack showing joined users
                      if (widget.hostUsername != null)
                        _AvatarStack(
                          participantImages: widget.mockParticipantImages ?? [],
                          isDark: isDark,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Avatar Stack (Facepile) component showing up to 3 user avatars with overlap
class _AvatarStack extends StatelessWidget {
  final List<String?> participantImages;
  final bool isDark;

  const _AvatarStack({
    required this.participantImages,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    if (participantImages.isEmpty) return const SizedBox.shrink();

    final displayCount =
        participantImages.length > 3 ? 3 : participantImages.length;
    final remainingCount = participantImages.length - 3;

    return Row(
      children: [
        // Stacked Avatars
        SizedBox(
          height: 28,
          width: (displayCount - 1) * 20.0 +
              28, // Total width: overlaps + last avatar
          child: Stack(
            children: List.generate(displayCount, (index) {
              final imageUrl = participantImages[index];
              return Positioned(
                left: index *
                    20.0, // 8px overlap (28px avatar - 8px = 20px spacing)
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isDark ? const Color(0xFF1C1C1E) : Colors.white,
                      width: 2,
                    ),
                  ),
                  child: CircleAvatar(
                    radius: 14,
                    backgroundColor: Colors.grey.shade300,
                    backgroundImage: imageUrl != null && imageUrl.isNotEmpty
                        ? NetworkImage(imageUrl)
                        : null,
                    onBackgroundImageError:
                        (imageUrl != null && imageUrl.isNotEmpty)
                            ? (exception, stackTrace) {}
                            : null,
                    child: imageUrl == null || imageUrl.isEmpty
                        ? Icon(
                            Icons.person,
                            size: 14,
                            color: Colors.grey.shade600,
                          )
                        : null,
                  ),
                ),
              );
            }),
          ),
        ),
        const SizedBox(width: 8),
        // Count and "joined" text
        if (remainingCount > 0)
          Text(
            '+$remainingCount ',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: innGreen,
            ),
          ),
        Text(
          'joined',
          style: const TextStyle(
            fontSize: 12,
            color: innGreen,
          ),
        ),
      ],
    );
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
