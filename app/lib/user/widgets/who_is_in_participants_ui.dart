import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'package:app/app_colors.dart';
import 'package:app/formatting/price_display.dart';
import 'package:app/models/public_activity_participant.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/api_client.dart';
import 'package:app/services/friend_service.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/user/navigation/open_user_profile.dart';
import 'package:app/user/widgets/split_payment_section.dart';
import 'package:app/widgets/inn_profile_photo.dart';

/// Max avatars in the horizontal stack; extra count shown as +N.
const int kWhoIsInMaxStack = 4;

/// Stacked circles (diameter × diameter px).
const double _kAvatarD = 48;
const double _kOverlap = 34;

/// Load split shares in Who’s-in dialog; [hostCanMarkPaid] enables Paid / Mark paid.
class WhoIsInSplitDialogConfig {
  final SplitPaymentEntityKind kind;
  final String entityId;
  final bool hostCanMarkPaid;

  const WhoIsInSplitDialogConfig({
    required this.kind,
    required this.entityId,
    required this.hostCanMarkPaid,
  });
}

class WhoIsInSplitPayerInfo {
  final String requestId;
  final double shareEgp;
  final bool isPaid;

  const WhoIsInSplitPayerInfo({
    required this.requestId,
    required this.shareEgp,
    required this.isPaid,
  });
}

double _whoIsInReadAmount(dynamic v) {
  if (v == null) return 0;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString().replaceAll(',', '')) ?? 0;
}

WhoIsInSplitPayerInfo? _whoIsInParseSplitRequest(Map<String, dynamic> r) {
  final id = (r['id'] ?? '').toString();
  if (id.isEmpty) return null;
  final share = _whoIsInReadAmount(r['shareAmount'] ?? r['share_amount']);
  final st = (r['status'] ?? 'unpaid').toString().toLowerCase();
  return WhoIsInSplitPayerInfo(
    requestId: id,
    shareEgp: share,
    isPaid: st == 'paid',
  );
}

/// Black IN wordmark on disk (same as plan ticket branding).
const String _kWhoIsInGlyphLogoAsset = 'assets/logo=black.svg';

/// Corner glyph on the avatar (replaces Host / In / Out text badges).
enum WhoIsInPresenceOverlay {
  /// Green circle with white IN logo — host, accepted, approved.
  inCheck,
  /// Red circle with X — declined.
  outX,
  /// No overlay — e.g. pending.
  neutral,
}

class _WhoIsInPresenceGlyph extends StatelessWidget {
  final WhoIsInPresenceOverlay overlay;
  final bool isDark;

