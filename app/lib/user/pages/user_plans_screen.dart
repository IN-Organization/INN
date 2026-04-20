import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/models/user_model.dart';
import 'package:app/models/plan_models.dart';
import 'package:app/app_colors.dart';
import 'package:app/services/plan_service.dart';
import 'package:app/user/pages/create_plan_screen.dart';
import 'package:app/widgets/hosting_blocked_dialog.dart';
import 'package:app/user/pages/hosted_plan_detail_screen.dart';
import 'package:app/widgets/inn_skeleton.dart';
import 'package:app/user/pages/my_reservations_screen.dart';

/// Same completed / published / cancelled styling as [HostedPlanDetailScreen] Activities badge.
const Color _kHostedPlanCompletedGreen = Color(0xFF01A669);

/// My Bookings → Plans tab: same 108×108 tile image as Activities cards ([MyBookingsListView]).
const String _kHostedPlanTileImageAsset = 'assets/hosted plan.png';

Widget _myPlansHostedStatusBadge(String status) {
  final s = status.toLowerCase();
  Color color;
  String label;
  switch (s) {
    case 'published':
      color = innGreen;
      label = 'Active';
      break;
    case 'cancelled':
      color = Colors.red.shade600;
      label = 'Cancelled';
      break;
    case 'completed':
      color = _kHostedPlanCompletedGreen;
      label = 'Completed';
      break;
    default:
      color = Colors.grey.shade600;
      label = status.isEmpty ? 'Draft' : status;
  }

  const double dot = 16;
  const double iconSz = 11;

  Widget leadingGlyph() {
    if (s == 'completed') {
      return Container(
        width: dot,
        height: dot,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          color: _kHostedPlanCompletedGreen,
          shape: BoxShape.circle,
        ),
        child: const Icon(Icons.check_rounded, size: iconSz, color: Colors.white),
      );
    }
    if (s == 'published') {
      return Container(
        width: dot,
        height: dot,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: innGreen.withOpacity(0.18),
          shape: BoxShape.circle,
        ),
        child: Icon(Icons.bolt_rounded, size: iconSz, color: innGreen),
      );
    }
    if (s == 'cancelled') {
      return Container(
        width: dot,
        height: dot,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.red.shade600.withOpacity(0.18),
          shape: BoxShape.circle,
        ),
        child: Icon(Icons.close_rounded, size: iconSz, color: Colors.red.shade600),
      );
    }
    return Container(
      width: dot,
      height: dot,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withOpacity(0.18),
        shape: BoxShape.circle,
      ),
      child: Icon(Icons.flag_outlined, size: iconSz, color: color),
    );
  }

  final Color labelColor = s == 'completed' ? _kHostedPlanCompletedGreen : color;

  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      leadingGlyph(),
      const SizedBox(width: 5),
      Text(
        label,
        style: TextStyle(
          color: labelColor,
          fontWeight: FontWeight.w700,
          fontSize: 11.5,
          height: 1.1,
          letterSpacing: -0.15,
        ),
      ),
    ],
  );
}

class UserPlansScreen extends StatefulWidget {
  final AppUser user;

  const UserPlansScreen({super.key, required this.user});

  @override
  State<UserPlansScreen> createState() => _UserPlansScreenState();
}

