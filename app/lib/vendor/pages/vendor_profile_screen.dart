import 'package:flutter/material.dart';
import 'package:app/models/user_model.dart';
import 'package:app/models/operating_hours.dart';
import 'package:app/app_colors.dart';
import 'package:app/vendor/pages/vendor_profile_edit_screen.dart';
import 'package:app/vendor/pages/vendor_revenue_screen.dart';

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
        border: Border.all(color: Colors.grey.shade300, width: 1.5, style: BorderStyle.solid),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.add_photo_alternate_outlined, size: 36, color: Colors.grey.shade400),
          const SizedBox(height: 6),
          Text(
            'Add photo',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade500, fontWeight: FontWeight.w500),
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
            child: Text('Logout',
                style: TextStyle(
                    color: Colors.red.shade700, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) onLogout();
  }

  @override
  Widget build(BuildContext context) {
    final businessName = vendor.vendorDisplayName;
    final description = (vendor.description != null && vendor.description!.isNotEmpty)
        ? vendor.description!
        : 'A warm and welcoming cafe serving artisanal coffee and homemade pastries.';
    final phone = vendor.phoneNumber.isNotEmpty
        ? vendor.phoneNumber
        : '+1 (555) 123-4567';
    final email =
        vendor.email.isNotEmpty ? vendor.email : 'info@cozycafe.com';
    final address = (vendor.businessAddress != null &&
            vendor.businessAddress!.isNotEmpty)
        ? vendor.businessAddress!
        : '123 Main Street, Downtown';
    final hoursMap = vendor.effectiveOperatingHours;
    final defaultCapacity = vendor.defaultCapacity != null
        ? '${vendor.defaultCapacity} guests'
        : '50 guests';

    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      body: SafeArea(
        top: true,
        child: CustomScrollView(
          slivers: [
            // Cover + profile header
            SliverToBoxAdapter(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  // Cover block (editable: tap camera to open edit)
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
                    child: Container(
                      width: double.infinity,
                      height: 140,
                      decoration: BoxDecoration(
                        color: innGreen,
                        image: vendor.coverPhotoUrl != null && vendor.coverPhotoUrl!.isNotEmpty
                            ? DecorationImage(
                                image: NetworkImage(vendor.coverPhotoUrl!),
                                fit: BoxFit.cover,
                              )
                            : null,
                      ),
                    ),
                  ),
                  // Profile area overlapping cover
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 80, 20, 0),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        // Profile/logo (editable: tap camera to open edit)
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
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
                              child: Container(
                                width: 88,
                                height: 88,
                                decoration: BoxDecoration(
                                  color: innGreen,
                                  borderRadius: BorderRadius.circular(16),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.12),
                                      blurRadius: 12,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: vendor.profilePhotoUrl != null && vendor.profilePhotoUrl!.isNotEmpty
                                    ? ClipRRect(
                                        borderRadius: BorderRadius.circular(16),
                                        child: Image.network(
                                          vendor.profilePhotoUrl!,
                                          fit: BoxFit.cover,
                                          width: 88,
                                          height: 88,
                                          errorBuilder: (_, __, ___) => Center(
                                            child: Text(
                                              _initials(),
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 32,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ),
                                      )
                                    : Center(
                                        child: Text(
                                          _initials(),
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 32,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                              ),
                            ),
                            Positioned(
                              right: -4,
                              bottom: -4,
                              child: GestureDetector(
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
                                child: Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color: innGreen,
                                    shape: BoxShape.circle,
                                    border: Border.all(color: Colors.white, width: 2),
                                  ),
                                  child: const Icon(
                                    Icons.camera_alt_rounded,
                                    color: Colors.white,
                                    size: 16,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                businessName,
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.grey.shade800,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Vendor Account',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.grey.shade600,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Camera in circle above Edit button (right-aligned)
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Material(
                              color: Colors.white,
                              shape: const CircleBorder(),
                              elevation: 2,
                              shadowColor: Colors.black.withOpacity(0.15),
                              child: InkWell(
                                onTap: onVendorUpdated != null
                                    ? () => Navigator.of(context).push(
                                          MaterialPageRoute(
                                            builder: (_) => VendorProfileEditScreen(
                                              vendor: vendor,
                                              onSaved: onVendorUpdated!,
                                            ),
                                          ),
                                        )
                                    : () {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                            const SnackBar(content: Text('Edit profile to change cover')));
                                      },
                                customBorder: const CircleBorder(),
                                child: Container(
                                  width: 36,
                                  height: 36,
                                  alignment: Alignment.center,
                                  child: Icon(
                                    Icons.camera_alt_rounded,
                                    size: 18,
                                    color: Colors.grey.shade700,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Material(
                              color: Colors.grey.shade200,
                              borderRadius: BorderRadius.circular(10),
                              child: InkWell(
                                onTap: onVendorUpdated == null
                                    ? () {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                            const SnackBar(
                                                content: Text('Edit profile – coming soon')));
                                      }
                                    : () {
                                        Navigator.of(context).push(
                                          MaterialPageRoute(
                                            builder: (_) => VendorProfileEditScreen(
                                              vendor: vendor,
                                              onSaved: onVendorUpdated!,
                                            ),
                                          ),
                                        );
                                      },
                                borderRadius: BorderRadius.circular(10),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 10),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.edit_rounded,
                                          size: 18,
                                          color: Colors.grey.shade700),
                                      const SizedBox(width: 6),
                                      Text(
                                        'Edit',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.grey.shade800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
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
            SliverToBoxAdapter(child: SizedBox(height: 28)),
            // Business Information card
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: _ProfileCard(
                  title: 'Business Information',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _InfoRow(label: 'Business Name', value: businessName),
                      const SizedBox(height: 16),
                      _InfoRow(label: 'Description', value: description),
                      const SizedBox(height: 16),
                      _InfoRow(
                        label: 'Phone',
                        value: phone,
                        icon: Icons.phone_rounded,
                      ),
                      const SizedBox(height: 16),
                      _InfoRow(
                        label: 'Email',
                        value: email,
                        icon: Icons.email_rounded,
                      ),
                      const SizedBox(height: 16),
                      _InfoRow(
                        label: 'Address',
                        value: address,
                        icon: Icons.location_on_rounded,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(child: SizedBox(height: 24)),
            // Place photos (always 4 slots; fixed height to avoid overflow)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: _ProfileCard(
                  title: 'Photos',
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      const spacing = 10.0;
                      const rowCount = 2;
                      final cellWidth = (constraints.maxWidth - spacing) / 2;
                      final cellHeight = 130.0;
                      final gridHeight = rowCount * cellHeight + spacing;
                      final ratio = cellWidth / cellHeight;
                      return SizedBox(
                        height: gridHeight,
                        child: GridView.count(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          crossAxisCount: 2,
                          mainAxisSpacing: spacing,
                          crossAxisSpacing: spacing,
                          childAspectRatio: ratio,
                          children: List.generate(4, (i) {
                            final urls = vendor.placePhotoUrls ?? [];
                            final url = i < urls.length ? urls[i] : null;
                            final hasPhoto = url != null && url.isNotEmpty;
                            return GestureDetector(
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
                              child: hasPhoto
                                  ? ClipRRect(
                                      borderRadius: BorderRadius.circular(10),
                                      child: Image.network(
                                        url,
                                        fit: BoxFit.cover,
                                        width: double.infinity,
                                        height: double.infinity,
                                        errorBuilder: (_, __, ___) => _buildAddPhotoPlaceholder(),
                                      ),
                                    )
                                  : _buildAddPhotoPlaceholder(),
                            );
                          }),
                        ),
                      );
                    },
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
                                  color: hoursMap[day]!.isOpen ? Colors.grey.shade800 : Colors.grey.shade600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (day != kWeekdayKeys.last)
                          Divider(height: 20, color: Colors.grey.shade300.withOpacity(0.6)),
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
            SliverToBoxAdapter(child: SizedBox(height: 28)),
            // Revenue
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  shadowColor: Colors.black.withOpacity(0.04),
                  elevation: 2,
                  child: InkWell(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) =>
                              VendorRevenueScreen(vendor: vendor),
                        ),
                      );
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 14),
                      child: Row(
                        children: [
                          Icon(Icons.attach_money_rounded,
                              size: 22, color: Colors.grey.shade700),
                          const SizedBox(width: 12),
                          Text(
                            'Revenue',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey.shade800,
                            ),
                          ),
                          const Spacer(),
                          Icon(Icons.chevron_right_rounded,
                              color: Colors.grey.shade500, size: 24),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(child: SizedBox(height: 28)),
            // Change Password
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  shadowColor: Colors.black.withOpacity(0.04),
                  elevation: 2,
                  child: InkWell(
                    onTap: () {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                          content: Text('Change Password – coming soon')));
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 14),
                      child: Row(
                        children: [
                          Icon(Icons.lock_rounded,
                              size: 22, color: Colors.grey.shade700),
                          const SizedBox(width: 12),
                          Text(
                            'Change Password',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey.shade800,
                            ),
                          ),
                          const Spacer(),
                          Icon(Icons.chevron_right_rounded,
                              color: Colors.grey.shade500, size: 24),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(child: SizedBox(height: 28)),
            // Logout
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    onTap: () => _confirmLogout(context),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                          vertical: 14, horizontal: 16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border:
                            Border.all(color: Colors.red.shade700, width: 1.5),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.logout_rounded,
                              size: 22, color: Colors.red.shade700),
                          const SizedBox(width: 10),
                          Text(
                            'Logout',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Colors.red.shade700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(child: SizedBox(height: 100)),
          ],
        ),
      ),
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

  const _InfoRow({
    required this.label,
    required this.value,
    this.icon,
  });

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