  const _WhoIsInPresenceGlyph({
    required this.overlay,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    if (overlay == WhoIsInPresenceOverlay.neutral) {
      return const SizedBox.shrink();
    }
    const double d = 22;
    final ring = isDark ? const Color(0xFF1C1C1E) : Colors.white;
    if (overlay == WhoIsInPresenceOverlay.outX) {
      final red = Colors.red.shade600;
      return Container(
        width: d,
        height: d,
        decoration: BoxDecoration(
          color: ring,
          shape: BoxShape.circle,
          border: Border.all(color: red, width: 2),
        ),
        alignment: Alignment.center,
        child: Icon(Icons.close_rounded, size: 12, color: red),
      );
    }
    return Container(
      width: d,
      height: d,
      decoration: const BoxDecoration(
        color: innGreen,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(4),
      child: SvgPicture.asset(
        _kWhoIsInGlyphLogoAsset,
        height: 10,
        fit: BoxFit.contain,
        alignment: Alignment.center,
        colorFilter: const ColorFilter.mode(
          Colors.white,
          BlendMode.srcIn,
        ),
        placeholderBuilder: (_) => const SizedBox(
          width: 10,
          height: 10,
        ),
      ),
    );
  }
}

/// Plan / invite sheet: one person row (loads profile by uid).
class WhoIsInPersonRow extends StatelessWidget {
  final String uid;
  final FriendService friendService;
  final String currentUserUid;
  final WhoIsInPresenceOverlay overlay;
  final bool isDark;
  final Color textColor;
  final Color sub;
  final WhoIsInSplitPayerInfo? split;
  final Future<void> Function()? onHostPaidToggle;
  final AppUser? viewer;
  final BuildContext? profileHostContext;

  const WhoIsInPersonRow({
    super.key,
    required this.uid,
    required this.friendService,
    required this.currentUserUid,
    required this.overlay,
    required this.isDark,
    required this.textColor,
    required this.sub,
    this.split,
    this.onHostPaidToggle,
    this.viewer,
    this.profileHostContext,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AppUser?>(
      future: friendService.getUserByUidMemo(uid),
      builder: (context, snap) {
        final u = snap.data;
        final name =
            u != null && u.name.isNotEmpty ? u.name : (u?.username ?? 'Unknown');
        final username = u?.username ?? '';
        final isYou = uid == currentUserUid;
        final showMoney =
            split != null && split!.shareEgp > 0;
        final canOpenProfile =
            uid.isNotEmpty && viewer != null && profileHostContext != null;

        Widget rowContent = Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 48,
                height: 48,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    InnProfilePhoto(
                      profilePhotoUrl: u?.profilePhotoUrl,
                      radius: 24,
                    ),
                    if (overlay != WhoIsInPresenceOverlay.neutral)
                      Positioned(
                        right: -2,
                        bottom: -2,
                        child: _WhoIsInPresenceGlyph(
                          overlay: overlay,
                          isDark: isDark,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (showMoney) ...[
                      Text.rich(
                        TextSpan(
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: textColor,
                          ),
                          children: [
                            TextSpan(text: name),
                            if (isYou)
                              TextSpan(
                                text: ' (you)',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: sub,
                                ),
                              ),
                          ],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        formatPriceEgp(split!.shareEgp),
                        style: TextStyle(fontSize: 13, color: sub),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ] else ...[
                      Text.rich(
                        TextSpan(
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: textColor,
                          ),
                          children: [
                            TextSpan(text: name),
                            if (isYou)
                              TextSpan(
                                text: ' (you)',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: sub,
                                ),
                              ),
                          ],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (username.isNotEmpty && username != name)
                        Text(
                          username.startsWith('@')
                              ? username.substring(1)
                              : username,
                          style: TextStyle(fontSize: 13, color: sub),
                        ),
                    ],
                  ],
                ),
              ),
              if (onHostPaidToggle != null && split != null)
                TextButton(
                  onPressed: () async {
                    await onHostPaidToggle!();
                  },
                  style: TextButton.styleFrom(
                    foregroundColor:
                        split!.isPaid ? sub : innGreen,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                  ),
                  child: Text(split!.isPaid ? 'Paid' : 'Mark paid'),
                ),
            ],
          ),
        );

        if (!canOpenProfile) return rowContent;

        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              UserProfileNavigation.openFromOverlay(
                context,
                hostContext: profileHostContext!,
                viewer: viewer!,
                userId: uid,
                profileUser: u,
              );
            },
            borderRadius: BorderRadius.circular(12),
            child: rowContent,
          ),
        );
      },
    );
  }
}

/// Public activity sheet row (data already on participant).
class WhoIsInActivityPersonRow extends StatelessWidget {
  final PublicActivityParticipant participant;
  final String listingId;
  final int rowIndex;
  final Color textColor;
  final Color sub;
  final WhoIsInPresenceOverlay overlay;
  final bool isDark;
  final String? currentUserUid;
  final WhoIsInSplitPayerInfo? split;
  final Future<void> Function()? onHostPaidToggle;
  final AppUser? viewer;
  final BuildContext? profileHostContext;
  final double bottomGap;
  final bool profileOpensFromOverlay;

  const WhoIsInActivityPersonRow({
    super.key,
    required this.participant,
    required this.listingId,
    required this.rowIndex,
    required this.textColor,
    required this.sub,
    required this.overlay,
    required this.isDark,
    this.currentUserUid,
    this.split,
    this.onHostPaidToggle,
    this.viewer,
    this.profileHostContext,
    this.bottomGap = 20,
    this.profileOpensFromOverlay = true,
  });

  String _primaryLine() {
    final d = participant.displayName?.trim() ?? '';
    if (d.isNotEmpty) return d;
    final u = participant.username?.trim() ?? '';
    if (u.isNotEmpty) return u;
    return 'Member';
  }

