import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/user/models/activities_vendor_filters.dart';
import 'package:app/user/widgets/activities_vendor_filters_sheet.dart';
import 'package:app/user/pages/my_reservations_screen.dart';
import 'package:app/user/widgets/public_activity_feed_card.dart';
import 'package:app/user/widgets/vendor_directory_widgets.dart';

/// Activities tab: vendor directory (no plans / public-plan feed).
class UserCommunityComingSoonScreen extends StatefulWidget {
  final AppUser user;

  const UserCommunityComingSoonScreen({super.key, required this.user});

  @override
  State<UserCommunityComingSoonScreen> createState() =>
      _UserCommunityComingSoonScreenState();
}

class _UserCommunityComingSoonScreenState
    extends State<UserCommunityComingSoonScreen>
    with SingleTickerProviderStateMixin {
  final TextEditingController _searchController = TextEditingController();
  final InnApiService _api = InnApiService();

  TabController? _tabController;

  void _ensureTabController() {
    _tabController ??= TabController(length: 2, vsync: this);
  }

  List<Map<String, dynamic>> _vendors = [];
  List<Map<String, dynamic>> _publicActivities = [];
  List<String> _categoryOptions = [ActivitiesVendorFilters.allCategories];
  List<String> _neighborhoodOptions = [];
  bool _loading = true;
  String? _error;

  ActivitiesVendorFilters _filters = ActivitiesVendorFilters.cleared;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _ensureTabController();
    _load();
  }

  @override
  void reassemble() {
    super.reassemble();
    _ensureTabController();
  }

  @override
  void dispose() {
    _tabController?.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final skipSpinner = InnApiService.hasCachedVendorDirectoryData;
    if (!skipSpinner && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      InnApiService.invalidateVendorDirectoryCache();
      final results = await Future.wait<List<Map<String, dynamic>>>([
        _api.getActivitiesVendorDirectory(bypassCache: true),
        _api.getVendorCategoriesRaw(bypassCache: true),
      ]);
      final vendorRows = results[0];
      final catMaps = results[1];
      // Only show categories that have at least one vendor (matches directory filter logic).
      final names = catMaps
          .map((m) => (m['name'] ?? '').toString().trim())
          .where((n) => n.isNotEmpty)
          .where(
            (n) => vendorRows.any((v) => activitiesVendorMatchesCategory(v, n)),
          )
          .toList()
        ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
      List<Map<String, dynamic>> publicRows = [];
      try {
        publicRows = await _api.listPublicActivities();
      } catch (_) {}
      final hoods = neighborhoodOptionsFromVendors(vendorRows);
      if (!mounted) return;
      setState(() {
        _vendors = vendorRows;
        _publicActivities = publicRows;
        _categoryOptions = [ActivitiesVendorFilters.allCategories, ...names];
        _neighborhoodOptions = hoods;
        if (!_categoryOptions.contains(_filters.category)) {
          _filters = _filters.copyWith(
            category: ActivitiesVendorFilters.allCategories,
          );
        }
        final hood = _filters.neighborhood;
        if (hood != null && !_neighborhoodOptions.contains(hood)) {
          _filters = _filters.copyWith(clearNeighborhood: true);
        }
        if (_filters.priceRange == 'Free') {
          _filters = _filters.copyWith(clearPriceRange: true);
        }
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  /// Pull-to-refresh: bypass session cache and hit the API again.
  Future<void> _refreshFromNetwork() async {
    InnApiService.invalidateVendorDirectoryCache();
    await _load();
  }

  List<Map<String, dynamic>> get _filterMatchedVendors {
    return _vendors
        .where((v) => activitiesVendorMatchesFilters(v, _filters))
        .toList();
  }

  List<Map<String, dynamic>> get _visibleVendors {
    var list = List<Map<String, dynamic>>.from(_filterMatchedVendors);
    final q = _searchQuery.trim().toLowerCase();
    if (q.isNotEmpty) {
      list = list
          .where(
            (v) => vendorDirectoryDisplayName(v).toLowerCase().contains(q),
          )
          .toList();
    }
    return list;
  }

  Map<String, Map<String, dynamic>> get _vendorById {
    return {
      for (final v in _vendors)
        if (vendorDirectoryUid(v).isNotEmpty) vendorDirectoryUid(v): v,
    };
  }

  List<Map<String, dynamic>> get _visiblePublicActivities {
    var list = List<Map<String, dynamic>>.from(_publicActivities);
    if (_filters.hasActiveFilters) {
      final byId = _vendorById;
      list = list
          .where((p) => activitiesPublicListingMatchesFilters(p, _filters, byId))
          .toList();
    }
    final q = _searchQuery.trim().toLowerCase();
    if (q.isNotEmpty) {
      list = list.where((p) {
        final title = (p['title'] ?? '').toString().toLowerCase();
        final vendor = (p['vendorBusinessName'] ?? p['vendor_business_name'] ?? '')
            .toString()
            .toLowerCase();
        final off =
            (p['offeringName'] ?? p['offering_name'] ?? '').toString().toLowerCase();
        return title.contains(q) || vendor.contains(q) || off.contains(q);
      }).toList();
    }
    return list;
  }

  Future<void> _openFiltersSheet() async {
    final result = await showActivitiesVendorFiltersSheet(
      context: context,
      initial: _filters,
      categoryOptions: _categoryOptions,
      neighborhoodOptions: _neighborhoodOptions,
    );
    if (result != null && mounted) {
      setState(() => _filters = result);
    }
  }

  Widget _buildActivitiesTabBar({
    required TabController tabs,
    required bool isDark,
    required Color secondaryColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF2C2C2E) : const Color(0xFFF2F2F7),
          borderRadius: BorderRadius.circular(14),
        ),
        child: TabBar(
          controller: tabs,
          indicator: BoxDecoration(
            color: isDark
                ? Theme.of(context).colorScheme.surface
                : Colors.white,
            borderRadius: BorderRadius.circular(10),
            boxShadow: isDark
                ? null
                : [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.06),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
          ),
          indicatorSize: TabBarIndicatorSize.tab,
          indicatorWeight: 0,
          dividerColor: Colors.transparent,
          splashFactory: NoSplash.splashFactory,
          overlayColor: WidgetStateProperty.all(Colors.transparent),
          labelColor: innGreen,
          unselectedLabelColor: secondaryColor,
          labelStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
          unselectedLabelStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
          labelPadding: EdgeInsets.zero,
          tabs: const [
            Tab(text: 'Activities'),
            Tab(text: 'My activities'),
          ],
        ),
      ),
    );
  }

  Widget _buildBrowseTab({
    required Color textColor,
    required Color secondaryColor,
    required bool isDark,
    required Color searchFieldBg,
    required Color searchHintAndIconColor,
    required List<Map<String, dynamic>> visible,
    required List<Map<String, dynamic>> visiblePublic,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Row(
            children: [
              Expanded(
                child: Container(
                  height: 44,
                  decoration: BoxDecoration(
                    color: searchFieldBg,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: TextField(
                    controller: _searchController,
                    onChanged: (v) => setState(() => _searchQuery = v),
                    textAlignVertical: TextAlignVertical.center,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.0,
                      color: textColor,
                    ),
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.transparent,
                      hintText: 'Search...',
                      hintStyle: TextStyle(
                        color: searchHintAndIconColor,
                        fontSize: 15,
                        height: 1.0,
                      ),
                      prefixIcon: SizedBox(
                        height: 44,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            const SizedBox(width: 14),
                            SvgPicture.asset(
                              'assets/search.svg',
                              width: 18,
                              height: 18,
                              colorFilter: ColorFilter.mode(
                                searchHintAndIconColor,
                                BlendMode.srcIn,
                              ),
                            ),
                            const SizedBox(width: 10),
                          ],
                        ),
                      ),
                      prefixIconConstraints: const BoxConstraints(
                        minWidth: 42,
                        maxWidth: 42,
                        minHeight: 44,
                        maxHeight: 44,
                      ),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: Icon(
                                Icons.clear_rounded,
                                color: searchHintAndIconColor,
                                size: 20,
                              ),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
                              },
                            )
                          : null,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: const EdgeInsets.only(right: 4),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Material(
                color: searchFieldBg,
                borderRadius: BorderRadius.circular(22),
                child: InkWell(
                  onTap: _openFiltersSheet,
                  borderRadius: BorderRadius.circular(22),
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Icon(
                          Icons.tune_rounded,
                          size: 22,
                          color: _filters.hasActiveFilters
                              ? innGreen
                              : searchHintAndIconColor,
                        ),
                        if (_filters.hasActiveFilters)
                          Positioned(
                            top: 11,
                            right: 11,
                            child: Container(
                              width: 7,
                              height: 7,
                              decoration: const BoxDecoration(
                                color: innGreen,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _refreshFromNetwork,
            child: ListView(
              primary: false,
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              children: [
                if (_loading && _vendors.isEmpty)
                  const ActivitiesVendorGridSkeleton()
                else if (_error != null && _vendors.isEmpty)
                  SizedBox(
                    height: MediaQuery.of(context).size.height * 0.35,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Couldn\'t load vendors.',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: textColor,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _error!,
                              style: TextStyle(
                                fontSize: 13,
                                color: secondaryColor,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 16),
                            TextButton(
                              onPressed: _load,
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                else if (visible.isEmpty && visiblePublic.isEmpty)
                  SizedBox(
                    height: MediaQuery.of(context).size.height * 0.3,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        child: Text(
                          _vendors.isEmpty
                              ? 'No vendors yet.'
                              : 'No vendors match your search or filters.',
                          style: TextStyle(
                            fontSize: 15,
                            color: secondaryColor,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ),
                if (visible.isNotEmpty)
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: kActivitiesVendorGridCrossAxisSpacing,
                      mainAxisSpacing: 12,
                      childAspectRatio: activitiesVendorGridChildAspectRatio(
                        activitiesVendorGridCellWidth(context),
                      ),
                    ),
                    itemCount: visible.length,
                    itemBuilder: (context, index) {
                      return ActivitiesVendorGridCard(
                        currentUser: widget.user,
                        vendor: visible[index],
                        isDark: isDark,
                        textColor: textColor,
                        secondaryColor: secondaryColor,
                      );
                    },
                  ),
                if (visiblePublic.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Public activities',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: textColor,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'Activities others are hosting.',
                          style: TextStyle(
                            fontSize: 13,
                            color: secondaryColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    height: 300,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                      itemCount: visiblePublic.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 16),
                      itemBuilder: (context, index) {
                        final cardWidth =
                            MediaQuery.sizeOf(context).width * 0.75;
                        return Align(
                          alignment: Alignment.topCenter,
                          child: SizedBox(
                            width: cardWidth,
                            child: PublicActivityFeedCard(
                              listing: visiblePublic[index],
                              currentUser: widget.user,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    _ensureTabController();
    final tabs = _tabController!;

    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final textColor = theme.textTheme.bodyLarge?.color ?? cs.onSurface;
    final secondaryColor =
        isDark ? Colors.grey.shade400 : Colors.grey.shade600;
    const chromeBgLight = Color(0xFFF2F2F2);
    const searchPlaceholderLight = Color(0xFFA1A1A6);
    final searchFieldBg = isDark ? theme.cardColor : chromeBgLight;
    final searchHintAndIconColor =
        isDark ? cs.onSurfaceVariant : searchPlaceholderLight;

    final visible = _visibleVendors;
    final visiblePublic = _visiblePublicActivities;

    return Scaffold(
      primary: false,
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 35),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                'Activities',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: textColor,
                ),
              ),
            ),
            const SizedBox(height: 24),
            _buildActivitiesTabBar(
              tabs: tabs,
              isDark: isDark,
              secondaryColor: secondaryColor,
            ),
            const SizedBox(height: 20),
            Expanded(
              child: TabBarView(
                controller: tabs,
                children: [
                  _buildBrowseTab(
                    textColor: textColor,
                    secondaryColor: secondaryColor,
                    isDark: isDark,
                    searchFieldBg: searchFieldBg,
                    searchHintAndIconColor: searchHintAndIconColor,
                    visible: visible,
                    visiblePublic: visiblePublic,
                  ),
                  MyBookingsListView(
                    user: widget.user,
                    onlyDirectVendorBookings: true,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
