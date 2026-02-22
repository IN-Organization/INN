import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';
import 'package:app/models/plan_models.dart';
import 'package:app/user/pages/host_plan_choice_screen.dart';

class PlanDetailScreen extends StatefulWidget {
  final String imageUrl;
  final String title;
  final String description;
  final List<String> tags;
  final bool isSaved;
  final String? hostUsername;
  final String heroTag;
  final AppUser? user;

  const PlanDetailScreen({
    Key? key,
    required this.imageUrl,
    required this.title,
    required this.description,
    required this.tags,
    required this.isSaved,
    this.hostUsername,
    required this.heroTag,
    this.user,
  }) : super(key: key);

  @override
  State<PlanDetailScreen> createState() => _PlanDetailScreenState();
}

class _PlanDetailScreenState extends State<PlanDetailScreen> {
  late bool _isSaved;
  int _currentImageIndex = 0;
  late final PageController _imagePageController;
  int? _expandedActivityIndex;

  // Activities for this plan (would come from backend in production)
  late final List<_Activity> _activities;

  @override
  void initState() {
    super.initState();
    _isSaved = widget.isSaved;
    _imagePageController = PageController();
    _activities = _generateActivities();
  }

  @override
  void dispose() {
    _imagePageController.dispose();
    super.dispose();
  }

  void _toggleSave() {
    setState(() {
      _isSaved = !_isSaved;
    });
    HapticFeedback.lightImpact();
  }

  void _toggleActivity(int index) {
    HapticFeedback.selectionClick();
    setState(() {
      _expandedActivityIndex = _expandedActivityIndex == index ? null : index;
    });
  }