  String _usernameLabel() {
    final raw = participant.username?.trim() ?? '';
    if (raw.isEmpty) return '';
    return raw.startsWith('@') ? raw.substring(1) : raw;
  }

  @override
  Widget build(BuildContext context) {
    final usernameLabel = _usernameLabel();
    final avatarKey = participant.avatarIdentityKey(listingId, rowIndex);
    final uid = participant.userId?.trim() ?? '';
    final isYou =
        currentUserUid != null && uid.isNotEmpty && uid == currentUserUid;
    final displayName = _primaryLine();
    final showMoney = split != null && split!.shareEgp > 0;
    final canOpenProfile =
        uid.isNotEmpty && viewer != null && profileHostContext != null;

    Widget rowContent = Padding(
      padding: EdgeInsets.only(bottom: bottomGap),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 48,
            height: 48,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                InnProfilePhoto(
                  key: ValueKey<String>('sheet_$avatarKey'),
                  cacheNamespace: avatarKey,
                  profilePhotoUrl: participant.profilePhotoUrl,
                  radius: 24,
                ),
                if (overlay != WhoIsInPresenceOverlay.neutral)
                  Positioned(
                    right: -2,
                    bottom: -2,
                    child: _WhoIsInPresenceGlyph(
                      overlay: overlay,
                      isDark: isDark,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (showMoney) ...[
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: displayName,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: textColor,
                          ),
                        ),
                        if (isYou)
                          TextSpan(
                            text: ' (you)',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: sub,
                            ),
                          ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    formatPriceEgp(split!.shareEgp),
                    style: TextStyle(fontSize: 13, color: sub),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ] else ...[
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: displayName,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: textColor,
                          ),
                        ),
                        if (isYou)
                          TextSpan(
                            text: ' (you)',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: sub,
                            ),
                          ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (usernameLabel.isNotEmpty)
                    Text(
                      usernameLabel,
                      style: TextStyle(fontSize: 13, color: sub),
                    ),
                ],
              ],
            ),
          ),
          if (onHostPaidToggle != null && split != null)
            TextButton(
              onPressed: () async {
                await onHostPaidToggle!();
              },
              style: TextButton.styleFrom(
                foregroundColor: split!.isPaid ? sub : innGreen,
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 4,
                ),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
              ),
              child: Text(split!.isPaid ? 'Paid' : 'Mark paid'),
            ),
        ],
      ),
    );

    if (!canOpenProfile) return rowContent;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          final host = profileHostContext ?? context;
          if (profileOpensFromOverlay) {
            UserProfileNavigation.openFromOverlay(
              context,
              hostContext: host,
              viewer: viewer!,
              userId: uid,
              participant: participant,
            );
          } else {
            UserProfileNavigation.open(
              host,
              viewer: viewer!,
              userId: uid,
              participant: participant,
            );
          }
        },
        borderRadius: BorderRadius.circular(12),
        child: rowContent,
      ),
    );
  }
}

/// Sheet entry for plan (uid + corner overlay on avatar).
class WhoIsInPlanSheetEntry {
  final String uid;
  final WhoIsInPresenceOverlay overlay;

  const WhoIsInPlanSheetEntry({
    required this.uid,
    required this.overlay,
  });
}

class WhoIsInOverlappingAvatarStack extends StatelessWidget {
  final bool isDark;
  final List<String?> photoUrls;
  final List<String> cacheNamespaces;
  final int totalCount;

  const WhoIsInOverlappingAvatarStack({
    super.key,
    required this.isDark,
    required this.photoUrls,
    required this.cacheNamespaces,
    required this.totalCount,
  });

