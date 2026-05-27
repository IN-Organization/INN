import 'package:flutter/material.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/api_client.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/user/pages/plan_detail_screen.dart';
import 'package:app/user/widgets/plan_cover_layout.dart';
import 'package:app/user/widgets/plan_feed_card.dart';

/// Fetches full curated plan via `GET /api/plans/:id` after tap (home list is summary-only).
class CuratedPlanDetailHost extends StatefulWidget {
  final String planId;
  final AppUser user;
  final String heroTag;
  final String previewImageUrl;
  final String previewTitle;

  const CuratedPlanDetailHost({
    super.key,
    required this.planId,
    required this.user,
    required this.heroTag,
    required this.previewImageUrl,
    required this.previewTitle,
  });

  @override
  State<CuratedPlanDetailHost> createState() => _CuratedPlanDetailHostState();
}

class _CuratedPlanDetailHostState extends State<CuratedPlanDetailHost> {
  late final Future<Map<String, dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = InnApiService().getPlan(widget.planId);
  }

  @override
  Widget build(BuildContext context) {
    const imageHeight = PlanCoverLayout.detailCoverHeight;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snap) {
        if (snap.hasError) {
          final msg = snap.error is ApiException
              ? (snap.error as ApiException).toUserMessage()
              : snap.error.toString();
          return Scaffold(
            backgroundColor: Theme.of(context).scaffoldBackgroundColor,
            appBar: AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              leading: IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Couldn\'t load this plan.\n$msg',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    color: isDark
                        ? Colors.grey.shade400
                        : Colors.grey.shade700,
                  ),
                ),
              ),
            ),
          );
        }

        if (!snap.hasData) {
          return Scaffold(
            backgroundColor: Theme.of(context).scaffoldBackgroundColor,
            body: CustomScrollView(
              physics: const NeverScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: Stack(
                    children: [
                      Hero(
                        tag: widget.heroTag,
                        child: SizedBox(
                          height: imageHeight,
                          width: double.infinity,
                          child: PlanFeedImage(imageUrl: widget.previewImageUrl),
                        ),
                      ),
                      Positioned(
                        top: MediaQuery.paddingOf(context).top + 8,
                        left: 8,
                        child: Material(
                          color: Colors.black38,
                          shape: const CircleBorder(),
                          child: IconButton(
                            icon: const Icon(Icons.arrow_back_rounded,
                                color: Colors.white),
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: 0,
                        left: 0,
                        right: 0,
                        height: 120,
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.transparent,
                                Colors.black.withOpacity(0.85),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: 24,
                        left: 20,
                        right: 20,
                        child: Text(
                          widget.previewTitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            height: 1.2,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const CircularProgressIndicator(),
                        const SizedBox(height: 16),
                        Text(
                          'Loading plan…',
                          style: TextStyle(
                            fontSize: 14,
                            color: isDark
                                ? Colors.grey.shade400
                                : Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        return PlanDetailScreen.fromCuratedApiPlan(
          plan: snap.data!,
          user: widget.user,
          heroTag: widget.heroTag,
        );
      },
    );
  }
}