  List<_Activity> _generateActivities() {
    final lower = widget.title.toLowerCase();

    if (lower.contains('sunset') || lower.contains('dinner')) {
      return [
        _Activity(
          name: 'Meet & Greet',
          time: '6:00 PM',
          endTime: '6:30 PM',
          location: 'The Olive Garden Lounge',
          description:
              'Arrive and meet the group at the lounge entrance. Complimentary welcome drinks will be served.',
          imageUrl:
              'https://images.unsplash.com/photo-1517248135467-4c7edcad34c4?w=400',
        ),
        _Activity(
          name: 'Sunset Viewing',
          time: '6:30 PM',
          endTime: '7:15 PM',
          location: 'Skyline Terrace, 12th Floor',
          description:
              'Head to the open-air terrace for golden hour views over the city skyline.',
          imageUrl:
              'https://images.unsplash.com/photo-1506929562872-bb421503ef21?w=400',
        ),
        _Activity(
          name: 'Dinner',
          time: '7:30 PM',
          endTime: '9:15 PM',
          location: 'Nara Restaurant',
          description:
              'Three-course set menu with vegetarian and dietary options available. Drinks not included.',
          imageUrl:
              'https://images.unsplash.com/photo-1414235077428-338989a2e8c0?w=400',
        ),
        _Activity(
          name: 'Wrap Up & Socials',
          time: '9:15 PM',
          endTime: '10:00 PM',
          location: 'Nara Lounge Area',
          description:
              'Wind down with dessert and coffee. Exchange contacts and plan your next outing.',
          imageUrl:
              'https://images.unsplash.com/photo-1529543544282-ea99407407c1?w=400',
        ),
      ];
    } else if (lower.contains('padel') || lower.contains('brunch')) {
      return [
        _Activity(
          name: 'Warm-Up & Teams',
          time: '9:00 AM',
          endTime: '9:30 AM',
          location: 'Urban Padel Club',
          description:
              'Quick warm-up session and team formation. All skill levels welcome, equipment provided.',
          imageUrl:
              'https://images.unsplash.com/photo-1554068865-24cecd4e34b8?w=400',
        ),
        _Activity(
          name: 'Padel Matches',
          time: '9:30 AM',
          endTime: '11:00 AM',
          location: 'Courts 3 & 4, Urban Padel Club',
          description:
              'Round-robin format so everyone plays. Water and towels provided courtside.',
          imageUrl:
              'https://images.unsplash.com/photo-1526232761682-d26e03ac148e?w=400',
        ),
        _Activity(
          name: 'Brunch',
          time: '11:30 AM',
          endTime: '1:00 PM',
          location: 'The Hamptons Cafe',
          description:
              'Laid-back brunch spread with avocado toast, fresh juices, and more. Dine-in seating reserved.',
          imageUrl:
              'https://images.unsplash.com/photo-1504674900247-0877df9cc836?w=400',
        ),
      ];
    } else {
      return [
        _Activity(
          name: 'Arrival & Kit Up',
          time: '5:00 PM',
          endTime: '5:30 PM',
          location: 'Al Barsha Sports Complex',
          description:
              'Check in at the front desk, pick up your jersey, and get warmed up on the pitch.',
          imageUrl:
              'https://images.unsplash.com/photo-1431324155629-1a6deb1dec8d?w=400',
        ),
        _Activity(
          name: 'Friendly Match',
          time: '5:30 PM',
          endTime: '7:00 PM',
          location: 'Pitch 2, Al Barsha Sports Complex',
          description:
              'Two 30-minute halves with a short break. Mixed ability teams, referee provided.',
          imageUrl:
              'https://images.unsplash.com/photo-1574629810360-7efbbe195018?w=400',
        ),
        _Activity(
          name: 'Street Food Tour',
          time: '7:30 PM',
          endTime: '9:00 PM',
          location: '2nd December Street',
          description:
              'Walk through the local food stalls and try shawarma, manakish, and fresh juices from three vendors.',
          imageUrl:
              'https://images.unsplash.com/photo-1504544750208-dc0358e63f7f?w=400',
        ),
        _Activity(
          name: 'Chai & Chill',
          time: '9:00 PM',
          endTime: '9:45 PM',
          location: 'Karak House',
          description:
              'End the night with traditional karak chai and casual conversation.',
          imageUrl:
              'https://images.unsplash.com/photo-1544787219-7f47ccb76574?w=400',
        ),
      ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final secondaryColor = isDark ? Colors.grey.shade400 : Colors.grey.shade600;
    final screenWidth = MediaQuery.of(context).size.width;
    final imageHeight = (screenWidth * 0.7).clamp(250.0, 400.0);

    // Plan cover images (would come from backend)
    final planImages = [
      widget.imageUrl,
      widget.imageUrl,
    ];

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Stack(
        children: [
          CustomScrollView(
            physics: const ClampingScrollPhysics(),
            slivers: [
              // ── Cover Image ──
              SliverToBoxAdapter(
                child: Stack(
                  children: [
                    Hero(
                      tag: widget.heroTag,
                      child: SizedBox(
                        height: imageHeight,
                        width: double.infinity,
                        child: PageView.builder(
                          controller: _imagePageController,
                          itemCount: planImages.length,
                          onPageChanged: (i) =>
                              setState(() => _currentImageIndex = i),
                          itemBuilder: (context, index) {
                            return _CoverImage(
                              url: planImages[index],
                              isDark: isDark,
                            );
                          },
                        ),
                      ),
                    ),
                    // Bottom gradient
                    Positioned(
                      bottom: 0,
                      left: 0,
                      right: 0,
                      height: 100,
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              Colors.black.withOpacity(0.45),
                            ],
                          ),
                        ),
                      ),
                    ),
                    // Dots
                    if (planImages.length > 1)
                      Positioned(
                        bottom: 14,
                        left: 0,
                        right: 0,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(
                            planImages.length,
                            (i) => AnimatedContainer(
                              duration: const Duration(milliseconds: 250),
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              width: _currentImageIndex == i ? 20 : 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: _currentImageIndex == i
                                    ? Colors.white
                                    : Colors.white38,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                        ),
                      ),
                    // Back + Save
                    Positioned(
                      top: MediaQuery.of(context).padding.top + 8,
                      left: 14,
                      right: 14,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _CircleButton(
                            icon: Icons.arrow_back_rounded,
                            onTap: () => Navigator.of(context).pop(),
                          ),
                          _CircleButton(
                            icon: _isSaved
                                ? Icons.favorite
                                : Icons.favorite_border,
                            iconColor:
                                _isSaved ? Colors.red : Colors.grey.shade700,
                            onTap: _toggleSave,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // ── Content ──
              SliverToBoxAdapter(
                child: Container(
                  decoration: BoxDecoration(
                    color: Theme.of(context).scaffoldBackgroundColor,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(24),
                      topRight: Radius.circular(24),
                    ),
                  ),
                  transform: Matrix4.translationValues(0, -24, 0),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: screenWidth > 600 ? 32 : 22,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 44),

                        // Tags
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children:
                              widget.tags.map((t) => _Tag(label: t)).toList(),
                        ),
                        const SizedBox(height: 14),

                        // Title
                        Text(
                          widget.title,
                          style: TextStyle(
                            fontSize: screenWidth > 400 ? 24 : 21,
                            fontWeight: FontWeight.w800,
                            color: textColor,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 10),

                        // Host row (public plans)
                        if (widget.hostUsername != null) ...[
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 16,
                                backgroundColor: isDark
                                    ? const Color(0xFF2A2A2A)
                                    : Colors.grey.shade200,
                                child: Icon(Icons.person,
                                    size: 18, color: secondaryColor),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'by ',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: secondaryColor,
                                ),
                              ),
                              Text(
                                widget.hostUsername!,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: innGreen,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                        ],

                        // Quick info chips
                        _buildQuickInfo(isDark, secondaryColor),
                        const SizedBox(height: 22),

                        // Divider
                        Divider(
                          color: isDark
                              ? const Color(0xFF2B2B2B)
                              : Colors.grey.shade200,
                          height: 1,
                        ),
                        const SizedBox(height: 22),

                        // About
                        Text(
                          'About',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: textColor,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          widget.description,
                          style: TextStyle(
                            fontSize: 14,
                            color: secondaryColor,
                            height: 1.55,
                          ),
                        ),
                        const SizedBox(height: 26),

                        // Divider
                        Divider(
                          color: isDark
                              ? const Color(0xFF2B2B2B)
                              : Colors.grey.shade200,
                          height: 1,
                        ),
                        const SizedBox(height: 22),

                        // ── Activities Timeline ──
                        Text(
                          'Activities',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: textColor,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${_activities.length} activities \u2022 ${_activities.first.time} \u2013 ${_activities.last.endTime}',
                          style: TextStyle(
                            fontSize: 13,
                            color: secondaryColor,
                          ),
                        ),
                        const SizedBox(height: 18),

                        // Activity cards
                        ...List.generate(_activities.length, (index) {
                          return _ActivityCard(
                            activity: _activities[index],
                            index: index,
                            isLast: index == _activities.length - 1,
                            isExpanded: _expandedActivityIndex == index,
                            isDark: isDark,
                            textColor: textColor,
                            secondaryColor: secondaryColor,
                            onTap: () => _toggleActivity(index),
                          );
                        }),

                        // Bottom padding for the sticky bar
                        SizedBox(
                          height: 100 + MediaQuery.of(context).padding.bottom,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),

          // ── Bottom Bar ──
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: _buildBottomBar(isDark),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickInfo(bool isDark, Color secondaryColor) {
    final bgColor = isDark ? const Color(0xFF1E1E1E) : const Color(0xFFF4F6F8);

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        _QuickChip(
          icon: Icons.calendar_today_rounded,
          text: 'Sat, Feb 22',
          bgColor: bgColor,
          secondaryColor: secondaryColor,
        ),
        _QuickChip(
          icon: Icons.access_time_rounded,
          text: '${_activities.first.time} \u2013 ${_activities.last.endTime}',
          bgColor: bgColor,
          secondaryColor: secondaryColor,
        ),
        _QuickChip(
          icon: Icons.people_outline_rounded,
          text: 'Up to 12',
          bgColor: bgColor,
          secondaryColor: secondaryColor,
        ),
        _QuickChip(
          icon: Icons.location_on_outlined,
          text: 'Downtown',
          bgColor: bgColor,
          secondaryColor: secondaryColor,
        ),
      ],
    );
  }

  Widget _buildBottomBar(bool isDark) {
    return Container(
      padding: EdgeInsets.only(
        left: 22,
        right: 22,
        top: 14,
        bottom: MediaQuery.of(context).padding.bottom + 14,
      ),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        border: Border(
          top: BorderSide(
            color: isDark ? const Color(0xFF2B2B2B) : Colors.grey.shade200,
          ),
        ),
      ),
      child: Row(
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Free',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: Theme.of(context).textTheme.bodyLarge?.color,
                ),
              ),
              Text(
                'per person',
                style: TextStyle(
                  fontSize: 12,
                  color: isDark ? Colors.grey.shade500 : Colors.grey.shade500,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(width: 20),
          Expanded(
            child: GestureDetector(
              onTap: () {
                HapticFeedback.mediumImpact();
                if (widget.user != null) {
                  _openHostPlanChoice();
                } else {
                  _showJoinSheet();
                }
              },
              child: Container(
                height: 50,
                decoration: BoxDecoration(
                  color: innGreen,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Center(
                  child: Text(
                    'Host Plan',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _openHostPlanChoice() {
    final activities = _activities
        .map((a) => PlanActivity(
              name: a.name,
              time: a.time,
              endTime: a.endTime,
              location: a.location,
              description: a.description,
              imageUrl: a.imageUrl,
              needsReservation: true,
            ))
        .toList();
    final template = PlanTemplate(
      title: widget.title,
      description: widget.description,
      tags: widget.tags,
      imageUrl: widget.imageUrl,
      activities: activities,
    );
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => HostPlanChoiceScreen(
          user: widget.user!,
          template: template,
        ),
      ),
    );
  }

  void _showJoinSheet() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: EdgeInsets.only(
          left: 24,
          right: 24,
          top: 28,
          bottom: MediaQuery.of(ctx).padding.bottom + 24,
        ),
        decoration: BoxDecoration(
          color: Theme.of(ctx).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(24),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: isDark ? Colors.grey.shade700 : Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 22),
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: innGreen.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.celebration_rounded,
                color: innGreen,
                size: 28,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Join "${widget.title}"?',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Theme.of(ctx).textTheme.bodyLarge?.color,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              'You\'ll receive updates and the meeting point details.',
              style: TextStyle(
                fontSize: 13,
                color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                height: 1.4,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 22),
            GestureDetector(
              onTap: () {
                Navigator.of(ctx).pop();
                _showSuccessSnackbar();
              },
              child: Container(
                width: double.infinity,
                height: 50,
                decoration: BoxDecoration(
                  color: innGreen,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Center(
                  child: Text(
                    'Confirm & Join',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () => Navigator.of(ctx).pop(),
              child: Container(
                width: double.infinity,
                height: 50,
                decoration: BoxDecoration(
                  color: Theme.of(ctx).cardColor,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Center(
                  child: Text(
                    'Not Yet',
                    style: TextStyle(
                      color: Theme.of(ctx).textTheme.bodyLarge?.color,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showSuccessSnackbar() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: innGreen,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        margin: const EdgeInsets.all(16),
        content: const Row(
          children: [
            Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
            SizedBox(width: 8),
            Text(
              'You\'ve joined the plan!',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ],
        ),
        duration: const Duration(seconds: 3),
      ),
    );
  }
}

// ─── Data class ───

class _Activity {
  final String name;
  final String time;
  final String endTime;
  final String location;
  final String description;
  final String imageUrl;

  const _Activity({
    required this.name,
    required this.time,
    required this.endTime,
    required this.location,
    required this.description,
    required this.imageUrl,
  });
}

// ─── Activity Card ───

class _ActivityCard extends StatelessWidget {
  final _Activity activity;
  final int index;
  final bool isLast;
  final bool isExpanded;
  final bool isDark;
  final Color textColor;
  final Color secondaryColor;
  final VoidCallback onTap;

  const _ActivityCard({
    required this.activity,
    required this.index,
    required this.isLast,
    required this.isExpanded,
    required this.isDark,
    required this.textColor,
    required this.secondaryColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cardBg = Theme.of(context).cardColor;

    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 2),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Timeline column
            SizedBox(
              width: 44,
              child: Column(
                children: [
                  // Dot
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: isExpanded ? innGreen : Colors.transparent,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: innGreen,
                        width: 2.5,
                      ),
                    ),
                  ),
                  // Line
                  if (!isLast)
                    Expanded(
                      child: Container(
                        width: 2,
                        color: isDark
                            ? const Color(0xFF2B2B2B)
                            : Colors.grey.shade200,
                      ),
                    ),
                ],
              ),
            ),
            // Card content
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: GestureDetector(
                  onTap: onTap,
                  child: Container(
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Header row (always visible)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      activity.name,
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: textColor,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.access_time_rounded,
                                          size: 14,
                                          color: innGreen,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          '${activity.time} \u2013 ${activity.endTime}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: innGreen,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.location_on_outlined,
                                          size: 14,
                                          color: secondaryColor,
                                        ),
                                        const SizedBox(width: 4),
                                        Expanded(
                                          child: Text(
                                            activity.location,
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: secondaryColor,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              // Thumbnail
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: SizedBox(
                                  width: 60,
                                  height: 60,
                                  child: Image.network(
                                    activity.imageUrl,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => Container(
                                      color: isDark
                                          ? const Color(0xFF252525)
                                          : Colors.grey.shade200,
                                      child: Icon(
                                        Icons.image_rounded,
                                        size: 22,
                                        color: Colors.grey.shade400,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Expand indicator
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
                          child: Row(
                            children: [
                              Text(
                                isExpanded ? 'Less' : 'Details',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: innGreen,
                                ),
                              ),
                              const SizedBox(width: 2),
                              AnimatedRotation(
                                turns: isExpanded ? 0.5 : 0.0,
                                duration: const Duration(milliseconds: 200),
                                child: Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  size: 18,
                                  color: innGreen,
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Expanded content
                        AnimatedCrossFade(
                          firstChild: const SizedBox(width: double.infinity),
                          secondChild: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 14),
                                child: Divider(
                                  height: 1,
                                  color: isDark
                                      ? const Color(0xFF2B2B2B)
                                      : Colors.grey.shade200,
                                ),
                              ),
                              // Large image
                              Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(14, 12, 14, 0),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: AspectRatio(
                                    aspectRatio: 16 / 9,
                                    child: Image.network(
                                      activity.imageUrl,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => Container(
                                        color: isDark
                                            ? const Color(0xFF252525)
                                            : Colors.grey.shade200,
                                        child: Icon(
                                          Icons.image_rounded,
                                          size: 36,
                                          color: Colors.grey.shade400,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(14, 10, 14, 14),
                                child: Text(
                                  activity.description,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: secondaryColor,
                                    height: 1.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          crossFadeState: isExpanded
                              ? CrossFadeState.showSecond
                              : CrossFadeState.showFirst,
                          duration: const Duration(milliseconds: 250),
                          sizeCurve: Curves.easeInOut,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Small Widgets ───

class _CoverImage extends StatelessWidget {
  final String url;
  final bool isDark;

  const _CoverImage({required this.url, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: isDark ? const Color(0xFF1A1A1A) : Colors.grey.shade200,
      child: url.startsWith('http')
          ? Image.network(
              url,
              fit: BoxFit.cover,
              width: double.infinity,
              height: double.infinity,
              errorBuilder: (_, __, ___) => _placeholder(),
            )
          : _placeholder(),
    );
  }

  Widget _placeholder() {
    return Center(
      child: Icon(
        Icons.image_rounded,
        size: 44,
        color: isDark ? Colors.grey.shade700 : Colors.grey.shade400,
      ),
    );
  }
}

class _CircleButton extends StatelessWidget {
  final IconData icon;
  final Color? iconColor;
  final VoidCallback onTap;

  const _CircleButton({
    required this.icon,
    this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.12),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Icon(
          icon,
          color: iconColor ?? Colors.grey.shade800,
          size: 20,
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  final String label;
  const _Tag({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: innGreen.withOpacity(0.1),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: innGreen.withOpacity(0.25)),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: innGreen,
        ),
      ),
    );
  }
}

class _QuickChip extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color bgColor;
  final Color secondaryColor;

  const _QuickChip({
    required this.icon,
    required this.text,
    required this.bgColor,
    required this.secondaryColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: secondaryColor),
          const SizedBox(width: 5),
          Text(
            text,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: secondaryColor,
            ),
          ),
        ],
      ),
    );
  }
}
