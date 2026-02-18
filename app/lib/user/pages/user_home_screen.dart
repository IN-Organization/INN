import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:app/models/user_model.dart';
import 'package:app/models/plan_models.dart';
import 'package:app/app_colors.dart';
import 'package:app/services/plan_service.dart';
import 'package:app/user/pages/user_plans_screen.dart';
import 'package:app/user/pages/user_profile_screen.dart';
import 'package:app/user/pages/user_community_screen.dart';
import 'package:app/user/pages/plan_detail_screen.dart';
import 'package:app/user/pages/public_plan_detail_screen.dart';
import 'package:app/user/pages/hosted_plan_detail_screen.dart';
import 'package:app/user/pages/user_notifications_screen.dart';
import 'package:app/user/pages/user_favorite_plans_screen.dart';

class UserHomeScreen extends StatefulWidget {
  final AppUser user;

  const UserHomeScreen({Key? key, required this.user}) : super(key: key);

  @override
  State<UserHomeScreen> createState() => _UserHomeScreenState();
}

class _UserHomeScreenState extends State<UserHomeScreen> {
  int _currentIndex = 0;
  late final List<Widget> _screens;

  @override
  void initState() {
    super.initState();
    _screens = [
      _HomeTab(user: widget.user),
      UserPlansScreen(user: widget.user),
      UserCommunityScreen(user: widget.user),
      UserProfileScreen(user: widget.user),
    ];
  }

