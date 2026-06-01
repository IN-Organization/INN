import 'package:flutter/material.dart';

import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/api_client.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/user/widgets/vendor_directory_widgets.dart';

/// Home tab: Activities section with the full vendor directory (same data as Activities tab).
class HomeActivitiesVendorsSection extends StatefulWidget {
  final AppUser user;
  final VoidCallback? onSeeMore;

  const HomeActivitiesVendorsSection({
    super.key,
    required this.user,
    this.onSeeMore,
  });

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
      await ApiClient.warmupBackend();
      final vendorRows = await InnApiService().getHomeActivitiesVendors();
      if (!mounted) return;
      setState(() {
        _vendors = vendorRows;
        _loading = false;
        _error = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error =
            'Couldn\'t load activities. If the server was waking up, wait a moment and tap Retry.';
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
        const SizedBox(height: 36),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Activities',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                ),
              ),
              if (widget.onSeeMore != null)
                GestureDetector(
                  onTap: widget.onSeeMore,
                  behavior: HitTestBehavior.opaque,
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'More',
                        style: TextStyle(
                          fontSize: 15,
                          color: innGreen,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: innGreen,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        if (_loading && _vendors.isEmpty)
          const HomeActivitiesVendorStripSkeleton()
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
          HomeActivitiesVendorStrip(
            currentUser: widget.user,
            vendors: _vendors,
            isDark: isDark,
            textColor: textColor ?? theme.colorScheme.onSurface,
            secondaryColor: secondaryColor,
          ),
      ],
    );
  }
}
