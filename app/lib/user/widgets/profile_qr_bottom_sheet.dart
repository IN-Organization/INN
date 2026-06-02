import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';
import 'package:app/user/pages/profile/profile_qr_scan_screen.dart';
import 'package:app/user/utils/profile_share_link.dart';

/// Profile share sheet: QR, copy link, system share, and in-app scan.
void showProfileQrBottomSheet(
  BuildContext context,
  AppUser profileUser, {
  required AppUser viewer,
}) {
  final uid = profileUser.uid.trim();
  if (uid.isEmpty) return;

  final handle = profileUser.username.trim();
  final displayHandle = handle.isNotEmpty
      ? (handle.startsWith('@') ? handle : '@$handle')
      : profileUser.name.trim();
  final shareLink = profileShareLink(uid, username: handle);
  // Always encode deep link in QR so in-app scan resolves reliably.
  final qrPayload = profileDeepLink(uid);
  final isOwnProfile = viewer.uid.trim() == uid;

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      final isDark = Theme.of(sheetContext).brightness == Brightness.dark;
      final bg = isDark ? const Color(0xFF1C1C1E) : Colors.white;
      final textColor =
          Theme.of(sheetContext).textTheme.bodyLarge?.color ?? Colors.black;
      final bottomInset = MediaQuery.paddingOf(sheetContext).bottom;

      return Material(
        color: bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: EdgeInsets.only(bottom: 40 + bottomInset),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.2)
                      : Colors.black.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                isOwnProfile ? 'Your profile QR' : 'Profile QR',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: textColor,
                ),
              ),
              if (displayHandle.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  displayHandle,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: isDark
                        ? Colors.grey.shade400
                        : Colors.grey.shade600,
                  ),
                ),
              ],
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: QrImageView(
                  data: qrPayload,
                  version: QrVersions.auto,
                  size: 200,
                  padding: const EdgeInsets.all(8),
                  backgroundColor: Colors.white,
                  eyeStyle: const QrEyeStyle(
                    eyeShape: QrEyeShape.square,
                    color: Color(0xFF111111),
                  ),
                  dataModuleStyle: const QrDataModuleStyle(
                    dataModuleShape: QrDataModuleShape.square,
                    color: Color(0xFF111111),
                  ),
                  errorCorrectionLevel: QrErrorCorrectLevel.M,
                ),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  TextButton.icon(
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: shareLink));
                      if (!sheetContext.mounted) return;
                      ScaffoldMessenger.of(sheetContext).showSnackBar(
                        const SnackBar(
                          content: Text('Profile link copied'),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    },
                    icon: const Icon(
                      Icons.copy_rounded,
                      size: 18,
                      color: innGreen,
                    ),
                    label: const Text(
                      'Copy link',
                      style: TextStyle(
                        color: innGreen,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton.icon(
                    onPressed: () async {
                      final box = sheetContext.findRenderObject();
                      final origin = box is RenderBox
                          ? box.localToGlobal(Offset.zero) & box.size
                          : null;
                      await Share.share(
                        shareLink,
                        subject: isOwnProfile
                            ? 'My IN profile'
                            : '${profileUser.name.trim()} on IN',
                        sharePositionOrigin: origin,
                      );
                    },
                    icon: const Icon(
                      Icons.ios_share_rounded,
                      size: 18,
                      color: innGreen,
                    ),
                    label: const Text(
                      'Share',
                      style: TextStyle(
                        color: innGreen,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              TextButton.icon(
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ProfileQrScanScreen(viewer: viewer),
                    ),
                  );
                },
                icon: Icon(
                  Icons.qr_code_scanner_rounded,
                  size: 18,
                  color: isDark ? Colors.grey.shade400 : Colors.grey.shade700,
                ),
                label: Text(
                  'Scan profile QR',
                  style: TextStyle(
                    color: isDark ? Colors.grey.shade400 : Colors.grey.shade700,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
