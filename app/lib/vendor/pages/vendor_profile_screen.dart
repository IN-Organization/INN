import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:app/models/user_model.dart';
import 'package:app/models/operating_hours.dart';
import 'package:app/app_colors.dart';
import 'package:app/vendor/pages/vendor_profile_edit_screen.dart';
import 'package:app/vendor/pages/vendor_change_password_screen.dart';
import 'package:app/vendor/pages/vendor_settings_screen.dart';
import 'package:app/vendor/pages/vendor_settings_screen.dart';
import 'package:app/vendor/pages/vendor_settings_screen.dart';
import 'package:app/vendor/vendor_language_controller.dart';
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

  static String _weekdayLabel(BuildContext context, String key) {
    if (!VendorLanguageController.isArabic) return kWeekdayLabels[key] ?? key;
    const ar = {
      'sun': 'الأحد',
      'mon': 'الاثنين',
      'tue': 'الثلاثاء',
      'wed': 'الأربعاء',
      'thu': 'الخميس',
      'fri': 'الجمعة',
      'sat': 'السبت',
    };
    return ar[key] ?? (kWeekdayLabels[key] ?? key);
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
        ],
      ),
    );
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(vendorText(context, 'Logout', 'تسجيل الخروج')),
        content: Text(vendorText(
            context, 'Are you sure you want to logout?', 'هل تريد تسجيل الخروج؟')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(vendorText(context, 'Cancel', 'إلغاء')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              vendorText(context, 'Logout', 'تسجيل الخروج'),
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
            VendorSettingsScreen(
              vendor: vendor,
              onLogout: onLogout,
              onVendorUpdated: onVendorUpdated,
            ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = Directionality.of(context) == TextDirection.rtl ||
        VendorLanguageController.isArabic;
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
                  const SizedBox(height: 28),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Row(
                      children: [
                        Text(
                          vendorText(context, 'Profile', 'الملف الشخصي'),
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            color: Colors.black87,
                          ),
                        ),
                        const Spacer(),
                        GestureDetector(
                          onTap: () => _showSettingsMenu(context),
                          child: Icon(
                            Icons.more_vert,
                            size: 24,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Stack(
                    children: [
                      // Circular profile picture centered
                      Padding(
                        padding: const EdgeInsets.only(top: 40),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Align(
                            alignment: isArabic
                                ? Alignment.centerRight
                                : Alignment.centerLeft,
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
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  // Name and status
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      crossAxisAlignment: isArabic
                          ? CrossAxisAlignment.end
                          : CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            if (isArabic && vendor.isReservable == true)
                              _ReservableBadge(
                                reservationSlotMinutes:
                                    vendor.reservationSlotMinutes,
                              ),
                            if (isArabic && vendor.isReservable == true)
                              const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                businessName,
                                style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.black87,
                                ),
                                textAlign: isArabic
                                    ? TextAlign.right
                                    : TextAlign.left,
                              ),
                            ),
                            if (!isArabic && vendor.isReservable == true)
                              const SizedBox(width: 10),
                            if (!isArabic && vendor.isReservable == true)
                              _ReservableBadge(
                                reservationSlotMinutes:
                                    vendor.reservationSlotMinutes,
                              ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        // Description
                        Align(
                          alignment: isArabic
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Text(
                            description,
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey.shade700,
                              height: 1.5,
                            ),
                            textAlign: isArabic ? TextAlign.right : TextAlign.left,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if ((vendor.partnerCategory != null &&
                                vendor.partnerCategory!.isNotEmpty) ||
                            (vendor.priceRangeMin != null) ||
                            address.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          _VenueMetaRow(
                            category: vendor.partnerCategory,
                            location: address,
                            capacityText: defaultCapacity,
                            feesText: vendor.priceRangeMin != null
                                ? 'EGP ${vendor.priceRangeMin}${vendor.priceRangeMax != null ? ' – ${vendor.priceRangeMax}' : ''}'
                                : null,
                          ),
                        ],
                        const SizedBox(height: 44),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            // Place photos (carousel with max 4 photos)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: _ProfileCard(
                  title: vendorText(context, 'Place photos', 'صور المكان'),
                  child: _PhotoGrid(
                    vendor: vendor,
                    onVendorUpdated: onVendorUpdated,
                    buildAddPhotoPlaceholder: _buildAddPhotoPlaceholder,
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(child: SizedBox(height: 44)),
            // Operating Hours card
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: _ProfileCard(
                  title: vendorText(context, 'Operating Hours', 'ساعات العمل'),
                  child: Column(
                    children: [
                      for (final day in kWeekdayKeys) ...[
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                _weekdayLabel(context, day),
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.grey.shade800,
                                ),
                                textAlign: VendorLanguageController.isArabic
                                    ? TextAlign.right
                                    : TextAlign.left,
                              ),
                            ),
                            Expanded(
                              child: Text(
                                hoursMap[day]!.isOpen
                                    ? '${_timeToDisplay(hoursMap[day]!.openTime)} – ${_timeToDisplay(hoursMap[day]!.closeTime)}'
                                    : vendorText(context, 'Closed', 'مغلق'),
                                style: TextStyle(
                                  fontSize: 14,
                                  color: hoursMap[day]!.isOpen
                                      ? Colors.grey.shade800
                                      : Colors.grey.shade600,
                                ),
                                textAlign: VendorLanguageController.isArabic
                                    ? TextAlign.left
                                    : TextAlign.right,
                              ),
                            ),
                          ],
                        ),
                        if (day != kWeekdayKeys.last)
                          Divider(
                            height: 20,
                            color:
                                const Color(0xFFD1D1D1).withValues(alpha: 0.35),
                          ),
                      ],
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

class _PhotoGrid extends StatelessWidget {
  final AppUser vendor;
  final void Function(AppUser)? onVendorUpdated;
  final Widget Function() buildAddPhotoPlaceholder;

  const _PhotoGrid({
    required this.vendor,
    required this.onVendorUpdated,
    required this.buildAddPhotoPlaceholder,
  });

  @override
  Widget build(BuildContext context) {
    final urls = vendor.placePhotoUrls ?? [];
    final maxPhotos = 4;
    final items = <Widget>[];
    for (int i = 0; i < maxPhotos; i++) {
      if (i < urls.length && urls[i].isNotEmpty) {
        items.add(
          GestureDetector(
            onTap: onVendorUpdated != null
                ? () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => VendorProfileEditScreen(
                          vendor: vendor,
                          onSaved: onVendorUpdated!,
                        ),
                      ),
                    )
                : null,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.network(
                urls[i],
                fit: BoxFit.cover,
                width: double.infinity,
                height: double.infinity,
                errorBuilder: (_, __, ___) => buildAddPhotoPlaceholder(),
              ),
            ),
          ),
        );
      } else {
        items.add(buildAddPhotoPlaceholder());
      }
    }
    return Row(
      children: List.generate(items.length, (index) {
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: index == items.length - 1 ? 0 : 8),
            child: AspectRatio(
              aspectRatio: 1,
              child: items[index],
            ),
          ),
        );
      }),
    );
  }
}

// Hot-reload compatibility shim:
// keeps legacy symbols alive so stale widget instances can unmount cleanly.
class _PhotoCarousel extends StatefulWidget {
  const _PhotoCarousel({
    required AppUser vendor,
    required void Function(AppUser)? onVendorUpdated,
    required Widget Function() buildAddPhotoPlaceholder,
  });

  @override
  State<_PhotoCarousel> createState() => _PhotoCarouselState();
}

class _PhotoCarouselState extends State<_PhotoCarousel> {
  final PageController _pageController = PageController();

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class _ProfileCard extends StatelessWidget {
  final String title;
  final Widget child;

  const _ProfileCard({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Column(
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
        const SizedBox(height: 14),
        child,
      ],
    );
  }
}

class _DetailInfoTile extends StatelessWidget {
  final String iconAsset;
  final String text;

  const _DetailInfoTile({
    required this.iconAsset,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    final isArabic = Directionality.of(context) == TextDirection.rtl ||
        VendorLanguageController.isArabic;
    return Align(
      alignment: isArabic ? Alignment.centerRight : Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.max,
        mainAxisAlignment:
            isArabic ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isArabic) ...[
            SvgPicture.asset(
              iconAsset,
              width: 18,
              height: 18,
              colorFilter:
                  ColorFilter.mode(Colors.grey.shade600, BlendMode.srcIn),
            ),
            const SizedBox(width: 6),
          ],
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              textAlign: isArabic ? TextAlign.right : TextAlign.left,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade800,
              ),
            ),
          ),
          if (isArabic) ...[
            const SizedBox(width: 6),
            SvgPicture.asset(
              iconAsset,
              width: 18,
              height: 18,
              colorFilter:
                  ColorFilter.mode(Colors.grey.shade600, BlendMode.srcIn),
            ),
          ],
        ],
      ),
    );
  }
}

