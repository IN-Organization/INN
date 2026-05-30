import 'dart:convert';

/// One person on a public activity listing (host or accepted joiner) from GET /api/public-activities.
class PublicActivityParticipant {
  final String? userId;
  final String? profilePhotoUrl;
  final String? participantKind;
  final String? displayName;
  final String? username;

  const PublicActivityParticipant({
    this.userId,
    this.profilePhotoUrl,
    this.participantKind,
    this.displayName,
    this.username,
  });

  /// Stable key for [ValueKey] / image cache namespace (not globally unique across listings).
  String avatarIdentityKey(String listingId, int stackIndex) {
    final lid = listingId.trim();
    final uid = userId?.trim();
    if (uid != null && uid.isNotEmpty) {
      return 'pa_${lid}_u_${uid}_i$stackIndex';
    }
    final u = profilePhotoUrl?.trim();
    return 'pa_${lid}_s${stackIndex}_${u ?? 'none'}';
  }

  static String _str(Map<String, dynamic> m, List<String> keys) {
    for (final k in keys) {
      final o = m[k];
      if (o == null) continue;
      final s = o.toString().trim();
      if (s.isNotEmpty) return s;
    }
    return '';
  }

  static String? _profileUrlFromMap(Map<String, dynamic> m) {
    final direct = _str(m, [
      'profilePhotoUrl',
      'profile_photo_url',
      'profilePhotoURL',
    ]).trim();
    if (direct.isNotEmpty) return direct;
    final user = m['user'];
    if (user is Map) {
      final u = Map<String, dynamic>.from(user);
      final nested = _str(u, ['profilePhotoUrl', 'profile_photo_url']).trim();
      if (nested.isNotEmpty) return nested;
    }
    return null;
  }

