import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Backend API base URL for IN (no trailing slash).
/// Loaded from .env (INN_API_URL) when you run the app; edit .env for device/emulator (use your PC IP).
///
/// - Same machine / desktop: http://localhost:3000
/// - Device or emulator: use your host machine's IP, e.g. http://192.168.1.9:3000
///   (Find IP: Windows → ipconfig  |  Mac/Linux → ifconfig)
String get kInnApiBaseUrl =>
    dotenv.env['INN_API_URL'] ??
    const String.fromEnvironment(
      'INN_API_URL',
      defaultValue: 'http://localhost:3000',
    );

/// API version segment used by versioned endpoints.
///
/// Keep as `v1` for now. If your backend is not yet versioned in URL paths,
/// callers can continue passing absolute `/api/...` routes.
const String kInnApiVersion = 'v1';

/// Canonical API base path for versioned routes.
String get kInnVersionedApiBasePath => '/api/$kInnApiVersion';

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
