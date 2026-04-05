import 'package:flutter/material.dart';
import 'package:app/models/user_model.dart';
import 'package:app/user/pages/hosted_plan_detail_screen.dart';

Future<void> showHostingBlockedDialog(
  BuildContext context, {
  required AppUser user,
  required String blockingPlanId,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Finish your current plan'),
      content: const Text(
        'You can host one plan at a time. Open it from My Plans. You can start a new plan after vendors check you in for reserved activities, or once the last scheduled activity has passed.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('OK'),
        ),
        TextButton(
          onPressed: () {
            Navigator.of(ctx).pop();
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => HostedPlanDetailScreen(
                  user: user,
                  hostedPlanId: blockingPlanId,
                ),
              ),
            );
          },
          child: const Text('Open plan'),
        ),
      ],
    ),
  );
}
