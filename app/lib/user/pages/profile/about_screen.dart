import 'package:flutter/material.dart';
import 'package:app/app_colors.dart';
import 'package:app/user/pages/profile/profile_scaffold.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final cardBg = Theme.of(context).cardColor;
    final secondaryColor = isDark ? Colors.grey.shade400 : Colors.grey.shade600;

    return ProfileScaffold(
      title: 'About INN',
      child: Column(
        children: [
          const SizedBox(height: 16),
          Center(
            child: Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: innGreen,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Center(
                child: Text(
                  'INN',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'INN',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: textColor,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Version 1.0.0',
            style: TextStyle(fontSize: 14, color: secondaryColor),
          ),
          const SizedBox(height: 28),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'INN helps you discover plans—dinners, sports, outings—and connect with people who want to do the same. Join plans created by others or host your own, and keep everything in one place.',
                  style: TextStyle(
                    fontSize: 14,
                    color: secondaryColor,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Icon(Icons.copyright_rounded, size: 16, color: secondaryColor),
                    const SizedBox(width: 6),
                    Text(
                      'INN. All rights reserved.',
                      style: TextStyle(fontSize: 13, color: secondaryColor),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
