import 'dart:convert';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';
import 'package:app/user/pages/hosted_plan_detail_screen.dart';
import 'package:app/user/pages/curated_plan_detail_host.dart';
import 'package:app/user/pages/plan_detail_screen.dart';
import 'package:app/services/favorites_service.dart';
import 'package:app/user/pages/public_plan_detail_screen.dart';
import 'package:app/user/widgets/plan_cover_layout.dart';
import 'package:app/widgets/inn_profile_photo.dart';

/// Image for plan/banner feeds (network, asset path, or data URL).
class PlanFeedImage extends StatelessWidget {
  final String imageUrl;

  /// Decode size for [CachedNetworkImage] memory cache (physical pixels); lowers decode cost.
  final int? memCacheWidth;
  final int? memCacheHeight;

  const PlanFeedImage({
    super.key,
    required this.imageUrl,
    this.memCacheWidth,
    this.memCacheHeight,
  });

  @override
  Widget build(BuildContext context) {
    if (imageUrl.isEmpty) return _placeholder(context);
    if (imageUrl.startsWith('data:image')) {
      try {
        final base64Str =
            imageUrl.contains(',') ? imageUrl.split(',').last : imageUrl;
        final bytes = base64Decode(base64Str);
        return Image.memory(
          bytes,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _placeholder(context),
        );
      } catch (_) {
        return _placeholder(context);
      }
    }
    final u = imageUrl.trim();
    if (u.startsWith('http://') || u.startsWith('https://')) {
      return CachedNetworkImage(
        imageUrl: u,
        fit: BoxFit.cover,
        memCacheWidth: memCacheWidth,
        memCacheHeight: memCacheHeight,
        placeholder: (_, __) => _placeholder(context),
        errorWidget: (_, __, ___) => _placeholder(context),
      );
    }
    return Image.network(
      imageUrl,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) => _placeholder(context),
    );
  }

  Widget _placeholder(BuildContext context) {
    return Container(
      color: Theme.of(context).brightness == Brightness.dark
          ? Colors.grey.shade800
          : Colors.grey.shade300,
      child: Icon(
        Icons.image_not_supported,
        size: 50,
        color: Colors.grey.shade500,
      ),
    );
  }
}

/// Plan / curated card used on home and activities feeds.
class PlanFeedCard extends StatefulWidget {
  final AppUser? user;
  final String? hostedPlanId;
  final bool isHostView;
  final String imageUrl;
  final String title;
  final String description;
  final List<String> tags;
  final bool isSaved;
  final bool isSoldOut;
  final String? hostUsername;
  final String? hostImageUrl;
  final String? hostUid;
  final String heroTag;
  final List<String?>? mockParticipantImages;
  final bool isInOfficial;
  final List<Map<String, dynamic>>? curatedActivityMaps;
  final String? curatedLocation;
  final num? curatedPrice;
  final int? curatedCapacity;

  /// When set with [isInOfficial], opens [CuratedPlanDetailHost] (GET /api/plans/:id) instead of inlining activities.
  final String? curatedPlanId;
  final VoidCallback? onReturnFromDetail;
  final bool openOnTap;

  /// Title on home / curated overlay cards (image + fade only).
  static const double _overlayTitleFontSize = 22;
  static const double _tightDescFontSize = 13;
  static const double _tightDescLineHeight = 1.35;
  static const double _titleDescGap = 10;

  /// Carousel height for overlay plan cards (image area only).
  static double tightCarouselHeight(
    double cardWidth, {
    TextScaler textScaler = TextScaler.noScaling,
  }) {
    return PlanCoverLayout.feedCoverDisplayHeight(cardWidth);
  }

  const PlanFeedCard({
    super.key,
    this.user,
    this.hostedPlanId,
    this.isHostView = false,
    required this.imageUrl,
    required this.title,
    required this.description,
    required this.tags,
    required this.isSaved,
    this.isSoldOut = false,
    this.hostUsername,
    this.hostImageUrl,
    this.hostUid,
    required this.heroTag,
    this.mockParticipantImages,
    this.isInOfficial = false,
    this.curatedActivityMaps,
    this.curatedLocation,
    this.curatedPrice,
    this.curatedCapacity,
    this.curatedPlanId,
    this.onReturnFromDetail,
    this.openOnTap = true,
  });

  @override
  State<PlanFeedCard> createState() => _PlanFeedCardState();
}

