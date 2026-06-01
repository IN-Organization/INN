import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';

/// Profile share QR — encodes `inn:user:{uid}` for future deep links.
void showProfileQrBottomSheet(BuildContext context, AppUser user) {
  final uid = user.uid.trim();
  if (uid.isEmpty) return;

  final handle = user.username.trim();
  final displayHandle = handle.isNotEmpty
      ? (handle.startsWith('@') ? handle : '@$handle')
      : user.name.trim();
  final payload = 'inn:user:$uid';

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      final isDark = Theme.of(sheetContext).brightness == Brightness.dark;
      final bg = isDark ? const Color(0xFF1C1C1E) : Colors.white;
      final textColor =
          Theme.of(sheetContext).textTheme.bodyLarge?.color ?? Colors.black;
      final fg = isDark ? Colors.white : const Color(0xFF111111);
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
                'Your profile QR',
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
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.06)
                      : const Color(0xFFF5F5F7),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: QrImageView(
                  data: payload,
                  version: QrVersions.auto,
                  size: 200,
                  backgroundColor: Colors.transparent,
                  eyeStyle: QrEyeStyle(
                    eyeShape: QrEyeShape.square,
                    color: fg,
                  ),
                  dataModuleStyle: QrDataModuleStyle(
                    dataModuleShape: QrDataModuleShape.square,
                    color: fg,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Others can scan this to open your profile when supported.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: isDark
                      ? Colors.grey.shade500
                      : Colors.grey.shade600,
                ),
              ),
              const SizedBox(height: 20),
              TextButton.icon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: payload));
                  if (!sheetContext.mounted) return;
                  ScaffoldMessenger.of(sheetContext).showSnackBar(
                    const SnackBar(
                      content: Text('Profile link copied'),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                },
                icon: const Icon(Icons.copy_rounded, size: 18, color: innGreen),
                label: const Text(
                  'Copy link',
                  style: TextStyle(
                    color: innGreen,
                    fontWeight: FontWeight.w700,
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
