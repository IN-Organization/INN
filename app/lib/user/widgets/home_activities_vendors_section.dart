import 'package:flutter/material.dart';

import 'package:app/models/user_model.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/user/widgets/vendor_directory_widgets.dart';

/// Home tab: Activities section with the full vendor directory (same data as Activities tab).
class HomeActivitiesVendorsSection extends StatefulWidget {
  final AppUser user;

  const HomeActivitiesVendorsSection({super.key, required this.user});

  @override
  State<HomeActivitiesVendorsSection> createState() =>
      _HomeActivitiesVendorsSectionState();
}

class _HomeActivitiesVendorsSectionState
    extends State<HomeActivitiesVendorsSection> {
  List<Map<String, dynamic>> _vendors = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final skipSpinner = InnApiService.hasCachedVendorDirectoryData;
    if (!skipSpinner && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final vendorRows = await InnApiService().getAllVendorsForDirectory();
      if (!mounted) return;
      setState(() {
        _vendors = vendorRows;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final textColor = theme.textTheme.bodyLarge?.color;
    final secondaryColor =
        isDark ? Colors.grey.shade400 : Colors.grey.shade600;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Activities',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                'Browse all vendors and book directly.',
                style: TextStyle(
                  fontSize: 13,
                  color: secondaryColor,
                ),
              ),
            ],
          ),
        ),
        if (_loading && _vendors.isEmpty)
          const VendorDirectoryGridSkeleton(height: 360)
        else if (_error != null && _vendors.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Couldn\'t load vendors.',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: _load,
                  child: const Text('Retry'),
                ),
              ],
            ),
          )
        else if (_vendors.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              'No vendors yet.',
              style: TextStyle(fontSize: 14, color: secondaryColor),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            child: GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                childAspectRatio: 0.64,
              ),
              itemCount: _vendors.length,
              itemBuilder: (context, index) {
                final v = _vendors[index];
                return VendorDirectoryCell(
                  currentUser: widget.user,
                  vendorUid: vendorDirectoryUid(v),
                  name: vendorDirectoryDisplayName(v),
                  imageUrl: vendorDirectoryImageUrl(v),
                  isDark: isDark,
                  textColor: textColor ?? theme.colorScheme.onSurface,
                  secondaryColor: secondaryColor,
                );
              },
            ),
          ),
      ],
    );
  }
}
