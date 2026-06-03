import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';
import 'package:app/models/plan_models.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/services/plan_service.dart';
import 'package:app/user/pages/host_plan_private_flow_screen.dart';
import 'package:app/widgets/hosting_blocked_dialog.dart';
import 'package:app/services/favorites_service.dart';
import 'package:app/user/widgets/detail_favorite_button.dart';
import 'package:app/user/widgets/plan_cover_layout.dart';
import 'package:app/user/widgets/vendor_directory_widgets.dart';

class PlanDetailScreen extends StatefulWidget {
  final String imageUrl;
  final String title;
  final String description;
  final List<String> tags;
  final bool isSaved;
  final String? hostUsername;
  final String? hostProfileImage;
  final List<AppUser>? joinedPeople;
  final String heroTag;
  final AppUser? user;

  /// Curated IN plan id (`GET /api/plans/:id`). Required for favorites.
  final String? planId;

  /// When opening from curated IN plans, pass activities from API.
  final List<Map<String, dynamic>>? activityMaps;
  final String? location;
  final num? price;
  final int? capacity;

  const PlanDetailScreen({
    super.key,
    required this.imageUrl,
    required this.title,
    required this.description,
    required this.tags,
    required this.isSaved,
    this.hostUsername,
    this.hostProfileImage,
    this.joinedPeople,
    required this.heroTag,
    this.user,
    this.planId,
    this.activityMaps,
    this.location,
    this.price,
    this.capacity,
  });

  /// Curated IN template from `GET /api/plans/:id` (same shape as [getById]).
  factory PlanDetailScreen.fromCuratedApiPlan({
    required Map<String, dynamic> plan,
    required AppUser? user,
    required String heroTag,
  }) {
    final title = (plan['title'] ?? '').toString();
    final description = (plan['description'] ?? '').toString();
    final imageUrl =
        (plan['imageUrl'] ?? plan['image_url'] ?? '').toString();
    final tags = _planDetailTagsFromJson(plan['tags']);
    final rawActs = plan['activities'] as List<dynamic>?;
    final activityMaps = rawActs != null
        ? rawActs
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList()
        : <Map<String, dynamic>>[];
    final locRaw = plan['adminLocation'] ??
        plan['admin_location'] ??
        plan['location'];
    final location =
        locRaw != null && locRaw.toString().trim().isNotEmpty
            ? locRaw.toString()
            : null;
    final price = plan['price'] is num ? plan['price'] as num : null;
    int? capacity;
    final cap = plan['capacity'];
    if (cap is int) {
      capacity = cap;
    } else if (cap is num) {
      capacity = cap.toInt();
    }

    final planId = (plan['id'] ?? plan['planId'] ?? plan['plan_id'] ?? '')
        .toString()
        .trim();

    return PlanDetailScreen(
      user: user,
      planId: planId.isNotEmpty ? planId : null,
      imageUrl: imageUrl,
      title: title,
      description: description,
      tags: tags,
      isSaved: false,
      hostUsername: 'IN',
      hostProfileImage: null,
      heroTag: heroTag,
      activityMaps: activityMaps.isNotEmpty ? activityMaps : null,
      location: location,
      price: price,
      capacity: capacity,
    );
  }

  @override
  State<PlanDetailScreen> createState() => _PlanDetailScreenState();
}

List<String> _planDetailTagsFromJson(dynamic raw) {
  if (raw is List) {
    return raw.map((e) => e.toString()).toList();
  }
  return [];
}

