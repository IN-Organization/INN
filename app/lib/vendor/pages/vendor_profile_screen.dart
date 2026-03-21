import 'package:flutter/material.dart';
import 'package:app/models/user_model.dart';
import 'package:app/models/operating_hours.dart';
import 'package:app/app_colors.dart';
import 'package:app/vendor/pages/vendor_profile_edit_screen.dart';
import 'package:app/vendor/pages/vendor_revenue_screen.dart';
import 'package:app/vendor/pages/vendor_change_password_screen.dart';
import 'package:app/vendor/pages/vendor_settings_screen.dart';
import 'package:app/vendor/pages/vendor_settings_screen.dart';
import 'package:app/vendor/pages/vendor_settings_screen.dart';
import 'package:app/services/auth_service.dart';

class VendorProfileScreen extends StatelessWidget {
  final AppUser vendor;
  final VoidCallback onLogout;
  final void Function(AppUser updatedVendor)? onVendorUpdated;

  const VendorProfileScreen({
    Key? key,
    required this.vendor,
    required this.onLogout,
    this.onVendorUpdated,
  }) : super(key: key);

  static String _slotLabel(int minutes) {
    if (minutes == 30) return '30 min';
    if (minutes == 60) return '1 hour';
    if (minutes == 90) return '1.5 hours';
    if (minutes == 120) return '2 hours';
    return '$minutes min';
  }

  static String _timeToDisplay(String? time) {
    if (time == null || time.isEmpty) return '--';
    final parts = time.split(':');
    if (parts.length < 2) return time;
    final h = int.tryParse(parts[0]) ?? 0;
    final m = int.tryParse(parts[1]) ?? 0;
    final hour12 = h == 0 ? 12 : (h > 12 ? h - 12 : h);
    final period = h < 12 ? 'AM' : 'PM';
    return '$hour12:${m.toString().padLeft(2, '0')} $period';
  }

  String _initials() {
    final name = vendor.vendorDisplayName;
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    if (name.length >= 2) return name.substring(0, 2).toUpperCase();
    return name.isNotEmpty ? name[0].toUpperCase() : 'V';
  }

