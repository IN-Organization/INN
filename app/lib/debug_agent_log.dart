import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Sends NDJSON-style payloads to the Cursor debug ingest (session 40bbf5).
/// Android **emulator** uses 10.0.2.2 to reach the host. iOS simulator / desktop use loopback.
/// Physical devices may need the dev machine LAN IP instead (logs would be empty otherwise).
String _debugIngestHost() {
  if (kIsWeb) return '127.0.0.1';
  if (defaultTargetPlatform == TargetPlatform.android) {
    return '10.0.2.2';
  }
  return '127.0.0.1';
}

void agentDebugLog({
  required String location,
  required String message,
  Map<String, Object?>? data,
  String hypothesisId = 'perf',
  String runId = 'baseline',
}) {
  final uri = Uri.parse(
    'http://${_debugIngestHost()}:7617/ingest/657e82a2-5a08-4700-bc8a-798b582f8a0a',
  );
  final body = <String, Object?>{
    'sessionId': '40bbf5',
    'location': location,
    'message': message,
    'timestamp': DateTime.now().millisecondsSinceEpoch,
    'hypothesisId': hypothesisId,
    'runId': runId,
    if (data != null) 'data': data,
  };
  http
      .post(
        uri,
        headers: const {
          'Content-Type': 'application/json',
          'X-Debug-Session-Id': '40bbf5',
        },
        body: jsonEncode(body),
      )
      .catchError((Object _) => http.Response('', 500));
}
