import 'package:flutter/material.dart';
import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/auth_service.dart';

class VendorPendingApprovalScreen extends StatefulWidget {
  final AppUser vendor;

  const VendorPendingApprovalScreen({super.key, required this.vendor});

  @override
  State<VendorPendingApprovalScreen> createState() =>
      _VendorPendingApprovalScreenState();
}

class _VendorPendingApprovalScreenState
    extends State<VendorPendingApprovalScreen> {
  final AuthService _authService = AuthService();
  bool _refreshing = false;

  Future<void> _checkAgain() async {
    setState(() => _refreshing = true);
    try {
      final updated = await _authService.refreshCurrentUser();
      if (!mounted) return;
      if (updated != null && updated.vendorCanUseApp) {
        // AuthWrapper stream will also emit; this helps immediate navigation if parent listens.
        return;
      }
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 24),
              Icon(Icons.pending_actions, size: 64, color: innGreen),
              const SizedBox(height: 24),
              Text(
                'Account pending approval',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 12),
              Text(
                'Thanks for signing up. Your partner account is waiting for review. '
                "You'll get full access once the team has approved you.",
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      height: 1.4,
                    ),
              ),
              const Spacer(),
              FilledButton.icon(
                onPressed: _refreshing ? null : _checkAgain,
                icon: _refreshing
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh),
                label: const Text("I've been approved — refresh"),
                style: FilledButton.styleFrom(
                  backgroundColor: innGreen,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => _authService.signOut(),
                child: const Text('Sign out'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
