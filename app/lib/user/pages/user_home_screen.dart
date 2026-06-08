import 'dart:async';
import 'dart:convert';
import 'dart:math' show min;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app/models/user_model.dart';
import 'package:app/models/plan_models.dart';
import 'package:app/app_colors.dart';
import 'package:app/services/plan_service.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/services/api_client.dart';
import 'package:app/user/pages/user_plans_screen.dart';
import 'package:app/user/pages/user_profile_screen.dart';
import 'package:app/user/pages/user_tickets_screen.dart';
import 'package:app/user/pages/user_community_coming_soon_screen.dart';
import 'package:app/user/pages/user_notifications_screen.dart';
import 'package:app/user/user_notification_provider.dart';
import 'package:app/user/widgets/active_tickets_entry_card.dart';
import 'package:app/widgets/inn_skeleton.dart';
import 'package:app/widgets/inn_profile_photo.dart';
import 'package:app/widgets/inn_feature_announcement_dialog.dart';
import 'package:app/user/widgets/plan_feed_card.dart';
import 'package:app/user/widgets/home_activities_vendors_section.dart';
import 'package:app/user/widgets/home_public_activities_section.dart';
import 'package:app/push/push_notification_router.dart';
import 'package:app/services/inn_api_service.dart';

/// Split payment / rating intro popups: once per app **process** (cold start).
/// Dismissed popups do not reappear until the app is fully terminated and relaunched
/// (same session: background/resume or switching tabs does not show them again).

class UserHomeScreen extends StatefulWidget {
  final AppUser user;

  const UserHomeScreen({super.key, required this.user});

  @override
  State<UserHomeScreen> createState() => _UserHomeScreenState();
}

