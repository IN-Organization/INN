import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/favorites_service.dart';
import 'package:app/user/pages/curated_plan_detail_host.dart';
import 'package:app/user/widgets/plan_feed_card.dart';

class UserFavoritePlansScreen extends StatefulWidget {
  final AppUser user;

  const UserFavoritePlansScreen({super.key, required this.user});

  @override
  State<UserFavoritePlansScreen> createState() =>
      _UserFavoritePlansScreenState();
}

class _UserFavoritePlansScreenState extends State<UserFavoritePlansScreen> {
  List<FavoritePlanEntry> _favoritePlans = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
    FavoritesService.instance.addListener(_load);
  }

  @override
  void dispose() {
    FavoritesService.instance.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final plans =
        await FavoritesService.instance.listPlanFavorites(widget.user.uid);
    if (!mounted) return;
    setState(() {
      _favoritePlans = plans;
      _loading = false;
    });
  }

  Future<void> _removeFavorite(FavoritePlanEntry plan) async {
    await FavoritesService.instance.removePlanFavorite(
      widget.user.uid,
      plan.id,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Removed from favorites'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  void _openPlan(FavoritePlanEntry plan) {
    HapticFeedback.lightImpact();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CuratedPlanDetailHost(
          planId: plan.id,
          user: widget.user,
          heroTag: 'fav_plan_${plan.id}',
          previewImageUrl: plan.imageUrl,
          previewTitle: plan.title,
        ),
      ),
    );
  }

  IconData _categoryIcon(List<String> tags) {
    final tag = tags.isNotEmpty ? tags.first.toLowerCase() : '';
    if (tag.contains('food') || tag.contains('drink')) {
      return Icons.restaurant_rounded;
    }
    if (tag.contains('entertain')) return Icons.movie_rounded;
    if (tag.contains('sport')) return Icons.sports_basketball_rounded;
    if (tag.contains('outdoor')) return Icons.park_rounded;
    return Icons.event_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final secondaryTextColor =
        isDark ? Colors.grey.shade400 : Colors.grey.shade600;
    final cardBg = Theme.of(context).cardColor;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_rounded, color: textColor),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Favorite Plans',
          style: TextStyle(
            color: textColor,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _favoritePlans.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.favorite_border_rounded,
                        size: 80,
                        color: secondaryTextColor.withOpacity(0.5),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'No favorite plans yet',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Tap the heart on a plan to save it here.',
                        style: TextStyle(
                          fontSize: 14,
                          color: secondaryTextColor,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(20),
                  itemCount: _favoritePlans.length,
                  itemBuilder: (context, index) {
                    final plan = _favoritePlans[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: _buildPlanCard(
                        plan,
                        isDark,
                        textColor,
                        secondaryTextColor,
                        cardBg,
                      ),
                    );
                  },
                ),
    );
  }

  Widget _buildPlanCard(
    FavoritePlanEntry plan,
    bool isDark,
    Color textColor,
    Color secondaryTextColor,
    Color cardBg,
  ) {
    final category = plan.tags.isNotEmpty ? plan.tags.first : 'Plan';
    final location = plan.location?.trim() ?? '';

    return GestureDetector(
      onTap: () => _openPlan(plan),
      child: Container(
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(16),
          boxShadow: isDark
              ? null
              : [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(16),
              ),
              child: SizedBox(
                height: 160,
                width: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (plan.imageUrl.trim().isNotEmpty)
                      PlanFeedImage(imageUrl: plan.imageUrl)
                    else
                      ColoredBox(
                        color: innGreen.withOpacity(0.1),
                        child: Icon(
                          _categoryIcon(plan.tags),
                          size: 48,
                          color: innGreen.withOpacity(0.3),
                        ),
                      ),
                    Positioned(
                      top: 12,
                      right: 12,
                      child: GestureDetector(
                        onTap: () => _removeFavorite(plan),
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.1),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.favorite_rounded,
                            color: Colors.red,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: innGreen.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      category,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: innGreen,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    plan.title,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: textColor,
                    ),
                  ),
                  if (location.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          Icons.location_on_rounded,
                          size: 16,
                          color: secondaryTextColor,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            location,
                            style: TextStyle(
                              fontSize: 13,
                              color: secondaryTextColor,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
