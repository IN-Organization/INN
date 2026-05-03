import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/widgets/inn_skeleton.dart';
import 'package:app/user/pages/booking_vendor_detail_screen.dart';
import 'package:app/user/widgets/public_activity_feed_card.dart';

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

  static const String _allFilterLabel = 'All';

  List<Map<String, dynamic>> _vendors = [];
  List<Map<String, dynamic>> _publicActivities = [];
  List<String> _filterLabels = [_allFilterLabel];
  bool _loading = true;
  String? _error;

  String _categoryFilter = _allFilterLabel;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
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
      final results = await Future.wait<List<Map<String, dynamic>>>([
        _api.getAllVendorsForDirectory(),
        _api.getVendorCategoriesRaw(),
      ]);
      final vendorRows = results[0];
      final catMaps = results[1];
      // Only show categories that have at least one vendor (matches directory filter logic).
      final names = catMaps
          .map((m) => (m['name'] ?? '').toString().trim())
          .where((n) => n.isNotEmpty)
          .where(
            (n) => vendorRows.any((v) => _vendorMatchesCategory(v, n)),
          )
          .toList()
        ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
      List<Map<String, dynamic>> publicRows = [];
      try {
        publicRows = await _api.listPublicActivities();
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _vendors = vendorRows;
        _publicActivities = publicRows;
        _filterLabels = [_allFilterLabel, ...names];
        if (!_filterLabels.contains(_categoryFilter)) {
          _categoryFilter = _allFilterLabel;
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

  List<Map<String, dynamic>> get _visibleVendors {
    var list = List<Map<String, dynamic>>.from(_vendors);
    final q = _searchQuery.trim().toLowerCase();
    if (q.isNotEmpty) {
      list = list
          .where((v) => _vendorDisplayName(v).toLowerCase().contains(q))
          .toList();
    }
    if (_categoryFilter != _allFilterLabel) {
      list = list.where((v) => _vendorMatchesCategory(v, _categoryFilter)).toList();
    }
    return list;
  }

  List<Map<String, dynamic>> get _visiblePublicActivities {
    var list = List<Map<String, dynamic>>.from(_publicActivities);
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

  static String _vendorDisplayName(Map<String, dynamic> v) {
    return (v['businessName'] ??
            v['business_name'] ??
            v['name'] ??
            'Vendor')
        .toString();
  }

  static String _vendorUid(Map<String, dynamic> v) {
    final id = (v['id'] ?? v['uid'] ?? v['userId'] ?? v['user_id'])
        .toString()
        .trim();
    return id;
  }

  static String? _vendorImageUrl(Map<String, dynamic> v) {
    final url = (v['profilePhotoUrl'] ??
            v['profile_photo_url'] ??
            v['coverPhotoUrl'] ??
            v['cover_photo_url'] ??
            '')
        .toString()
        .trim();
    if (url.isEmpty) return null;
    return url;
  }

  static bool _vendorMatchesCategory(Map<String, dynamic> v, String filter) {
    final raw = v['activityCategories'] ?? v['activity_categories'];
    if (raw is! List) return false;
    final f = filter.toLowerCase();
    for (final c in raw) {
      final s = c.toString().toLowerCase();
      if (s == f || s.contains(f) || f.contains(s)) return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final textColor =
        theme.textTheme.bodyLarge?.color ?? cs.onSurface;
    final secondaryColor =
        isDark ? Colors.grey.shade400 : Colors.grey.shade600;
    // Search field (light): bg #F2F2F7, placeholder / icons #A1A1A6
    const searchFieldBgLight = Color(0xFFF2F2F7);
    const searchPlaceholderLight = Color(0xFFA1A1A6);
    final searchFieldBg =
        isDark ? theme.cardColor : searchFieldBgLight;
    final searchHintAndIconColor = isDark
        ? cs.onSurfaceVariant
        : searchPlaceholderLight;

    final visible = _visibleVendors;
    final visiblePublic = _visiblePublicActivities;

    // [primary: false]: this tab lives under [UserHomeScreen]'s Scaffold next to
    // [_HomeTab]'s scroll view (both stay mounted via Offstage). Only one vertical
    // primary scroll view may use [PrimaryScrollController] per route.
    return Scaffold(
      primary: false,
      backgroundColor: isDark ? theme.scaffoldBackgroundColor : Colors.white,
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
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Container(
                height: 44,
                decoration: BoxDecoration(
                  color: searchFieldBg,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: TextField(
                  controller: _searchController,
                  onChanged: (v) => setState(() => _searchQuery = v),
                  style: TextStyle(fontSize: 15, color: textColor),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Search vendors by name',
                    hintStyle: TextStyle(
                      color: searchHintAndIconColor,
                      fontSize: 15,
                    ),
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      color: searchHintAndIconColor,
                      size: 22,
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
                    contentPadding:
                        const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 48,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 24),
                itemCount: _filterLabels.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (context, i) {
                  final label = _filterLabels[i];
                  final selected = _categoryFilter == label;
                  const filterTextLight = Color(0xFF777D82);
                  const filterBorderUnselectedLight = Color(0xFFE5E7EB);
                  const filterBorderUnselectedDark = Color(0xFF343434);
                  final filterBorderUnselected =
                      isDark ? filterBorderUnselectedDark : filterBorderUnselectedLight;
                  final filterBgUnselected =
                      isDark ? theme.cardColor : Colors.white;
                  final filterTextUnselected =
                      isDark ? Colors.grey.shade300 : filterTextLight;
                  return FilterChip(
                    label: Text(label),
                    selected: selected,
                    onSelected: (_) =>
                        setState(() => _categoryFilter = label),
                    showCheckmark: false,
                    labelStyle: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      height: 1.2,
                      color:
                          selected ? Colors.white : filterTextUnselected,
                    ),
                    labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                    selectedColor: innGreen,
                    backgroundColor:
                        selected ? innGreen : filterBgUnselected,
                    side: BorderSide(
                      color: selected ? innGreen : filterBorderUnselected,
                      width: 1,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(29),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 24),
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
                      const SizedBox(
                        height: 420,
                        child: _VendorGridSkeleton(),
                      )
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
                                  : 'No vendors match your search or filter.',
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
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 4,
                          crossAxisSpacing: 16,
                          mainAxisSpacing: 16,
                          childAspectRatio: 0.64,
                        ),
                        itemCount: visible.length,
                        itemBuilder: (context, index) {
                          final v = visible[index];
                          final vendorUid = _vendorUid(v);
                          return _VendorDirectoryCell(
                            currentUser: widget.user,
                            vendorUid: vendorUid,
                            name: _vendorDisplayName(v),
                            imageUrl: _vendorImageUrl(v),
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
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: 16),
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
        ),
      ),
    );
  }
}

class _VendorGridSkeleton extends StatelessWidget {
  const _VendorGridSkeleton();

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
        childAspectRatio: 0.64,
      ),
      itemCount: 12,
      itemBuilder: (_, __) {
        return InnShimmer(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final side = constraints.maxWidth;
              final theme = Theme.of(context);
              const tileFill = Colors.white;
              final tileBorder = theme.brightness == Brightness.dark
                  ? const Color(0xFF343434)
                  : const Color(0xFFE5E7EB);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: side,
                    height: side,
                    decoration: BoxDecoration(
                      color: tileFill,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: tileBorder,
                        width: 1,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InnSkeletonBox(
                      width: side,
                      height: side,
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  const SizedBox(height: 8),
                  InnSkeletonBox(
                    height: 10,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  const SizedBox(height: 4),
                  InnSkeletonBox(
                    height: 10,
                    width: 40,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

class _VendorDirectoryCell extends StatelessWidget {
  final AppUser currentUser;
  final String vendorUid;
  final String name;
  final String? imageUrl;
  final bool isDark;
  final Color textColor;
  final Color secondaryColor;

  const _VendorDirectoryCell({
    required this.currentUser,
    required this.vendorUid,
    required this.name,
    required this.imageUrl,
    required this.isDark,
    required this.textColor,
    required this.secondaryColor,
  });

  void _openVendor(BuildContext context) {
    if (vendorUid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This vendor has no profile id yet.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    HapticFeedback.lightImpact();
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (_) => BookingVendorDetailScreen(
          currentUser: currentUser,
          vendorId: vendorUid,
          bookingContext: null,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = constraints.maxWidth;
        const tileFill = Colors.white;
        final tileBorder = isDark
            ? const Color(0xFF343434)
            : const Color(0xFFE5E7EB);
        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _openVendor(context),
            borderRadius: BorderRadius.circular(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: side,
                  height: side,
                  decoration: BoxDecoration(
                    color: tileFill,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: tileBorder,
                      width: 1,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _VendorDirectoryImage(
                    imageUrl: imageUrl,
                    isDark: isDark,
                    secondaryColor: secondaryColor,
                    placeholderColor: Colors.white,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: textColor,
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _VendorDirectoryImage extends StatelessWidget {
  final String? imageUrl;
  final bool isDark;
  final Color secondaryColor;
  final Color placeholderColor;

  const _VendorDirectoryImage({
    required this.imageUrl,
    required this.isDark,
    required this.secondaryColor,
    required this.placeholderColor,
  });

  @override
  Widget build(BuildContext context) {
    final url = imageUrl;
    if (url == null || url.isEmpty) {
      return ColoredBox(
        color: placeholderColor,
        child: Icon(
          Icons.store_rounded,
          color: secondaryColor.withOpacity(0.5),
          size: 28,
        ),
      );
    }
    if (url.startsWith('data:image')) {
      try {
        final base64Str =
            url.contains(',') ? url.split(',').last : url;
        final bytes = base64Decode(base64Str);
        return Image.memory(
          bytes,
          fit: BoxFit.cover,
          alignment: Alignment.center,
          errorBuilder: (_, __, ___) => _fallback(),
        );
      } catch (_) {
        return _fallback();
      }
    }
    return Image.network(
      url,
      fit: BoxFit.cover,
      alignment: Alignment.center,
      errorBuilder: (_, __, ___) => _fallback(),
    );
  }

  Widget _fallback() {
    return ColoredBox(
      color: placeholderColor,
      child: Icon(
        Icons.store_rounded,
        color: secondaryColor.withOpacity(0.5),
        size: 28,
      ),
    );
  }
}
