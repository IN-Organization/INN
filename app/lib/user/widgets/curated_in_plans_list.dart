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

  @override
  void initState() {
    super.initState();
    _feedFuture = InnApiService().loadHomeFeed();
  }

  Future<void> _refresh() async {
    InnApiService.invalidateHomeFeedCache();
    setState(() {
      _feedFuture = InnApiService().loadHomeFeed(bypassCache: true);
    });
    await _feedFuture;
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
          return ListView.separated(
            primary: false,
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
            itemCount: plans.length,
            separatorBuilder: (_, __) =>
                const SizedBox(height: kCuratedInPlansListVerticalGap),
            itemBuilder: (context, index) {
              final p = Map<String, dynamic>.from(plans[index] as Map);
              return curatedInPlanFeedCard(
                context: context,
                user: widget.user,
                plan: p,
                index: index,
                heroPrefix: 'plans_tab_in_plan',
              );
            },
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
