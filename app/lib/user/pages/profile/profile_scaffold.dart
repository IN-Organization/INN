import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Reusable profile sub-screen layout: back button, title, and body.
class ProfileScaffold extends StatelessWidget {
  final String title;
  final Widget child;
  final List<Widget>? actions;
  final Color? backgroundColor;
  final bool disableScroll;

  /// Vertical space between the title row and the scrollable body (default matches prior 8+8 layout).
  final double gapBelowTitle;

  const ProfileScaffold({
    super.key,
    required this.title,
    required this.child,
    this.actions,
    this.backgroundColor,
    this.disableScroll = false,
    this.gapBelowTitle = 16,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;

    return Scaffold(
      backgroundColor:
          backgroundColor ?? Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(32, 35, 32, 0),
              child: Stack(
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: GestureDetector(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        Navigator.of(context).pop();
                      },
                      child: Icon(
                        Icons.chevron_left_rounded,
                        size: 32,
                        color: isDark
                            ? Colors.grey.shade400
                            : Colors.grey.shade700,
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.center,
                    child: Text(
                      title,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: textColor,
                      ),
                    ),
                  ),
                  if (actions != null)
                    Positioned(
                      right: 0,
                      top: 0,
                      bottom: 0,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: actions!,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(height: gapBelowTitle),
            Expanded(
              child: disableScroll
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(32, 0, 32, 32),
                      child: child,
                    )
                  : SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(32, 0, 32, 32),
                      child: child,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