  @override
  Widget build(BuildContext context) {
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
            unselectedItemColor: Colors.grey,
            selectedFontSize: 12,
            unselectedFontSize: 12,
            selectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600),
            unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500),
            elevation: 0,
            enableFeedback: false,
            items: [
              BottomNavigationBarItem(
                icon: Padding(
                  padding: const EdgeInsets.only(top: 10, bottom: 10),
                  child: SvgPicture.asset(
                    'assets/home.svg',
                    width: 24,
                    height: 24,
                    colorFilter:
                        const ColorFilter.mode(Colors.grey, BlendMode.srcIn),
                  ),
                ),
                activeIcon: Padding(
                  padding: const EdgeInsets.only(top: 10, bottom: 10),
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
                  padding: const EdgeInsets.only(top: 10, bottom: 10),
                  child: SvgPicture.asset(
                    'assets/fi-rr-calendar.svg',
                    width: 24,
                    height: 24,
                    colorFilter:
                        const ColorFilter.mode(Colors.grey, BlendMode.srcIn),
                  ),
                ),
                activeIcon: Padding(
                  padding: const EdgeInsets.only(top: 10, bottom: 10),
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
                  padding: const EdgeInsets.only(top: 10, bottom: 10),
                  child: SvgPicture.asset(
                    'assets/fi-rr-flame.svg',
                    width: 24,
                    height: 24,
                    colorFilter:
                        const ColorFilter.mode(Colors.grey, BlendMode.srcIn),
                  ),
                ),
                activeIcon: Padding(
                  padding: const EdgeInsets.only(top: 10, bottom: 10),
                  child: SvgPicture.asset(
                    'assets/fi-rr-flame.svg',
                    width: 24,
                    height: 24,
                    colorFilter:
                        const ColorFilter.mode(innGreen, BlendMode.srcIn),
                  ),
                ),
                label: 'Community',
              ),
              BottomNavigationBarItem(
                icon: Padding(
                  padding: const EdgeInsets.only(top: 10, bottom: 10),
                  child: SvgPicture.asset(
                    'assets/fi-rr-user.svg',
                    width: 24,
                    height: 24,
                    colorFilter:
                        const ColorFilter.mode(Colors.grey, BlendMode.srcIn),
                  ),
                ),
                activeIcon: Padding(
                  padding: const EdgeInsets.only(top: 10, bottom: 10),
                  child: SvgPicture.asset(
                    'assets/fi-rr-user.svg',
                    width: 24,
                    height: 24,
                    colorFilter:
                        const ColorFilter.mode(innGreen, BlendMode.srcIn),
                  ),
                ),
                label: 'Profile',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeTab extends StatelessWidget {
  final AppUser user;

  const _HomeTab({required this.user});

  String _getNotificationCountText(int count) {
    if (count > 9) {
      return '+9';
    }
    return count.toString();
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final int notificationCount =
        12; // TODO: Replace with actual notification count

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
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
                      width: 120,
                      height: 55,
                      fit: BoxFit.contain,
                      alignment: Alignment.centerLeft,
                    ),
                    const Spacer(),
                    // Heart Icon (Saved Plans)
                    IconButton(
                      icon: SvgPicture.asset(
                        'assets/favorites.svg',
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
                            builder: (context) => UserFavoritePlansScreen(
                              user: user,
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(width: 12),
                    // Notification Icon with Badge
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        IconButton(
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
              // Banners - Horizontal Scroll with Peek Effect
              SizedBox(
                height: 160,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  itemCount: 2,
                  itemBuilder: (context, index) {
                    return Padding(
                      padding: EdgeInsets.only(
                        right: index < 1 ? 12 : 0,
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Stack(
                          children: [
                            // Banner Image
                            Container(
                              width: screenWidth * 0.85,
                              height: 160,
                              child: Image.network(
                                index == 0
                                    ? 'https://via.placeholder.com/600x160'
                                    : 'https://via.placeholder.com/600x160/0099ff',
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) {
                                  return Container(
                                    color: index == 0
                                        ? innGreen.withOpacity(0.1)
                                        : Colors.blue.withOpacity(0.1),
                                    child: Center(
                                      child: Icon(
                                        Icons.image,
                                        size: 50,
                                        color: Colors.grey.shade400,
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                            // Gradient Overlay
                            Container(
                              width: screenWidth * 0.85,
                              height: 160,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Colors.transparent,
                                    Colors.black.withOpacity(0.3),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 24),
              // Search Bar and rest of content
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Search Bar
                    Container(
                      height: 54,
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(27),
                      ),
                      child: TextField(
                        decoration: InputDecoration(
                          hintText: 'Search plans...',
                          hintStyle: TextStyle(
                            color:
                                Theme.of(context).brightness == Brightness.dark
                                    ? const Color(0xFF8B8B8B)
                                    : Colors.grey.shade500,
                            fontSize: 16,
                          ),
                          prefixIcon: Padding(
                            padding: const EdgeInsets.all(15),
                            child: SvgPicture.asset(
                              'assets/fi-rr-search.svg',
                              width: 24,
                              height: 24,
                              colorFilter: ColorFilter.mode(
                                Theme.of(context).brightness == Brightness.dark
                                    ? const Color(0xFF8B8B8B)
                                    : Colors.grey.shade600,
                                BlendMode.srcIn,
                              ),
                            ),
                          ),
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 16),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Filter Chips
                    SizedBox(
                      height: 44,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          _FilterChip(
                            label: 'Individual',
                            icon: Icons.person_rounded,
                            isSelected: true,
                          ),
                          const SizedBox(width: 12),
                          _FilterChip(
                            label: 'Couples',
                            icon: Icons.favorite_rounded,
                            isSelected: false,
                          ),
                          const SizedBox(width: 12),
                          _FilterChip(
                            label: 'Group Hangouts',
                            icon: Icons.group_rounded,
                            isSelected: false,
                          ),
                          const SizedBox(width: 12),
                          _FilterChip(
                            label: 'Solo Fun',
                            icon: Icons.celebration_rounded,
                            isSelected: false,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    // IN Plans Section
                    Text(
                      'IN Plans',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: Theme.of(context).textTheme.bodyLarge?.color,
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
              // IN Plans Horizontal Scroll
              SizedBox(
                height: 360,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  itemCount: 3,
                  itemBuilder: (context, index) {
                    final plans = [
                      {
                        'title': 'Sunset Social & Dinner',
                        'description':
                            'A relaxed evening of good food and great company by the city\'s best spots.',
                        'tags': ['Food', 'Drinks', 'Chill'],
                        'isSaved': false,
                      },
                      {
                        'title': 'Padel & Brunch Vibes',
                        'description':
                            'Get active with a fun padel match followed by a laid‑back brunch with friends.',
                        'tags': ['Padel', 'Sports', 'Food'],
                        'isSaved': true,
                      },
                      {
                        'title': 'Football & Street Eats Night',
                        'description':
                            'Team up for a friendly football game then explore local street food favorites.',
                        'tags': ['Football', 'Food', 'Outdoor'],
                        'isSaved': false,
                      },
                    ];
                    return Padding(
                      padding: EdgeInsets.only(right: index < 2 ? 16 : 0),
                      child: SizedBox(
                        width: MediaQuery.of(context).size.width * 0.75,
                        child: _PlanCard(
                          user: user,
                          imageUrl: 'https://via.placeholder.com/400x200',
                          title: plans[index]['title'] as String,
                          description: plans[index]['description'] as String,
                          tags: plans[index]['tags'] as List<String>,
                          isSaved: plans[index]['isSaved'] as bool,
                          heroTag: 'in_plan_$index',
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 24),
              // Public Plans Section (already hosted – join, not host)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  'Public Plans',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).textTheme.bodyLarge?.color,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  'Plans others are hosting. Tap to see details and join.',
                  style: TextStyle(
                    fontSize: 13,
                    color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 380,
                child: StreamBuilder<List<HostedPlan>>(
                  stream: PlanService().streamPublicHostedPlansSimple(),
                  builder: (context, snap) {
                    if (snap.hasError) {
                      debugPrint('[PublicPlans] stream error: ${snap.error}');
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 32),
                          child: Text(
                            'Couldn\'t load public plans. Pull to refresh.',
                            style: TextStyle(
                              fontSize: 14,
                              color: isDark
                                  ? Colors.grey.shade400
                                  : Colors.grey.shade600,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      );
                    }
                    if (snap.connectionState == ConnectionState.waiting &&
                        !snap.hasData) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: SizedBox(
                            width: 28,
                            height: 28,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: innGreen,
                            ),
                          ),
                        ),
                      );
                    }
                    final publicPlans = snap.data ?? [];
                    if (publicPlans.isEmpty) {
                      return _PublicPlansEmptyState(
                        isDark: isDark,
                        onAddTestPlans: () async {
                          try {
                            final n = await PlanService().seedTestPublicPlans();
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Added $n test plans. Swipe to see them.',
                                  ),
                                  behavior: SnackBarBehavior.floating,
                                  backgroundColor: innGreen,
                                ),
                              );
                            }
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Failed: $e'),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            }
                          }
                        },
                      );
                    }
                    return ListView.builder(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      itemCount: publicPlans.length,
                      itemBuilder: (context, index) {
                        final plan = publicPlans[index];
                        final t = plan.template;
                        final isMine = plan.hostUid == user.uid;
                        return Padding(
                          padding: EdgeInsets.only(
                              right: index < publicPlans.length - 1 ? 16 : 0),
                          child: SizedBox(
                            width: MediaQuery.of(context).size.width * 0.75,
                            child: _PlanCard(
                              user: user,
                              hostedPlanId: plan.id,
                              isHostView: isMine,
                              imageUrl: t.imageUrl.isNotEmpty
                                  ? t.imageUrl
                                  : 'https://via.placeholder.com/400x200',
                              title: t.title,
                              description: t.description,
                              tags: t.tags,
                              isSaved: false,
                              heroTag: 'public_${plan.id}',
                              hostUsername: isMine ? 'You' : null,
                            ),
                          ),
                        );
                      },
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
              ),
            ],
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
              'No public plans yet. Host one from My Plans, or add test plans.',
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
              label: const Text('Add test plans'),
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
  final String heroTag;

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
    required this.heroTag,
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
    Navigator.of(context).push(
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
  }

  @override
  Widget build(BuildContext context) {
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
                color: Colors.grey.withOpacity(0.1),
                spreadRadius: 2,
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Image with gradient overlay, match badge, and save icon
              ClipRRect(
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(16),
                  topRight: Radius.circular(16),
                ),
                child: Stack(
                  children: [
                    // Plan Image with Hero
                    Hero(
                      tag: widget.heroTag,
                      child: Container(
                        height: 200,
                        width: double.infinity,
                        color: Colors.grey.shade300,
                        child: widget.imageUrl.startsWith('http')
                            ? Image.network(
                                widget.imageUrl,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) {
                                  return Container(
                                    color: Colors.grey.shade300,
                                    child: Icon(
                                      Icons.image_not_supported,
                                      size: 50,
                                      color: Colors.grey.shade500,
                                    ),
                                  );
                                },
                              )
                            : Container(
                                color: Colors.grey.shade300,
                                child: Icon(
                                  Icons.image,
                                  size: 50,
                                  color: Colors.grey.shade500,
                                ),
                              ),
                      ),
                    ),
                    // Gradient Overlay
                    Container(
                      height: 200,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withOpacity(0.3),
                          ],
                        ),
                      ),
                    ),
                    // Sold Out Overlay
                    if (widget.isSoldOut)
                      Container(
                        height: 200,
                        color: Colors.black.withOpacity(0.6),
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 24, vertical: 12),
                            decoration: BoxDecoration(
                              color: Colors.red,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'SOLD OUT',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.2,
                              ),
                            ),
                          ),
                        ),
                      ),
                    // Save Heart Icon
                    Positioned(
                      top: 12,
                      right: 12,
                      child: GestureDetector(
                        onTap: _toggleSave,
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.1),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Icon(
                            _isSaved ? Icons.favorite : Icons.favorite_border,
                            color: _isSaved ? Colors.red : Colors.grey.shade700,
                            size: 24,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // Content Section
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title
                    Text(
                      widget.title,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: Theme.of(context).textTheme.bodyLarge?.color,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    // Host Username (for Public Plans)
                    if (widget.hostUsername != null) ...[
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 12,
                            backgroundColor: Colors.grey.shade300,
                            backgroundImage: const NetworkImage(
                              'https://via.placeholder.com/100',
                            ),
                            onBackgroundImageError: (_, __) {},
                          ),
                          const SizedBox(width: 6),
                          Text(
                            widget.hostUsername!,
                            style: TextStyle(
                              fontSize: 13,
                              color: Theme.of(context).brightness ==
                                      Brightness.dark
                                  ? Colors.grey.shade400
                                  : Colors.grey.shade600,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                    ],
                    // Description
                    Text(
                      widget.description,
                      style: TextStyle(
                        fontSize: 14,
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Colors.grey.shade400
                            : Colors.grey.shade600,
                        height: 1.4,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 12),
                    // Tags
                    SizedBox(
                      height: 32,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount:
                            widget.tags.length > 3 ? 3 : widget.tags.length,
                        separatorBuilder: (context, index) =>
                            const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          return Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: innGreen.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: innGreen.withOpacity(0.3),
                              ),
                            ),
                            child: Text(
                              widget.tags[index],
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: innGreen,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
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
