import 'dart:async';
import 'dart:math' show min;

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

class _UserHomeScreenState extends State<UserHomeScreen>
    with WidgetsBindingObserver {
  int _currentIndex = 0;

  /// Lazily build tab bodies so opening the app does not mount Activities/Profile/Plans.
  final Set<int> _tabsEverOpened = {0};
  Widget? _plansTab;
  Widget? _activitiesTab;
  Widget? _profileTab;

  /// Single bundle: one HTTP round-trip via [InnApiService.loadHomeFeed] (or cache).
  late Future<InnHomeFeedData> _homeFeedBundle;
  late Future<List<dynamic>> _homeCuratedPlansFuture;
  late Future<List<dynamic>> _homeBannersFuture;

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

  void _rebindHomeFeed({required bool bypassCache}) {
    final api = InnApiService();
    _homeFeedBundle = api.loadHomeFeed(bypassCache: bypassCache);
    _homeCuratedPlansFuture = _homeFeedBundle.then((d) => d.curated);
    _homeBannersFuture = _homeFeedBundle.then((d) => d.banners);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _rebindHomeFeed(bypassCache: false);
    PlanService.bindMyHostedPlansSession(widget.user.uid);
    PlanService.setMyHostedPlansTabVisible(_currentIndex == 1);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    PlanService.unbindMyHostedPlansSession();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      PlanService.setMyHostedPlansAppPaused(true);
    } else if (state == AppLifecycleState.resumed) {
      PlanService.setMyHostedPlansAppPaused(false);
    }
  }

  Future<void> _refreshHomeFeed() async {
    InnApiService.invalidateHomeFeedCache();
    setState(() {
      _rebindHomeFeed(bypassCache: true);
    });
    await _homeFeedBundle;
  }

  Widget _lazyTabShellBody() {
    final children = <Widget>[];
    if (_tabsEverOpened.contains(0)) {
      children.add(
        Offstage(
          offstage: _currentIndex != 0,
          child: _HomeTab(
            user: widget.user,
            curatedPlansFuture: _homeCuratedPlansFuture,
            bannersFuture: _homeBannersFuture,
            onRefreshHomeFeed: _refreshHomeFeed,
          ),
        ),
      );
    }
    if (_plansTab != null) {
      children.add(
        Offstage(
          offstage: _currentIndex != 1,
          child: _plansTab!,
        ),
      );
    }
    if (_activitiesTab != null) {
      children.add(
        Offstage(
          offstage: _currentIndex != 2,
          child: _activitiesTab!,
        ),
      );
    }
    if (_profileTab != null) {
      children.add(
        Offstage(
          offstage: _currentIndex != 3,
          child: _profileTab!,
        ),
      );
    }
    return Stack(fit: StackFit.expand, children: children);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final inactiveNav = cs.onSurface.withOpacity(0.55);
    return Scaffold(
      // Offstage stack: tabs are created on first visit and kept alive (see [_tabsEverOpened]).
      // Home feed [Future]s live in this State. My Plans polling follows tab + app lifecycle.
      body: _lazyTabShellBody(),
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
              final prev = _currentIndex;
              setState(() {
                _currentIndex = index;
                _tabsEverOpened.add(index);
                if (index == 1) {
                  _plansTab ??= UserPlansScreen(user: widget.user);
                } else if (index == 2) {
                  _activitiesTab ??=
                      UserCommunityComingSoonScreen(user: widget.user);
                } else if (index == 3) {
                  _profileTab ??= UserProfileScreen(user: widget.user);
                }
              });
              if (prev != index) {
                PlanService.setMyHostedPlansTabVisible(index == 1);
              }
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

/// Home banners: many repeated cycles + start in the middle + invisible [jumpToPage] near the
/// edges = swipe left (forward) through … 1,2,3,1,2,3 … without hitting the end. Auto 3s.
/// [PageView] + [PageScrollPhysics] with [_peekViewportFraction] for L/R peek;
/// each page is wider than the card by [_gap] so neighbors stay on-screen; card is
/// centered in the page so snaps align banner center with the viewport center.
class _HomeBannerCarousel extends StatefulWidget {
  final List<dynamic> banners;
  final double screenWidth;

  const _HomeBannerCarousel({
    required this.banners,
    required this.screenWidth,
  });

  @override
  State<_HomeBannerCarousel> createState() => _HomeBannerCarouselState();
}

class _HomeBannerCarouselState extends State<_HomeBannerCarousel> {
  static const int _kBufferCycles = 100;
  static const Duration _autoAdvanceInterval = Duration(seconds: 3);
  static const Duration _resumeCooldown = Duration(seconds: 3);
  static const Duration _snapDuration = Duration(milliseconds: 480);
  /// Width ratio of each page vs the viewport; remainder shows equal L/R peek.
  static const double _peekViewportFraction = 0.88;
  static const double _gap = 12;
  static const double _height = 200;
  /// Max logical width for a single full-width banner (narrow screens use full width).
  static const double _singleBannerMaxWidth = 1440;

  PageController? _pageController;
  Timer? _timer;
  Timer? _resumeCooldownTimer;
  bool _rebalancing = false;
  bool _pausedByUser = false;
  bool _programmaticMove = false;

  double get _viewportWidth =>
      widget.screenWidth.clamp(1.0, double.infinity);

  /// Scroll/page stride; [PageController] snaps per page so the active page stays viewport-centered.
  double get _pageWidth => _viewportWidth * _peekViewportFraction;

  /// Fills most of the page; `_gap` is the rest so neighbors stay visible and aren’t clipped away.
  double get _carouselCardWidth =>
      (_pageWidth - _gap).clamp(48.0, double.infinity);

  List<Map<String, dynamic>> _bannerMaps() {
    return widget.banners
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList(growable: false);
  }

  int get _n => _bannerMaps().length;

  int get _itemCount => _n <= 1 ? _n : _n * _kBufferCycles;

  void _attachPageController() {
    _pageController?.removeListener(_onPageChanged);
    _pageController?.dispose();
    final n = _n;
    final initialPage = n <= 1 ? 0 : n * (_kBufferCycles ~/ 2);
    final vf = n <= 1 ? 1.0 : _peekViewportFraction;
    _pageController = PageController(
      initialPage: initialPage,
      viewportFraction: vf,
    );
    if (n > 1) {
      _pageController!.addListener(_onPageChanged);
    }
  }

  @override
  void initState() {
    super.initState();
    _attachPageController();
    _startTimer();
  }

  void _onPageChanged() => _rebalancePages(synchronous: false);

  void _rebalancePages({required bool synchronous}) {
    if (_rebalancing || !mounted) return;
    final c = _pageController;
    if (c == null || !c.hasClients || _n <= 1) return;
    final page = c.page;
    if (page == null) return;
    final i = page.round();
    final maxIdx = _itemCount - 1;
    final leadPages = 3 * _n;
    final shiftPages = 25 * _n;
    int? target;
    if (i < leadPages) {
      target = (i + shiftPages).clamp(0, maxIdx);
    } else if (i > maxIdx - leadPages) {
      target = (i - shiftPages).clamp(0, maxIdx);
    }
    if (target == null || target == i) return;

    void apply(int dest) {
      if (!mounted || _pageController == null || !_pageController!.hasClients) {
        _rebalancing = false;
        return;
      }
      _pageController!.jumpToPage(dest);
      _rebalancing = false;
    }

    _rebalancing = true;
    final dest = target;
    if (synchronous) {
      apply(dest);
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => apply(dest));
    }
  }

  void _startTimer() {
    _timer?.cancel();
    if (_n <= 1) return;
    _timer = Timer.periodic(_autoAdvanceInterval, (_) => _advance());
  }

  void _pauseAutoPlayFromUser() {
    if (_n <= 1) return;
    _timer?.cancel();
    _timer = null;
    _resumeCooldownTimer?.cancel();
    _resumeCooldownTimer = null;
    _pausedByUser = true;
  }

  void _scheduleResumeCooldown() {
    if (_n <= 1 || !_pausedByUser) return;
    _resumeCooldownTimer?.cancel();
    _resumeCooldownTimer = Timer(_resumeCooldown, () {
      _resumeCooldownTimer = null;
      if (!mounted) return;
      _pausedByUser = false;
      _startTimer();
    });
  }

  bool _isScrollBusy() {
    final c = _pageController;
    if (c == null || !c.hasClients) return false;
    return c.position.isScrollingNotifier.value;
  }

  void _onUserPointerDown(PointerDownEvent event) {
    _pauseAutoPlayFromUser();
  }

  void _onUserPointerUpOrCancel() {
    if (_n <= 1 || !_pausedByUser) return;
    if (!_isScrollBusy()) {
      _scheduleResumeCooldown();
    }
  }

  bool _onScrollNotification(ScrollNotification n) {
    if (n is ScrollStartNotification && n.dragDetails != null) {
      _pauseAutoPlayFromUser();
    }
    if (n is ScrollEndNotification) {
      if (_pausedByUser && !_programmaticMove) {
        _scheduleResumeCooldown();
      }
    }
    return false;
  }

  void _advance({int layoutRetries = 8}) {
    if (!mounted || _n <= 1) return;
    final c = _pageController;
    if (c == null || !c.hasClients) {
      if (layoutRetries <= 0) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _advance(layoutRetries: layoutRetries - 1);
      });
      return;
    }
    final pos = c.position;
    if (pos.isScrollingNotifier.value) return;
    final cur =
        (c.page ?? c.initialPage.toDouble()).round().clamp(0, _itemCount - 1);
    final next = (cur + 1).clamp(0, _itemCount - 1);
    _programmaticMove = true;
    c.animateToPage(
      next,
      duration: _snapDuration,
      curve: Curves.easeOutCubic,
    ).whenComplete(() {
      if (!mounted) {
        _programmaticMove = false;
        return;
      }
      try {
        _rebalancePages(synchronous: true);
      } finally {
        _programmaticMove = false;
      }
    });
  }

  @override
  void didUpdateWidget(covariant _HomeBannerCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.banners.length != widget.banners.length) {
      _resumeCooldownTimer?.cancel();
      _resumeCooldownTimer = null;
      _pausedByUser = false;
      _attachPageController();
      _startTimer();
      setState(() {});
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _resumeCooldownTimer?.cancel();
    _pageController?.removeListener(_onPageChanged);
    _pageController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final maps = _bannerMaps();
    final cardW = _n <= 1
        ? min(_singleBannerMaxWidth, _viewportWidth)
        : _carouselCardWidth;
    return SizedBox(
      height: _height,
      child: NotificationListener<ScrollNotification>(
        onNotification: _onScrollNotification,
        child: Listener(
          onPointerDown: _onUserPointerDown,
          onPointerUp: (_) => _onUserPointerUpOrCancel(),
          onPointerCancel: (_) => _onUserPointerUpOrCancel(),
          child: PageView.builder(
            controller: _pageController!,
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(
              parent: PageScrollPhysics(),
            ),
            padEnds: true,
            itemCount: _itemCount,
            itemBuilder: (context, index) {
              final b = maps[_n <= 1 ? 0 : index % _n];
              final imageUrl =
                  (b['imageUrl'] ?? b['image_url'] ?? '').toString();
              final linkUrl =
                  (b['linkUrl'] ?? b['link_url'] ?? '').toString();

              return Center(
                child: GestureDetector(
                  onTap: () async {
                    if (linkUrl.isNotEmpty) {
                      final uri = Uri.parse(linkUrl);
                      try {
                        if (await canLaunchUrl(uri)) {
                          await launchUrl(uri,
                              mode: LaunchMode.externalApplication);
                        }
                      } catch (e) {
                        debugPrint('Failed to launch banner link: $e');
                      }
                    }
                  },
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Stack(
                      children: [
                        SizedBox(
                          width: cardW,
                          height: _height,
                          child: PlanFeedImage(imageUrl: imageUrl),
                        ),
                        SizedBox(
                          width: cardW,
                          height: _height,
                          child: Container(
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
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _HomeTab extends StatelessWidget {
  final AppUser user;
  final Future<List<dynamic>> curatedPlansFuture;
  final Future<List<dynamic>> bannersFuture;
  final Future<void> Function() onRefreshHomeFeed;

  const _HomeTab({
    required this.user,
    required this.curatedPlansFuture,
    required this.bannersFuture,
    required this.onRefreshHomeFeed,
  });

  static String _notificationCountText(int count) {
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
        child: RefreshIndicator(
          onRefresh: onRefreshHomeFeed,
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
                                  _HomeTab._notificationCountText(
                                      notificationCount),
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
                  future: bannersFuture,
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

                    return _HomeBannerCarousel(
                      banners: banners,
                      screenWidth: screenWidth,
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
                    future: curatedPlansFuture,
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