  @override
  Widget build(BuildContext context) {
    if (photoUrls.isEmpty) return const SizedBox.shrink();

    final ring = isDark ? const Color(0xFF1C1C1E) : Colors.white;
    final show = math.min(kWhoIsInMaxStack, photoUrls.length);
    final extra = totalCount > kWhoIsInMaxStack ? totalCount - kWhoIsInMaxStack : 0;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: _kAvatarD,
          width: (show - 1) * _kOverlap + _kAvatarD,
          child: Stack(
            clipBehavior: Clip.none,
            children: List.generate(show, (i) {
              final url = i < photoUrls.length ? photoUrls[i] : null;
              final ns =
                  i < cacheNamespaces.length ? cacheNamespaces[i] : 'wi_$i';
              return Positioned(
                left: i * _kOverlap,
                child: Container(
                  width: _kAvatarD,
                  height: _kAvatarD,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: ring, width: 2),
                  ),
                  child: InnProfilePhoto(
                    cacheNamespace: ns,
                    profilePhotoUrl: url,
                    radius: _kAvatarD / 2,
                  ),
                ),
              );
            }),
          ),
        ),
        if (extra > 0) ...[
          const SizedBox(width: 6),
          Text(
            '+$extra',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
            ),
          ),
        ],
      ],
    );
  }
}

/// Loads [uids] photos then shows overlap stack. Tappable.
class WhoIsInPlanAvatarStrip extends StatelessWidget {
  final List<String> stackUids;
  final int totalParticipantCount;
  final VoidCallback onTap;
  final FriendService friendService;
  final bool isDark;

  const WhoIsInPlanAvatarStrip({
    super.key,
    required this.stackUids,
    required this.totalParticipantCount,
    required this.onTap,
    required this.friendService,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    if (stackUids.isEmpty) return const SizedBox.shrink();

    return FutureBuilder<List<AppUser?>>(
      future: Future.wait(
        stackUids.map(friendService.getUserByUidMemo),
      ),
      builder: (context, snap) {
        final users = snap.data;
        if (users == null) {
          return const SizedBox(
            height: _kAvatarD,
            width: _kAvatarD,
            child: Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2, color: innGreen),
              ),
            ),
          );
        }
        final urls = users.map((u) => u?.profilePhotoUrl).toList();
        final ns = <String>[
          for (var i = 0; i < stackUids.length; i++)
            'hosted_plan_stack:${stackUids[i]}:$i',
        ];
        return InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: WhoIsInOverlappingAvatarStack(
              isDark: isDark,
              photoUrls: urls,
              cacheNamespaces: ns,
              totalCount: totalParticipantCount,
            ),
          ),
        );
      },
    );
  }
}

class _PlanWhoIsInDialogBody extends StatefulWidget {
  final String title;
  final List<WhoIsInPlanSheetEntry> entries;
  final FriendService friendService;
  final String currentUserUid;
  final bool isDark;
  final Color textColor;
  final Color sub;
  final WhoIsInSplitDialogConfig? splitConfig;
  final AppUser viewer;
  final BuildContext profileHostContext;

  const _PlanWhoIsInDialogBody({
    required this.title,
    required this.entries,
    required this.friendService,
    required this.currentUserUid,
    required this.isDark,
    required this.textColor,
    required this.sub,
    required this.viewer,
    required this.profileHostContext,
    this.splitConfig,
  });

  @override
  State<_PlanWhoIsInDialogBody> createState() => _PlanWhoIsInDialogBodyState();
}

class _PlanWhoIsInDialogBodyState extends State<_PlanWhoIsInDialogBody> {
  final InnApiService _api = InnApiService();
  Map<String, WhoIsInSplitPayerInfo> _splitByUid = {};
  bool _splitLoading = false;

  @override
  void initState() {
    super.initState();
    if (widget.splitConfig != null) {
      _reloadSplit();
    }
  }