  static List<String> _stringListFrom(dynamic v) {
    if (v == null) return [];
    if (v is List) {
      final out = <String>[];
      for (final e in v) {
        if (e == null) continue;
        final s = e.toString().trim();
        if (s.isNotEmpty) out.add(s);
      }
      return out;
    }
    if (v is String && v.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(v);
        if (decoded is List) return _stringListFrom(decoded);
      } catch (_) {}
    }
    return [];
  }

  static bool _sameUrl(String? a, String? b) {
    final x = a?.trim() ?? '';
    final y = b?.trim() ?? '';
    if (x.isEmpty && y.isEmpty) return true;
    return x == y;
  }

  /// Drop [profilePhotoUrl] when it matches vendor branding (card logo).
  static PublicActivityParticipant _stripVendor(
    PublicActivityParticipant p,
    Set<String> blockedUrls,
  ) {
    final u = p.profilePhotoUrl?.trim();
    if (u == null || u.isEmpty) return p;
    if (!blockedUrls.contains(u)) return p;
    return PublicActivityParticipant(
      userId: p.userId,
      profilePhotoUrl: null,
      participantKind: p.participantKind,
      displayName: p.displayName,
      username: p.username,
    );
  }

  /// Same host-first ordering as the backend `joined_participants` aggregate.
  static List<PublicActivityParticipant> fromListingMap(
    Map<String, dynamic> listing, {
    required String vendorProfileUrl,
    required String vendorCoverUrl,
  }) {
    final hostPhoto =
        _str(listing, ['hostProfilePhotoUrl', 'host_profile_photo_url']).trim();

    final blocked = <String>{
      for (final s in [vendorProfileUrl, vendorCoverUrl])
        if (s.trim().isNotEmpty) s.trim(),
    };

    dynamic raw =
        listing['joinedParticipants'] ?? listing['joined_participants'];
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        raw = jsonDecode(raw);
      } catch (_) {
        raw = <dynamic>[];
      }
    }

    var slots = <PublicActivityParticipant>[];

    if (raw is List && raw.isNotEmpty) {
      for (final e in raw) {
        if (e is! Map) continue;
        final m = Map<String, dynamic>.from(e);
        final url = _profileUrlFromMap(m);
        final uid = _str(m, ['userId', 'user_id']).trim();
        final kind =
            _str(m, ['participantKind', 'participant_kind']).trim();
        final display = _str(m, ['displayName', 'display_name']).trim();
        final uname = _str(m, ['username']).trim();
        slots.add(
          PublicActivityParticipant(
            userId: uid.isNotEmpty ? uid : null,
            profilePhotoUrl: url != null && url.isNotEmpty ? url.trim() : null,
            participantKind: kind.isNotEmpty ? kind : null,
            displayName: display.isNotEmpty ? display : null,
            username: uname.isNotEmpty ? uname : null,
          ),
        );
      }
      if (slots.isNotEmpty) {
        if (slots.first.profilePhotoUrl == null && hostPhoto.isNotEmpty) {
          slots = List<PublicActivityParticipant>.from(slots);
          final h = slots.first;
          slots[0] = PublicActivityParticipant(
            userId: h.userId,
            profilePhotoUrl: hostPhoto,
            participantKind: h.participantKind,
            displayName: h.displayName,
            username: h.username,
          );
        }
      }
    }

    if (slots.isEmpty) {
      final arr = _stringListFrom(
        listing['participantAvatarUrls'] ?? listing['participant_avatar_urls'],
      );
      if (arr.isNotEmpty) {
        final uniqueUrls = <String>[];
        final urlSeen = <String>{};
        for (final raw in arr) {
          final url = raw.trim();
          if (url.isEmpty || urlSeen.contains(url)) continue;
          urlSeen.add(url);
          uniqueUrls.add(url);
        }
        slots = [
          for (var i = 0; i < uniqueUrls.length; i++)
            PublicActivityParticipant(
              userId: null,
              profilePhotoUrl: uniqueUrls[i],
              participantKind: i == 0 ? 'host' : 'joiner',
              displayName: null,
              username: null,
            ),
        ];
        if (hostPhoto.isNotEmpty) {
          if (!_sameUrl(
            slots.isNotEmpty ? slots.first.profilePhotoUrl : null,
            hostPhoto,
          )) {
            final rest = slots
                .where((s) => !_sameUrl(s.profilePhotoUrl, hostPhoto))
                .toList();
            slots = [
              PublicActivityParticipant(
                userId: null,
                profilePhotoUrl: hostPhoto,
                participantKind: 'host',
                displayName: null,
                username: null,
              ),
              ...rest,
            ];
          }
        }
      }
    }

    if (slots.isEmpty && hostPhoto.isNotEmpty) {
      final hostDisplay =
          _str(listing, ['hostDisplayName', 'host_display_name']).trim();
      slots = [
        PublicActivityParticipant(
          userId: null,
          profilePhotoUrl: hostPhoto,
          participantKind: 'host',
          displayName: hostDisplay.isNotEmpty ? hostDisplay : 'Host',
          username: null,
        ),
      ];
    }

    slots = [
      for (final p in slots) _stripVendor(p, blocked),
    ];

    return dedupeParticipants(slots);
  }

  /// Stable identity for avatar stacks and participant lists.
  ///
  /// Prefer [userId], then [profilePhotoUrl], then host label — vendor-only hosts
  /// often have no user id but still share the same photo as another slot.
  static String identityKey(PublicActivityParticipant p) {
    final uid = p.userId?.trim();
    if (uid != null && uid.isNotEmpty) return 'u:$uid';
    final url = p.profilePhotoUrl?.trim();
    if (url != null && url.isNotEmpty) return 'p:$url';
    final kind = (p.participantKind ?? '').toLowerCase();
    if (kind == 'host') {
      final name = (p.displayName ?? p.username ?? '').trim();
      if (name.isNotEmpty) return 'host:$name';
    }
    return '';
  }

  /// Remove duplicate people from API payloads (keep first occurrence).
  static List<PublicActivityParticipant> dedupeParticipants(
    List<PublicActivityParticipant> input,
  ) {
    final seenUserIds = <String>{};
    final seenPhotos = <String>{};
    final seenKeys = <String>{};
    final out = <PublicActivityParticipant>[];

    for (final p in input) {
      final uid = p.userId?.trim();
      if (uid != null && uid.isNotEmpty) {
        if (seenUserIds.contains(uid)) continue;
        seenUserIds.add(uid);
        final url = p.profilePhotoUrl?.trim();
        if (url != null && url.isNotEmpty) seenPhotos.add(url);
        out.add(p);
        continue;
      }

      final url = p.profilePhotoUrl?.trim();
      if (url != null && url.isNotEmpty) {
        if (seenPhotos.contains(url)) continue;
        seenPhotos.add(url);
        out.add(p);
        continue;
      }

      final key = identityKey(p);
      if (key.isNotEmpty) {
        if (seenKeys.contains(key)) continue;
        seenKeys.add(key);
      }
      out.add(p);
    }
    return out;
  }
}