class _PlanFeedCardState extends State<PlanFeedCard>
    with SingleTickerProviderStateMixin {
  late bool _isSaved;
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _isSaved = widget.isSaved;
    _syncSavedFromFavorites();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.95).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _syncSavedFromFavorites() async {
    final planId = widget.curatedPlanId?.trim() ?? '';
    final uid = widget.user?.uid.trim() ?? '';
    if (planId.isEmpty || uid.isEmpty) return;
    final saved =
        await FavoritesService.instance.isPlanFavorite(uid, planId);
    if (!mounted) return;
    setState(() => _isSaved = saved);
  }

  void _onCardTap() {
    _animationController.forward().then((_) {
      _animationController.reverse();
    });
    if (widget.hostedPlanId != null && widget.user != null) {
      if (widget.isHostView) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => HostedPlanDetailScreen(
              user: widget.user!,
              hostedPlanId: widget.hostedPlanId!,
            ),
          ),
        );
        return;
      }
      Navigator.of(context).push(
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 400),
          reverseTransitionDuration: const Duration(milliseconds: 350),
          pageBuilder: (context, animation, secondaryAnimation) {
            return PublicPlanDetailScreen(
              user: widget.user!,
              hostedPlanId: widget.hostedPlanId!,
            );
          },
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final curvedAnimation = CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
              reverseCurve: Curves.easeInCubic,
            );
            return FadeTransition(
              opacity: curvedAnimation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.05),
                  end: Offset.zero,
                ).animate(curvedAnimation),
                child: child,
              ),
            );
          },
        ),
      );
      return;
    }
    if (widget.curatedPlanId != null &&
        widget.user != null &&
        widget.isInOfficial) {
      Navigator.of(context)
          .push(
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 400),
          reverseTransitionDuration: const Duration(milliseconds: 350),
          pageBuilder: (context, animation, secondaryAnimation) {
            return CuratedPlanDetailHost(
              planId: widget.curatedPlanId!,
              user: widget.user!,
              heroTag: widget.heroTag,
              previewImageUrl: widget.imageUrl,
              previewTitle: widget.title,
            );
          },
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final curvedAnimation = CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
              reverseCurve: Curves.easeInCubic,
            );
            return FadeTransition(
              opacity: curvedAnimation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.05),
                  end: Offset.zero,
                ).animate(curvedAnimation),
                child: child,
              ),
            );
          },
        ),
      )
          .then((_) {
        widget.onReturnFromDetail?.call();
      });
      return;
    }
    Navigator.of(context)
        .push(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 400),
        reverseTransitionDuration: const Duration(milliseconds: 350),
        pageBuilder: (context, animation, secondaryAnimation) {
          return PlanDetailScreen(
            user: widget.user,
            planId: widget.curatedPlanId,
            imageUrl: widget.imageUrl,
            title: widget.title,
            description: widget.description,
            tags: widget.tags,
            isSaved: _isSaved,
            hostUsername: widget.hostUsername,
            heroTag: widget.heroTag,
            activityMaps: widget.curatedActivityMaps,
            location: widget.curatedLocation,
            price: widget.curatedPrice,
            capacity: widget.curatedCapacity,
          );
        },
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final curvedAnimation = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
          return FadeTransition(
            opacity: curvedAnimation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.05),
                end: Offset.zero,
              ).animate(curvedAnimation),
              child: child,
            ),
          );
        },
      ),
    )
        .then((_) {
      widget.onReturnFromDetail?.call();
    });
  }

  /// Title + description only (no host row or participant avatars).
  bool get _useTightLayout {
    final noHost = widget.hostUsername == null;
    final noAvatars = widget.mockParticipantImages == null ||
        widget.mockParticipantImages!.isEmpty;
    return noHost && noAvatars;
  }

  Widget _textBody(BuildContext context, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.hostUsername != null) ...[
          Row(
            children: [
              if (widget.isInOfficial)
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.asset(
                    widget.hostImageUrl ?? 'assets/splash logo.png',
                    width: 32,
                    height: 32,
                    fit: BoxFit.cover,
                  ),
                )
              else
                InnProfilePhoto(
                  profilePhotoUrl: widget.hostImageUrl,
                  radius: 16,
                ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.hostUsername!,
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark
                        ? Colors.grey.shade400
                        : Colors.grey.shade700,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
        ],
        Text(
          widget.title,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: Theme.of(context).textTheme.bodyLarge?.color,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: PlanFeedCard._titleDescGap),
        Text(
          widget.description,
          style: TextStyle(
            fontSize: PlanFeedCard._tightDescFontSize,
            height: PlanFeedCard._tightDescLineHeight,
            color:
                isDark ? Colors.grey.shade400 : Colors.grey.shade600,
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  /// Home / curated list: image with bottom fade, title, and description.
  Widget _overlayImageCard(bool isDark, Widget imageSection) {
    final description = widget.description.trim();
    return Stack(
      fit: StackFit.expand,
      children: [
        imageSection,
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.transparent,
                  Colors.black.withOpacity(0.35),
                  Colors.black.withOpacity(0.9),
                ],
                stops: const [0.4, 0.68, 1.0],
              ),
            ),
          ),
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 18,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.title,
                style: const TextStyle(
                  fontSize: PlanFeedCard._overlayTitleFontSize,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  height: 1.2,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              if (description.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  description,
                  style: TextStyle(
                    fontSize: PlanFeedCard._tightDescFontSize,
                    height: PlanFeedCard._tightDescLineHeight,
                    color: Colors.white.withOpacity(0.85),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
        if (widget.isSoldOut) _soldOutOverlay(),
      ],
    );
  }

  Widget _soldOutOverlay() {
    return Positioned.fill(
      child: Container(
        color: Colors.black.withOpacity(0.6),
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.red,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text(
              'SOLD OUT',
              style: TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.1,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _imageStack(bool isDark, Widget imageSection) {
    return Stack(
      children: [
        imageSection,
        Positioned.fill(
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.transparent,
                  Colors.black.withOpacity(0.4),
                ],
              ),
            ),
          ),
        ),
        if (widget.isSoldOut) _soldOutOverlay(),
      ],
    );
  }

  Widget _buildCoverImage(double width, double dpr) {
    final fullH = PlanCoverLayout.imageHeightForWidth(width);
    final displayH = PlanCoverLayout.feedCoverDisplayHeight(width);
    final mem = PlanCoverLayout.memCacheSize(width, dpr);
    final image = PlanFeedImage(
      imageUrl: widget.imageUrl,
      memCacheWidth: mem.width,
      memCacheHeight: mem.height,
    );

    if (displayH >= fullH - 1) {
      return AspectRatio(
        aspectRatio: PlanCoverLayout.aspectRatio,
        child: image,
      );
    }

    return SizedBox(
      width: width,
      height: displayH,
      child: ClipRect(
        child: Align(
          alignment: Alignment.center,
          child: SizedBox(
            width: width,
            height: fullH,
            child: image,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final dpr = MediaQuery.devicePixelRatioOf(context);

    return ScaleTransition(
      scale: _scaleAnimation,
      child: GestureDetector(
        onTap: (widget.isSoldOut || !widget.openOnTap) ? null : _onCardTap,
        child: Container(
          decoration: BoxDecoration(
            color: _useTightLayout ? Colors.transparent : Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(isDark ? 0.2 : 0.05),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final w = constraints.maxWidth.isFinite &&
                        constraints.maxWidth > 0
                    ? constraints.maxWidth
                    : MediaQuery.sizeOf(context).width;
                final cover = _buildCoverImage(w, dpr);
                final overlayH = PlanCoverLayout.feedCoverDisplayHeight(w);
                return _useTightLayout
                    ? SizedBox(
                        width: w,
                        height: overlayH,
                        child: _overlayImageCard(isDark, cover),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _imageStack(isDark, cover),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _textBody(context, isDark),
                                  const Spacer(),
                                  if (widget.hostUsername != null)
                                    PlanFeedAvatarStack(
                                      participantImages:
                                          widget.mockParticipantImages ?? [],
                                      isDark: isDark,
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class PlanFeedAvatarStack extends StatelessWidget {
  final List<String?> participantImages;
  final bool isDark;

  const PlanFeedAvatarStack({
    super.key,
    required this.participantImages,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    if (participantImages.isEmpty) return const SizedBox.shrink();

    final displayCount =
        participantImages.length > 3 ? 3 : participantImages.length;
    final remainingCount = participantImages.length - 3;

    return Row(
      children: [
        SizedBox(
          height: 28,
          width: (displayCount - 1) * 20.0 + 28,
          child: Stack(
            children: List.generate(displayCount, (index) {
              final imageUrl = participantImages[index];
              return Positioned(
                left: index * 20.0,
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isDark ? const Color(0xFF1C1C1E) : Colors.white,
                      width: 2,
                    ),
                  ),
                  child: InnProfilePhoto(
                    profilePhotoUrl: imageUrl,
                    radius: 14,
                  ),
                ),
              );
            }),
          ),
        ),
        const SizedBox(width: 8),
        if (remainingCount > 0)
          Text(
            '+$remainingCount ',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: innGreen,
            ),
          ),
        const Text(
          'joined',
          style: TextStyle(
            fontSize: 12,
            color: innGreen,
          ),
        ),
      ],
    );
  }
}
