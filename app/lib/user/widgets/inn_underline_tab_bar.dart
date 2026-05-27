import 'package:flutter/material.dart';

import 'package:app/app_colors.dart';

/// Divider under secondary tabs (#E0E0E0 @ 30% opacity).
const Color kInnTabBarDivider = Color(0xFFE0E0E0);

/// Space from tab label text to the underline / divider line.
const double kInnTabBarTextToLineGap = 16;

const double _kInnTabBarLabelTopPadding = 4;
const double _kInnTabBarFontSize = 16;
const double _kInnTabBarLineHeight = 1.2;
const double _kInnTabBarIndicatorWeight = 3;

/// Tab label area: text + 10px gap above the underline (indicator is separate).
double get _innTabLabelAreaHeight =>
    _kInnTabBarLabelTopPadding +
    _kInnTabBarFontSize * _kInnTabBarLineHeight +
    kInnTabBarTextToLineGap;

Color innTabBarDividerColor({bool isDark = false}) {
  if (isDark) return innDarkDivider(0.5);
  return kInnTabBarDivider.withOpacity(0.3);
}

/// Two-tab bar: teal label + underline on selected, gray label + light divider.
class InnUnderlineTabBar extends StatelessWidget {
  final TabController controller;
  final List<String> tabLabels;
  final bool isDark;
  final EdgeInsetsGeometry padding;

  const InnUnderlineTabBar({
    super.key,
    required this.controller,
    required this.tabLabels,
    this.isDark = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 24),
  });

  @override
  Widget build(BuildContext context) {
    final unselectedColor =
        isDark ? Colors.grey.shade400 : const Color(0xFF9E9E9E);

    return Padding(
      padding: padding,
      child: TabBar(
        controller: controller,
        tabAlignment: TabAlignment.fill,
        indicatorColor: innGreen,
        indicatorWeight: _kInnTabBarIndicatorWeight,
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: innTabBarDividerColor(isDark: isDark),
        dividerHeight: 1,
        splashFactory: NoSplash.splashFactory,
        overlayColor: WidgetStateProperty.all(Colors.transparent),
        labelColor: innGreen,
        unselectedLabelColor: unselectedColor,
        labelStyle: const TextStyle(
          fontSize: _kInnTabBarFontSize,
          fontWeight: FontWeight.w600,
          height: _kInnTabBarLineHeight,
        ),
        unselectedLabelStyle: const TextStyle(
          fontSize: _kInnTabBarFontSize,
          fontWeight: FontWeight.w500,
          height: _kInnTabBarLineHeight,
        ),
        labelPadding: EdgeInsets.zero,
        tabs: [
          for (final label in tabLabels)
            Tab(
              height: _innTabLabelAreaHeight,
              child: Padding(
                padding: const EdgeInsets.only(
                  top: _kInnTabBarLabelTopPadding,
                  bottom: kInnTabBarTextToLineGap,
                ),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: Text(label),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
