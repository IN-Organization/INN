import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/user/widgets/plan_cover_layout.dart';
import 'package:app/user/widgets/plan_feed_card.dart';
import 'package:app/widgets/inn_skeleton.dart';

/// Vertical gap between plan cards on the Plans tab.
const double kCuratedInPlansListVerticalGap = 24;

/// Horizontal inset for search and plan cards (chips row bleeds full width).
const double kCuratedInPlansListHorizontalPadding = 24;

/// Space below category filter chips.
const double kCuratedInPlansListBelowChipsGap = 24;

/// Vertical list of curated IN plans (same cards as home carousel).
class CuratedInPlansListView extends StatefulWidget {
  final AppUser user;

  const CuratedInPlansListView({super.key, required this.user});

  @override
  State<CuratedInPlansListView> createState() => _CuratedInPlansListViewState();
}

class _CuratedInPlansListViewState extends State<CuratedInPlansListView> {
  late Future<List<dynamic>> _plansFuture;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedCategory = 'All';

  @override
  void initState() {
    super.initState();
    _plansFuture = InnApiService().getCuratedPlans();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    setState(() {
      _plansFuture = InnApiService().getCuratedPlans(bypassCache: true);
    });
    await _plansFuture;
  }

  List<String> _categoryOptionsFromPlans(List<dynamic> plans) {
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
      child: FutureBuilder<List<dynamic>>(
        future: _plansFuture,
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
          final plans = snap.data ?? const <dynamic>[];
          final categories = _categoryOptionsFromPlans(plans);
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
            padding: const EdgeInsets.only(top: 4, bottom: 24),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: kCuratedInPlansListHorizontalPadding,
                ),
                child: Container(
                height: 44,
                decoration: BoxDecoration(
                  color: isDark ? innDarkSurface : const Color(0xFFF2F2F2),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: TextField(
                  controller: _searchController,
                  onChanged: (v) => setState(() => _searchQuery = v),
                  textAlignVertical: TextAlignVertical.center,
                  // Makes the internal padding math consistent when we clamp the
                  // container to a fixed height (44px).
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.0,
                    color: secondaryColor,
                  ),
                  // Reduce default MaterialTextField vertical padding.
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    hintText: 'Search plans',
                    hintStyle: TextStyle(
                      fontSize: 15,
                      color: secondaryColor,
                      height: 1.0,
                    ),
                    prefixIconConstraints: const BoxConstraints(
                      minWidth: 45,
                      minHeight: 44,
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
                          secondaryColor,
                          BlendMode.srcIn,
                        ),
                      ),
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
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 40,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: kCuratedInPlansListHorizontalPadding,
                  ),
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
              const SizedBox(height: kCuratedInPlansListBelowChipsGap),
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
                      left: kCuratedInPlansListHorizontalPadding,
                      right: kCuratedInPlansListHorizontalPadding,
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
    final imageH = PlanCoverLayout.feedCoverDisplayHeight(cardW);
    return Column(
      children: List.generate(3, (i) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: i < 2 ? kCuratedInPlansListVerticalGap : 0,
          ),
          child: InnShimmer(
            child: InnSkeletonBox(
              width: cardW,
              height: imageH,
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        );
      }),
    );
  }
}
