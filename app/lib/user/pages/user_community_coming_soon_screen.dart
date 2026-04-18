import 'dart:convert';
import 'dart:math' show min;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/widgets/inn_skeleton.dart';
import 'package:app/user/pages/booking_vendor_detail_screen.dart';
import 'package:app/user/pages/public_activity_detail_screen.dart';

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
                        padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
                        child: Text(
                          'Public activities',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: textColor,
                          ),
                        ),
                      ),
                      for (final p in visiblePublic)
                        _PublicActivityRow(
                          listing: p,
                          currentUser: widget.user,
                          textColor: textColor,
                          secondaryColor: secondaryColor,
                          isDark: isDark,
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

class _PublicActivityRow extends StatelessWidget {
  final Map<String, dynamic> listing;
  final AppUser currentUser;
  final Color textColor;
  final Color secondaryColor;
  final bool isDark;

  const _PublicActivityRow({
    required this.listing,
    required this.currentUser,
    required this.textColor,
    required this.secondaryColor,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final title = (listing['title'] ?? '').toString().trim();
    final vendor = (listing['vendorBusinessName'] ?? listing['vendor_business_name'] ?? '')
        .toString()
        .trim();
    final vendorPhoto =
        (listing['vendorProfilePhotoUrl'] ?? listing['vendor_profile_photo_url'] ?? '')
            .toString()
            .trim();
    final hostDisplayName = _publicActivityHostDisplayName(listing);
    final hostPhoto =
        (listing['hostProfilePhotoUrl'] ?? listing['host_profile_photo_url'] ?? '')
            .toString()
            .trim();
    final startRaw = listing['scheduledStart'] ?? listing['scheduled_start'];
    DateTime? start;
    if (startRaw is String) start = DateTime.tryParse(startRaw);
    final timeStr = start != null
        ? DateFormat('EEE, MMM d · h:mm a').format(start.toLocal())
        : '';
    final cardBg = Theme.of(context).cardColor;
    final joinedCount = _publicActivityJoinedCount(listing);
    final avatarUrls = _publicActivityParticipantAvatarUrlSlots(listing);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            HapticFeedback.lightImpact();
            Navigator.of(context, rootNavigator: true).push(
              MaterialPageRoute<void>(
                builder: (_) => PublicActivityDetailScreen(
                  user: currentUser,
                  listing: Map<String, dynamic>.from(listing),
                ),
              ),
            );
          },
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              color: cardBg,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (hostDisplayName.isNotEmpty || hostPhoto.isNotEmpty) ...[
                  _PublicActivityAuthorRow(
                    displayName: hostDisplayName,
                    imageUrl: hostPhoto.isNotEmpty ? hostPhoto : null,
                    textColor: textColor,
                    secondaryColor: secondaryColor,
                    isDark: isDark,
                    cardBg: cardBg,
                  ),
                  const SizedBox(height: 8),
                ],
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox(
                        width: 52,
                        height: 52,
                        child: _VendorDirectoryImage(
                          imageUrl: vendorPhoto.isNotEmpty ? vendorPhoto : null,
                          isDark: isDark,
                          secondaryColor: secondaryColor,
                          placeholderColor: cardBg,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title.isNotEmpty ? title : 'Activity',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: textColor,
                            ),
                          ),
                          if (vendor.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              vendor,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                color: secondaryColor,
                              ),
                            ),
                          ],
                          if (timeStr.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              timeStr,
                              style: TextStyle(
                                fontSize: 12,
                                color: secondaryColor,
                              ),
                            ),
                          ],
                          const SizedBox(height: 6),
                          _PublicActivityJoinAvatarsRow(
                            joinedCount: joinedCount,
                            avatarUrls: avatarUrls,
                            ringColor: cardBg,
                            secondaryColor: secondaryColor,
                            isDark: isDark,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Host display name from API (`host_display_name` / camelCase); never a static "Host" label.
String _publicActivityHostDisplayName(Map<String, dynamic> listing) {
  for (final k in ['hostDisplayName', 'host_display_name']) {
    final v = listing[k];
    if (v == null) continue;
    final s = v.toString().trim();
    if (s.isNotEmpty) return s;
  }
  return '';
}

int _publicActivityJoinedCount(Map<String, dynamic> listing) {
  final v = listing['joinedCount'] ?? listing['joined_count'];
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v?.toString() ?? '') ?? 0;
}

