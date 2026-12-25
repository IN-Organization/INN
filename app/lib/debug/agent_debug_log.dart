import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// Debug-mode NDJSON ingest (session 18d576). No secrets/PII in [data].
/// Guarded by [kDebugMode] so no HTTP requests are made in release builds.
void agentDebugLog(
  String location,
  String message,
  Map<String, dynamic> data, {
  String hypothesisId = '?',
  String runId = 'pre-fix',
}) {
  if (!kDebugMode) return;
  // #region agent log
  unawaited(() async {
    try {
      final client = HttpClient();
      final req = await client.postUrl(
        Uri.parse(
          'http://127.0.0.1:7826/ingest/02631bb8-6df6-4642-a489-18656b7735bc',
        ),
      );
      req.headers.set('Content-Type', 'application/json');
      req.headers.set('X-Debug-Session-Id', '18d576');
      req.write(
        jsonEncode({
          'sessionId': '18d576',
          'location': location,
          'message': message,
          'data': data,
          'hypothesisId': hypothesisId,
          'runId': runId,
          'timestamp': DateTime.now().millisecondsSinceEpoch,
        }),
      );
      await req.close();
      client.close();
    } catch (_) {}
  }());
  // #endregion
}

/// Safe prefix for ticket/scan strings (no full codes in logs).
String agentDebugCodeHint(String? raw) {
  if (raw == null || raw.isEmpty) return 'empty';
  final s = raw.trim();
  if (s.length <= 12) return s;
  return '${s.substring(0, 12)}…';
}
