import 'package:flutter/material.dart';
import 'package:app/app_colors.dart';
import 'package:app/services/auth_service.dart';

class VendorRejectedScreen extends StatelessWidget {
  const VendorRejectedScreen({super.key, this.suspended = false});

  final bool suspended;

  @override
  Widget build(BuildContext context) {
    final title = suspended ? 'Account suspended' : 'Application not approved';
    final message = suspended
        ? 'This partner account is suspended. If you think this is a mistake, contact support.'
        : "We're not able to approve your partner application at this time. "
            'You can sign out, or contact support for more information.';

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 24),
              Icon(
                suspended ? Icons.block : Icons.cancel_outlined,
                size: 64,
                color: Theme.of(context).colorScheme.error,
              ),
              const SizedBox(height: 24),
              Text(
                title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 12),
              Text(
                message,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      height: 1.4,
                    ),
              ),
              const Spacer(),
              FilledButton(
                onPressed: () => AuthService().signOut(),
                style: FilledButton.styleFrom(
                  backgroundColor: innGreen,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: const Text('Sign out'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
