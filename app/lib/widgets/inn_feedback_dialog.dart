import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:app/services/inn_api_service.dart';

String innFeedbackAppPlatformLabel() {
  if (kIsWeb) return 'web';
  switch (defaultTargetPlatform) {
    case TargetPlatform.iOS:
      return 'ios';
    case TargetPlatform.android:
      return 'android';
    case TargetPlatform.macOS:
      return 'macos';
    case TargetPlatform.windows:
      return 'windows';
    case TargetPlatform.linux:
      return 'linux';
    default:
      return 'unknown';
  }
}

/// Shows feedback dialog and POSTs to `/api/feedback` when signed in.
Future<void> showInnFeedbackDialog(
  BuildContext context, {
  required String source,
  String title = 'Send your feedback',
  String hintText = 'Tell us what you think about the app...',
  String cancelLabel = 'Cancel',
  String sendLabel = 'Send',
  String thanksMessage = 'Thanks! Your feedback was sent.',
}) async {
  final controller = TextEditingController();
  final rootContext = context;

  await showDialog<void>(
    context: context,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setModalState) {
          var sending = false;

          Future<void> submit() async {
            final text = controller.text.trim();
            if (text.length < 2) {
              ScaffoldMessenger.of(rootContext).showSnackBar(
                const SnackBar(content: Text('Please enter at least 2 characters.')),
              );
              return;
            }
            setModalState(() => sending = true);
            try {
              await InnApiService().submitFeedback(
                message: text,
                source: source,
                appPlatform: innFeedbackAppPlatformLabel(),
              );
              if (ctx.mounted) Navigator.of(ctx).pop();
              if (rootContext.mounted) {
                ScaffoldMessenger.of(rootContext).showSnackBar(
                  SnackBar(content: Text(thanksMessage)),
                );
              }
            } catch (e) {
              setModalState(() => sending = false);
              if (rootContext.mounted) {
                ScaffoldMessenger.of(rootContext).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Could not send feedback. Check your connection and try again.',
                    ),
                  ),
                );
              }
            }
          }

          return AlertDialog(
            title: Text(title),
            content: TextField(
              controller: controller,
              minLines: 4,
              maxLines: 8,
              enabled: !sending,
              decoration: InputDecoration(
                hintText: hintText,
                border: const OutlineInputBorder(),
              ),
            ),
            actions: [
              TextButton(
                onPressed: sending ? null : () => Navigator.of(ctx).pop(),
                child: Text(cancelLabel),
              ),
              FilledButton(
                onPressed: sending ? null : submit,
                child: sending
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(sendLabel),
              ),
            ],
          );
        },
      );
    },
  );
  controller.dispose();
}