  Future<void> _reloadSplit() async {
    final c = widget.splitConfig;
    if (c == null) return;
    setState(() => _splitLoading = true);
    try {
      final m = await _api.getPlanSplitPayments(c.entityId);
      if (!mounted) return;
      final next = <String, WhoIsInSplitPayerInfo>{};
      final reqs = m['requests'];
      if (reqs is List) {
        for (final raw in reqs) {
          if (raw is Map) {
            final r = Map<String, dynamic>.from(raw);
            final uid =
                (r['payerUserId'] ?? r['payer_user_id'] ?? '').toString().trim();
            final info = _whoIsInParseSplitRequest(r);
            if (uid.isNotEmpty && info != null) next[uid] = info;
          }
        }
      }
      setState(() {
        _splitByUid = next;
        _splitLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _splitLoading = false);
    }
  }

  Future<void> _togglePaid(String requestId, bool paid) async {
    try {
      await _api.patchSplitPaymentRequest(
        requestId,
        status: paid ? 'paid' : 'unpaid',
      );
      await _reloadSplit();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(paid ? 'Marked as paid.' : 'Marked as unpaid.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toUserMessage()),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  WhoIsInSplitPayerInfo? _splitFor(String uid) => _splitByUid[uid];

  List<Widget> _planRows() {
    final entries = widget.entries;
    final inned =
        entries.where((e) => e.overlay != WhoIsInPresenceOverlay.outX).toList();
    final outs =
        entries.where((e) => e.overlay == WhoIsInPresenceOverlay.outX).toList();
    final host = widget.splitConfig?.hostCanMarkPaid == true;

    Widget rowFor(WhoIsInPlanSheetEntry e) {
      return WhoIsInPersonRow(
        uid: e.uid,
        friendService: widget.friendService,
        currentUserUid: widget.currentUserUid,
        overlay: e.overlay,
        isDark: widget.isDark,
        textColor: widget.textColor,
        sub: widget.sub,
        split: _splitFor(e.uid),
        viewer: widget.viewer,
        profileHostContext: widget.profileHostContext,
        onHostPaidToggle: host && _splitFor(e.uid) != null
            ? () async {
                final cur = _splitFor(e.uid);
                if (cur == null) return;
                await _togglePaid(cur.requestId, !cur.isPaid);
              }
            : null,
      );
    }

    return [
      for (final e in inned) rowFor(e),
      if (outs.isNotEmpty && inned.isNotEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Divider(
            height: 1,
            thickness: 1,
            color: widget.sub.withValues(alpha: 0.22),
          ),
        ),
      for (final e in outs) rowFor(e),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 400),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    widget.title,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: widget.textColor,
                      height: 1.2,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close, size: 20, color: widget.sub),
                  style: IconButton.styleFrom(
                    padding: const EdgeInsets.all(4),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            if (widget.splitConfig != null && _splitLoading)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: LinearProgressIndicator(
                  minHeight: 2,
                  color: innGreen,
                  backgroundColor: innGreen.withValues(alpha: 0.12),
                ),
              ),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: mq.size.height * 0.72,
              ),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: _planRows(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

void showPlanWhoIsInDialog(
  BuildContext context, {
  required String title,
  required List<WhoIsInPlanSheetEntry> entries,
  required FriendService friendService,
  required AppUser viewer,
  required bool isDark,
  required Color textColor,
  required Color sub,
  WhoIsInSplitDialogConfig? splitConfig,
}) {
  showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) {
      final cs = Theme.of(ctx).colorScheme;
      final useWhiteBg = !isDark;
      return Dialog(
        backgroundColor: useWhiteBg ? Colors.white : cs.surface,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: _PlanWhoIsInDialogBody(
          title: title,
          entries: entries,
          friendService: friendService,
          currentUserUid: viewer.uid,
          isDark: isDark,
          textColor: textColor,
          sub: sub,
          viewer: viewer,
          profileHostContext: context,
          splitConfig: splitConfig,
        ),
      );
    },
  );
}

class _ActivityWhoIsInDialogBody extends StatefulWidget {
  final String title;
  final String listingId;
  final List<PublicActivityParticipant> participants;
  final String? currentUserUid;
  final Color textColor;
  final Color sub;
  final WhoIsInSplitDialogConfig? splitConfig;
  final AppUser viewer;
  final BuildContext profileHostContext;

  const _ActivityWhoIsInDialogBody({
    required this.title,
    required this.listingId,
    required this.participants,
    required this.currentUserUid,
    required this.textColor,
    required this.sub,
    required this.viewer,
    required this.profileHostContext,
    this.splitConfig,
  });

  @override
  State<_ActivityWhoIsInDialogBody> createState() =>
      _ActivityWhoIsInDialogBodyState();
}

class _ActivityWhoIsInDialogBodyState extends State<_ActivityWhoIsInDialogBody> {
  final InnApiService _api = InnApiService();
  Map<String, WhoIsInSplitPayerInfo> _splitByUid = {};
  bool _splitLoading = false;

  @override
  void initState() {
    super.initState();
    if (widget.splitConfig != null) {
      _reloadSplit();
    }
  }

  Future<void> _reloadSplit() async {
    final c = widget.splitConfig;
    if (c == null) return;
    setState(() => _splitLoading = true);
    try {
      final m = await _api.getPublicActivitySplitPayments(c.entityId);
      if (!mounted) return;
      final next = <String, WhoIsInSplitPayerInfo>{};
      final reqs = m['requests'];
      if (reqs is List) {
        for (final raw in reqs) {
          if (raw is Map) {
            final r = Map<String, dynamic>.from(raw);
            final uid =
                (r['payerUserId'] ?? r['payer_user_id'] ?? '').toString().trim();
            final info = _whoIsInParseSplitRequest(r);
            if (uid.isNotEmpty && info != null) next[uid] = info;
          }
        }
      }
      setState(() {
        _splitByUid = next;
        _splitLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _splitLoading = false);
    }
  }

  Future<void> _togglePaid(String requestId, bool paid) async {
    try {
      await _api.patchSplitPaymentRequest(
        requestId,
        status: paid ? 'paid' : 'unpaid',
      );
      await _reloadSplit();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(paid ? 'Marked as paid.' : 'Marked as unpaid.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toUserMessage()),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Widget _activityRow(int i, bool actDark, bool host) {
    final p = widget.participants[i];
    final uid = p.userId?.trim() ?? '';
    final sp = uid.isNotEmpty ? _splitByUid[uid] : null;
    return WhoIsInActivityPersonRow(
      participant: p,
      listingId: widget.listingId,
      rowIndex: i,
      textColor: widget.textColor,
      sub: widget.sub,
      overlay: WhoIsInPresenceOverlay.inCheck,
      isDark: actDark,
      currentUserUid: widget.currentUserUid,
      split: sp,
      viewer: widget.viewer,
      profileHostContext: widget.profileHostContext,
      onHostPaidToggle: host && sp != null
          ? () async {
              final cur = _splitByUid[uid];
              if (cur == null) return;
              await _togglePaid(cur.requestId, !cur.isPaid);
            }
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final actDark = Theme.of(context).brightness == Brightness.dark;
    final host = widget.splitConfig?.hostCanMarkPaid == true;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 400),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    widget.title,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: widget.textColor,
                      height: 1.2,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close, size: 20, color: widget.sub),
                  style: IconButton.styleFrom(
                    padding: const EdgeInsets.all(4),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            if (widget.splitConfig != null && _splitLoading)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: LinearProgressIndicator(
                  minHeight: 2,
                  color: innGreen,
                  backgroundColor: innGreen.withValues(alpha: 0.12),
                ),
              ),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: mq.size.height * 0.72,
              ),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < widget.participants.length; i++)
                      _activityRow(i, actDark, host),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

void showActivityWhoIsInDialog(
  BuildContext context, {
  required String title,
  required String listingId,
  required List<PublicActivityParticipant> participants,
  required AppUser viewer,
  required Color textColor,
  required Color sub,
  WhoIsInSplitDialogConfig? splitConfig,
}) {
  showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) {
      final cs = Theme.of(ctx).colorScheme;
      final isLight = Theme.of(ctx).brightness == Brightness.light;
      return Dialog(
        backgroundColor: isLight ? Colors.white : cs.surface,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: _ActivityWhoIsInDialogBody(
          title: title,
          listingId: listingId,
          participants: participants,
          currentUserUid: viewer.uid,
          textColor: textColor,
          sub: sub,
          viewer: viewer,
          profileHostContext: context,
          splitConfig: splitConfig,
        ),
      );
    },
  );
}

/// Host credit under the schedule on public activity detail.
class PublicActivityHostedByRow extends StatelessWidget {
  final PublicActivityParticipant host;
  final String hostLabel;
  final String listingId;
  final Color textColor;
  final Color sub;
  final AppUser viewer;
  final BuildContext profileHostContext;

  const PublicActivityHostedByRow({
    super.key,
    required this.host,
    required this.hostLabel,
    required this.listingId,
    required this.textColor,
    required this.sub,
    required this.viewer,
    required this.profileHostContext,
  });

  static const double _avatarSize = 28;

  @override
  Widget build(BuildContext context) {
    final uid = host.userId?.trim() ?? '';
    final avatarKey = host.avatarIdentityKey(listingId, 0);
    final canOpenProfile = uid.isNotEmpty;

    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'by',
          style: TextStyle(
            fontSize: 13,
            height: 1.25,
            color: sub,
            fontWeight: FontWeight.w400,
          ),
        ),
        const SizedBox(width: 8),
        InnProfilePhoto(
          key: ValueKey<String>(avatarKey),
          cacheNamespace: avatarKey,
          profilePhotoUrl: host.profilePhotoUrl,
          radius: _avatarSize / 2,
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            hostLabel,
            style: TextStyle(
              fontSize: 14,
              height: 1.25,
              color: textColor,
              fontWeight: FontWeight.w500,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );

    if (!canOpenProfile) return row;

    return InkWell(
      onTap: () {
        UserProfileNavigation.open(
          profileHostContext,
          viewer: viewer,
          participant: host,
        );
      },
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: row,
      ),
    );
  }
}

/// Activity detail: joined members + host join requests in one vertical list.
class PublicActivityPeopleList extends StatelessWidget {
  final List<PublicActivityParticipant> joined;
  final List<Map<String, dynamic>> joinRequests;
  final String listingId;
  final bool isDark;
  final Color textColor;
  final Color sub;
  final AppUser viewer;
  final BuildContext profileHostContext;
  final Set<String> actingRequestIds;
  final void Function(String requestId, String status)? onJoinDecision;
  final bool showViewerWhenEmpty;

  const PublicActivityPeopleList({
    super.key,
    required this.joined,
    this.joinRequests = const [],
    required this.listingId,
    required this.isDark,
    required this.textColor,
    required this.sub,
    required this.viewer,
    required this.profileHostContext,
    this.actingRequestIds = const {},
    this.onJoinDecision,
    this.showViewerWhenEmpty = true,
  });

  static String _str(Map<String, dynamic> m, List<String> keys) {
    for (final k in keys) {
      final o = m[k];
      if (o == null) continue;
      final s = o.toString().trim();
      if (s.isNotEmpty) return s;
    }
    return '';
  }

  List<Map<String, dynamic>> _extraJoinRequests(Set<String> joinedUserIds) {
    final out = <Map<String, dynamic>>[];
    for (final r in joinRequests) {
      final uid = _str(r, [
        'requesterUid',
        'requester_uid',
        'userId',
        'user_id',
      ]);
      final status = _str(r, ['status']).toLowerCase();
      final accepted = status == 'accepted' || status == 'approved';
      if (uid.isNotEmpty && joinedUserIds.contains(uid) && accepted) {
        continue;
      }
      out.add(r);
    }
    return out;
  }

  static PublicActivityParticipant _viewerParticipant(AppUser viewer) {
    final name = viewer.name.trim();
    final username = viewer.username.trim();
    return PublicActivityParticipant(
      userId: viewer.uid,
      profilePhotoUrl: viewer.profilePhotoUrl,
      participantKind: 'host',
      displayName: name.isNotEmpty
          ? name
          : (username.isNotEmpty ? username : 'Member'),
      username: username.isNotEmpty ? username : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final joinedUserIds = {
      for (final p in joined)
        if ((p.userId?.trim() ?? '').isNotEmpty) p.userId!.trim(),
    };
    final extras = onJoinDecision != null
        ? _extraJoinRequests(joinedUserIds)
        : const <Map<String, dynamic>>[];

    var members = joined;
    if (members.isEmpty && extras.isEmpty && showViewerWhenEmpty) {
      members = [_viewerParticipant(viewer)];
    }

    final totalRows = members.length + extras.length;

    var rowIndex = 0;
    final children = <Widget>[];

    for (var i = 0; i < members.length; i++) {
      final isLast = rowIndex == totalRows - 1;
      children.add(
        WhoIsInActivityPersonRow(
          participant: members[i],
          listingId: listingId,
          rowIndex: rowIndex,
          textColor: textColor,
          sub: sub,
          overlay: WhoIsInPresenceOverlay.neutral,
          isDark: isDark,
          currentUserUid: viewer.uid,
          viewer: viewer,
          profileHostContext: profileHostContext,
          bottomGap: isLast ? 0 : 20,
          profileOpensFromOverlay: false,
        ),
      );
      rowIndex++;
    }

    for (var i = 0; i < extras.length; i++) {
      final r = extras[i];
      final isLast = rowIndex == totalRows - 1;
      children.add(
        _PublicActivityJoinRequestRow(
          request: r,
          rowIndex: rowIndex,
          listingId: listingId,
          textColor: textColor,
          sub: sub,
          isDark: isDark,
          viewer: viewer,
          profileHostContext: profileHostContext,
          acting: actingRequestIds.contains(_str(r, ['id'])),
          bottomGap: isLast ? 0 : 20,
          onJoinDecision: onJoinDecision,
        ),
      );
      rowIndex++;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }
}

class _PublicActivityJoinRequestRow extends StatelessWidget {
  final Map<String, dynamic> request;
  final int rowIndex;
  final String listingId;
  final Color textColor;
  final Color sub;
  final bool isDark;
  final AppUser viewer;
  final BuildContext profileHostContext;
  final bool acting;
  final double bottomGap;
  final void Function(String requestId, String status)? onJoinDecision;

  const _PublicActivityJoinRequestRow({
    required this.request,
    required this.rowIndex,
    required this.listingId,
    required this.textColor,
    required this.sub,
    required this.isDark,
    required this.viewer,
    required this.profileHostContext,
    required this.acting,
    required this.bottomGap,
    this.onJoinDecision,
  });

  String _str(List<String> keys) =>
      PublicActivityPeopleList._str(request, keys);

  @override
  Widget build(BuildContext context) {
    final requestId = _str(['id']);
    final status = _str(['status']).toLowerCase();
    final pending = status == 'pending';
    final approved = status == 'accepted' || status == 'approved';
    final name = _str([
      'requesterFullName',
      'requester_full_name',
      'requesterUsername',
      'requester_username',
    ]);
    final username = _str([
      'requesterUsername',
      'requester_username',
    ]);
    final photo = _str([
      'requesterProfilePhotoUrl',
      'requester_profile_photo_url',
    ]);
    final uid = _str([
      'requesterUid',
      'requester_uid',
      'userId',
      'user_id',
    ]);
    final displayName = name.isNotEmpty ? name : 'Member';
    final usernameLabel = username.isEmpty
        ? ''
        : (username.startsWith('@') ? username.substring(1) : username);
    final avatarKey = 'jr_${listingId}_${uid.isNotEmpty ? uid : rowIndex}';
    final canOpenProfile = uid.isNotEmpty;

    Widget rowContent = Padding(
      padding: EdgeInsets.only(bottom: bottomGap),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          InnProfilePhoto(
            key: ValueKey<String>('people_$avatarKey'),
            cacheNamespace: avatarKey,
            profilePhotoUrl: photo.isNotEmpty ? photo : null,
            radius: 24,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: displayName,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: textColor,
                        ),
                      ),
                      if (!pending)
                        TextSpan(
                          text: approved ? ' · Approved' : ' · Rejected',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: approved ? innGreen : sub,
                          ),
                        ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (usernameLabel.isNotEmpty)
                  Text(
                    usernameLabel,
                    style: TextStyle(fontSize: 13, color: sub),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          if (pending && onJoinDecision != null) ...[
            IconButton(
              onPressed: acting || requestId.isEmpty
                  ? null
                  : () => onJoinDecision!(requestId, 'accepted'),
              icon: const Icon(Icons.check_rounded, color: innGreen),
            ),
            IconButton(
              onPressed: acting || requestId.isEmpty
                  ? null
                  : () => onJoinDecision!(requestId, 'rejected'),
              icon: Icon(Icons.close_rounded, color: sub),
            ),
          ],
        ],
      ),
    );

    if (!canOpenProfile) return rowContent;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          UserProfileNavigation.open(
            profileHostContext,
            viewer: viewer,
            userId: uid,
          );
        },
        borderRadius: BorderRadius.circular(12),
        child: rowContent,
      ),
    );
  }
}
