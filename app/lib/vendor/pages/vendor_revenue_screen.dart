import 'package:flutter/material.dart';
import 'package:app/models/user_model.dart';
import 'package:app/app_colors.dart';

class VendorRevenueScreen extends StatelessWidget {
  final AppUser vendor;

  const VendorRevenueScreen({Key? key, required this.vendor}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.bar_chart_rounded, size: 64, color: innGreen.withOpacity(0.6)),
              const SizedBox(height: 16),
              Text(
                'Revenue',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: Colors.grey.shade800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Track earnings and analytics',
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey.shade600,
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Coming soon',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: innGreen,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