class _UserHomeScreenState extends State<UserHomeScreen>
    with WidgetsBindingObserver {
  static const Duration _kFallbackTripDuration = Duration(hours: 2);
  static const String _kVendorRatingDoneStorageKey = 'inn_vendor_rating_done_v1';
  static const String _kPlanRatingValueStorageKey = 'inn_plan_rating_value_v1';
  static const String _kVendorRatingSkippedStorageKey =
      'inn_vendor_rating_skipped_v1';
  int _currentIndex = 0;

  /// Lazily build tab bodies so opening the app does not mount other tabs.
  final Set<int> _tabsEverOpened = {0};
  Widget? _plansTab;
  Widget? _activitiesTab;
  Widget? _ticketsTab;
  Widget? _profileTab;

  /// Single bundle: one HTTP round-trip via [InnApiService.loadHomeFeed] (or cache).
  late Future<InnHomeFeedData> _homeFeedBundle;

  /// Latest profile photo URL after PATCH; [ValueNotifier] + [ValueListenableBuilder]
  /// so the bottom nav updates on Flutter web (parent [setState] alone is unreliable there).
  late final ValueNotifier<String?> _bottomNavProfilePhotoOverride;
  bool _ratingScanInFlight = false;
  DateTime? _lastRatingScanAt;

  /// Bumped on pull-to-refresh so [HomeActivitiesVendorsSection] remounts and reloads vendors.
  int _homeFeedRefreshGeneration = 0;

  bool _splitPaymentIntroShownThisSession = false;
  bool _activitiesRatingIntroShownThisSession = false;

  static const double _navIconPaddingTop = 8;
  static const double _navIconPaddingBottom = 8;
  static const double _profileNavAvatarSize = 30;

  Widget _ticketsNavIcon({required bool active, required Color inactiveNav}) {
    final color = active ? innGreen : inactiveNav;
    return Padding(
      padding: const EdgeInsets.only(
        top: _navIconPaddingTop,
        bottom: _navIconPaddingBottom,
      ),
      child: Icon(
        Icons.confirmation_number_outlined,
        size: 24,
        color: color,
      ),
    );
  }

  Widget _profileNavIcon({required bool active}) {
    final color = active ? innGreen : Colors.grey;
    return ValueListenableBuilder<String?>(
      valueListenable: _bottomNavProfilePhotoOverride,
      builder: (context, override, _) {
        final o = override?.trim();
        final w = widget.user.profilePhotoUrl?.trim();
        final url = (o != null && o.isNotEmpty) ? o : w;
        final hasPhoto = url != null && url.isNotEmpty;

        if (!hasPhoto) {
          return Padding(
            padding: const EdgeInsets.only(
              top: _navIconPaddingTop,
              bottom: _navIconPaddingBottom,
            ),
            child: ClipOval(
              child: Image.asset(
                'assets/no profile.jpg',
                width: _profileNavAvatarSize,
                height: _profileNavAvatarSize,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => SvgPicture.asset(
                  'assets/fi-rr-user.svg',
                  width: _profileNavAvatarSize,
                  height: _profileNavAvatarSize,
                  colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
                ),
              ),
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.only(
            top: _navIconPaddingTop,
            bottom: _navIconPaddingBottom,
          ),
          child: SizedBox(
            width: _profileNavAvatarSize,
            height: _profileNavAvatarSize,
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: color.withOpacity(active ? 1 : 0.35),
                  width: active ? 2 : 1,
                ),
              ),
              child: ClipOval(
                key: ValueKey<String>(url),
                child: InnProfilePhoto(
                  key: ValueKey<String>('nav_profile_$url'),
                  profilePhotoUrl: url,
                  width: _profileNavAvatarSize,
                  height: _profileNavAvatarSize,
                  fit: BoxFit.cover,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _rebindHomeFeed({required bool bypassCache}) {
    final api = InnApiService();
    _homeFeedBundle = api.loadHomeFeed(bypassCache: bypassCache);
  }

  void _onHomeFeedBackgroundRefreshed() {
    if (!mounted) return;
    setState(() => _rebindHomeFeed(bypassCache: false));
  }

  @override
  void initState() {
    super.initState();
    if (kDebugMode) {
      debugPrint(
        '[IN perf] UserHomeScreen.initState uid=${widget.user.uid} t=${DateTime.now().toIso8601String()}',
      );
    }
    WidgetsBinding.instance.addObserver(this);
    _bottomNavProfilePhotoOverride = ValueNotifier<String?>(null);
    InnApiService.homeFeedRefreshNotifier.addListener(
        _onHomeFeedBackgroundRefreshed);
    PushNotificationRouter.pendingDeepLink.addListener(_handlePendingPushDeepLink);
    _rebindHomeFeed(bypassCache: false);
    PlanService.bindMyHostedPlansSession(widget.user.uid);
    PlanService.setMyHostedPlansTabVisible(_currentIndex == 2);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkAndPromptPendingVendorRating();
      unawaited(_maybeShowSplitPaymentIntro());
    });
  }

  Future<void> _maybeShowSplitPaymentIntro() async {
    if (kInnFeatureIntroDesignValidationMode) {
      if (!mounted) return;
      await showSplitPaymentFeatureIntroPopup(context);
      return;
    }
    if (_splitPaymentIntroShownThisSession) return;
    if (!mounted) return;
    await showSplitPaymentFeatureIntroPopup(context);
    _splitPaymentIntroShownThisSession = true;
  }

  Future<void> _maybeShowActivitiesRatingIntro() async {
    if (kInnFeatureIntroDesignValidationMode) {
      if (!mounted) return;
      await showActivitiesRatingFeatureIntroPopup(context);
      return;
    }
    if (_activitiesRatingIntroShownThisSession) return;
    if (!mounted) return;
    await showActivitiesRatingFeatureIntroPopup(context);
    _activitiesRatingIntroShownThisSession = true;
  }

  bool _userSnapshotChanged(AppUser next, AppUser prev) {
    return next.uid != prev.uid ||
        next.name != prev.name ||
        next.username != prev.username ||
        next.profilePhotoUrl != prev.profilePhotoUrl ||
        next.bio != prev.bio ||
        next.instagramUrl != prev.instagramUrl;
  }

  void _syncLazyTabUsers() {
    if (_plansTab != null) {
      _plansTab = UserPlansScreen(user: widget.user);
    }
    if (_activitiesTab != null) {
      _activitiesTab = UserCommunityComingSoonScreen(user: widget.user);
    }
    if (_ticketsTab != null) {
      _ticketsTab = UserTicketsScreen(user: widget.user);
    }
    if (_profileTab != null) {
      _profileTab = UserProfileScreen(
        user: widget.user,
        onProfilePhotoUrlChanged: (url) {
          _bottomNavProfilePhotoOverride.value = url;
        },
      );
    }
  }

  @override
  void didUpdateWidget(covariant UserHomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.user.uid != oldWidget.user.uid) {
      _bottomNavProfilePhotoOverride.value = null;
      _plansTab = null;
      _ticketsTab = null;
      _activitiesTab = null;
      _profileTab = null;
      PlanService.bindMyHostedPlansSession(widget.user.uid);
      return;
    }
    final newP = widget.user.profilePhotoUrl?.trim();
    final oldP = oldWidget.user.profilePhotoUrl?.trim();
    if (newP != oldP && newP != null && newP.isNotEmpty) {
      _bottomNavProfilePhotoOverride.value = null;
    }
    if (_userSnapshotChanged(widget.user, oldWidget.user)) {
      setState(_syncLazyTabUsers);
    }
  }

  @override
  void dispose() {
    InnApiService.homeFeedRefreshNotifier.removeListener(
        _onHomeFeedBackgroundRefreshed);
    PushNotificationRouter.pendingDeepLink.removeListener(_handlePendingPushDeepLink);
    WidgetsBinding.instance.removeObserver(this);
    PlanService.unbindMyHostedPlansSession();
    _bottomNavProfilePhotoOverride.dispose();
    super.dispose();
  }

  void _handlePendingPushDeepLink() {
    final dl = PushNotificationRouter.pendingDeepLink.value;
    if (!mounted || dl == null) return;
    // Source of truth is the in-app notification list (synced from backend).
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      PushNotificationRouter.clear();
      try {
        final notif = Provider.of<UserNotificationProvider>(context, listen: false);
        await Navigator.push<void>(
          context,
          MaterialPageRoute<void>(
            builder: (_) => ChangeNotifierProvider<UserNotificationProvider>.value(
              value: notif,
              child: UserNotificationsScreen(user: widget.user),
            ),
          ),
        );
      } catch (_) {}
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      PlanService.setMyHostedPlansAppPaused(true);
    } else if (state == AppLifecycleState.resumed) {
      PlanService.setMyHostedPlansAppPaused(false);
      _checkAndPromptPendingVendorRating();
    }
  }

  Future<void> _checkAndPromptPendingVendorRating() async {
    // Plan-level popup rating is disabled.
    // Ratings are now submitted at vendor/activity level from My Bookings Activities.
    return;
  }

  Future<_PendingVendorRating?> _findPendingVendorRating() async {
    final prefs = await SharedPreferences.getInstance();
    final done = prefs.getStringList(_kVendorRatingDoneStorageKey) ?? const [];
    final skipped =
        prefs.getStringList(_kVendorRatingSkippedStorageKey) ?? const [];
    final hiddenKeys = {...done, ...skipped};

    final hosted = await PlanService().refreshHostedPlansForUser(widget.user.uid);
    final joined = await PlanService().refreshJoinedPlansForUser(widget.user.uid);
    final all = [...hosted, ...joined];
    all.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    for (final plan in all) {
      final detailed = await PlanService().getHostedPlan(plan.id);
      if (detailed == null) continue;
      final storageKey = 'plan:${detailed.id}';
      if (hiddenKeys.contains(storageKey)) continue;
      DateTime? planEndAt;
      for (final activity in detailed.template.activities) {
        DateTime? endAt;
        final scheduledEnd = activity.scheduledEnd?.trim() ?? '';
        if (scheduledEnd.isNotEmpty) {
          endAt = DateTime.tryParse(scheduledEnd)?.toLocal();
        }
        final scheduledStart = activity.scheduledStart?.trim() ?? '';
        final start = scheduledStart.isNotEmpty
            ? DateTime.tryParse(scheduledStart)?.toLocal()
            : null;
        if (endAt == null && start != null) {
          final templateDuration =
              _durationFromTemplateTimes(activity.time, activity.endTime);
          if (templateDuration != null && templateDuration.inMinutes > 0) {
            endAt = start.add(templateDuration);
          } else {
            endAt = start.add(_kFallbackTripDuration);
          }
        }
        if (endAt != null && (planEndAt == null || endAt.isAfter(planEndAt))) {
          planEndAt = endAt;
        }
      }
      if (planEndAt == null && (detailed.lastActivityAt ?? '').trim().isNotEmpty) {
        planEndAt = DateTime.tryParse(detailed.lastActivityAt!.trim())?.toLocal();
      }
      if (planEndAt == null || DateTime.now().isBefore(planEndAt)) continue;
      final firstActivity =
          detailed.template.activities.isNotEmpty ? detailed.template.activities.first : null;
      return _PendingVendorRating(
        storageKey: storageKey,
        planId: detailed.id,
        planTitle: detailed.template.title,
        vendorId: firstActivity?.vendorId?.trim() ?? '',
        vendorProfilePhotoUrl: firstActivity?.vendorProfilePhotoUrl,
      );
    }
    return null;
  }

  String _ratingSubmitErrorMessage(Object error) {
    if (error is ApiException) {
      if (error.statusCode == 404) {
        return 'Feedback service is unavailable right now. Please try again.';
      }
      return 'Could not submit feedback (${error.statusCode}). Please try again.';
    }
    return 'Could not submit feedback. Please check your connection and try again.';
  }

  Duration? _durationFromTemplateTimes(String startRaw, String endRaw) {
    DateTime? hhmm(String raw) {
      final s = raw.trim();
      if (s.isEmpty) return null;
      final parts = s.split(':');
      if (parts.length != 2) return null;
      final h = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      if (h == null || m == null) return null;
      if (h < 0 || h > 23 || m < 0 || m > 59) return null;
      return DateTime(2000, 1, 1, h, m);
    }

    final st = hhmm(startRaw);
    final en = hhmm(endRaw);
    if (st == null || en == null) return null;
    var diff = en.difference(st);
    if (diff.isNegative || diff.inMinutes == 0) {
      diff += const Duration(days: 1);
    }
    return diff;
  }

  Future<String?> _loadVendorAvatarUrl(String vendorId) async {
    final id = vendorId.trim();
    if (id.isEmpty) return null;
    try {
      final vendor = await InnApiService().getVendorByIdMemo(id);
      if (vendor == null) return null;
      final candidates = <dynamic>[
        vendor['profilePhotoUrl'],
        vendor['profile_photo_url'],
        vendor['logoUrl'],
        vendor['logo_url'],
        vendor['businessLogoUrl'],
        vendor['business_logo_url'],
        vendor['avatarUrl'],
        vendor['avatar_url'],
      ];
      for (final v in candidates) {
        final url = v?.toString().trim() ?? '';
        final lower = url.toLowerCase();
        if (lower.startsWith('http://') || lower.startsWith('https://')) {
          return url;
        }
      }
    } catch (_) {}
    return null;
  }

  Future<List<String>> _loadPlanVendorAvatarUrls({
    required String planId,
    String? fallbackVendorId,
    String? preferredSingleUrl,
  }) async {
    final urls = <String>[];
    final seen = <String>{};

    void addUrl(String? raw) {
      final url = raw?.trim() ?? '';
      if (url.isEmpty) return;
      final lower = url.toLowerCase();
      if (!lower.startsWith('http://') && !lower.startsWith('https://')) return;
      if (seen.add(url)) urls.add(url);
    }

    addUrl(preferredSingleUrl);

    final pid = planId.trim();
    if (pid.isNotEmpty) {
      try {
        final hosted = await PlanService().getHostedPlan(pid);
        for (final a in hosted?.template.activities ?? const <PlanActivity>[]) {
          addUrl(a.vendorProfilePhotoUrl);
        }
      } catch (_) {}
    }

    if (urls.isEmpty && fallbackVendorId != null && fallbackVendorId.trim().isNotEmpty) {
      addUrl(await _loadVendorAvatarUrl(fallbackVendorId));
    }
    return urls;
  }

  Future<void> _showVendorRatingSheet(_PendingVendorRating pending) async {
    if (!mounted) return;
    final rootContext = context;
    int stars = 0;
    String comment = '';
    final vendorAvatarsFuture = _loadPlanVendorAvatarUrls(
      planId: pending.planId,
      fallbackVendorId: pending.vendorId,
      preferredSingleUrl: pending.vendorProfilePhotoUrl,
    );
    bool sending = false;
    bool submitted = false;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final bottom = MediaQuery.of(ctx).viewInsets.bottom;
            final cs = Theme.of(context).colorScheme;
            final canSubmit = !sending;
            return Padding(
              padding: EdgeInsets.only(bottom: bottom),
              child: Container(
                constraints: BoxConstraints(
                  minHeight: MediaQuery.sizeOf(context).height * 0.64,
                ),
                decoration: BoxDecoration(
                  color: cs.surface,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.14),
                      blurRadius: 24,
                      offset: const Offset(0, -4),
                    ),
                  ],
                ),
                child: SafeArea(
                  top: false,
                  bottom: false,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      20,
                      12,
                      20,
                      16,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Material(
                              color: cs.surfaceContainerHighest.withOpacity(0.5),
                              shape: const CircleBorder(),
                              child: InkWell(
                                customBorder: const CircleBorder(),
                                onTap: sending ? null : () => Navigator.of(ctx).pop(),
                                child: Padding(
                                  padding: const EdgeInsets.all(8),
                                  child: Icon(
                                    Icons.close_rounded,
                                    size: 22,
                                    color: cs.onSurface,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Center(
                          child: FutureBuilder<List<String>>(
                            future: vendorAvatarsFuture,
                            builder: (context, snapshot) {
                              return _RatingVendorAvatarStack(
                                imageUrls: snapshot.data ?? const <String>[],
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'How was your ${pending.planTitle}?',
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Help us improve your next experience.',
                          style: TextStyle(
                            fontSize: 14,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 16),
                        const SizedBox(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(5, (i) {
                            final selected = stars >= i + 1;
                            return Padding(
                              padding: EdgeInsets.only(right: i == 4 ? 0 : 10),
                              child: InkWell(
                              borderRadius: BorderRadius.circular(999),
                              onTap: sending
                                  ? null
                                  : () => setModalState(() => stars = i + 1),
                              child: Padding(
                                padding: const EdgeInsets.all(4),
                                child: Icon(
                                  selected
                                      ? Icons.star_rounded
                                      : Icons.star_outline_rounded,
                                  color: selected
                                      ? Colors.amber.shade700
                                      : cs.onSurfaceVariant.withOpacity(0.55),
                                  size: 58,
                                ),
                              ),
                              ),
                            );
                          }),
                        ),
                        const SizedBox(height: 20),
                        TextField(
                          maxLines: 3,
                          maxLength: 300,
                          onChanged: (value) => comment = value,
                          style: const TextStyle(fontSize: 12),
                          buildCounter: (
                            BuildContext context, {
                            required int currentLength,
                            required bool isFocused,
                            required int? maxLength,
                          }) =>
                              null,
                          enabled: !sending,
                          decoration: InputDecoration(
                            hintText: 'Add a comment (optional)',
                            filled: true,
                            fillColor: cs.surfaceContainerLow.withOpacity(0.35),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: cs.outline.withOpacity(0.2),
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: cs.outline.withOpacity(0.2),
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: innGreen.withOpacity(0.55),
                                width: 1.2,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: canSubmit
                                ? () async {
                                    if (submitted) {
                                      ScaffoldMessenger.of(rootContext).showSnackBar(
                                        const SnackBar(
                                          content: Text('Rating already saved.'),
                                          behavior: SnackBarBehavior.floating,
                                        ),
                                      );
                                      return;
                                    }
                                    if (stars <= 0) {
                                      ScaffoldMessenger.of(rootContext).showSnackBar(
                                        const SnackBar(
                                          content: Text('Please select a star rating first.'),
                                          behavior: SnackBarBehavior.floating,
                                        ),
                                      );
                                      return;
                                    }
                                    setModalState(() => sending = true);
                                    try {
                                      final trimmedComment = comment.trim();
                                      await InnApiService().submitPlanRating(
                                        planId: pending.planId,
                                        stars: stars,
                                        comment: trimmedComment,
                                      );
                                      await _storePlanRatingValue(
                                        planId: pending.planId,
                                        stars: stars,
                                      );
                                      await _storeRatingDone(pending.storageKey);
                                      if (ctx.mounted) {
                                        setModalState(() => submitted = true);
                                      }
                                      if (ctx.mounted) {
                                        Navigator.of(ctx).pop();
                                      }
                                      if (rootContext.mounted) {
                                        await showDialog<void>(
                                          context: rootContext,
                                          builder: (dialogCtx) {
                                            final dcs = Theme.of(dialogCtx).colorScheme;
                                            return AlertDialog(
                                              backgroundColor: dcs.surface,
                                              shape: RoundedRectangleBorder(
                                                borderRadius: BorderRadius.circular(16),
                                              ),
                                              title: const Text('Saved'),
                                              content: const Text(
                                                'Your rating was submitted successfully.',
                                              ),
                                              actions: [
                                                TextButton(
                                                  onPressed: () =>
                                                      Navigator.of(dialogCtx).pop(),
                                                  child: const Text('OK'),
                                                ),
                                              ],
                                            );
                                          },
                                        );
                                      }
                                    } catch (e) {
                                      if (kDebugMode) {
                                        debugPrint('[rating] submit failed: $e');
                                      }
                                      if (rootContext.mounted) {
                                        await showDialog<void>(
                                          context: rootContext,
                                          builder: (dialogCtx) => AlertDialog(
                                            title: const Text('Could not submit rating'),
                                            content: Text(_ratingSubmitErrorMessage(e)),
                                            actions: [
                                              TextButton(
                                                onPressed: () =>
                                                    Navigator.of(dialogCtx).pop(),
                                                child: const Text('OK'),
                                              ),
                                            ],
                                          ),
                                        );
                                      }
                                    } finally {
                                      if (ctx.mounted) {
                                        setModalState(() => sending = false);
                                      }
                                    }
                                  }
                                : null,
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size.fromHeight(54),
                              backgroundColor: innGreen,
                              foregroundColor: Colors.white,
                              disabledBackgroundColor: cs.surfaceContainerHighest,
                              disabledForegroundColor: cs.onSurfaceVariant,
                              elevation: 0,
                              shadowColor: Colors.transparent,
                              surfaceTintColor: Colors.transparent,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(29),
                              ),
                            ),
                            child: sending
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : Text(submitted ? 'Saved' : 'Submit'),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Center(
                          child: TextButton(
                            onPressed: sending
                                ? null
                                : () async {
                                    await _storeRatingSkipped(pending.storageKey);
                                    if (ctx.mounted) Navigator.of(ctx).pop();
                                  },
                            style: TextButton.styleFrom(
                              foregroundColor: innGreen,
                              textStyle: const TextStyle(
                                fontSize: 13,
                                decoration: TextDecoration.underline,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            child: const Text('Skip'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _storeRatingDone(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final current = prefs.getStringList(_kVendorRatingDoneStorageKey) ?? <String>[];
    if (!current.contains(key)) {
      current.add(key);
      await prefs.setStringList(_kVendorRatingDoneStorageKey, current);
    }
  }

  Future<void> _storePlanRatingValue({
    required String planId,
    required int stars,
  }) async {
    final id = planId.trim();
    if (id.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kPlanRatingValueStorageKey);
    Map<String, dynamic> map = <String, dynamic>{};
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          map = Map<String, dynamic>.from(decoded);
        }
      } catch (_) {}
    }
    map['plan:$id'] = stars;
    await prefs.setString(_kPlanRatingValueStorageKey, jsonEncode(map));
  }

  Future<void> _storeRatingSkipped(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final current =
        prefs.getStringList(_kVendorRatingSkippedStorageKey) ?? <String>[];
    if (!current.contains(key)) {
      current.add(key);
      await prefs.setStringList(_kVendorRatingSkippedStorageKey, current);
    }
  }

  Future<void> _refreshHomeFeed() async {
    InnApiService.invalidateHomeFeedCache();
    InnApiService.invalidateVendorDirectoryCache();
    setState(() {
      _homeFeedRefreshGeneration++;
      _rebindHomeFeed(bypassCache: true);
    });
    await _homeFeedBundle;
  }

  void _selectBottomNavTab(int index) {
    final prev = _currentIndex;
    setState(() {
      _currentIndex = index;
      _tabsEverOpened.add(index);
      if (index == 1) {
        _activitiesTab ??=
            UserCommunityComingSoonScreen(user: widget.user);
      } else if (index == 2) {
        _plansTab ??= UserPlansScreen(user: widget.user);
      } else if (index == 3) {
        _ticketsTab ??= UserTicketsScreen(user: widget.user);
      } else if (index == 4) {
        _profileTab ??= UserProfileScreen(
          user: widget.user,
          onProfilePhotoUrlChanged: (url) {
            _bottomNavProfilePhotoOverride.value = url;
          },
        );
      }
    });
    if (prev != index) {
      PlanService.setMyHostedPlansTabVisible(index == 2);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (index == 0 && kInnFeatureIntroDesignValidationMode) {
          unawaited(showSplitPaymentFeatureIntroPopup(context));
        }
        if (index == 1) {
          unawaited(_maybeShowActivitiesRatingIntro());
        }
      });
    }
  }

  Widget _lazyTabShellBody() {
    final children = <Widget>[];
    if (_tabsEverOpened.contains(0)) {
      children.add(
        Offstage(
          offstage: _currentIndex != 0,
          child: _HomeTab(
            user: widget.user,
            homeFeedFuture: _homeFeedBundle,
            onRefreshHomeFeed: _refreshHomeFeed,
            homeFeedRefreshGeneration: _homeFeedRefreshGeneration,
            onOpenPlansTab: () => _selectBottomNavTab(2),
            onOpenActivitiesTab: () => _selectBottomNavTab(1),
          ),
        ),
      );
    }
    if (_activitiesTab != null) {
      children.add(
        Offstage(
          offstage: _currentIndex != 1,
          child: _activitiesTab!,
        ),
      );
    }
    if (_plansTab != null) {
      children.add(
        Offstage(
          offstage: _currentIndex != 2,
          child: _plansTab!,
        ),
      );
    }
    if (_ticketsTab != null) {
      children.add(
        Offstage(
          offstage: _currentIndex != 3,
          child: _ticketsTab!,
        ),
      );
    }
    if (_profileTab != null) {
      children.add(
        Offstage(
          offstage: _currentIndex != 4,
          child: _profileTab!,
        ),
      );
    }
    return Stack(fit: StackFit.expand, children: children);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final inactiveNav = cs.onSurface.withOpacity(0.55);
    return Scaffold(
      // Offstage stack: tabs are created on first visit and kept alive (see [_tabsEverOpened]).
      // Home feed [Future]s live in this State. My Plans polling follows tab + app lifecycle.
      body: _lazyTabShellBody(),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: Theme.of(context).brightness == Brightness.dark
                  ? innDarkDivider(0.5)
                  : Colors.grey.shade300,
              width: 1,
            ),
          ),
        ),
        child: Theme(
          data: Theme.of(context).copyWith(
            splashColor: Colors.transparent,
            highlightColor: Colors.transparent,
          ),
          child: BottomNavigationBar(
            currentIndex: _currentIndex,
            onTap: _selectBottomNavTab,
            type: BottomNavigationBarType.fixed,
            selectedItemColor: innGreen,
            unselectedItemColor: inactiveNav,
            selectedFontSize: 12,
            unselectedFontSize: 12,
            selectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600),
            unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500),
            backgroundColor:
                Theme.of(context).bottomNavigationBarTheme.backgroundColor ??
                    cs.surface,
            elevation: 0,
            enableFeedback: false,
            items: [
              BottomNavigationBarItem(
                icon: Padding(
                  padding: const EdgeInsets.only(
                    top: _navIconPaddingTop,
                    bottom: _navIconPaddingBottom,
                  ),
                  child: SvgPicture.asset(
                    'assets/home.svg',
                    width: 24,
                    height: 24,
                    colorFilter:
                        ColorFilter.mode(inactiveNav, BlendMode.srcIn),
                  ),
                ),
                activeIcon: Padding(
                  padding: const EdgeInsets.only(
                    top: _navIconPaddingTop,
                    bottom: _navIconPaddingBottom,
                  ),
                  child: SvgPicture.asset(
                    'assets/home.svg',
                    width: 24,
                    height: 24,
                    colorFilter:
                        const ColorFilter.mode(innGreen, BlendMode.srcIn),
                  ),
                ),
                label: 'Home',
              ),
              BottomNavigationBarItem(
                icon: Padding(
                  padding: const EdgeInsets.only(
                    top: _navIconPaddingTop,
                    bottom: _navIconPaddingBottom,
                  ),
                  child: SvgPicture.asset(
                    'assets/fi-rr-flame.svg',
                    width: 24,
                    height: 24,
                    colorFilter:
                        ColorFilter.mode(inactiveNav, BlendMode.srcIn),
                  ),
                ),
                activeIcon: Padding(
                  padding: const EdgeInsets.only(
                    top: _navIconPaddingTop,
                    bottom: _navIconPaddingBottom,
                  ),
                  child: SvgPicture.asset(
                    'assets/fi-rr-flame.svg',
                    width: 24,
                    height: 24,
                    colorFilter:
                        const ColorFilter.mode(innGreen, BlendMode.srcIn),
                  ),
                ),
                label: 'Activities',
              ),
              BottomNavigationBarItem(
                icon: Padding(
                  padding: const EdgeInsets.only(
                    top: _navIconPaddingTop,
                    bottom: _navIconPaddingBottom,
                  ),
                  child: SvgPicture.asset(
                    'assets/fi-rr-calendar.svg',
                    width: 24,
                    height: 24,
                    colorFilter:
                        ColorFilter.mode(inactiveNav, BlendMode.srcIn),
                  ),
                ),
                activeIcon: Padding(
                  padding: const EdgeInsets.only(
                    top: _navIconPaddingTop,
                    bottom: _navIconPaddingBottom,
                  ),
                  child: SvgPicture.asset(
                    'assets/fi-rr-calendar.svg',
                    width: 24,
                    height: 24,
                    colorFilter:
                        const ColorFilter.mode(innGreen, BlendMode.srcIn),
                  ),
                ),
                label: 'Plans',
              ),
              BottomNavigationBarItem(
                icon: _ticketsNavIcon(active: false, inactiveNav: inactiveNav),
                activeIcon:
                    _ticketsNavIcon(active: true, inactiveNav: inactiveNav),
                label: 'Orders',
              ),
              BottomNavigationBarItem(
                icon: _profileNavIcon(active: false),
                activeIcon: _profileNavIcon(active: true),
                label: 'Profile',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PendingVendorRating {
  final String storageKey;
  final String planId;
  final String planTitle;
  final String vendorId;
  final String? vendorProfilePhotoUrl;

  const _PendingVendorRating({
    required this.storageKey,
    required this.planId,
    required this.planTitle,
    required this.vendorId,
    this.vendorProfilePhotoUrl,
  });
}

class _RatingVendorAvatarStack extends StatelessWidget {
  final List<String> imageUrls;

  const _RatingVendorAvatarStack({required this.imageUrls});

  @override
  Widget build(BuildContext context) {
    final urls = imageUrls.take(3).toList();
    final showFallbackOnly = urls.isEmpty;
    final count = showFallbackOnly ? 1 : urls.length;
    const avatarSize = 58.0;
    const overlap = 32.0;
    return SizedBox(
      width: avatarSize + ((count - 1) * overlap),
      height: avatarSize,
      child: Stack(
        children: List.generate(count, (index) {
          final imageUrl = showFallbackOnly ? null : urls[index];
          return Positioned(
            left: index * overlap,
            child: Container(
              width: avatarSize,
              height: avatarSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: Theme.of(context).colorScheme.surface,
                  width: 2,
                ),
              ),
              child: ClipOval(
                child: imageUrl == null
                    ? Container(
                        color: innGreen,
                      )
                    : CachedNetworkImage(
                        imageUrl: imageUrl,
                        fit: BoxFit.cover,
                        placeholder: (_, __) => const ColoredBox(color: innGreen),
                        errorWidget: (_, __, ___) => const ColoredBox(color: innGreen),
                      ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

/// Home banners: many repeated cycles + start in the middle + invisible [jumpToPage] near the
/// edges = swipe left (forward) through … 1,2,3,1,2,3 … without hitting the end. Auto 3s.
/// [PageView] + [PageScrollPhysics] with [_peekViewportFraction] for L/R peek;
/// each page is wider than the card by [_gap] so neighbors stay on-screen; card is
/// centered in the page so snaps align banner center with the viewport center.
class _HomeBannerCarousel extends StatefulWidget {
  final List<dynamic> banners;
  final double screenWidth;

  const _HomeBannerCarousel({
    required this.banners,
    required this.screenWidth,
  });

  @override
  State<_HomeBannerCarousel> createState() => _HomeBannerCarouselState();
}

class _HomeBannerCarouselState extends State<_HomeBannerCarousel> {
  static const int _kBufferCycles = 100;
  static const Duration _autoAdvanceInterval = Duration(seconds: 3);
  static const Duration _resumeCooldown = Duration(seconds: 3);
  static const Duration _snapDuration = Duration(milliseconds: 480);
  /// Width ratio of each page vs the viewport; remainder shows equal L/R peek.
  static const double _peekViewportFraction = 0.88;
  static const double _gap = 12;
  static const double _height = 200;
  /// Max logical width for a single full-width banner (narrow screens use full width).
  static const double _singleBannerMaxWidth = 1440;

  PageController? _pageController;
  Timer? _timer;
  Timer? _resumeCooldownTimer;
  bool _rebalancing = false;
  bool _pausedByUser = false;
  bool _programmaticMove = false;

  double get _viewportWidth =>
      widget.screenWidth.clamp(1.0, double.infinity);

  /// Scroll/page stride; [PageController] snaps per page so the active page stays viewport-centered.
  double get _pageWidth => _viewportWidth * _peekViewportFraction;

  /// Fills most of the page; `_gap` is the rest so neighbors stay visible and aren’t clipped away.
  double get _carouselCardWidth =>
      (_pageWidth - _gap).clamp(48.0, double.infinity);

  List<Map<String, dynamic>> _bannerMaps() {
    return widget.banners
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList(growable: false);
  }

  int get _n => _bannerMaps().length;

  int get _itemCount => _n <= 1 ? _n : _n * _kBufferCycles;

  void _attachPageController() {
    _pageController?.removeListener(_onPageChanged);
    _pageController?.dispose();
    final n = _n;
    final initialPage = n <= 1 ? 0 : n * (_kBufferCycles ~/ 2);
    final vf = n <= 1 ? 1.0 : _peekViewportFraction;
    _pageController = PageController(
      initialPage: initialPage,
      viewportFraction: vf,
    );
    if (n > 1) {
      _pageController!.addListener(_onPageChanged);
    }
  }

  @override
  void initState() {
    super.initState();
    _attachPageController();
    _startTimer();
  }

  void _onPageChanged() => _rebalancePages(synchronous: false);

  void _rebalancePages({required bool synchronous}) {
    if (_rebalancing || !mounted) return;
    final c = _pageController;
    if (c == null || !c.hasClients || _n <= 1) return;
    final page = c.page;
    if (page == null) return;
    final i = page.round();
    final maxIdx = _itemCount - 1;
    final leadPages = 3 * _n;
    final shiftPages = 25 * _n;
    int? target;
    if (i < leadPages) {
      target = (i + shiftPages).clamp(0, maxIdx);
    } else if (i > maxIdx - leadPages) {
      target = (i - shiftPages).clamp(0, maxIdx);
    }
    if (target == null || target == i) return;

    void apply(int dest) {
      if (!mounted || _pageController == null || !_pageController!.hasClients) {
        _rebalancing = false;
        return;
      }
      _pageController!.jumpToPage(dest);
      _rebalancing = false;
    }

    _rebalancing = true;
    final dest = target;
    if (synchronous) {
      apply(dest);
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => apply(dest));
    }
  }

  void _startTimer() {
    _timer?.cancel();
    if (_n <= 1) return;
    _timer = Timer.periodic(_autoAdvanceInterval, (_) => _advance());
  }

  void _pauseAutoPlayFromUser() {
    if (_n <= 1) return;
    _timer?.cancel();
    _timer = null;
    _resumeCooldownTimer?.cancel();
    _resumeCooldownTimer = null;
    _pausedByUser = true;
  }

  void _scheduleResumeCooldown() {
    if (_n <= 1 || !_pausedByUser) return;
    _resumeCooldownTimer?.cancel();
    _resumeCooldownTimer = Timer(_resumeCooldown, () {
      _resumeCooldownTimer = null;
      if (!mounted) return;
      _pausedByUser = false;
      _startTimer();
    });
  }

  bool _isScrollBusy() {
    final c = _pageController;
    if (c == null || !c.hasClients) return false;
    return c.position.isScrollingNotifier.value;
  }

  void _onUserPointerDown(PointerDownEvent event) {
    _pauseAutoPlayFromUser();
  }

  void _onUserPointerUpOrCancel() {
    if (_n <= 1 || !_pausedByUser) return;
    if (!_isScrollBusy()) {
      _scheduleResumeCooldown();
    }
  }

  bool _onScrollNotification(ScrollNotification n) {
    if (n is ScrollStartNotification && n.dragDetails != null) {
      _pauseAutoPlayFromUser();
    }
    if (n is ScrollEndNotification) {
      if (_pausedByUser && !_programmaticMove) {
        _scheduleResumeCooldown();
      }
    }
    return false;
  }

  void _advance({int layoutRetries = 8}) {
    if (!mounted || _n <= 1) return;
    final c = _pageController;
    if (c == null || !c.hasClients) {
      if (layoutRetries <= 0) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _advance(layoutRetries: layoutRetries - 1);
      });
      return;
    }
    final pos = c.position;
    if (pos.isScrollingNotifier.value) return;
    final cur =
        (c.page ?? c.initialPage.toDouble()).round().clamp(0, _itemCount - 1);
    final next = (cur + 1).clamp(0, _itemCount - 1);
    _programmaticMove = true;
    c.animateToPage(
      next,
      duration: _snapDuration,
      curve: Curves.easeOutCubic,
    ).whenComplete(() {
      if (!mounted) {
        _programmaticMove = false;
        return;
      }
      try {
        _rebalancePages(synchronous: true);
      } finally {
        _programmaticMove = false;
      }
    });
  }

  @override
  void didUpdateWidget(covariant _HomeBannerCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.banners.length != widget.banners.length) {
      _resumeCooldownTimer?.cancel();
      _resumeCooldownTimer = null;
      _pausedByUser = false;
      _attachPageController();
      _startTimer();
      setState(() {});
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _resumeCooldownTimer?.cancel();
    _pageController?.removeListener(_onPageChanged);
    _pageController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final maps = _bannerMaps();
    final cardW = _n <= 1
        ? min(_singleBannerMaxWidth, _viewportWidth)
        : _carouselCardWidth;
    return SizedBox(
      height: _height,
      child: NotificationListener<ScrollNotification>(
        onNotification: _onScrollNotification,
        child: Listener(
          onPointerDown: _onUserPointerDown,
          onPointerUp: (_) => _onUserPointerUpOrCancel(),
          onPointerCancel: (_) => _onUserPointerUpOrCancel(),
          child: PageView.builder(
            controller: _pageController!,
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(
              parent: PageScrollPhysics(),
            ),
            padEnds: true,
            itemCount: _itemCount,
            itemBuilder: (context, index) {
              final b = maps[_n <= 1 ? 0 : index % _n];
              final imageUrl =
                  (b['imageUrl'] ?? b['image_url'] ?? '').toString();
              final linkUrl =
                  (b['linkUrl'] ?? b['link_url'] ?? '').toString();
              final dpr = MediaQuery.devicePixelRatioOf(context);
              final memW = (cardW * dpr).round().clamp(200, 1600);
              final memH = (_height * dpr).round().clamp(120, 1200);

              return Center(
                child: GestureDetector(
                  onTap: () async {
                    if (linkUrl.isNotEmpty) {
                      final uri = Uri.parse(linkUrl);
                      try {
                        if (await canLaunchUrl(uri)) {
                          await launchUrl(uri,
                              mode: LaunchMode.externalApplication);
                        }
                      } catch (e) {
                        debugPrint('Failed to launch banner link: $e');
                      }
                    }
                  },
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Stack(
                      children: [
                        SizedBox(
                          width: cardW,
                          height: _height,
                          child: PlanFeedImage(
                            imageUrl: imageUrl,
                            memCacheWidth: memW,
                            memCacheHeight: memH,
                          ),
                        ),
                        SizedBox(
                          width: cardW,
                          height: _height,
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.transparent,
                                  Colors.black.withOpacity(0.2),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _HomeTab extends StatelessWidget {
  final AppUser user;
  /// Single future for banners + curated so one [FutureBuilder] schedules one loading→data transition.
  final Future<InnHomeFeedData> homeFeedFuture;
  final Future<void> Function() onRefreshHomeFeed;
  final int homeFeedRefreshGeneration;
  final VoidCallback onOpenPlansTab;
  final VoidCallback onOpenActivitiesTab;

  const _HomeTab({
    required this.user,
    required this.homeFeedFuture,
    required this.onRefreshHomeFeed,
    required this.homeFeedRefreshGeneration,
    required this.onOpenPlansTab,
    required this.onOpenActivitiesTab,
  });

  Widget _plansSectionHeader(BuildContext context) {
    final textColor = Theme.of(context).textTheme.bodyLarge?.color;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Plans',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: textColor,
            ),
          ),
          GestureDetector(
            onTap: onOpenPlansTab,
            behavior: HitTestBehavior.opaque,
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'More',
                  style: TextStyle(
                    fontSize: 15,
                    color: innGreen,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: innGreen,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _notificationCountText(int count) {
    if (count > 9) {
      return '+9';
    }
    return count.toString();
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final secondaryTextColor =
        isDark ? Colors.grey.shade400 : Colors.grey.shade600;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;

    return Scaffold(
      primary: false,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: onRefreshHomeFeed,
          child: SingleChildScrollView(
            primary: false,
            physics: const AlwaysScrollableScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 32),
                // Header with app logo and notification
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // App Logo
                      Image.asset(
                        'assets/Logo.png',
                        width: 98,
                        height: 45,
                        fit: BoxFit.contain,
                        alignment: Alignment.centerLeft,
                      ),
                      const Spacer(),
                      if (kDebugMode)
                        TextButton(
                          onPressed: () async {
                            try {
                              await InnApiService().sendPushTestToMe();
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Sent push test (check notifications / system tray).'),
                                ),
                              );
                            } catch (e) {
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Push test failed: $e'),
                                ),
                              );
                            }
                          },
                          child: const Text('Push test'),
                        ),
                      // Notification Icon with Badge
                      Consumer<UserNotificationProvider>(
                        builder: (context, notif, _) {
                          final notificationCount = notif.unreadCount;
                          return Stack(
                            clipBehavior: Clip.none,
                            children: [
                              IconButton(
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                                icon: SvgPicture.asset(
                                  'assets/notification.svg',
                                  width: 24,
                                  height: 24,
                                  colorFilter: ColorFilter.mode(
                                    Theme.of(context).brightness ==
                                            Brightness.dark
                                        ? Colors.white
                                        : Colors.black,
                                    BlendMode.srcIn,
                                  ),
                                ),
                                onPressed: () async {
                                  await Navigator.push<void>(
                                    context,
                                    MaterialPageRoute<void>(
                                      builder: (pushContext) =>
                                          ChangeNotifierProvider<
                                              UserNotificationProvider>.value(
                                        value: notif,
                                        child: UserNotificationsScreen(
                                          user: user,
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                              if (notificationCount > 0)
                                Positioned(
                                  top: 2,
                                  right: 2,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFA0226),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    constraints: const BoxConstraints(
                                      minWidth: 18,
                                      minHeight: 18,
                                    ),
                                    child: Text(
                                      _HomeTab._notificationCountText(
                                        notificationCount,
                                      ),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                FutureBuilder<InnHomeFeedData>(
                  future: homeFeedFuture,
                  builder: (context, snap) {
                    if (snap.connectionState == ConnectionState.waiting &&
                        !snap.hasData) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const InnHomeBannersSkeleton(),
                          const SizedBox(height: 38),
                          _plansSectionHeader(context),
                          const InnCuratedPlansHorizontalSkeleton(),
                        ],
                      );
                    }
                    if (snap.hasError) {
                      debugPrint('HOME FEED ERROR: ${snap.error}');
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Text(
                          'Couldn\'t load home content.',
                          style: TextStyle(
                            fontSize: 14,
                            color: isDark
                                ? Colors.grey.shade400
                                : Colors.grey.shade600,
                          ),
                        ),
                      );
                    }
                    final feed = snap.data!;
                    final banners = feed.banners;
                    final plans = feed.curated;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (banners.isEmpty)
                          const SizedBox.shrink()
                        else
                          _HomeBannerCarousel(
                            banners: banners,
                            screenWidth: screenWidth,
                          ),
                        HomeActiveTicketsSection(
                          user: user,
                          textColor: textColor,
                          secondaryTextColor: secondaryTextColor,
                          refreshGeneration: homeFeedRefreshGeneration,
                        ),
                        _plansSectionHeader(context),
                        plans.isEmpty
                            ? Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 24),
                                child: Text(
                                  'No plans yet.',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: isDark
                                        ? Colors.grey.shade400
                                        : Colors.grey.shade600,
                                  ),
                                ),
                              )
                            : SizedBox(
                                height: PlanFeedCard.tightCarouselHeight(
                                  screenWidth * 0.75,
                                  textScaler:
                                      MediaQuery.textScalerOf(context),
                                ),
                                child: ListView.builder(
                                  scrollDirection: Axis.horizontal,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 24),
                                  itemCount: plans.length,
                                  itemBuilder: (context, index) {
                                    final p =
                                        plans[index] as Map<String, dynamic>;
                                    final planId =
                                        (p['id'] ?? p['planId'] ?? p['plan_id'])
                                            ?.toString();
                                    final title = p['title'] as String? ?? '';
                                    final description =
                                        p['description'] as String? ?? '';
                                    final imageUrl = p['imageUrl'] as String? ??
                                        p['image_url'] as String? ??
                                        'https://via.placeholder.com/400x200';
                                    final tags = (p['tags'] as List<dynamic>?)
                                            ?.map((e) => e.toString())
                                            .toList() ??
                                        (p['category'] != null
                                            ? [p['category'].toString()]
                                            : <String>[]);
                                    final rawActs =
                                        p['activities'] as List<dynamic>?;
                                    final activities = rawActs != null
                                        ? rawActs
                                            .map((e) =>
                                                Map<String, dynamic>.from(
                                                    e as Map))
                                            .toList()
                                        : <Map<String, dynamic>>[];
                                    final location = p['location'] as String?;
                                    final price = (p['price'] is num)
                                        ? p['price'] as num?
                                        : null;
                                    final capacity = (p['capacity'] is int)
                                        ? p['capacity'] as int?
                                        : ((p['capacity'] is num)
                                            ? (p['capacity'] as num).toInt()
                                            : null);
                                    final heroKey =
                                        planId != null && planId.isNotEmpty
                                            ? 'in_plan_$planId'
                                            : 'in_plan_$index';
                                    final cardWidth =
                                        MediaQuery.sizeOf(context).width *
                                            0.75;
                                    return Padding(
                                      padding: EdgeInsets.only(
                                          right: index < plans.length - 1
                                              ? 16
                                              : 0),
                                      child: Align(
                                        alignment: Alignment.topCenter,
                                        child: SizedBox(
                                          width: cardWidth,
                                          child: PlanFeedCard(
                                          user: user,
                                          imageUrl: imageUrl,
                                          title: title,
                                          description: description,
                                          tags: tags,
                                          isSaved: false,
                                          heroTag: heroKey,
                                          isInOfficial: true,
                                          curatedPlanId: planId != null &&
                                                  planId.isNotEmpty
                                              ? planId
                                              : null,
                                          curatedActivityMaps: planId ==
                                                      null ||
                                                  planId.isEmpty
                                              ? (activities.isNotEmpty
                                                  ? activities
                                                  : null)
                                              : null,
                                          curatedLocation: planId == null ||
                                                  planId.isEmpty
                                              ? location
                                              : null,
                                          curatedPrice: planId == null ||
                                                  planId.isEmpty
                                              ? price
                                              : null,
                                          curatedCapacity: planId == null ||
                                                  planId.isEmpty
                                              ? capacity
                                              : null,
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                      ],
                    );
                  },
                ),
                HomeActivitiesVendorsSection(
                  key: ValueKey<String>(
                    'home_activities_vendors_$homeFeedRefreshGeneration',
                  ),
                  user: user,
                  onSeeMore: onOpenActivitiesTab,
                ),
                HomePublicActivitiesSection(
                  key: ValueKey<String>(
                    'home_public_activities_$homeFeedRefreshGeneration',
                  ),
                  user: user,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

