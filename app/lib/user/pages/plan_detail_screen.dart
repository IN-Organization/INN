import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';
import 'package:app/models/plan_models.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/user/pages/host_plan_private_flow_screen.dart';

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
  /// When opening from curated IN plans, pass activities from API.
  final List<Map<String, dynamic>>? activityMaps;
  final String? location;
  final num? price;
  final int? capacity;

  const PlanDetailScreen({
    Key? key,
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
    this.activityMaps,
    this.location,
    this.price,
    this.capacity,
  }) : super(key: key);

  @override
  State<PlanDetailScreen> createState() => _PlanDetailScreenState();
}

class _PlanDetailScreenState extends State<PlanDetailScreen>
    with TickerProviderStateMixin {
  late bool _isSaved;
  int _currentImageIndex = 0;
  late final PageController _imagePageController;
  late final TabController _tabController;

  // Activities parsed from the plan response
  late final List<_Activity> _activities;
  late List<String> _tabLabels;

  // New: vendors fetched per activity slot, keyed by vendorCategoryId
  // Map<vendorCategoryId, List<vendor map>>
  final Map<String, List<Map<String, dynamic>>> _vendorsByCategory = {};
  // Whether we are still loading vendors (so we can show a spinner)
  bool _isLoadingVendors = false;

  @override
  void initState() {
    super.initState();
    _isSaved = widget.isSaved;
    _imagePageController = PageController();
    _activities = _activitiesFromApiOrGenerated();
    
    // Generate tab labels based on activity names, falling back to category or generic name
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
    // Start fetching vendors for each activity slot that has a vendorCategoryId
    _fetchVendorsForActivities();
  }

  /// For each activity in the plan that carries a vendorCategoryId, fetch all
  /// matching vendors from the backend and store them in _vendorsByCategory.
  Future<void> _fetchVendorsForActivities() async {
    if (widget.activityMaps == null || widget.activityMaps!.isEmpty) return;

    // Collect unique category IDs to avoid duplicate requests
    final categoryIds = <String>{};
    for (final m in widget.activityMaps!) {
      final catId = m['vendorCategoryId'] as String?;
      if (catId != null && catId.isNotEmpty) {
        categoryIds.add(catId);
      }
    }
    if (categoryIds.isEmpty) return;

    if (mounted) setState(() => _isLoadingVendors = true);

    final api = InnApiService();
    await Future.wait(categoryIds.map((catId) async {
      try {
        final res = await api.getVendorsByCategory(catId);
        final items = (res['items'] as List<dynamic>?) ?? [];
        final vendors = items
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        if (mounted) {
          setState(() {
            _vendorsByCategory[catId] = vendors;
          });
        }
      } catch (_) {
        // On failure, leave the category empty — fall back to static display
        if (mounted) {
          setState(() {
            _vendorsByCategory.putIfAbsent(catId, () => []);
          });
        }
      }
    }));

    if (mounted) setState(() => _isLoadingVendors = false);
  }

  /// Resolve category from API. Prefer type/category/name (admin-set). Fallback: infer from description/location.
  static String _resolveCategory(Map<String, dynamic> m) {
    final raw = (m['category'] ?? m['type'] ?? m['name'] ?? m['category_name'] ?? '').toString().trim();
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
    if (combined.contains('sport') || combined.contains('padel') || combined.contains('football') ||
        combined.contains('gym') || combined.contains('match') || combined.contains('court')) return 'Sport';
    if (combined.contains('café') || combined.contains('cafe') || combined.contains('coffee')) return 'Café';
    if (combined.contains('restaurant') || combined.contains('food') || combined.contains('dinner') ||
        combined.contains('lunch') || combined.contains('meal') || combined.contains('brunch')) return 'Restaurant';
    if (combined.contains('cinema') || combined.contains('movie') || combined.contains('film')) return 'Cinema';
    if (combined.contains('entertainment') || combined.contains('bowling') || combined.contains('arcade')) return 'Entertainment';
    if (combined.contains('adventure') || combined.contains('outdoor')) return 'Adventure';
    return null;
  }

  String get _displayPrice {
    if (widget.price != null && widget.price! > 0) {
      return '${widget.price} EGP';
    }
    if (widget.activityMaps != null && widget.activityMaps!.isNotEmpty) {
      num total = 0;
      for (final m in widget.activityMaps!) {
        final p = m['price'];
        if (p is num) total += p;
        else if (p != null) total += (num.tryParse(p.toString()) ?? 0);
      }
      if (total > 0) return '${total.toStringAsFixed(0)} EGP';
    }
    return 'Free';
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

  void _toggleSave() {
    setState(() {
      _isSaved = !_isSaved;
    });
    HapticFeedback.lightImpact();
  }

  List<_Activity> _generateActivities() {
    final lower = widget.title.toLowerCase();

    if (lower.contains('sunset') || lower.contains('dinner')) {
      return [
        _Activity(
          name: 'Meet & Greet',
          category: 'Entertainment',
          time: '6:00 PM',
          endTime: '6:30 PM',
          location: 'The Olive Garden Lounge',
          description:
              'Arrive and meet the group at the lounge entrance. Complimentary welcome drinks will be served.',
          imageUrl:
              'https://images.unsplash.com/photo-1517248135467-4c7edcad34c4?w=400',
        ),
        _Activity(
          name: 'Sunset Viewing',
          category: 'Entertainment',
          time: '6:30 PM',
          endTime: '7:15 PM',
          location: 'Skyline Terrace, 12th Floor',
          description:
              'Head to the open-air terrace for golden hour views over the city skyline.',
          imageUrl:
              'https://images.unsplash.com/photo-1506929562872-bb421503ef21?w=400',
        ),
        _Activity(
          name: 'Dinner',
          category: 'Food',
          time: '7:30 PM',
          endTime: '9:15 PM',
          location: 'Nara Restaurant',
          description:
              'Three-course set menu with vegetarian and dietary options available. Drinks not included.',
          imageUrl:
              'https://images.unsplash.com/photo-1414235077428-338989a2e8c0?w=400',
        ),
        _Activity(
          name: 'Wrap Up & Socials',
          category: 'Coffee',
          time: '9:15 PM',
          endTime: '10:00 PM',
          location: 'Nara Lounge Area',
          description:
              'Wind down with dessert and coffee. Exchange contacts and plan your next outing.',
          imageUrl:
              'https://images.unsplash.com/photo-1529543544282-ea99407407c1?w=400',
        ),
      ];
    } else if (lower.contains('padel') || lower.contains('brunch')) {
      return [
        _Activity(
          name: 'Warm-Up & Teams',
          category: 'Padel',
          time: '9:00 AM',
          endTime: '9:30 AM',
          location: 'Urban Padel Club',
          description:
              'Quick warm-up session and team formation. All skill levels welcome, equipment provided.',
          imageUrl:
              'https://images.unsplash.com/photo-1554068865-24cecd4e34b8?w=400',
        ),
        _Activity(
          name: 'Padel Matches',
          category: 'Padel',
          time: '9:30 AM',
          endTime: '11:00 AM',
          location: 'Courts 3 & 4, Urban Padel Club',
          description:
              'Round-robin format so everyone plays. Water and towels provided courtside.',
          imageUrl:
              'https://images.unsplash.com/photo-1526232761682-d26e03ac148e?w=400',
        ),
        _Activity(
          name: 'Brunch',
          category: 'Food',
          time: '11:30 AM',
          endTime: '1:00 PM',
          location: 'The Hamptons Cafe',
          description:
              'Laid-back brunch spread with avocado toast, fresh juices, and more. Dine-in seating reserved.',
          imageUrl:
              'https://images.unsplash.com/photo-1504674900247-0877df9cc836?w=400',
        ),
      ];
    } else {
      return [
        _Activity(
          name: 'Arrival & Kit Up',
          category: 'Entertainment',
          time: '5:00 PM',
          endTime: '5:30 PM',
          location: 'Al Barsha Sports Complex',
          description:
              'Check in at the front desk, pick up your jersey, and get warmed up on the pitch.',
          imageUrl:
              'https://images.unsplash.com/photo-1431324155629-1a6deb1dec8d?w=400',
        ),
        _Activity(
          name: 'Friendly Match',
          category: 'Entertainment',
          time: '5:30 PM',
          endTime: '7:00 PM',
          location: 'Pitch 2, Al Barsha Sports Complex',
          description:
              'Two 30-minute halves with a short break. Mixed ability teams, referee provided.',
          imageUrl:
              'https://images.unsplash.com/photo-1574629810360-7efbbe195018?w=400',
        ),
        _Activity(
          name: 'Street Food Tour',
          category: 'Food',
          time: '7:30 PM',
          endTime: '9:00 PM',
          location: '2nd December Street',
          description:
              'Walk through the local food stalls and try shawarma, manakish, and fresh juices from three vendors.',
          imageUrl:
              'https://images.unsplash.com/photo-1504544750208-dc0358e63f7f?w=400',
        ),
        _Activity(
          name: 'Chai & Chill',
          category: 'Coffee',
          time: '9:00 PM',
          endTime: '9:45 PM',
          location: 'Karak House',
          description:
              'End the night with traditional karak chai and casual conversation.',
          imageUrl:
              'https://images.unsplash.com/photo-1544787219-7f47ccb76574?w=400',
        ),
      ];
    }
  }

  List<_Activity> _getActivitiesByCategory(String category) {
    return _activities.where((a) => a.category == category).toList();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final secondaryColor = isDark ? Colors.grey.shade400 : Colors.grey.shade600;
    final screenWidth = MediaQuery.of(context).size.width;
    final imageHeight = (screenWidth * 0.85).clamp(280.0, 500.0);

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
                      height: 180,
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
                            // Title
                            Text(
                              widget.title,
                              style: TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                                height: 1.2,
                              ),
                            ),
                            const SizedBox(height: 12),
                            // Location and Capacity
                            if ((widget.location ?? '').isNotEmpty || (widget.capacity ?? 0) > 0)
                              Row(
                                children: [
                                  if ((widget.location ?? '').isNotEmpty) ...[
                                    Icon(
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
                                  if ((widget.location ?? '').isNotEmpty && (widget.capacity ?? 0) > 0)
                                    const SizedBox(width: 16),
                                  if ((widget.capacity ?? 0) > 0) ...[
                                    Icon(
                                      Icons.people_outline_rounded,
                                      size: 16,
                                      color: Colors.white70,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Up to ${widget.capacity}',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: Colors.white70,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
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
                          _CircleButton(
                            icon: Icons.chevron_left_rounded,
                            onTap: () => Navigator.of(context).pop(),
                          ),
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

                        // Plan Description title
                        Text(
                          'Plan Description',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: secondaryColor,
                          ),
                        ),
                        const SizedBox(height: 8),

                        // Description
                        Text(
                          widget.description,
                          style: TextStyle(
                            fontSize: 14,
                            color: secondaryColor,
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
                                              if ((person.name ?? '').isNotEmpty)
                                                Text(
                                                  person.name ?? '',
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
                              .toList(),
                        ],

                        const SizedBox(height: 18),

                        // Divider
                        Divider(
                          color: isDark
                              ? const Color(0xFF2B2B2B)
                              : Colors.grey.shade200,
                          height: 1,
                        ),
                        const SizedBox(height: 22),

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
                          height: 400,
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

    // Find the original activity map to get the vendorCategoryId
    String? vendorCategoryId;
    if (widget.activityMaps != null && activityIndex < widget.activityMaps!.length) {
      vendorCategoryId = widget.activityMaps![activityIndex]['vendorCategoryId'] as String?;
    }

    // Collect vendors for this specific activity
    final vendors = <Map<String, dynamic>>[];
    if (vendorCategoryId != null && vendorCategoryId.isNotEmpty) {
      final v = _vendorsByCategory[vendorCategoryId];
      if (v != null) vendors.addAll(v);
    }

    // If we have a category ID but are still loading, show spinner
    if (vendorCategoryId != null && vendorCategoryId.isNotEmpty && _isLoadingVendors && vendors.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: innGreen),
      );
    }

    // If vendors were fetched and found, show vendor cards
    if (vendors.isNotEmpty) {
      return ListView.separated(
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: vendors.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final vendor = vendors[index];
          final placeName = (vendor['businessName'] ??
                  vendor['business_name'] ??
                  vendor['name'] ??
                  activity.name)
              .toString();
          final placeLocation = (vendor['location'] ??
                  vendor['venueLocation'] ??
                  activity.location)
              .toString();
          final placeDescription = (vendor['description'] ?? activity.description).toString();
          final profileImage = (vendor['profilePhotoUrl'] ??
                  vendor['profile_photo_url'] ??
                  vendor['logoUrl'] ??
                  vendor['logo_url'] ??
                  vendor['coverPhotoUrl'] ??
                  vendor['cover_photo_url'] ??
                  activity.imageUrl)
              .toString();
          return _VendorCard(
            vendor: vendor,
            isDark: isDark,
            textColor: textColor,
            secondaryColor: secondaryColor,
            onTap: () => _showActivityBottomSheet(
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
            ),
          );
        },
      );
    }

    // If vendors were fetched but none found (empty list), show a friendly message
    if (vendorCategoryId != null &&
        vendorCategoryId.isNotEmpty &&
        !_isLoadingVendors &&
        _vendorsByCategory.containsKey(vendorCategoryId)) {
      return _buildNoVendorsEmptyState(activity.name, isDark, textColor, secondaryColor);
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
              'No venues available',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'No $category venues have been added yet. Check back soon.',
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

  Widget _buildQuickInfo(bool isDark, Color secondaryColor) {
    final bgColor = isDark ? const Color(0xFF1E1E1E) : const Color(0xFFF4F6F8);

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        if ((widget.capacity ?? 0) > 0)
          _QuickChip(
            icon: Icons.people_outline_rounded,
            text: 'Up to ${widget.capacity}',
            bgColor: bgColor,
            secondaryColor: secondaryColor,
          ),
        if ((widget.location ?? '').isNotEmpty)
          _QuickChip(
            icon: Icons.location_on_outlined,
            text: widget.location!,
            bgColor: bgColor,
            secondaryColor: secondaryColor,
          ),
      ],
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
      child: Row(
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Total Price',
                style: TextStyle(
                  fontSize: 12,
                  color: isDark ? Colors.grey.shade500 : Colors.grey.shade500,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                _displayPrice,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: Theme.of(context).textTheme.bodyLarge?.color,
                ),
              ),
            ],
          ),
          const SizedBox(width: 20),
          Expanded(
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
          ),
        ],
      ),
    );
  }

  void _openHostPlanChoice(BuildContext context) {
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
          user: widget.user!,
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

    int _currentImageIndex = 0;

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
                                  setState(() => _currentImageIndex = index);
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
                                  '${_currentImageIndex + 1}/${imageList.length}',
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
                          Icon(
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
                      const SizedBox(height: 16),

                      // Capacity
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.people_outline_rounded,
                            size: 20,
                            color: innGreen,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              activity.capacity,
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
  final String capacity;
  final String budgetRange;

  _Activity({
    required this.name,
    required this.category,
    required this.time,
    required this.endTime,
    required this.location,
    required this.description,
    required this.imageUrl,
    List<String>? imageUrls,
    this.capacity = 'Up to 12 people',
    this.budgetRange = 'AED 120 - AED 280',
  }) : _imageUrls = imageUrls;
}

// ─── Vendor Card (for Tab View, fetching live venue info) ───

class _VendorCard extends StatelessWidget {
  final Map<String, dynamic> vendor;
  final bool isDark;
  final Color textColor;
  final Color secondaryColor;
  final VoidCallback onTap;

  const _VendorCard({
    required this.vendor,
    required this.isDark,
    required this.textColor,
    required this.secondaryColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cardBg = Theme.of(context).cardColor;
    final name = vendor['businessName'] ?? vendor['name'] ?? 'Vendor';
    final location = vendor['location'] ?? vendor['venueLocation'] ?? '';
    final imageUrl = vendor['profilePhotoUrl'] ?? vendor['logoUrl'] ?? vendor['coverPhotoUrl'] ?? '';
    final minPrice = vendor['priceRangeMin']?.toString();
    final maxPrice = vendor['priceRangeMax']?.toString();
    final priceStr = (minPrice != null && maxPrice != null) 
        ? 'AED $minPrice - $maxPrice' 
        : (minPrice != null ? 'From AED $minPrice' : '');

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
                  child: _networkOrDataImage(imageUrl, width: 80, height: 80),
                ),
              ),
              const SizedBox(width: 12),
              // Content
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Vendor Name
                    Text(
                      name,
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
                    if (location.isNotEmpty) ...[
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
                              location,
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
                      const SizedBox(height: 4),
                    ],
                    // Price
                    if (priceStr.isNotEmpty)
                      Row(
                        children: [
                          Icon(
                            Icons.payments_outlined,
                            size: 12,
                            color: innGreen,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              priceStr,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: innGreen,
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
                  child: _networkOrDataImage(activity.imageUrl, width: 80, height: 80),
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

// ─── Activity Card (Legacy) ───

class _ActivityCard extends StatelessWidget {
  final _Activity activity;
  final int index;
  final bool isDark;
  final Color textColor;
  final Color secondaryColor;
  final VoidCallback onTap;

  const _ActivityCard({
    required this.activity,
    required this.index,
    required this.isDark,
    required this.textColor,
    required this.secondaryColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cardBg = Theme.of(context).cardColor;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Thumbnail on the left
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    width: 90,
                    height: 90,
                    child: _networkOrDataImage(activity.imageUrl, width: 90, height: 90),
                  ),
                ),
                const SizedBox(width: 12),
                // Content on the right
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
                          fontWeight: FontWeight.w700,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(height: 4),
                      // Category placeholder
                      Text(
                        activity.category,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: innGreen,
                        ),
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
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(
                              activity.location,
                              style: TextStyle(
                                fontSize: 11,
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
      ),
    );
  }
}

// ─── Small Widgets ───

/// Image that supports http/https and data:base64 (admin uploads).
Widget _networkOrDataImage(String url, {double? width, double? height, BoxFit fit = BoxFit.cover}) {
  if (url.isEmpty) {
    return Container(
      color: Colors.grey.shade200,
      child: Icon(Icons.image_not_supported, size: 40, color: Colors.grey.shade400),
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
          child: Icon(Icons.image_not_supported, size: 40, color: Colors.grey.shade400),
        ),
      );
    } catch (_) {
      return Container(
        color: Colors.grey.shade200,
        child: Icon(Icons.image_not_supported, size: 40, color: Colors.grey.shade400),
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
      child: Icon(Icons.image_not_supported, size: 40, color: Colors.grey.shade400),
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

class _CircleButton extends StatelessWidget {
  final IconData icon;
  final Color? iconColor;
  final VoidCallback onTap;

  const _CircleButton({
    required this.icon,
    this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
        ),
        child: Icon(
          icon,
          color: iconColor ?? Colors.grey.shade800,
          size: 26,
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  final String label;
  const _Tag({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: innGreen.withOpacity(0.1),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: innGreen.withOpacity(0.25)),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: innGreen,
        ),
      ),
    );
  }
}

class _QuickChip extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color bgColor;
  final Color secondaryColor;

  const _QuickChip({
    required this.icon,
    required this.text,
    required this.bgColor,
    required this.secondaryColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: secondaryColor),
          const SizedBox(width: 5),
          Text(
            text,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: secondaryColor,
            ),
          ),
        ],
      ),
    );
  }
}
