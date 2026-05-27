import 'package:flutter/material.dart';

import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/user/widgets/plan_feed_card.dart';
import 'package:app/widgets/inn_skeleton.dart';

/// Vertical gap between plan cards on the Plans tab.
const double kCuratedInPlansListVerticalGap = 24;

/// Vertical list of curated IN plans (same cards as home carousel).
class CuratedInPlansListView extends StatefulWidget {
  final AppUser user;

  const CuratedInPlansListView({super.key, required this.user});

  @override
  State<CuratedInPlansListView> createState() => _CuratedInPlansListViewState();
}

class _CuratedInPlansListViewState extends State<CuratedInPlansListView> {
  late Future<InnHomeFeedData> _feedFuture;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedCategory = 'All';

  @override
  void initState() {
    super.initState();
    _feedFuture = InnApiService().loadHomeFeed();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    InnApiService.invalidateHomeFeedCache();
    setState(() {
      _feedFuture = InnApiService().loadHomeFeed(bypassCache: true);
    });
    await _feedFuture;
  }

  List<String> _categoryOptions(List<dynamic> plans) {
    final out = <String>{'All'};
    for (final item in plans) {
      if (item is! Map) continue;
      final p = Map<String, dynamic>.from(item);
      final tags = (p['tags'] as List<dynamic>?)
              ?.map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty) ??
          const Iterable<String>.empty();
      out.addAll(tags);
      final category = (p['category'] ?? p['category_name'] ?? '')
          .toString()
          .trim();
      if (category.isNotEmpty) out.add(category);
    }
    return out.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  }

  bool _matchesSearch(Map<String, dynamic> p, String q) {
    if (q.isEmpty) return true;
    final title = (p['title'] ?? '').toString().toLowerCase();
    final desc = (p['description'] ?? '').toString().toLowerCase();
    final tags = (p['tags'] as List<dynamic>?)
            ?.map((e) => e.toString().toLowerCase())
            .join(' ') ??
        '';
    final category = (p['category'] ?? p['category_name'] ?? '')
        .toString()
        .toLowerCase();
    return title.contains(q) ||
        desc.contains(q) ||
        tags.contains(q) ||
        category.contains(q);
  }

  bool _matchesCategory(Map<String, dynamic> p, String category) {
    if (category == 'All') return true;
    final lc = category.toLowerCase();
    final tags = (p['tags'] as List<dynamic>?) ?? const <dynamic>[];
    for (final t in tags) {
      if (t.toString().toLowerCase() == lc) return true;
    }
    final cat = (p['category'] ?? p['category_name'] ?? '')
        .toString()
        .toLowerCase();
    return cat == lc;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final secondaryColor =
        isDark ? Colors.grey.shade400 : Colors.grey.shade600;

    return RefreshIndicator(
      color: innGreen,
      onRefresh: _refresh,
      child: FutureBuilder<InnHomeFeedData>(
        future: _feedFuture,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting &&
              !snap.hasData) {
            return ListView(
              primary: false,
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [
                SizedBox(height: 8),
                InnCuratedPlansVerticalSkeleton(),
              ],
            );
          }
          if (snap.hasError) {
            return ListView(
              primary: false,
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                SizedBox(
                  height: MediaQuery.sizeOf(context).height * 0.4,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Couldn\'t load plans.',
                            style: TextStyle(
                              fontSize: 14,
                              color: secondaryColor,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          TextButton.icon(
                            onPressed: _refresh,
                            icon: const Icon(Icons.refresh_rounded),
                            label: const Text('Try again'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          }
          final plans = snap.data?.curated ?? [];
          final categories = _categoryOptions(plans);
          if (!categories.contains(_selectedCategory)) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              setState(() => _selectedCategory = 'All');
            });
          }
          final query = _searchQuery.trim().toLowerCase();
          final visible = plans
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .where((p) => _matchesSearch(p, query))
              .where((p) => _matchesCategory(p, _selectedCategory))
              .toList();

          if (plans.isEmpty) {
            return ListView(
              primary: false,
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                SizedBox(
                  height: MediaQuery.sizeOf(context).height * 0.4,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Text(
                        'No IN plans yet.',
                        style: TextStyle(
                          fontSize: 15,
                          color: secondaryColor,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ),
              ],
            );
          }
          return ListView(
            primary: false,
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
            children: [
              Container(
                height: 44,
                decoration: BoxDecoration(
                  color: isDark ? innDarkSurface : const Color(0xFFF2F2F2),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: TextField(
                  controller: _searchController,
                  onChanged: (v) => setState(() => _searchQuery = v),
                  textAlignVertical: TextAlignVertical.center,
                  decoration: InputDecoration(
                    hintText: 'Search plans',
                    hintStyle: TextStyle(
                      fontSize: 14,
                      color: secondaryColor,
                    ),
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      color: secondaryColor,
                    ),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: Icon(
                              Icons.clear_rounded,
                              color: secondaryColor,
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
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 40,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: categories.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final label = categories[index];
                    final selected = _selectedCategory == label;
                    return FilterChip(
                      label: Text(label),
                      selected: selected,
                      onSelected: (_) =>
                          setState(() => _selectedCategory = label),
                      showCheckmark: false,
                      labelStyle: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: selected ? Colors.white : secondaryColor,
                      ),
                      selectedColor: innGreen,
                      backgroundColor:
                          selected ? innGreen : (isDark ? innDarkSurface : const Color(0xFFF2F2F2)),
                      side: BorderSide.none,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(29),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
              if (visible.isEmpty)
                SizedBox(
                  height: MediaQuery.sizeOf(context).height * 0.35,
                  child: Center(
                    child: Text(
                      'No plans match your search or filters.',
                      style: TextStyle(fontSize: 14, color: secondaryColor),
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              else
                ...List.generate(visible.length, (index) {
                  final p = visible[index];
                  return Padding(
                    padding: EdgeInsets.only(
                      bottom: index < visible.length - 1
                          ? kCuratedInPlansListVerticalGap
                          : 0,
                    ),
                    child: curatedInPlanFeedCard(
                      context: context,
                      user: widget.user,
                      plan: p,
                      index: index,
                      heroPrefix: 'plans_tab_in_plan',
                    ),
                  );
                }),
            ],
          );
        },
      ),
    );
  }
}

/// Builds a [PlanFeedCard] from a curated plan API map (home feed shape).
Widget curatedInPlanFeedCard({
  required BuildContext context,
  required AppUser user,
  required Map<String, dynamic> plan,
  required int index,
  String heroPrefix = 'in_plan',
}) {
  final planId =
      (plan['id'] ?? plan['planId'] ?? plan['plan_id'])?.toString();
  final title = plan['title'] as String? ?? '';
  final description = plan['description'] as String? ?? '';
  final imageUrl = plan['imageUrl'] as String? ??
      plan['image_url'] as String? ??
      'https://via.placeholder.com/400x200';
  final tags = (plan['tags'] as List<dynamic>?)
          ?.map((e) => e.toString())
          .toList() ??
      (plan['category'] != null ? [plan['category'].toString()] : <String>[]);
  final rawActs = plan['activities'] as List<dynamic>?;
  final activities = rawActs != null
      ? rawActs
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList()
      : <Map<String, dynamic>>[];
  final location = plan['location'] as String?;
  final price = (plan['price'] is num) ? plan['price'] as num? : null;
  final capacity = (plan['capacity'] is int)
      ? plan['capacity'] as int?
      : ((plan['capacity'] is num) ? (plan['capacity'] as num).toInt() : null);
  final heroKey = planId != null && planId.isNotEmpty
      ? '${heroPrefix}_$planId'
      : '${heroPrefix}_$index';
  final hasPlanId = planId != null && planId.isNotEmpty;

  return PlanFeedCard(
    user: user,
    imageUrl: imageUrl,
    title: title,
    description: description,
    tags: tags,
    isSaved: false,
    heroTag: heroKey,
    isInOfficial: true,
    curatedPlanId: hasPlanId ? planId : null,
    curatedActivityMaps:
        !hasPlanId && activities.isNotEmpty ? activities : null,
    curatedLocation: !hasPlanId ? location : null,
    curatedPrice: !hasPlanId ? price : null,
    curatedCapacity: !hasPlanId ? capacity : null,
  );
}

/// Full-width placeholder while curated plans load.
class InnCuratedPlansVerticalSkeleton extends StatelessWidget {
  const InnCuratedPlansVerticalSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final cardW = MediaQuery.sizeOf(context).width - 48;
    final imageH = cardW * 9 / 16;
    return Column(
      children: List.generate(3, (i) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: i < 2 ? kCuratedInPlansListVerticalGap : 0,
          ),
          child: InnShimmer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InnSkeletonBox(
                  width: cardW,
                  height: imageH,
                  borderRadius: BorderRadius.circular(16),
                ),
                const SizedBox(height: 12),
                InnSkeletonBox(
                  width: cardW * 0.88,
                  height: 16,
                  borderRadius: BorderRadius.circular(6),
                ),
                const SizedBox(height: 8),
                InnSkeletonBox(
                  width: cardW * 0.72,
                  height: 14,
                  borderRadius: BorderRadius.circular(6),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }
}
