import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/favorites_service.dart';
import 'package:app/user/pages/booking_vendor_detail_screen.dart';
import 'package:app/user/pages/public_activity_detail_screen.dart';
import 'package:app/user/widgets/public_activity_feed_card.dart';

/// Own profile: saved public activities (favorited from detail screen).
class ProfileFavoriteActivitiesSection extends StatefulWidget {
  final AppUser user;

  const ProfileFavoriteActivitiesSection({super.key, required this.user});

  @override
  State<ProfileFavoriteActivitiesSection> createState() =>
      ProfileFavoriteActivitiesSectionState();
}

class ProfileFavoriteActivitiesSectionState
    extends State<ProfileFavoriteActivitiesSection> {
  List<Map<String, dynamic>> _listings = [];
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
    final items =
        await FavoritesService.instance.listActivityFavorites(widget.user.uid);
    if (!mounted) return;
    setState(() {
      _listings = items;
      _loading = false;
    });
  }

  Future<void> reload() => _load();

  void _openSavedActivity(Map<String, dynamic> listing) {
    HapticFeedback.lightImpact();
    final key = FavoritesService.activityFavoriteKey(listing);
    if (FavoritesService.isVendorFavoriteKey(key)) {
      final vendorId = FavoritesService.vendorIdFromFavoriteKey(key);
      if (vendorId.isEmpty) return;
      Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(
          builder: (_) => BookingVendorDetailScreen(
            currentUser: widget.user,
            vendorId: vendorId,
          ),
        ),
      );
      return;
    }
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (_) => PublicActivityDetailScreen(
          user: widget.user,
          listing: Map<String, dynamic>.from(listing),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const SizedBox.shrink();
    if (_listings.isEmpty) return const SizedBox.shrink();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;

    return Padding(
      padding: const EdgeInsets.only(bottom: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              'Saved activities',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
          ),
          const SizedBox(height: 12),
          ..._listings.map((listing) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: PublicActivityFeedCard(
                listing: listing,
                currentUser: widget.user,
                showJoinButton: !FavoritesService.isVendorFavoriteKey(
                  FavoritesService.activityFavoriteKey(listing),
                ),
                showListingStatus: true,
                edgeToEdge: true,
                onOpenListing: (context, listing) => _openSavedActivity(listing),
              ),
            );
          }),
          if (_listings.length > 3)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                '${_listings.length} saved',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: isDark ? Colors.grey.shade500 : innGreen,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