/// Ordered slots: host first, then accepted users (matches API). Null = show placeholder.
List<String?> _publicActivityParticipantAvatarUrlSlots(Map<String, dynamic> listing) {
  final v =
      listing['participantAvatarUrls'] ?? listing['participant_avatar_urls'];
  if (v is! List) return [];
  return v.map<String?>((e) {
    if (e == null) return null;
    final s = e.toString().trim();
    return s.isEmpty ? null : s;
  }).toList();
}

String _publicActivityJoinLabel(int count) {
  if (count <= 9) return '$count joined';
  return '+9 joined';
}

/// Activity owner (registrant) — compact row so the main card title/image hierarchy stays primary.
class _PublicActivityAuthorRow extends StatelessWidget {
  final String displayName;
  final String? imageUrl;
  final Color textColor;
  final Color secondaryColor;
  final bool isDark;
  final Color cardBg;

  const _PublicActivityAuthorRow({
    required this.displayName,
    required this.imageUrl,
    required this.textColor,
    required this.secondaryColor,
    required this.isDark,
    required this.cardBg,
  });

  @override
  Widget build(BuildContext context) {
    final bg = isDark ? const Color(0xFF3A3A3C) : const Color(0xFFE5E5EA);
    final url = imageUrl;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: cardBg, width: 2),
            color: bg,
          ),
          clipBehavior: Clip.antiAlias,
          child: url != null && url.isNotEmpty
              ? CachedNetworkImage(
                  imageUrl: url,
                  fit: BoxFit.cover,
                  memCacheWidth: 64,
                  memCacheHeight: 64,
                  errorWidget: (_, __, ___) => _hostPlaceholder(secondaryColor),
                )
              : _hostPlaceholder(secondaryColor),
        ),
        if (displayName.isNotEmpty) ...[
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: textColor,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _hostPlaceholder(Color secondaryColor) {
    return Icon(
      Icons.person_rounded,
      size: 22,
      color: secondaryColor.withOpacity(0.75),
    );
  }
}

class _PublicActivityJoinAvatarsRow extends StatelessWidget {
  final int joinedCount;
  final List<String?> avatarUrls;
  final Color ringColor;
  final Color secondaryColor;
  final bool isDark;

  const _PublicActivityJoinAvatarsRow({
    required this.joinedCount,
    required this.avatarUrls,
    required this.ringColor,
    required this.secondaryColor,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final label = _publicActivityJoinLabel(joinedCount);
    final slots = joinedCount <= 0 ? 0 : min(4, joinedCount);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (slots > 0)
          SizedBox(
            width: 24 + (slots - 1) * 14,
            height: 24,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                for (var i = 0; i < slots; i++)
                  Positioned(
                    left: i * 14.0,
                    child: _PublicActivityParticipantAvatar(
                      imageUrl: i < avatarUrls.length ? avatarUrls[i] : null,
                      ringColor: ringColor,
                      secondaryColor: secondaryColor,
                      isDark: isDark,
                    ),
                  ),
              ],
            ),
          ),
        if (slots > 0) const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: secondaryColor,
            ),
          ),
        ),
      ],
    );
  }
}

class _PublicActivityParticipantAvatar extends StatelessWidget {
  final String? imageUrl;
  final Color ringColor;
  final Color secondaryColor;
  final bool isDark;

  const _PublicActivityParticipantAvatar({
    required this.imageUrl,
    required this.ringColor,
    required this.secondaryColor,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final bg = isDark ? const Color(0xFF3A3A3C) : const Color(0xFFE5E5EA);
    final url = imageUrl;
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: ringColor, width: 2),
        color: bg,
      ),
      clipBehavior: Clip.antiAlias,
      child: url != null && url.isNotEmpty
          ? CachedNetworkImage(
              imageUrl: url,
              fit: BoxFit.cover,
              memCacheWidth: 48,
              memCacheHeight: 48,
              errorWidget: (_, __, ___) => _placeholder(),
            )
          : _placeholder(),
    );
  }

  Widget _placeholder() {
    return Icon(
      Icons.person_rounded,
      size: 14,
      color: secondaryColor.withOpacity(0.75),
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
