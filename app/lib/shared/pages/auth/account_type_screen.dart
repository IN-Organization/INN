import 'package:flutter/material.dart';
import 'package:app/app_colors.dart';

class AccountTypeScreen extends StatelessWidget {
  final VoidCallback onUserSelected;
  final VoidCallback onVendorSelected;
  final VoidCallback onNavigateToLogin;

  const AccountTypeScreen({
    Key? key,
    required this.onUserSelected,
    required this.onVendorSelected,
    required this.onNavigateToLogin,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 32),
              // INN logo
              Align(
                alignment: Alignment.centerLeft,
                child: Image.asset(
                  'assets/Logo.png',
                  width: 80,
                  height: 36,
                  fit: BoxFit.contain,
                ),
              ),
              const SizedBox(height: 48),
              // Create Account
              const Text(
                'Create Account',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Choose your account type',
                style: TextStyle(
                  fontSize: 15,
                  color: Colors.grey.shade600,
                ),
              ),
              const SizedBox(height: 48),
              // User Account Card
              _AccountTypeCard(
                icon: Icons.person_outline,
                title: 'User Account',
                description: 'Browse and book stays at various properties',
                onTap: onUserSelected,
              ),
              const SizedBox(height: 20),
              // Vendor Account Card
              _AccountTypeCard(
                icon: Icons.store_outlined,
                title: 'Vendor Account',
                description: 'List and manage your properties',
                onTap: onVendorSelected,
              ),
              const SizedBox(height: 32),
              // Already have an account
              Center(
                child: Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      "Already have an account? ",
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 14,
                      ),
                    ),
                    GestureDetector(
                      onTap: onNavigateToLogin,
                      child: const Text(
                        'Login',
                        style: TextStyle(
                          color: innGreen,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

class _AccountTypeCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final VoidCallback onTap;

  const _AccountTypeCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: const Color(0x29475467),
            width: 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: innGreen.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 32, color: innGreen),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios, color: innGreen, size: 20),
          ],
        ),
      ),
    );
  }
}
