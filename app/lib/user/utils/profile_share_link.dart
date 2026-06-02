import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Deep-link payload scanned inside the IN app (`inn:user:{uid}`).
const String kInnProfileDeepLinkPrefix = 'inn:user:';

/// Configurable HTTPS base for copy/share (no trailing slash).
/// Set `INN_PROFILE_SHARE_URL` in `.env` or `--dart-define=INN_PROFILE_SHARE_URL=...`.
String? get _profileShareBaseUrl {
  const fromDefine = String.fromEnvironment('INN_PROFILE_SHARE_URL');
  if (fromDefine.trim().isNotEmpty) {
    return fromDefine.trim().replaceAll(RegExp(r'/+$'), '');
  }
  final fromEnv = dotenv.env['INN_PROFILE_SHARE_URL']?.trim();
  if (fromEnv != null && fromEnv.isNotEmpty) {
    return fromEnv.replaceAll(RegExp(r'/+$'), '');
  }
  return null;
}

/// In-app deep link (always valid for QR scan inside IN).
String profileDeepLink(String uid) {
  final id = uid.trim();
  return '$kInnProfileDeepLinkPrefix$id';
}

/// Public URL for copy / system share. Falls back to [profileDeepLink] when unset.
String profileShareLink(String uid, {String? username}) {
  final id = uid.trim();
  if (id.isEmpty) return '';

  final base = _profileShareBaseUrl;
  if (base != null && base.isNotEmpty) {
    final handle = username?.trim();
    if (handle != null && handle.isNotEmpty) {
      final bare = handle.startsWith('@') ? handle.substring(1) : handle;
      if (bare.isNotEmpty) {
        return '$base/@$bare';
      }
    }
    return '$base/profile/$id';
  }
  return profileDeepLink(id);
}

/// QR payload: HTTPS share URL when configured, otherwise in-app deep link.
String profileQrPayload(String uid, {String? username}) {
  final share = profileShareLink(uid, username: username);
  if (share.startsWith('http://') || share.startsWith('https://')) {
    final uri = Uri.tryParse(share);
    final host = uri?.host.toLowerCase() ?? '';
    if (host.isNotEmpty &&
        host != 'localhost' &&
        host != '127.0.0.1' &&
        !host.startsWith('10.') &&
        !host.startsWith('192.168.')) {
      return share;
    }
  }
  return profileDeepLink(uid);
}

/// Resolves a scanned or pasted profile link to a Firebase/backend user id.
String? parseProfileUserIdFromSharePayload(String? raw) {
  if (raw == null) return null;
  var s = raw.trim();
  if (s.isEmpty) return null;

  final lower = s.toLowerCase();
  if (lower.startsWith(kInnProfileDeepLinkPrefix)) {
    final id = s.substring(kInnProfileDeepLinkPrefix.length).trim();
    return id.isEmpty ? null : id;
  }

  if (lower.startsWith('inn://user/')) {
    final id = s.substring('inn://user/'.length).trim();
    return id.isEmpty ? null : id;
  }

  final uri = Uri.tryParse(s);
  if (uri != null) {
    final qUid = uri.queryParameters['uid']?.trim();
    if (qUid != null && qUid.isNotEmpty) return qUid;

    final segments = uri.pathSegments.where((p) => p.isNotEmpty).toList();
    if (segments.isNotEmpty) {
      if (segments.length >= 2 &&
          (segments[segments.length - 2] == 'profile' ||
              segments[segments.length - 2] == 'u' ||
              segments[segments.length - 2] == 'user')) {
        final id = segments.last.trim();
        if (id.isNotEmpty) return id;
      }
      if (segments.length == 1 && segments.first.startsWith('@')) {
        // Username path — resolved by caller via API if needed.
        return null;
      }
    }
  }

  return null;
}

/// Username from `https://…/@handle` paths (no uid).
String? parseProfileUsernameFromSharePayload(String? raw) {
  if (raw == null) return null;
  final uri = Uri.tryParse(raw.trim());
  if (uri == null) return null;
  for (final segment in uri.pathSegments) {
    if (segment.startsWith('@') && segment.length > 1) {
      return segment.substring(1);
    }
  }
  return null;
}
