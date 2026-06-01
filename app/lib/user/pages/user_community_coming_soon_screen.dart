import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/api_client.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/user/models/activities_vendor_filters.dart';
import 'package:app/user/widgets/activities_vendor_filters_sheet.dart';
import 'package:app/user/widgets/public_activity_feed_card.dart';
import 'package:app/user/widgets/vendor_directory_widgets.dart';

const double _kActivitiesHorizontalPadding = 24;
const Duration _kSearchDebounce = Duration(milliseconds: 250);

/// Activities tab: vendor directory (no plans / public-plan feed).
class UserCommunityComingSoonScreen extends StatefulWidget {
  final AppUser user;

  const UserCommunityComingSoonScreen({super.key, required this.user});

  @override
  State<UserCommunityComingSoonScreen> createState() =>
      _UserCommunityComingSoonScreenState();
}

class _UserCommunityComingSoonScreenState
    extends State<UserCommunityComingSoonScreen> {
  final TextEditingController _searchController = TextEditingController();
  final InnApiService _api = InnApiService();

  List<Map<String, dynamic>> _vendors = [];
  List<Map<String, dynamic>> _publicActivities = [];
  List<String> _categoryOptions = [ActivitiesVendorFilters.allCategories];
  List<String> _neighborhoodOptions = [];
  bool _loading = true;
  String? _error;
  bool _publicActivitiesUnavailable = false;

  ActivitiesVendorFilters _filters = ActivitiesVendorFilters.cleared;
  String _searchQuery = '';

  List<Map<String, dynamic>> _visibleVendors = [];
  List<Map<String, dynamic>> _visiblePublicActivities = [];

  int _loadGeneration = 0;
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _loadGeneration++;
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  String _errorMessage(Object e) {
    if (e is ApiException) return e.toUserMessage();
    return 'Something went wrong. Please try again.';
  }

  void _recomputeVisibleLists() {
    var vendors = _vendors
        .where((v) => activitiesVendorMatchesFilters(v, _filters))
        .toList();
    final q = _searchQuery.trim().toLowerCase();
    if (q.isNotEmpty) {
      vendors = vendors
          .where(
            (v) => vendorDirectoryDisplayName(v).toLowerCase().contains(q),
          )
          .toList();
    }

    final byId = <String, Map<String, dynamic>>{
      for (final v in _vendors)
        if (vendorDirectoryUid(v).isNotEmpty) vendorDirectoryUid(v): v,
    };

    var publicList = List<Map<String, dynamic>>.from(_publicActivities);
    if (_filters.hasActiveFilters) {
      publicList = publicList
          .where(
            (p) => activitiesPublicListingMatchesFilters(p, _filters, byId),
          )
          .toList();
    }
    if (q.isNotEmpty) {
      publicList = publicList.where((p) {
        final title = (p['title'] ?? '').toString().toLowerCase();
        final vendor = (p['vendorBusinessName'] ?? p['vendor_business_name'] ?? '')
            .toString()
            .toLowerCase();
        final off =
            (p['offeringName'] ?? p['offering_name'] ?? '').toString().toLowerCase();
        return title.contains(q) || vendor.contains(q) || off.contains(q);
      }).toList();
    }

    _visibleVendors = vendors;
    _visiblePublicActivities = publicList;
  }

  void _applyDataUpdate({
    required List<Map<String, dynamic>> vendorRows,
    required List<Map<String, dynamic>> publicRows,
    required List<String> categoryNames,
    required List<String> hoods,
  }) {
    _vendors = vendorRows;
    _publicActivities = publicRows;
    _categoryOptions = [ActivitiesVendorFilters.allCategories, ...categoryNames];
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
    _recomputeVisibleLists();
  }

  Future<void> _load({bool forceRefresh = false}) async {
    final generation = ++_loadGeneration;
    final skipSpinner = !forceRefresh && InnApiService.hasCachedVendorDirectoryData;
    if (!skipSpinner && mounted) {
      setState(() {
        _loading = true;
        _error = null;
        _publicActivitiesUnavailable = false;
      });
    }
    if (forceRefresh) {
      InnApiService.invalidateVendorDirectoryCache();
    }
    final bypassCache = forceRefresh;
    try {
      final results = await Future.wait<List<Map<String, dynamic>>>([
        _api.getActivitiesVendorDirectory(bypassCache: bypassCache),
        _api.getVendorCategoriesRaw(bypassCache: bypassCache),
      ]);
      if (generation != _loadGeneration || !mounted) return;

      final vendorRows = results[0];
      final catMaps = results[1];

      final vendorCategoryKeys = <String>{};
      for (final v in vendorRows) {
        for (final n in vendorActivityCategoryNames(v)) {
          vendorCategoryKeys.add(n.toLowerCase());
        }
      }
      final names = catMaps
          .map((m) => (m['name'] ?? '').toString().trim())
          .where((n) => n.isNotEmpty)
          .where((n) {
            final f = n.toLowerCase();
            return vendorCategoryKeys.any(
              (vc) => vc == f || vc.contains(f) || f.contains(vc),
            );
          })
          .toList()
        ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

      List<Map<String, dynamic>> publicRows = [];
      var publicFailed = false;
      try {
        publicRows = await _api.listPublicActivities(bypassCache: bypassCache);
      } catch (_) {
        publicFailed = true;
      }
      if (generation != _loadGeneration || !mounted) return;

      final hoods = neighborhoodOptionsFromVendors(vendorRows);
      setState(() {
        _applyDataUpdate(
          vendorRows: vendorRows,
          publicRows: publicRows,
          categoryNames: names,
          hoods: hoods,
        );
        _loading = false;
        _error = null;
        _publicActivitiesUnavailable = publicFailed;
      });
    } catch (e) {
      if (generation != _loadGeneration || !mounted) return;
      setState(() {
        _loading = false;
        _error = _errorMessage(e);
      });
    }
  }

  /// Pull-to-refresh: bypass session cache and hit the API again.
  Future<void> _refreshFromNetwork() => _load(forceRefresh: true);

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(_kSearchDebounce, () {
      if (!mounted) return;
      setState(() {
        _searchQuery = value;
        _recomputeVisibleLists();
      });
    });
  }

  void _clearSearch() {
    _searchDebounce?.cancel();
    _searchController.clear();
    setState(() {
      _searchQuery = '';
      _recomputeVisibleLists();
    });
  }

  Future<void> _openFiltersSheet() async {
    final result = await showActivitiesVendorFiltersSheet(
      context: context,
      initial: _filters,
      categoryOptions: _categoryOptions,
      neighborhoodOptions: _neighborhoodOptions,
    );
    if (result != null && mounted) {
      setState(() {
        _filters = result;
        _recomputeVisibleLists();
      });
    }
  }

  String _emptyResultsMessage() {
    if (_vendors.isEmpty && _publicActivities.isEmpty) {
      return 'No vendors yet.';
    }
    if (_visibleVendors.isEmpty &&
        _visiblePublicActivities.isEmpty &&
        _searchQuery.trim().isNotEmpty) {
      return 'No results match your search.';
    }
    if (_visibleVendors.isEmpty &&
        _visiblePublicActivities.isEmpty &&
        _filters.hasActiveFilters) {
      return 'No vendors or activities match your filters.';
    }
    return 'No vendors match your search or filters.';
  }

  Widget _buildBrowseTab({
    required BuildContext context,
    required Color textColor,
    required Color secondaryColor,
    required bool isDark,
    required Color searchFieldBg,
    required Color searchHintAndIconColor,
  }) {
    final publicActivityCardWidth = PublicActivityFeedCard.feedCardWidth(
      context,
      horizontalPadding: _kActivitiesHorizontalPadding,
    );
    final visible = _visibleVendors;
    final visiblePublic = _visiblePublicActivities;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding:
              const EdgeInsets.symmetric(horizontal: _kActivitiesHorizontalPadding),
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
                    onChanged: _onSearchChanged,
                    textAlignVertical: TextAlignVertical.center,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.0,
                      color: textColor,
                    ),
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      isDense: true,
                      filled: true,
                      fillColor: Colors.transparent,
                      hintText: 'Search vendors or activities',
                      hintStyle: TextStyle(
                        color: searchHintAndIconColor,
                        fontSize: 15,
                        height: 1.0,
                      ),
                      prefixIcon: Padding(
                        padding: const EdgeInsetsDirectional.only(
                          start: 12,
                          top: 13,
                          bottom: 13,
                        ),
                        child: SvgPicture.asset(
                          'assets/fi-rr-search.svg',
                          width: 9,
                          height: 9,
                          colorFilter: ColorFilter.mode(
                            searchHintAndIconColor,
                            BlendMode.srcIn,
                          ),
                        ),
                      ),
                      prefixIconConstraints: const BoxConstraints(
                        minWidth: 45,
                        maxWidth: 45,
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
                              tooltip: 'Clear search',
                              onPressed: _clearSearch,
                            )
                          : null,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Tooltip(
                message: 'Filters',
                child: Material(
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
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _refreshFromNetwork,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              slivers: [
                if (_loading && _vendors.isEmpty)
                  const SliverToBoxAdapter(
                    child: ActivitiesVendorGridSkeleton(),
                  )
                else if (_error != null && _vendors.isEmpty)
                  SliverToBoxAdapter(
                    child: SizedBox(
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
                                onPressed: () => _load(forceRefresh: true),
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  )
                else if (visible.isEmpty && visiblePublic.isEmpty)
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: MediaQuery.of(context).size.height * 0.3,
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 32),
                          child: Text(
                            _emptyResultsMessage(),
                            style: TextStyle(
                              fontSize: 15,
                              color: secondaryColor,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ),
                  ),
                if (visible.isNotEmpty)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(
                      _kActivitiesHorizontalPadding,
                      4,
                      _kActivitiesHorizontalPadding,
                      0,
                    ),
                    sliver: SliverGrid(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: kActivitiesVendorGridCrossAxisSpacing,
                        mainAxisSpacing: kActivitiesVendorGridMainAxisSpacing,
                        childAspectRatio: activitiesVendorGridChildAspectRatio(
                          activitiesVendorGridCellWidth(context),
                        ),
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (context, index) => ActivitiesVendorGridCard(
                          currentUser: widget.user,
                          vendor: visible[index],
                          isDark: isDark,
                          textColor: textColor,
                          secondaryColor: secondaryColor,
                        ),
                        childCount: visible.length,
                      ),
                    ),
                  ),
                if (visiblePublic.isNotEmpty) ...[
                  const SliverToBoxAdapter(child: SizedBox(height: 8)),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        _kActivitiesHorizontalPadding,
                        12,
                        _kActivitiesHorizontalPadding,
                        24,
                      ),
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
                  ),
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: PublicActivityFeedCard.tightCarouselHeight(
                        textScaler: MediaQuery.textScalerOf(context),
                      ),
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.fromLTRB(
                          _kActivitiesHorizontalPadding,
                          0,
                          _kActivitiesHorizontalPadding,
                          16,
                        ),
                        itemCount: visiblePublic.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(width: 16),
                        itemBuilder: (context, index) {
                          return Align(
                            alignment: Alignment.topCenter,
                            child: SizedBox(
                              width: publicActivityCardWidth,
                              child: PublicActivityFeedCard(
                                listing: visiblePublic[index],
                                currentUser: widget.user,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ] else if (_publicActivitiesUnavailable &&
                    visible.isNotEmpty &&
                    !_loading)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        _kActivitiesHorizontalPadding,
                        8,
                        _kActivitiesHorizontalPadding,
                        0,
                      ),
                      child: Text(
                        'Public activities are temporarily unavailable.',
                        style: TextStyle(fontSize: 13, color: secondaryColor),
                      ),
                    ),
                  ),
                const SliverToBoxAdapter(child: SizedBox(height: 24)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final textColor = theme.textTheme.bodyLarge?.color ?? cs.onSurface;
    final secondaryColor =
        isDark ? Colors.grey.shade400 : Colors.grey.shade600;
    const searchPlaceholderLight = Color(0xFFA1A1A6);
    final searchFieldBg =
        activitiesBrowseChromeBackground(context, isDark: isDark);
    final searchHintAndIconColor =
        isDark ? cs.onSurfaceVariant : searchPlaceholderLight;

    return Scaffold(
      primary: false,
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 35),
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: _kActivitiesHorizontalPadding),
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
            Expanded(
              child: _buildBrowseTab(
                context: context,
                textColor: textColor,
                secondaryColor: secondaryColor,
                isDark: isDark,
                searchFieldBg: searchFieldBg,
                searchHintAndIconColor: searchHintAndIconColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
