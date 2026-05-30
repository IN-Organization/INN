import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';

/// Tappable Instagram handle on user profile headers.
class ProfileInstagramLink extends StatelessWidget {
  final AppUser user;
  final Color? color;

  const ProfileInstagramLink({
    super.key,
    required this.user,
    this.color,
  });

  Future<void> _open(BuildContext context) async {
    final url = user.instagramUrl?.trim();
    if (url == null || url.isEmpty) return;
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    HapticFeedback.lightImpact();
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not open Instagram'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final label = user.instagramDisplayLabel;
    if (label == null) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: GestureDetector(
        onTap: () => _open(context),
        behavior: HitTestBehavior.opaque,
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: color ?? innGreen,
          ),
        ),
      ),
    );
  }
}
