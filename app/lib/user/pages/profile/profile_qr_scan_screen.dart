import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/user/navigation/open_user_profile.dart';
import 'package:app/user/utils/profile_share_link.dart';

/// Scan a profile QR / link and open that user's profile.
class ProfileQrScanScreen extends StatefulWidget {
  final AppUser viewer;

  const ProfileQrScanScreen({super.key, required this.viewer});

  @override
  State<ProfileQrScanScreen> createState() => _ProfileQrScanScreenState();
}

class _ProfileQrScanScreenState extends State<ProfileQrScanScreen> {
  final MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.normal,
    facing: CameraFacing.back,
  );

  bool _handling = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_handling) return;
    final code = capture.barcodes
        .map((b) => b.rawValue?.trim())
        .whereType<String>()
        .firstWhere((s) => s.isNotEmpty, orElse: () => '');
    if (code.isEmpty) return;

    _handling = true;
    HapticFeedback.mediumImpact();

    try {
      var uid = parseProfileUserIdFromSharePayload(code);
      if (uid == null) {
        final username = parseProfileUsernameFromSharePayload(code);
        if (username != null && username.isNotEmpty) {
          final api = InnApiService();
          final results = await api.searchUsers(username);
          for (final row in results) {
            if (row is! Map) continue;
            final map = Map<String, dynamic>.from(row);
            final u = (map['username'] ?? '').toString().trim().toLowerCase();
            if (u == username.toLowerCase() ||
                u == '@${username.toLowerCase()}') {
              uid = (map['uid'] ?? map['id'] ?? '').toString().trim();
              break;
            }
          }
        }
      }

      if (!mounted) return;
      if (uid == null || uid.isEmpty) {
        _handling = false;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Not a valid IN profile QR'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }

      if (uid == widget.viewer.uid) {
        if (mounted) Navigator.of(context).pop();
        return;
      }

      await UserProfileNavigation.open(
        context,
        viewer: widget.viewer,
        userId: uid,
      );
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      _handling = false;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not open profile'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Scan profile QR'),
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
          ),
          Center(
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                border: Border.all(color: innGreen, width: 2),
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
          Positioned(
            left: 24,
            right: 24,
            bottom: 32 + MediaQuery.paddingOf(context).bottom,
            child: Text(
              'Point at a profile QR from IN',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isDark ? Colors.grey.shade300 : Colors.white70,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
