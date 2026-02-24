import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/app_colors.dart';

/// Reusable profile sub-screen layout: back button, title, and body.
class ProfileScaffold extends StatelessWidget {
  final String title;
  final Widget child;
  final List<Widget>? actions;
  final Color? backgroundColor;
  final bool disableScroll;

  const ProfileScaffold({
    Key? key,
    required this.title,
    required this.child,
    this.actions,
    this.backgroundColor,
    this.disableScroll = false,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final cardBg = Theme.of(context).cardColor;

    return Scaffold(
      backgroundColor:
          backgroundColor ?? Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 35, 24, 8),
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
                        color: Colors.black,
                      ),
                    ),
                  ),
                  if (actions != null)
                    Positioned(
                      right: 0,
                      child: Row(children: actions!),
                    ),
                ],
              ),
            ),
            Expanded(
              child: disableScroll
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
                      child: child,
                    )
                  : SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
                      child: child,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