class _VenueMetaRow extends StatelessWidget {
  final String? category;
  final String? location;
  final String? capacityText;
  final String? feesText;

  const _VenueMetaRow({
    this.category,
    this.location,
    this.capacityText,
    this.feesText,
  });

  @override
  Widget build(BuildContext context) {
    final firstRow = <Widget>[];
    if (category != null && category!.trim().isNotEmpty) {
      firstRow.add(Expanded(
        child: _DetailInfoTile(
          iconAsset: 'assets/category.svg',
          text: category!.trim(),
        ),
      ));
    }
    if (location != null && location!.trim().isNotEmpty) {
      if (firstRow.isNotEmpty) firstRow.add(_metaDivider());
      firstRow.add(Expanded(
        child: _DetailInfoTile(
          iconAsset: 'assets/location.svg',
          text: location!.trim(),
        ),
      ));
    }

    final secondRow = <Widget>[];
    if (capacityText != null && capacityText!.trim().isNotEmpty) {
      secondRow.add(Expanded(
        child: _DetailInfoTile(
          iconAsset: 'assets/capacity.svg',
          text: capacityText!.trim(),
        ),
      ));
    }
    if (feesText != null && feesText!.trim().isNotEmpty) {
      if (secondRow.isNotEmpty) secondRow.add(_metaDivider());
      secondRow.add(Expanded(
        child: _DetailInfoTile(
          iconAsset: 'assets/money.svg',
          text: feesText!.trim(),
        ),
      ));
    }

    return Column(
      children: [
        if (firstRow.isNotEmpty) Row(children: firstRow),
        if (firstRow.isNotEmpty && secondRow.isNotEmpty)
          const SizedBox(height: 10),
        if (secondRow.isNotEmpty) Row(children: secondRow),
      ],
    );
  }

  Widget _metaDivider() {
    return Container(
      width: 1,
      height: 22,
      margin: const EdgeInsets.symmetric(horizontal: 10),
      color: const Color(0xFFD1D1D1).withValues(alpha: 0.45),
    );
  }
}

class _ReservableBadge extends StatelessWidget {
  final int? reservationSlotMinutes;

  const _ReservableBadge({this.reservationSlotMinutes});

  @override
  Widget build(BuildContext context) {
    final isArabic = Directionality.of(context) == TextDirection.rtl ||
        VendorLanguageController.isArabic;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!isArabic) ...[
          Icon(Icons.event_available_rounded, size: 18, color: innGreen),
          const SizedBox(width: 6),
        ],
        Text(
          vendorText(context, 'Reservable', 'قابل للحجز'),
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: innGreen,
          ),
        ),
        if (reservationSlotMinutes != null && reservationSlotMinutes! > 0)
          Text(
            ' • ${VendorProfileScreen._slotLabel(reservationSlotMinutes!)} ${vendorText(context, 'slots', 'فترات')}',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey.shade700,
            ),
          ),
        if (isArabic) ...[
          const SizedBox(width: 6),
          Icon(Icons.event_available_rounded, size: 18, color: innGreen),
        ],
      ],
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