class _PlanDetailScreenState extends State<PlanDetailScreen>
    with TickerProviderStateMixin {
  int _currentImageIndex = 0;
  late final PageController _imagePageController;
  late final TabController _tabController;

  // Activities parsed from the plan response
  late final List<_Activity> _activities;
  late List<String> _tabLabels;

  // Vendors selected per activity slot (dashboard multi-select), keyed by tab index.
  final Map<int, List<Map<String, dynamic>>> _vendorsByActivityIndex = {};
  bool _isLoadingVendors = false;
  bool _isFavorite = false;
  bool _favoriteBusy = false;

  List<String> _vendorIdsFromActivityMap(Map<String, dynamic> m) {
    final raw = m['vendorIds'] ?? m['vendor_ids'];
    if (raw is List) {
      return raw
          .map((e) => e.toString().trim())
          .where((s) => s.isNotEmpty)
          .toList();
    }
    final single = m['vendorId'] ?? m['vendor_id'];
    if (single != null && single.toString().trim().isNotEmpty) {
      return [single.toString().trim()];
    }
    return [];
  }

  @override
  void initState() {
    super.initState();
    _imagePageController = PageController();
    _activities = _activitiesFromApiOrGenerated();

    // Generate tab labels based on activity names, falling back to category or generic name
    _isFavorite = widget.isSaved;
    _loadFavoriteState();

    _tabLabels = [];
    if (_activities.isEmpty) {
      _tabLabels.add('Activities');
    } else {
      for (int i = 0; i < _activities.length; i++) {
        final a = _activities[i];
        final name = a.name.trim();
        _tabLabels.add(name.isNotEmpty ? name : 'Activity ${i + 1}');
      }
    }

    _tabController = TabController(length: _tabLabels.length, vsync: this);
    _fetchVendorsForActivities();
  }

  bool get _canFavorite {
    final planId = widget.planId?.trim() ?? '';
    final uid = widget.user?.uid.trim() ?? '';
    return planId.isNotEmpty && uid.isNotEmpty;
  }

  Future<void> _loadFavoriteState() async {
    if (!_canFavorite) return;
    final saved = await FavoritesService.instance.isPlanFavorite(
      widget.user!.uid,
      widget.planId!,
    );
    if (!mounted) return;
    setState(() => _isFavorite = saved);
  }

  Future<void> _toggleFavorite() async {
    if (!_canFavorite || _favoriteBusy) return;
    setState(() => _favoriteBusy = true);
    final entry = FavoritePlanEntry.fromPlanDetail(
      planId: widget.planId!,
      title: widget.title,
      description: widget.description,
      imageUrl: widget.imageUrl,
      tags: widget.tags,
      location: widget.location,
      price: widget.price,
      capacity: widget.capacity,
    );
    final nowFavorite = await FavoritesService.instance.togglePlanFavorite(
      uid: widget.user!.uid,
      entry: entry,
    );
    if (!mounted) return;
    setState(() {
      _isFavorite = nowFavorite;
      _favoriteBusy = false;
    });
  }

  /// Load vendors explicitly selected for each activity slot in the owner dashboard.
  Future<void> _fetchVendorsForActivities() async {
    final maps = widget.activityMaps;
    if (maps == null || maps.isEmpty) return;

    var hasAnyVendorIds = false;
    var hasLegacyCategoryOnly = false;
    for (final m in maps) {
      if (_vendorIdsFromActivityMap(m).isNotEmpty) {
        hasAnyVendorIds = true;
        break;
      }
      final catId = m['vendorCategoryId'] as String? ??
          m['vendor_category_id'] as String?;
      if (catId != null && catId.toString().trim().isNotEmpty) {
        hasLegacyCategoryOnly = true;
      }
    }
    if (!hasAnyVendorIds && !hasLegacyCategoryOnly) return;

    if (mounted) setState(() => _isLoadingVendors = true);

    final api = InnApiService();
    List<Map<String, dynamic>> directory = [];
    try {
      directory = await api.getActivitiesVendorDirectory();
    } catch (_) {}

    final byId = <String, Map<String, dynamic>>{};
    for (final v in directory) {
      final id = (v['id'] ?? '').toString();
      if (id.isNotEmpty) byId[id] = v;
    }

    for (var i = 0; i < maps.length; i++) {
      final ids = _vendorIdsFromActivityMap(maps[i]);
      if (ids.isNotEmpty) {
        final fromCache = InnApiService.vendorsFromDirectoryForIds(ids);
        final vendors = <Map<String, dynamic>>[];
        if (fromCache != null && fromCache.length == ids.length) {
          vendors.addAll(fromCache);
        } else {
          for (final id in ids) {
            final hit = byId[id];
            if (hit != null) {
              vendors.add(Map<String, dynamic>.from(hit));
            } else {
              try {
                final v = await api.getVendorByIdMemo(id);
                if (v != null) vendors.add(v);
              } catch (_) {}
            }
          }
        }
        if (mounted) {
          setState(() {
            _vendorsByActivityIndex[i] = vendors;
          });
        }
        continue;
      }

      // Legacy plans: activity still tied to a vendor category (pre multi-select).
      final catId = maps[i]['vendorCategoryId'] as String? ??
          maps[i]['vendor_category_id'] as String?;
      if (catId == null || catId.toString().trim().isEmpty) continue;
      final catKey = catId.toString().trim();
      try {
        final fromDir = InnApiService.vendorsFromDirectoryForCategoryId(catKey);
        if (fromDir != null) {
          if (mounted) {
            setState(() {
              _vendorsByActivityIndex[i] = fromDir;
            });
          }
          continue;
        }
        final res = await api.getVendorsByCategory(catKey);
        final items = (res['items'] as List<dynamic>?) ?? [];
        final vendors =
            items.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        if (mounted) {
          setState(() {
            _vendorsByActivityIndex[i] = vendors;
          });
        }
      } catch (_) {
        if (mounted) {
          setState(() {
            _vendorsByActivityIndex[i] = [];
          });
        }
      }
    }

    if (mounted) setState(() => _isLoadingVendors = false);
  }

  int _maxVendorCountForTabs() {
    var max = 0;
    final maps = widget.activityMaps;
    if (maps == null || maps.isEmpty) return max;
    for (var i = 0; i < maps.length; i++) {
      final count = _vendorsByActivityIndex[i]?.length ??
          _vendorIdsFromActivityMap(maps[i]).length;
      if (count > max) max = count;
    }
    return max;
  }

  double _planActivityTabContentWidth(BuildContext context) {
    final screenW = MediaQuery.sizeOf(context).width;
    final horizontalPad = screenW > 600 ? 32.0 : 22.0;
    return screenW - horizontalPad * 2;
  }

  double _planActivityTabCellWidth(BuildContext context) {
    final contentW = _planActivityTabContentWidth(context);
    return (contentW - kActivitiesVendorGridCrossAxisSpacing) / 2;
  }

  /// Height for the activity tab panel — fits the 2-column vendor grid like Activities.
  double _activityTabAreaHeight(BuildContext context) {
    const fallback = 400.0;
    final maxVendors = _maxVendorCountForTabs();
    if (maxVendors == 0) return fallback;
    final cellW = _planActivityTabCellWidth(context);
    final cardH = cellW / activitiesVendorGridChildAspectRatio(cellW);
    final rows = (maxVendors / 2).ceil();
    final gridH = rows * cardH +
        (rows > 1 ? (rows - 1) * kActivitiesVendorGridMainAxisSpacing : 0) +
        16;
    return gridH.clamp(280.0, 560.0);
  }

  /// Resolve category from API. Prefer type/category/name (admin-set). Fallback: infer from description/location.
  static String _resolveCategory(Map<String, dynamic> m) {
    final raw =
        (m['category'] ?? m['type'] ?? m['name'] ?? m['category_name'] ?? '')
            .toString()
            .trim();
    if (raw.isNotEmpty && raw.toLowerCase() != 'activity') return raw;
    final inferred = _inferCategoryFromActivity(m);
    return inferred ?? 'Activity';
  }

  /// Infer category from name/description/location when type is generic.
  static String? _inferCategoryFromActivity(Map<String, dynamic> m) {
    final name = (m['name'] as String? ?? '').toLowerCase();
    final desc = (m['description'] as String? ?? '').toLowerCase();
    final loc = (m['location'] as String? ?? '').toLowerCase();
    final combined = '$name $desc $loc';
    if (combined.contains('sport') ||
        combined.contains('padel') ||
        combined.contains('football') ||
        combined.contains('gym') ||
        combined.contains('match') ||
        combined.contains('court')) {
      return 'Sport';
    }
    if (combined.contains('café') ||
        combined.contains('cafe') ||
        combined.contains('coffee')) {
      return 'Café';
    }
    if (combined.contains('restaurant') ||
        combined.contains('food') ||
        combined.contains('dinner') ||
        combined.contains('lunch') ||
        combined.contains('meal') ||
        combined.contains('brunch')) {
      return 'Restaurant';
    }
    if (combined.contains('cinema') ||
        combined.contains('movie') ||
        combined.contains('film')) {
      return 'Cinema';
    }
    if (combined.contains('entertainment') ||
        combined.contains('bowling') ||
        combined.contains('arcade')) {
      return 'Entertainment';
    }
    if (combined.contains('adventure') || combined.contains('outdoor')) {
      return 'Adventure';
    }
    return null;
  }

  List<_Activity> _activitiesFromApiOrGenerated() {
    if (widget.activityMaps != null && widget.activityMaps!.isNotEmpty) {
      return widget.activityMaps!.map((m) {
        final rawName = (m['name'] as String? ?? '').toString().trim();
        final name = rawName.isEmpty ? _resolveCategory(m) : rawName;
        final category = _resolveCategory(m);
        return _Activity(
          name: name,
          category: category,
          time: m['time'] as String? ?? '',
          endTime: m['endTime'] as String? ?? m['end_time'] as String? ?? '',
          location: m['location'] as String? ?? '',
          description: m['description'] as String? ?? '',
          imageUrl: m['imageUrl'] as String? ?? m['image_url'] as String? ?? '',
        );
      }).toList();
    }
    return [];
  }

  @override
  void dispose() {
    _imagePageController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final secondaryColor = isDark ? Colors.grey.shade400 : Colors.grey.shade600;
    final screenWidth = MediaQuery.of(context).size.width;
    const imageHeight = PlanCoverLayout.detailCoverHeight;

    // Plan cover = plan thumbnail (from API)
    final planImages = widget.imageUrl.isNotEmpty
        ? [widget.imageUrl]
        : ['https://via.placeholder.com/400x200'];

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Stack(
        children: [
          CustomScrollView(
            physics: const ClampingScrollPhysics(),
            slivers: [
              // ── Cover Image ──
              SliverToBoxAdapter(
                child: Stack(
                  children: [
                    Hero(
                      tag: widget.heroTag,
                      child: SizedBox(
                        height: imageHeight,
                        width: double.infinity,
                        child: PageView.builder(
                          controller: _imagePageController,
                          itemCount: planImages.length,
                          onPageChanged: (i) =>
                              setState(() => _currentImageIndex = i),
                          itemBuilder: (context, index) {
                            return _CoverImage(
                              url: planImages[index],
                              isDark: isDark,
                            );
                          },
                        ),
                      ),
                    ),
                    // Bottom gradient for text readability
                    Positioned(
                      bottom: 0,
                      left: 0,
                      right: 0,
                      height: PlanCoverLayout.detailGradientHeight,
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              Colors.black.withOpacity(0.9),
                            ],
                          ),
                        ),
                      ),
                    ),
                    // Overlaid content on image
                    Positioned(
                      bottom: 0,
                      left: 0,
                      right: 0,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Creator badge (for public plans) or IN Logo (for templates)
                            Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(16),
                                  child: widget.hostUsername != null &&
                                          widget.hostProfileImage != null
                                      ? Image.network(
                                          widget.hostProfileImage!,
                                          width: 28,
                                          height: 28,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) =>
                                              Container(
                                            width: 28,
                                            height: 28,
                                            decoration: BoxDecoration(
                                              color: Colors.white24,
                                              borderRadius:
                                                  BorderRadius.circular(16),
                                            ),
                                            child: const Icon(Icons.person,
                                                size: 16,
                                                color: Colors.white70),
                                          ),
                                        )
                                      : Image.asset(
                                          'assets/splash logo.png',
                                          width: 28,
                                          height: 28,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) =>
                                              Container(
                                            width: 28,
                                            height: 28,
                                            decoration: BoxDecoration(
                                              color: Colors.white24,
                                              borderRadius:
                                                  BorderRadius.circular(16),
                                            ),
                                            child: const Icon(Icons.business,
                                                size: 16,
                                                color: Colors.white70),
                                          ),
                                        ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  widget.hostUsername ?? 'IN',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Colors.white70,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (widget.hostUsername == null) ...[
                                  const SizedBox(width: 3),
                                  Container(
                                    width: 16,
                                    height: 16,
                                    decoration: const BoxDecoration(
                                      color: Colors.blue,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.check,
                                      size: 10,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Text(
                                    widget.title,
                                    style: const TextStyle(
                                      fontSize: 28,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                      height: 1.2,
                                    ),
                                  ),
                                ),
                                if ((widget.capacity ?? 0) > 0) ...[
                                  const SizedBox(width: 12),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.people_outline_rounded,
                                        size: 16,
                                        color: Colors.white,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        'Up to ${widget.capacity}',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                            if ((widget.location ?? '').isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.location_on_outlined,
                                    size: 16,
                                    color: Colors.white70,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    widget.location!,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: Colors.white70,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    // Dots
                    if (planImages.length > 1)
                      Positioned(
                        bottom: 200,
                        left: 0,
                        right: 0,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(
                            planImages.length,
                            (i) => AnimatedContainer(
                              duration: const Duration(milliseconds: 250),
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              width: _currentImageIndex == i ? 20 : 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: _currentImageIndex == i
                                    ? Colors.white
                                    : Colors.white38,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                        ),
                      ),
                    // Back Button
                    Positioned(
                      top: MediaQuery.of(context).padding.top + 8,
                      left: 14,
                      right: 14,
                      child: Row(
                        children: [
                          IconButton(
                            onPressed: () => Navigator.of(context).pop(),
                            icon: const Icon(
                              Icons.chevron_left_rounded,
                              color: Colors.white,
                              size: 32,
                            ),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 40,
                              minHeight: 40,
                            ),
                            style: IconButton.styleFrom(
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                          ),
                          if (_canFavorite) ...[
                            const Spacer(),
                            DetailFavoriteButton(
                              isFavorite: _isFavorite,
                              enabled: !_favoriteBusy,
                              onPressed: _toggleFavorite,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // ── Content ──
              SliverToBoxAdapter(
                child: Container(
                  decoration: BoxDecoration(
                    color: Theme.of(context).scaffoldBackgroundColor,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(24),
                      topRight: Radius.circular(24),
                    ),
                  ),
                  transform: Matrix4.translationValues(0, -24, 0),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: screenWidth > 600 ? 32 : 22,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 44),

                        Text(
                          widget.description,
                          style: TextStyle(
                            fontSize: 14,
                            color: isDark ? Colors.white : Colors.black,
                            height: 1.55,
                          ),
                        ),

                        // People Joined section (only for public plans)
                        if (widget.hostUsername != null &&
                            widget.joinedPeople != null &&
                            widget.joinedPeople!.isNotEmpty) ...[
                          const SizedBox(height: 24),
                          Text(
                            'People Joined',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: secondaryColor,
                            ),
                          ),
                          const SizedBox(height: 12),
                          ...widget.joinedPeople!
                              .map((person) => Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: Row(
                                      children: [
                                        ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(20),
                                          child: person.profilePhotoUrl !=
                                                      null &&
                                                  person.profilePhotoUrl!
                                                      .isNotEmpty
                                              ? Image.network(
                                                  person.profilePhotoUrl!,
                                                  width: 40,
                                                  height: 40,
                                                  fit: BoxFit.cover,
                                                  errorBuilder: (_, __, ___) =>
                                                      Container(
                                                    width: 40,
                                                    height: 40,
                                                    decoration: BoxDecoration(
                                                      color: isDark
                                                          ? const Color(
                                                              0xFF2A2A2A)
                                                          : Colors
                                                              .grey.shade200,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              20),
                                                    ),
                                                    child: Icon(Icons.person,
                                                        size: 20,
                                                        color: secondaryColor),
                                                  ),
                                                )
                                              : Container(
                                                  width: 40,
                                                  height: 40,
                                                  decoration: BoxDecoration(
                                                    color: isDark
                                                        ? const Color(
                                                            0xFF2A2A2A)
                                                        : Colors.grey.shade200,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            20),
                                                  ),
                                                  child: Icon(Icons.person,
                                                      size: 20,
                                                      color: secondaryColor),
                                                ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                person.username,
                                                style: TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w600,
                                                  color: textColor,
                                                ),
                                              ),
                                              if (person.name.isNotEmpty)
                                                Text(
                                                  person.name,
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color: secondaryColor,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ))
                              ,
                        ],

                        const SizedBox(height: 40),

                        // ── Activities with Tabbed Navigation ──
                        Text(
                          'Activities',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: textColor,
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Tab Navigation
                        Container(
                          decoration: BoxDecoration(
                            border: Border(
                              bottom: BorderSide(
                                color: isDark
                                    ? const Color(0xFF2B2B2B)
                                    : Colors.grey.shade200,
                              ),
                            ),
                          ),
                          child: TabBar(
                            controller: _tabController,
                            isScrollable: false,
                            indicatorColor: innGreen,
                            indicatorWeight: 3,
                            indicatorSize: TabBarIndicatorSize.tab,
                            dividerColor: Colors.transparent,
                            labelColor: innGreen,
                            unselectedLabelColor: secondaryColor,
                            labelStyle: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                            unselectedLabelStyle: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                            tabs: _tabLabels
                                .map(
                                  (label) => Tab(text: label),
                                )
                                .toList(),
                          ),
                        ),

                        const SizedBox(height: 16),

                        // Tab Content with smooth transition
                        SizedBox(
                          height: _activityTabAreaHeight(context),
                          child: TabBarView(
                            controller: _tabController,
                            children: List.generate(
                              _tabLabels.length,
                              (index) => _buildActivityTabContent(
                                index,
                                isDark,
                                textColor,
                                secondaryColor,
                              ),
                            ),
                          ),
                        ),

                        // Bottom padding for the sticky bar
                        SizedBox(
                          height: 100 + MediaQuery.of(context).padding.bottom,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),

          // ── Bottom Bar ──
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: _buildBottomBar(context, isDark),
          ),
        ],
      ),
    );
  }

  Widget _buildActivityTabContent(
      int activityIndex, bool isDark, Color textColor, Color secondaryColor) {
    if (_activities.isEmpty || activityIndex >= _activities.length) {
      return _buildNoActivitiesEmptyState(isDark, textColor, secondaryColor);
    }

    final activity = _activities[activityIndex];

    final vendorIds = widget.activityMaps != null &&
            activityIndex < widget.activityMaps!.length
        ? _vendorIdsFromActivityMap(widget.activityMaps![activityIndex])
        : <String>[];

    final vendors = _vendorsByActivityIndex[activityIndex] ?? <Map<String, dynamic>>[];

    final hasLegacyCategory = widget.activityMaps != null &&
            activityIndex < widget.activityMaps!.length
        ? ((widget.activityMaps![activityIndex]['vendorCategoryId'] ??
                    widget.activityMaps![activityIndex]['vendor_category_id'])
                ?.toString()
                .trim()
                .isNotEmpty ??
            false)
        : false;
    final expectsVendors = vendorIds.isNotEmpty || hasLegacyCategory;

    if (expectsVendors &&
        _isLoadingVendors &&
        vendors.isEmpty) {
      return ActivitiesVendorGridSkeleton(
        height: _activityTabAreaHeight(context),
      );
    }

    // If vendors were fetched and found, show Activities browse cards
    if (vendors.isNotEmpty) {
      final cellW = _planActivityTabCellWidth(context);
      return GridView.builder(
        padding: const EdgeInsets.fromLTRB(0, 4, 0, 8),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: kActivitiesVendorGridCrossAxisSpacing,
          mainAxisSpacing: kActivitiesVendorGridMainAxisSpacing,
          childAspectRatio: activitiesVendorGridChildAspectRatio(cellW),
        ),
        itemCount: vendors.length,
        itemBuilder: (context, index) {
          final vendor = vendors[index];
          final placeName = vendorDirectoryDisplayName(vendor);
          final placeLocation = (vendor['location'] ??
                  vendor['venueLocation'] ??
                  activity.location)
              .toString();
          final placeDescription =
              (vendor['description'] ?? activity.description).toString();
          final profileImage = (vendor['profilePhotoUrl'] ??
                  vendor['profile_photo_url'] ??
                  vendor['logoUrl'] ??
                  vendor['logo_url'] ??
                  vendor['coverPhotoUrl'] ??
                  vendor['cover_photo_url'] ??
                  activity.imageUrl)
              .toString();
          return ActivitiesVendorGridCard(
            currentUser: widget.user,
            vendor: vendor,
            isDark: isDark,
            textColor: textColor,
            secondaryColor: secondaryColor,
            onTap: widget.user == null
                ? () => _showActivityBottomSheet(
                      context,
                      _Activity(
                        name: placeName,
                        category: activity.category,
                        time: activity.time,
                        endTime: activity.endTime,
                        location: placeLocation,
                        description: placeDescription,
                        imageUrl: profileImage,
                      ),
                      isDark,
                      textColor,
                      secondaryColor,
                    )
                : null,
          );
        },
      );
    }

    // If vendors were fetched but none found (empty list), show a friendly message
    if (expectsVendors &&
        !_isLoadingVendors &&
        vendors.isEmpty) {
      return _buildNoVendorsEmptyState(
          activity.name, isDark, textColor, secondaryColor);
    }

    // Fallback: no vendorCategoryId for this activity → show old static cards
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        _ActivityVendorCard(
          activity: activity,
          isDark: isDark,
          textColor: textColor,
          secondaryColor: secondaryColor,
          onTap: () => _showActivityBottomSheet(
            context,
            activity,
            isDark,
            textColor,
            secondaryColor,
          ),
        ),
      ],
    );
  }

  Widget _buildNoVendorsEmptyState(
      String category, bool isDark, Color textColor, Color secondaryColor) {
    return Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.only(top: 8, left: 24, right: 24, bottom: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: innGreen.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.store_outlined,
                size: 22,
                color: innGreen.withOpacity(0.7),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'No vendors available',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'No $category vendors have been added yet. Check back soon.',
              style: TextStyle(
                fontSize: 14,
                color: secondaryColor,
                height: 1.4,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoActivitiesEmptyState(
      bool isDark, Color textColor, Color secondaryColor) {
    return Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.only(top: 8, left: 24, right: 24, bottom: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: innGreen.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.event_note_outlined,
                size: 22,
                color: innGreen.withOpacity(0.7),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'No activities yet',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'There are no activities for this plan right now.',
              style: TextStyle(
                fontSize: 14,
                color: secondaryColor,
                height: 1.4,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomBar(BuildContext context, bool isDark) {
    return Container(
      padding: EdgeInsets.only(
        left: 22,
        right: 22,
        top: 14,
        bottom: MediaQuery.of(context).padding.bottom + 14,
      ),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        border: Border(
          top: BorderSide(
            color: isDark ? const Color(0xFF2B2B2B) : Colors.grey.shade200,
          ),
        ),
      ),
      child: GestureDetector(
        onTap: () {
          HapticFeedback.mediumImpact();
          if (widget.user != null) {
            _openHostPlanChoice(context);
          } else {
            _showJoinSheet(context);
          }
        },
        child: Container(
          height: 50,
          width: double.infinity,
          decoration: BoxDecoration(
            color: innGreen,
            borderRadius: BorderRadius.circular(29),
          ),
          child: const Center(
            child: Text(
              'Reserve Plan',
              style: TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openHostPlanChoice(BuildContext context) async {
    final u = widget.user!;
    try {
      final status = await PlanService().getHostingStatus(u.uid);
      if (!context.mounted) return;
      if (!status.canHostNew && status.blockingPlanId != null) {
        await showHostingBlockedDialog(
          context,
          user: u,
          blockingPlanId: status.blockingPlanId!,
        );
        return;
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not verify hosting status: $e'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }
    if (!context.mounted) return;

    // Build PlanActivity list, preserving vendorCategoryId from the raw API maps
    // so the Pick Vendor screen can look up the correct vendors per activity.
    final actMaps = widget.activityMaps ?? [];
    final activities = List.generate(_activities.length, (i) {
      final a = _activities[i];
      final rawMap = i < actMaps.length ? actMaps[i] : <String, dynamic>{};
      final vendorCategoryId = rawMap['vendorCategoryId'] as String? ??
          rawMap['vendor_category_id'] as String?;
      return PlanActivity(
        name: a.name,
        time: a.time,
        endTime: a.endTime,
        location: a.location,
        description: a.description,
        imageUrl: a.imageUrl,
        needsReservation: true,
        vendorCategoryId: vendorCategoryId,
      );
    });
    final template = PlanTemplate(
      title: widget.title,
      description: widget.description,
      tags: widget.tags,
      imageUrl: widget.imageUrl,
      activities: activities,
    );
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => HostPlanPrivateFlowScreen(
          user: u,
          template: template,
        ),
      ),
    );
  }

  void _showJoinSheet(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: EdgeInsets.only(
          left: 24,
          right: 24,
          top: 28,
          bottom: MediaQuery.of(ctx).padding.bottom + 24,
        ),
        decoration: BoxDecoration(
          color: Theme.of(ctx).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(24),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: isDark ? Colors.grey.shade700 : Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 22),
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: innGreen.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.celebration_rounded,
                color: innGreen,
                size: 28,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Join "${widget.title}"?',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Theme.of(ctx).textTheme.bodyLarge?.color,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              'You\'ll receive updates and the meeting point details.',
              style: TextStyle(
                fontSize: 13,
                color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                height: 1.4,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 22),
            GestureDetector(
              onTap: () {
                Navigator.of(ctx).pop();
                _showSuccessSnackbar(context);
              },
              child: Container(
                width: double.infinity,
                height: 50,
                decoration: BoxDecoration(
                  color: innGreen,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Center(
                  child: Text(
                    'Confirm & Join',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () => Navigator.of(ctx).pop(),
              child: Container(
                width: double.infinity,
                height: 50,
                decoration: BoxDecoration(
                  color: Theme.of(ctx).cardColor,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Center(
                  child: Text(
                    'Not Yet',
                    style: TextStyle(
                      color: Theme.of(ctx).textTheme.bodyLarge?.color,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showSuccessSnackbar(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: innGreen,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        margin: const EdgeInsets.all(16),
        content: const Row(
          children: [
            Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
            SizedBox(width: 8),
            Text(
              'You\'ve joined the plan!',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ],
        ),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _showActivityBottomSheet(BuildContext context, _Activity activity,
      bool isDark, Color textColor, Color secondaryColor) {
    // imageUrls getter always returns non-null (falls back to []) even for
    // hot-reload instances constructed before the null-safety fix
    final urls = activity.imageUrls;
    final imageList =
        urls.isEmpty ? [activity.imageUrl] : urls.take(4).toList();

    int currentImageIndex = 0;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      enableDrag: true,
      isDismissible: true,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setState) => DraggableScrollableSheet(
          initialChildSize: 0.65,
          minChildSize: 0.3,
          maxChildSize: 0.92,
          expand: false,
          snap: true,
          snapSizes: const [0.3, 0.65, 0.92],
          builder: (_, scrollController) => Container(
            decoration: BoxDecoration(
              color: Theme.of(ctx).scaffoldBackgroundColor,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(36),
              ),
            ),
            child: ListView(
              controller: scrollController,
              padding: EdgeInsets.zero,
              children: [
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Drag handle
                      Center(
                        child: Container(
                          width: 36,
                          height: 4,
                          decoration: BoxDecoration(
                            color: isDark
                                ? Colors.grey.shade700
                                : Colors.grey.shade300,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Scrollable Images PageView (1-4 images)
                      Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: SizedBox(
                              height: 280,
                              width: double.infinity,
                              child: PageView.builder(
                                onPageChanged: (index) {
                                  setState(() => currentImageIndex = index);
                                },
                                itemCount: imageList.length,
                                itemBuilder: (context, index) {
                                  return _networkOrDataImage(
                                    imageList[index],
                                    fit: BoxFit.cover,
                                  );
                                },
                              ),
                            ),
                          ),
                          // Image counter badge
                          if (imageList.length > 1)
                            Positioned(
                              bottom: 12,
                              right: 12,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black54,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  '${currentImageIndex + 1}/${imageList.length}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // Vendor Name
                      Text(
                        activity.name,
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(height: 8),

                      // Description
                      Text(
                        activity.description,
                        style: TextStyle(
                          fontSize: 14,
                          color: secondaryColor,
                          height: 1.6,
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Location
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.location_on_rounded,
                            size: 20,
                            color: innGreen,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              activity.location,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: textColor,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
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

// ─── Data class ───

class _Activity {
  final String name;
  final String category;
  final String time;
  final String endTime;
  final String location;
  final String description;
  final String imageUrl;
  // Private nullable backing field so hot-reload instances never throw
  final List<String>? _imageUrls;
  List<String> get imageUrls => _imageUrls ?? const [];

  _Activity({
    required this.name,
    required this.category,
    required this.time,
    required this.endTime,
    required this.location,
    required this.description,
    required this.imageUrl,
    List<String>? imageUrls,
  }) : _imageUrls = imageUrls;
}

// ─── Activity Vendor Card (for Tab View) ───

class _ActivityVendorCard extends StatelessWidget {
  final _Activity activity;
  final bool isDark;
  final Color textColor;
  final Color secondaryColor;
  final VoidCallback onTap;

  const _ActivityVendorCard({
    required this.activity,
    required this.isDark,
    required this.textColor,
    required this.secondaryColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cardBg = Theme.of(context).cardColor;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Thumbnail
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 80,
                  height: 80,
                  child: _networkOrDataImage(activity.imageUrl,
                      width: 80, height: 80),
                ),
              ),
              const SizedBox(width: 12),
              // Content
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Activity name
                    Text(
                      activity.name,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: textColor,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    // Location
                    Row(
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 12,
                          color: secondaryColor,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            activity.location,
                            style: TextStyle(
                              fontSize: 12,
                              color: secondaryColor,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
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

// ─── Small Widgets ───

/// Image that supports http/https and data:base64 (admin uploads).
Widget _networkOrDataImage(String url,
    {double? width, double? height, BoxFit fit = BoxFit.cover}) {
  if (url.isEmpty) {
    return Container(
      color: Colors.grey.shade200,
      child: Icon(Icons.image_not_supported,
          size: 40, color: Colors.grey.shade400),
    );
  }
  if (url.startsWith('data:image')) {
    try {
      final base64 = url.contains(',') ? url.split(',').last : url;
      return Image.memory(
        base64Decode(base64),
        fit: fit,
        width: width,
        height: height,
        errorBuilder: (_, __, ___) => Container(
          color: Colors.grey.shade200,
          child: Icon(Icons.image_not_supported,
              size: 40, color: Colors.grey.shade400),
        ),
      );
    } catch (_) {
      return Container(
        color: Colors.grey.shade200,
        child: Icon(Icons.image_not_supported,
            size: 40, color: Colors.grey.shade400),
      );
    }
  }
  return Image.network(
    url,
    fit: fit,
    width: width,
    height: height,
    errorBuilder: (_, __, ___) => Container(
      color: Colors.grey.shade200,
      child: Icon(Icons.image_not_supported,
          size: 40, color: Colors.grey.shade400),
    ),
  );
}

class _CoverImage extends StatelessWidget {
  final String url;
  final bool isDark;

  const _CoverImage({required this.url, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: isDark ? const Color(0xFF1A1A1A) : Colors.grey.shade200,
      child: _buildImage(),
    );
  }

  Widget _buildImage() {
    if (url.isEmpty) return _placeholder();
    if (url.startsWith('data:image')) {
      try {
        final base64 = url.contains(',') ? url.split(',').last : url;
        final bytes = base64Decode(base64);
        return Image.memory(
          bytes,
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          errorBuilder: (_, __, ___) => _placeholder(),
        );
      } catch (_) {
        return _placeholder();
      }
    }
    if (url.startsWith('http')) {
      return Image.network(
        url,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, __, ___) => _placeholder(),
      );
    }
    return _placeholder();
  }

  Widget _placeholder() {
    return Center(
      child: Icon(
        Icons.image_rounded,
        size: 44,
        color: isDark ? Colors.grey.shade700 : Colors.grey.shade400,
      ),
    );
  }
}

