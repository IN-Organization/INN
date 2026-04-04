import 'package:flutter/material.dart';
import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';

class UserFavoritePlansScreen extends StatefulWidget {
  final AppUser user;

  const UserFavoritePlansScreen({super.key, required this.user});

  @override
  State<UserFavoritePlansScreen> createState() =>
      _UserFavoritePlansScreenState();
}

class _UserFavoritePlansScreenState extends State<UserFavoritePlansScreen> {
  // TODO: Replace with actual favorite plans from backend
  final List<FavoritePlan> _favoritePlans = [
    FavoritePlan(
      id: '1',
      title: 'Coffee Meetup',
      category: 'Food & Drink',
      location: 'Starbucks Downtown',
      date: DateTime.now().add(const Duration(days: 2)),
      hostName: 'Sarah Johnson',
      participantsCount: 5,
      maxParticipants: 10,
      imageUrl: null,
    ),
    FavoritePlan(
      id: '2',
      title: 'Movie Night',
      category: 'Entertainment',
      location: 'Cinema Plaza',
      date: DateTime.now().add(const Duration(days: 5)),
      hostName: 'Mike Chen',
      participantsCount: 8,
      maxParticipants: 15,
      imageUrl: null,
    ),
    FavoritePlan(
      id: '3',
      title: 'Beach Volleyball',
      category: 'Sports',
      location: 'Santa Monica Beach',
      date: DateTime.now().add(const Duration(days: 7)),
      hostName: 'Alex Rodriguez',
      participantsCount: 12,
      maxParticipants: 20,
      imageUrl: null,
    ),
  ];

  void _removeFavorite(String planId) {
    setState(() {
      _favoritePlans.removeWhere((plan) => plan.id == planId);
    });
    // TODO: Update favorite status on backend
  }

  String _getDateText(DateTime date) {
    final now = DateTime.now();
    final difference = date.difference(now);

    if (difference.inDays == 0) {
      return 'Today';
    } else if (difference.inDays == 1) {
      return 'Tomorrow';
    } else if (difference.inDays < 7) {
      return 'In ${difference.inDays} days';
    } else {
      return 'In ${(difference.inDays / 7).floor()} weeks';
    }
  }

  IconData _getCategoryIcon(String category) {
    switch (category.toLowerCase()) {
      case 'food & drink':
        return Icons.restaurant_rounded;
      case 'entertainment':
        return Icons.movie_rounded;
      case 'sports':
        return Icons.sports_basketball_rounded;
      case 'outdoor':
        return Icons.park_rounded;
      case 'education':
        return Icons.school_rounded;
      case 'social':
        return Icons.people_rounded;
      default:
        return Icons.event_rounded;
    }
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
      body: _favoritePlans.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.favorite_border_rounded,
                    size: 80,
                    color: secondaryTextColor.withValues(alpha: 0.5),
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
                    "Start saving plans you're interested in!",
                    style: TextStyle(
                      fontSize: 14,
                      color: secondaryTextColor,
                    ),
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
    FavoritePlan plan,
    bool isDark,
    Color textColor,
    Color secondaryTextColor,
    Color cardBg,
  ) {
    return GestureDetector(
      onTap: () {
        // TODO: Navigate to plan detail screen
      },
      child: Container(
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(16),
          boxShadow: isDark
              ? null
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image or placeholder
            Container(
              height: 160,
              decoration: BoxDecoration(
                color: innGreen.withValues(alpha: 0.1),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(16),
                  topRight: Radius.circular(16),
                ),
              ),
              child: Stack(
                children: [
                  // Placeholder icon
                  Center(
                    child: Icon(
                      _getCategoryIcon(plan.category),
                      size: 48,
                      color: innGreen.withValues(alpha: 0.3),
                    ),
                  ),
                  // Favorite button
                  Positioned(
                    top: 12,
                    right: 12,
                    child: GestureDetector(
                      onTap: () {
                        _removeFavorite(plan.id);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: const Text('Removed from favorites'),
                            duration: const Duration(seconds: 2),
                            action: SnackBarAction(
                              label: 'UNDO',
                              onPressed: () {
                                setState(() {
                                  _favoritePlans.insert(
                                    _favoritePlans.length,
                                    plan,
                                  );
                                });
                              },
                            ),
                          ),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.1),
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
            // Content
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Category badge
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: innGreen.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      plan.category,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: innGreen,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Title
                  Text(
                    plan.title,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  // Location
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
                          plan.location,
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
                  const SizedBox(height: 6),
                  // Date
                  Row(
                    children: [
                      Icon(
                        Icons.calendar_today_rounded,
                        size: 16,
                        color: secondaryTextColor,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _getDateText(plan.date),
                        style: TextStyle(
                          fontSize: 13,
                          color: secondaryTextColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Host and participants
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 12,
                            backgroundColor: innGreen,
                            child: Text(
                              plan.hostName[0].toUpperCase(),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            plan.hostName,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: textColor,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.grey.shade800
                              : Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.people_rounded,
                              size: 14,
                              color: secondaryTextColor,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${plan.participantsCount}/${plan.maxParticipants}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: textColor,
                              ),
                            ),
                          ],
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
    );
  }
}

// Model
class FavoritePlan {
  final String id;
  final String title;
  final String category;
  final String location;
  final DateTime date;
  final String hostName;
  final int participantsCount;
  final int maxParticipants;
  final String? imageUrl;

  FavoritePlan({
    required this.id,
    required this.title,
    required this.category,
    required this.location,
    required this.date,
    required this.hostName,
    required this.participantsCount,
    required this.maxParticipants,
    this.imageUrl,
  });
}