class _UserPlansScreenState extends State<UserPlansScreen>
    with SingleTickerProviderStateMixin {
  final PlanService _planService = PlanService();
  final ScrollController _plansScrollController = ScrollController();
  /// Nullable so hot reload can recover: [initState] is not re-run, but [reassemble] is.
  TabController? _bookingsTabController;

  void _ensureBookingsTabController() {
    _bookingsTabController ??= TabController(length: 2, vsync: this);
  }

  ({bool canHostNew, String? blockingPlanId})? _cachedHostingStatus;
  DateTime? _cachedHostingStatusAt;
  static const Duration _hostingStatusTtl = Duration(seconds: 45);

  @override
  void initState() {
    super.initState();
    _ensureBookingsTabController();
    _plansScrollController.addListener(_onPlansScrollNearEnd);
  }

  @override
  void reassemble() {
    super.reassemble();
    _ensureBookingsTabController();
  }

  @override
  void dispose() {
    _bookingsTabController?.dispose();
    _plansScrollController.removeListener(_onPlansScrollNearEnd);
    _plansScrollController.dispose();
    super.dispose();
  }

  void _onPlansScrollNearEnd() {
    if (!_plansScrollController.hasClients) return;
    final pos = _plansScrollController.position;
    if (!pos.hasPixels || !pos.hasViewportDimension) return;
    if (pos.maxScrollExtent <= 0) return;
    if (pos.pixels < pos.maxScrollExtent - 400) return;
    PlanService.loadMoreMyHostedPlansSession();
  }

  Future<void> _openCreatePlan() async {
    HapticFeedback.lightImpact();
    final now = DateTime.now();
    final cached = _cachedHostingStatus;
    final cachedAt = _cachedHostingStatusAt;
    if (cached != null &&
        cachedAt != null &&
        now.difference(cachedAt) < _hostingStatusTtl) {
      if (!mounted) return;
      if (!cached.canHostNew && cached.blockingPlanId != null) {
        await showHostingBlockedDialog(
          context,
          user: widget.user,
          blockingPlanId: cached.blockingPlanId!,
        );
        return;
      }
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => CreatePlanScreen(
            user: widget.user,
            onPlanCreated: (_) {
              PlanService.refreshMyHostedPlansSession();
            },
          ),
        ),
      );
      return;
    }
    try {
      final status = await _planService.getHostingStatus(widget.user.uid);
      if (!mounted) return;
      _cachedHostingStatus = (
        canHostNew: status.canHostNew,
        blockingPlanId: status.blockingPlanId,
      );
      _cachedHostingStatusAt = DateTime.now();
      if (!status.canHostNew && status.blockingPlanId != null) {
        await showHostingBlockedDialog(
          context,
          user: widget.user,
          blockingPlanId: status.blockingPlanId!,
        );
        return;
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not verify hosting status: $e'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }
    if (!mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => CreatePlanScreen(
          user: widget.user,
          onPlanCreated: (_) {
            PlanService.refreshMyHostedPlansSession();
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    _ensureBookingsTabController();
    final tabs = _bookingsTabController!;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final secondaryColor = isDark ? Colors.grey.shade400 : Colors.grey.shade600;

    return Scaffold(
      primary: false,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 35),
            // Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                children: [
                  Text(
                    'My Bookings',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: textColor,
                    ),
                  ),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: _openCreatePlan,
                    icon: const Icon(Icons.add_rounded,
                        size: 18, color: innGreen),
                    label: const Text(
                      'New Plan',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: innGreen,
                      ),
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: innGreen,
                      iconColor: innGreen,
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      surfaceTintColor: Colors.transparent,
                      elevation: 0,
                      overlayColor: innGreen.withOpacity(0.12),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF2C2C2E)
                      : const Color(0xFFF2F2F7),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: TabBar(
                  controller: tabs,
                  indicator: BoxDecoration(
                    color: isDark
                        ? Theme.of(context).colorScheme.surface
                        : Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: isDark
                        ? null
                        : [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.06),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                  ),
                  indicatorSize: TabBarIndicatorSize.tab,
                  indicatorWeight: 0,
                  dividerColor: Colors.transparent,
                  splashFactory: NoSplash.splashFactory,
                  overlayColor: WidgetStateProperty.all(Colors.transparent),
                  labelColor: innGreen,
                  unselectedLabelColor: secondaryColor,
                  labelStyle: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                  unselectedLabelStyle: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                  labelPadding: EdgeInsets.zero,
                  tabs: const [
                    Tab(text: 'Plans'),
                    Tab(text: 'Activities'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            // Tab content
            Expanded(
              child: TabBarView(
                controller: tabs,
                children: [
                  RefreshIndicator(
                    color: innGreen,
                    onRefresh: PlanService.refreshMyHostedPlansSession,
                    child: StreamBuilder<List<HostedPlan>>(
                      stream: PlanService.myHostedPlansSessionStream,
                      initialData: PlanService.myHostedPlansSessionCache,
                      builder: (context, snap) {
                        final isLoading =
                            snap.connectionState == ConnectionState.waiting &&
                                !snap.hasData;
                        if (isLoading) {
                          return const InnMyPlansListSkeleton();
                        }
                        if (snap.hasError) {
                          debugPrint('[MyPlans] stream error: ${snap.error}');
                          return ListView(
                            primary: false,
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: [
                              SizedBox(
                                height:
                                    MediaQuery.of(context).size.height * 0.4,
                                child: Center(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 32),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          'Couldn\'t load plans.',
                                          style: TextStyle(
                                            fontSize: 14,
                                            color: secondaryColor,
                                          ),
                                          textAlign: TextAlign.center,
                                        ),
                                        const SizedBox(height: 16),
                                        TextButton.icon(
                                          onPressed: () async {
                                            await PlanService
                                                .refreshMyHostedPlansSession();
                                          },
                                          icon: const Icon(
                                              Icons.refresh_rounded),
                                          label: const Text('Try again'),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        }
                        final hosted = snap.data ?? [];
                        final hasAny = hosted.isNotEmpty;
                        if (!hasAny) {
                          return SingleChildScrollView(
                            primary: false,
                            physics: const AlwaysScrollableScrollPhysics(),
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                minHeight:
                                    MediaQuery.of(context).size.height - 260,
                              ),
                              child: _buildEmptyState(
                                  isDark, textColor, secondaryColor),
                            ),
                          );
                        }
                        return _buildPlansList(
                          isDark,
                          textColor,
                          secondaryColor,
                          hostedPlans: hosted,
                        );
                      },
                    ),
                  ),
                  MyBookingsListView(
                    user: widget.user,
                    onlyDirectVendorBookings: true,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(bool isDark, Color textColor, Color secondaryColor) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: innGreen.withOpacity(0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.explore_rounded,
                size: 36,
                color: innGreen.withOpacity(0.6),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'No hosted plans yet',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Plans you host appear here after you finish hosting setup and pay at checkout (cash).',
              style: TextStyle(
                fontSize: 14,
                color: secondaryColor,
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            GestureDetector(
              onTap: _openCreatePlan,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: innGreen,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Text(
                  'Create Your First Plan',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlansList(
    bool isDark,
    Color textColor,
    Color secondaryColor, {
    required List<HostedPlan> hostedPlans,
  }) {
    if (hostedPlans.isNotEmpty && PlanService.myHostedPlansSessionHasMore) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_plansScrollController.hasClients) return;
        final maxExt = _plansScrollController.position.maxScrollExtent;
        if (maxExt < 8) {
          PlanService.loadMoreMyHostedPlansSession();
        }
      });
    }
    return ListView.builder(
      controller: _plansScrollController,
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 24),
      itemCount: hostedPlans.length,
      itemBuilder: (context, index) {
        final plan = hostedPlans[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: _HostedPlanTile(
            hostedPlan: plan,
            user: widget.user,
            isDark: isDark,
            textColor: textColor,
            secondaryColor: secondaryColor,
          ),
        );
      },
    );
  }
}

class _HostedPlanTile extends StatelessWidget {
  final HostedPlan hostedPlan;
  final AppUser user;
  final bool isDark;
  final Color textColor;
  final Color secondaryColor;

  const _HostedPlanTile({
    required this.hostedPlan,
    required this.user,
    required this.isDark,
    required this.textColor,
    required this.secondaryColor,
  });

  @override
  Widget build(BuildContext context) {
    final t = hostedPlan.template;
    final activityCount =
        hostedPlan.activityCount ?? t.activities.length;
    final vendorPhotoUrls = hostedPlan.vendorPreviewPhotoUrls.isNotEmpty
        ? hostedPlan.vendorPreviewPhotoUrls
        : _orderedVendorPhotoUrls(t.activities);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final avatarMem = (24 * dpr).round();
    final completionDate = _completionDateLine(hostedPlan);
    final isCompleted =
        hostedPlan.status.toLowerCase().trim() == 'completed';

    return Material(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          HapticFeedback.lightImpact();
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => HostedPlanDetailScreen(
                user: user,
                hostedPlanId: hostedPlan.id,
              ),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 108,
                    height: 108,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.asset(
                        _kHostedPlanTileImageAsset,
                        width: 108,
                        height: 108,
                        fit: BoxFit.cover,
                        gaplessPlayback: true,
                        errorBuilder: (context, _, __) => const ColoredBox(
                          color: innGreen,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                t.title,
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: textColor,
                                ),
                              ),
                            ),
                            if (!hostedPlan.isHosting) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: innGreen.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'Guest',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: innGreen,
                                  ),
                                ),
                              ),
                            ],
                            if (!isCompleted) ...[
                              const SizedBox(width: 8),
                              _myPlansHostedStatusBadge(hostedPlan.status),
                            ],
                          ],
                        ),
                        if (isCompleted) ...[
                          const SizedBox(height: 10),
                          Text(
                            (completionDate != null &&
                                    completionDate.isNotEmpty)
                                ? '$completionDate. Completed'
                                : 'Completed',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: secondaryColor,
                            ),
                          ),
                        ] else if (completionDate != null) ...[
                          const SizedBox(height: 10),
                          Text(
                            completionDate,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: secondaryColor,
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            if (vendorPhotoUrls.isNotEmpty) ...[
                              _VendorAvatarStack(
                                imageUrls: vendorPhotoUrls,
                                isDark: isDark,
                                borderColor: Theme.of(context).cardColor,
                                memCacheSize: avatarMem,
                              ),
                              const SizedBox(width: 8),
                            ],
                            Expanded(
                              child: Text(
                                '$activityCount activit${activityCount == 1 ? 'y' : 'ies'}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: secondaryColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (hostedPlan.maxParticipants != null ||
                  hostedPlan.scheduledDate != null) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    if (hostedPlan.maxParticipants != null) ...[
                      Icon(Icons.people_outline_rounded,
                          size: 14, color: secondaryColor),
                      const SizedBox(width: 4),
                      Text(
                        'Up to ${hostedPlan.maxParticipants}',
                        style:
                            TextStyle(fontSize: 12, color: secondaryColor),
                      ),
                    ],
                    if (hostedPlan.maxParticipants != null &&
                        hostedPlan.scheduledDate != null)
                      const SizedBox(width: 14),
                    if (hostedPlan.scheduledDate != null) ...[
                      Icon(Icons.calendar_today_rounded,
                          size: 13, color: secondaryColor),
                      const SizedBox(width: 4),
                      Text(
                        _formatDate(hostedPlan.scheduledDate!),
                        style:
                            TextStyle(fontSize: 12, color: secondaryColor),
                      ),
                    ],
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _formatDate(String raw) {
    final d = DateTime.tryParse(raw);
    if (d == null) return raw;
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${d.day} ${months[d.month - 1]}';
  }

  /// Latest activity instant (end if set, else start), then plan [scheduledDate].
  String? _completionDateLine(HostedPlan p) {
    final la = p.lastActivityAt;
    if (la != null && la.trim().isNotEmpty) {
      return _formatDate(la.trim());
    }
    final acts = p.template.activities;
    if (acts.isNotEmpty) {
      DateTime? best;
      for (final a in acts) {
        DateTime? t;
        final end = a.scheduledEnd;
        final start = a.scheduledStart;
        if (end != null && end.trim().isNotEmpty) {
          t = DateTime.tryParse(end);
        }
        t ??= (start != null && start.trim().isNotEmpty)
            ? DateTime.tryParse(start)
            : null;
        if (t != null && (best == null || t.isAfter(best))) {
          best = t;
        }
      }
      if (best != null) {
        return _formatDate(best.toIso8601String());
      }
    }
    final sd = p.scheduledDate;
    if (sd != null && sd.trim().isNotEmpty) {
      return _formatDate(sd);
    }
    return null;
  }
}

/// Unique vendor profile photo URLs in activity order (full plan payloads).
List<String> _orderedVendorPhotoUrls(List<PlanActivity> activities) {
  final seen = <String>{};
  final out = <String>[];
  for (final a in activities) {
    final u = (a.vendorProfilePhotoUrl ?? '').trim();
    if (u.isEmpty) continue;
    if (seen.add(u)) out.add(u);
  }
  return out;
}

/// Overlapping vendor avatars (max 4 + "+N").
class _VendorAvatarStack extends StatelessWidget {
  final List<String> imageUrls;
  final bool isDark;
  final Color borderColor;
  final int memCacheSize;

  const _VendorAvatarStack({
    required this.imageUrls,
    required this.isDark,
    required this.borderColor,
    required this.memCacheSize,
  });

  @override
  Widget build(BuildContext context) {
    const double size = 24;
    const double overlap = 14;
    final show = imageUrls.take(4).toList();
    final extra = imageUrls.length - show.length;
    if (show.isEmpty) return const SizedBox.shrink();

    final w = size +
        (show.length > 1 ? (show.length - 1) * overlap : 0) +
        (extra > 0 ? overlap : 0);

    return SizedBox(
      width: w,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (int i = 0; i < show.length; i++)
            Positioned(
              left: i * overlap,
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: borderColor, width: 2),
                  color: isDark ? const Color(0xFF2A2A2A) : Colors.grey.shade200,
                ),
                child: ClipOval(
                  child: CachedNetworkImage(
                    imageUrl: show[i],
                    fit: BoxFit.cover,
                    memCacheWidth: memCacheSize,
                    memCacheHeight: memCacheSize,
                    placeholder: (_, __) => ColoredBox(
                      color: isDark
                          ? const Color(0xFF2A2A2A)
                          : Colors.grey.shade200,
                    ),
                    errorWidget: (_, __, ___) => Icon(
                      Icons.storefront_rounded,
                      size: 13,
                      color: isDark ? Colors.white54 : Colors.grey.shade600,
                    ),
                  ),
                ),
              ),
            ),
          if (extra > 0)
            Positioned(
              left: show.length * overlap,
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isDark
                      ? const Color(0xFF3D3D3D)
                      : Colors.grey.shade400,
                  border: Border.all(color: borderColor, width: 2),
                ),
                alignment: Alignment.center,
                child: Text(
                  '+$extra',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : Colors.white,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

