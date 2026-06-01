import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Backend API base URL for IN (no trailing slash).
///
/// Priority (highest first):
/// 1. `--dart-define=INN_API_URL=...` (required for Play / production builds)
/// 2. `.env` (`INN_API_URL`, for local dev)
///
/// No implicit localhost default — configure the URL explicitly.
String get kInnApiBaseUrl {
  const fromDefine = String.fromEnvironment('INN_API_URL');
  if (fromDefine.isNotEmpty) return _resolveLocalDevHost(fromDefine);

  final fromDotenv = dotenv.env['INN_API_URL']?.trim();
  if (fromDotenv != null && fromDotenv.isNotEmpty) {
    return _resolveLocalDevHost(fromDotenv);
  }

  throw StateError(
    'INN_API_URL is not set. Add it to app/.env for local dev, or pass '
    '--dart-define=INN_API_URL=https://your-api.example.com for release builds.',
  );
}

/// In debug, `127.0.0.1` / `localhost` on Android emulator → host `10.0.2.2`.
String _resolveLocalDevHost(String url) {
  if (!kDebugMode || kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
    return url;
  }
  final uri = Uri.tryParse(url);
  if (uri == null || !uri.hasScheme) return url;
  final host = uri.host.toLowerCase();
  if (host != '127.0.0.1' && host != 'localhost') return url;
  return uri.replace(host: '10.0.2.2').toString();
}

/// Origins that may send `postMessage` from `/paymob/return` (iframe) to the Flutter app.
///
/// Always includes [kInnApiBaseUrl]'s origin. Add more via `INN_PAYMOB_POST_MESSAGE_ORIGINS`
/// (comma-separated URLs) when Paymob redirects to **ngrok** while the app still calls the API
/// on `localhost` or a LAN IP — those differ from the iframe's origin.
Set<String> paymobPostMessageAllowedOrigins() {
  final out = <String>{};
  final api = Uri.tryParse(kInnApiBaseUrl);
  if (api != null && api.hasScheme && api.host.isNotEmpty) {
    out.add(api.origin);
  }
  final extra = dotenv.env['INN_PAYMOB_POST_MESSAGE_ORIGINS']?.trim() ?? '';
  if (extra.isEmpty) return out;
  for (final part in extra.split(',')) {
    final s = part.trim();
    if (s.isEmpty) continue;
    final u = Uri.tryParse(s);
    if (u != null && u.hasScheme && u.host.isNotEmpty) {
      out.add(u.origin);
    }
  }
  return out;
}