  Widget _buildAddPhotoPlaceholder() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: Colors.grey.shade300,
          width: 1.5,
          style: BorderStyle.solid,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.add_photo_alternate_outlined,
            size: 32,
            color: Colors.grey.shade400,
          ),
          const SizedBox(height: 4),
          Text(
            'Add photo',
            style: TextStyle(
              fontSize: 11,
              color: Colors.grey.shade500,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Logout',
              style: TextStyle(
                color: Colors.red.shade700,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) onLogout();
  }

  void _showSettingsMenu(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            VendorSettingsScreen(vendor: vendor, onLogout: onLogout),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final businessName = vendor.vendorDisplayName;
    final description = (vendor.description != null &&
            vendor.description!.isNotEmpty)
        ? vendor.description!
        : 'A warm and welcoming cafe serving artisanal coffee and homemade pastries.';
    final phone = vendor.phoneNumber.isNotEmpty
        ? vendor.phoneNumber
        : '+1 (555) 123-4567';
    final email = vendor.email.isNotEmpty ? vendor.email : 'info@cozycafe.com';
    final address =
        (vendor.businessAddress != null && vendor.businessAddress!.isNotEmpty)
            ? vendor.businessAddress!
            : '123 Main Street, Downtown';
    final hoursMap = vendor.effectiveOperatingHours;
    final defaultCapacity = vendor.defaultCapacity != null
        ? '${vendor.defaultCapacity} guests'
        : '50 guests';

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        top: true,
        child: RefreshIndicator(
          color: innGreen,
          onRefresh: () async {
            final authService = AuthService();
            final updated = await authService.getCurrentUser();
            if (updated != null && onVendorUpdated != null) {
              onVendorUpdated!(updated);
            }
          },
          child: CustomScrollView(
          slivers: [
            // Profile header
            SliverToBoxAdapter(
              child: Column(
                children: [
                  Stack(
                    children: [
                      // Three-dot menu on top-right
                      Positioned(
                        top: 12,
                        right: 12,
                        child: GestureDetector(
                          onTap: () => _showSettingsMenu(context),
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade100,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.08),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Icon(
                              Icons.more_vert,
                              size: 22,
                              color: Colors.grey.shade700,
                            ),
                          ),
                        ),
                      ),
                      // Circular profile picture centered
                      Padding(
                        padding: const EdgeInsets.only(top: 40),
                        child: Center(
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                width: 120,
                                height: 120,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.white,
                                  border: Border.all(
                                    color: Colors.grey.shade200,
                                    width: 3,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.1),
                                      blurRadius: 12,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: ClipOval(
                                  child: vendor.profilePhotoUrl != null &&
                                          vendor.profilePhotoUrl!.isNotEmpty
                                      ? Image.network(
                                          vendor.profilePhotoUrl!,
                                          fit: BoxFit.cover,
                                          width: 120,
                                          height: 120,
                                          errorBuilder: (_, __, ___) =>
                                              Container(
                                            color: innGreen,
                                            alignment: Alignment.center,
                                            child: Text(
                                              _initials(),
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 40,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        )
                                      : Container(
                                          color: innGreen,
                                          alignment: Alignment.center,
                                          child: Text(
                                            _initials(),
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 40,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                ),
                              ),
                              // Camera icon for editing profile picture
                              if (onVendorUpdated != null)
                                Positioned(
                                  right: 0,
                                  bottom: 0,
                                  child: GestureDetector(
                                    onTap: () => Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => VendorProfileEditScreen(
                                          vendor: vendor,
                                          onSaved: onVendorUpdated!,
                                        ),
                                      ),
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: innGreen,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: Colors.white,
                                          width: 3,
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.camera_alt_rounded,
                                        color: Colors.white,
                                        size: 18,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  // Name and status
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      children: [
                        Text(
                          businessName,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            color: Colors.black87,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        // Description
                        Text(
                          description,
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey.shade700,
                            height: 1.5,
                          ),
                          textAlign: TextAlign.center,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (vendor.isReservable == true) ...[
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.event_available_rounded,
                                  size: 18, color: innGreen),
                              const SizedBox(width: 6),
                              Text(
                                'Reservable',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: innGreen,
                                ),
                              ),
                              if (vendor.reservationSlotMinutes != null &&
                                  vendor.reservationSlotMinutes! > 0) ...[
                                Text(
                                  ' • ${_slotLabel(vendor.reservationSlotMinutes!)} slots',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.grey.shade700,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                        const SizedBox(height: 16),
                        // Edit Profile and Share buttons
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: onVendorUpdated == null
                                    ? null
                                    : () => Navigator.of(context).push(
                                          MaterialPageRoute(
                                            builder: (_) =>
                                                VendorProfileEditScreen(
                                              vendor: vendor,
                                              onSaved: onVendorUpdated!,
                                            ),
                                          ),
                                        ),
                                icon: Icon(
                                  Icons.edit_outlined,
                                  size: 18,
                                  color: innGreen,
                                ),
                                label: Text(
                                  'Edit Profile',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: innGreen,
                                  ),
                                ),
                                style: OutlinedButton.styleFrom(
                                  side: BorderSide(color: innGreen),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) =>
                                          VendorRevenueScreen(vendor: vendor),
                                    ),
                                  );
                                },
                                icon: Icon(
                                  Icons.attach_money_rounded,
                                  size: 18,
                                  color: innGreen,
                                ),
                                label: Text(
                                  'Revenue',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: innGreen,
                                  ),
                                ),
                                style: OutlinedButton.styleFrom(
                                  side: BorderSide(color: innGreen),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            // Location, categories & price (discovery details)
            if ((vendor.venueLocation != null &&
                    vendor.venueLocation!.isNotEmpty) ||
                (vendor.partnerCategory != null &&
                    vendor.partnerCategory!.isNotEmpty) ||
                (vendor.priceRangeMin != null)) ...[
              SliverToBoxAdapter(child: SizedBox(height: 24)),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: _ProfileCard(
                    title: 'Venue details',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (vendor.venueLocation != null &&
                            vendor.venueLocation!.isNotEmpty) ...[
                          Row(
                            children: [
                              Icon(Icons.location_on_outlined,
                                  size: 20, color: innGreen),
                              const SizedBox(width: 10),
                              Text(
                                vendor.venueLocation!,
                                style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.grey.shade800),
                              ),
                            ],
                          ),
                          if ((vendor.partnerCategory != null &&
                                  vendor.partnerCategory!.isNotEmpty) ||
                              vendor.priceRangeMin != null)
                            Divider(
                                height: 20,
                                color: Colors.grey.shade300.withOpacity(0.6)),
                        ],
                        if (vendor.partnerCategory != null &&
                            vendor.partnerCategory!.isNotEmpty) ...[
                          Text(
                            'Category',
                            style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey.shade600),
                          ),
                          const SizedBox(height: 8),
                          Chip(
                            label: Text(vendor.partnerCategory!,
                                style: const TextStyle(fontSize: 12)),
                            backgroundColor: innGreen.withOpacity(0.12),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            visualDensity: VisualDensity.compact,
                          ),
                          if (vendor.priceRangeMin != null)
                            Divider(
                                height: 20,
                                color: Colors.grey.shade300.withOpacity(0.6)),
                        ],
                        if (vendor.priceRangeMin != null) ...[
                          Row(
                            children: [
                              Icon(Icons.payments_outlined,
                                  size: 20, color: innGreen),
                              const SizedBox(width: 10),
                              Text(
                                'From EGP ${vendor.priceRangeMin}${vendor.priceRangeMax != null ? ' – ${vendor.priceRangeMax}' : ''}',
                                style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.grey.shade800),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(child: SizedBox(height: 24)),
            ],
            // Place photos (carousel with max 4 photos)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: _ProfileCard(
                  title: 'Photos',
                  child: _PhotoCarousel(
                    vendor: vendor,
                    onVendorUpdated: onVendorUpdated,
                    buildAddPhotoPlaceholder: _buildAddPhotoPlaceholder,
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(child: SizedBox(height: 24)),
            // Operating Hours card
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: _ProfileCard(
                  title: 'Operating Hours',
                  child: Column(
                    children: [
                      for (final day in kWeekdayKeys) ...[
                        Row(
                          children: [
                            SizedBox(
                              width: 88,
                              child: Text(
                                kWeekdayLabels[day]!,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.grey.shade800,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                hoursMap[day]!.isOpen
                                    ? '${_timeToDisplay(hoursMap[day]!.openTime)} – ${_timeToDisplay(hoursMap[day]!.closeTime)}'
                                    : 'Closed',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: hoursMap[day]!.isOpen
                                      ? Colors.grey.shade800
                                      : Colors.grey.shade600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (day != kWeekdayKeys.last)
                          Divider(
                            height: 20,
                            color: Colors.grey.shade300.withOpacity(0.6),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(child: SizedBox(height: 24)),
            // Default Settings card
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: _ProfileCard(
                  title: 'Default Settings',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Capacity',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey.shade700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        defaultCapacity,
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey.shade800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(child: SizedBox(height: 100)),
          ],
        ),
        ),
      ),
    );
  }
}

class _PhotoCarousel extends StatefulWidget {
  final AppUser vendor;
  final void Function(AppUser)? onVendorUpdated;
  final Widget Function() buildAddPhotoPlaceholder;

  const _PhotoCarousel({
    required this.vendor,
    required this.onVendorUpdated,
    required this.buildAddPhotoPlaceholder,
  });

  @override
  State<_PhotoCarousel> createState() => _PhotoCarouselState();
}

class _PhotoCarouselState extends State<_PhotoCarousel> {
  int _currentPage = 0;
  final PageController _pageController = PageController();

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final urls = widget.vendor.placePhotoUrls ?? [];
    final maxPhotos = 4;

    // Create list of items (photos + add photo slots up to max 4)
    final items = <Widget>[];
    for (int i = 0; i < maxPhotos; i++) {
      if (i < urls.length && urls[i].isNotEmpty) {
        // Existing photo
        items.add(
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(
              urls[i],
              fit: BoxFit.cover,
              width: double.infinity,
              height: double.infinity,
              errorBuilder: (_, __, ___) => widget.buildAddPhotoPlaceholder(),
            ),
          ),
        );
      } else {
        // Add photo placeholder
        items.add(widget.buildAddPhotoPlaceholder());
      }
    }

    final totalPages = items.length;

    return Column(
      children: [
        // Carousel
        SizedBox(
          height: 200,
          child: PageView.builder(
            controller: _pageController,
            onPageChanged: (index) {
              setState(() {
                _currentPage = index;
              });
            },
            itemCount: totalPages,
            itemBuilder: (context, index) {
              return GestureDetector(
                onTap: widget.onVendorUpdated != null
                    ? () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => VendorProfileEditScreen(
                              vendor: widget.vendor,
                              onSaved: widget.onVendorUpdated!,
                            ),
                          ),
                        )
                    : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4.0),
                  child: items[index],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        // Page indicators
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(
            totalPages,
            (index) => Container(
              margin: const EdgeInsets.symmetric(horizontal: 4),
              width: _currentPage == index ? 24 : 8,
              height: 8,
              decoration: BoxDecoration(
                color: _currentPage == index ? innGreen : Colors.grey.shade300,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ProfileCard extends StatelessWidget {
  final String title;
  final Widget child;

  const _ProfileCard({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 12,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: Colors.grey.shade800,
            ),
          ),
          const SizedBox(height: 20),
          child,
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final IconData? icon;

  const _InfoRow({required this.label, required this.value, this.icon});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18, color: Colors.grey.shade600),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Colors.grey.shade800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            color: Colors.grey.shade800,
            height: 1.35,
          ),
        ),
      ],
    );
  }
}
