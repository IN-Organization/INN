import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';
import 'package:app/models/plan_models.dart';
import 'package:app/services/plan_service.dart';
import 'package:app/user/pages/host_plan_choice_screen.dart';
import 'package:app/widgets/hosting_blocked_dialog.dart';
import 'package:app/widgets/inn_skeleton.dart';

class SuggestedPlanScreen extends StatefulWidget {
  final AppUser? user;
  final Map<String, dynamic> answers;
  final void Function(Map<String, dynamic> plan) onPlanSaved;

  const SuggestedPlanScreen({
    super.key,
    this.user,
    required this.answers,
    required this.onPlanSaved,
  });

  @override
  State<SuggestedPlanScreen> createState() => _SuggestedPlanScreenState();
}

class _SuggestedPlanScreenState extends State<SuggestedPlanScreen> {
  bool _isLoading = true;
  late List<_SuggestedActivity> _activities;
  late String _planTitle;
  late List<String> _planTags;

  @override
  void initState() {
    super.initState();
    // Simulate generation delay
    Future.delayed(const Duration(milliseconds: 1500), () {
      if (mounted) {
        _generateFromAnswers();
        setState(() => _isLoading = false);
      }
    });
  }

  void _generateFromAnswers() {
    // Support both legacy keys (from fallback questionnaire) and dynamic keys (from admin questionnaire)
    Map<String, dynamic> answers = Map<String, dynamic>.from(widget.answers);
    if (!answers.containsKey('activities')) {
      // Dynamic questionnaire: collect first list as activities, first strings as location/budget/date/groupSize
      List<String> firstList = [];
      String? locationVal;
      String? budgetVal;
      String? dateVal;
      String? groupVal;
      for (final entry in answers.entries) {
        final v = entry.value;
        if (v is List && firstList.isEmpty) {
          firstList = v.map((e) => e.toString()).toList();
        } else if (v is String) {
          if (locationVal == null) {
            locationVal = v;
          } else if (budgetVal == null) {
            budgetVal = v;
          } else if (dateVal == null) {
            dateVal = v;
          } else {
            groupVal ??= v;
          }
        }
      }
      answers['activities'] = firstList;
      if (locationVal != null) answers['location'] = locationVal;
      if (budgetVal != null) answers['budget'] = budgetVal;
      if (dateVal != null) answers['date'] = dateVal;
      if (groupVal != null) answers['groupSize'] = groupVal;
    }
    final activities = answers['activities'] as List<String>? ?? [];
    final location = answers['location'] as String? ?? 'Downtown';
    final hasFood = activities.any((a) =>
        a.toLowerCase().contains('food') || a.toLowerCase().contains('dining'));
    final hasSports = activities.any((a) =>
        a.toLowerCase().contains('sport') ||
        a.toLowerCase().contains('activity'));
    final hasOutdoors =
        activities.any((a) => a.toLowerCase().contains('outdoor'));
    final hasNightlife =
        activities.any((a) => a.toLowerCase().contains('night'));
    final hasWellness =
        activities.any((a) => a.toLowerCase().contains('wellness'));

    _planTags = [];
    _activities = [];

    // Build plan title
    if (hasSports && hasFood) {
      _planTitle = 'Active Day & Eats';
    } else if (hasSports) {
      _planTitle = 'Sports & Social';
    } else if (hasFood && hasNightlife) {
      _planTitle = 'Dinner & Night Out';
    } else if (hasFood) {
      _planTitle = 'Foodie Experience';
    } else if (hasOutdoors) {
      _planTitle = 'Outdoor Adventure';
    } else if (hasWellness) {
      _planTitle = 'Wellness Day';
    } else {
      _planTitle = 'Your Custom Plan';
    }

    // Build activities based on selected interests
    if (hasSports) {
      _planTags.add('Sports');
      _activities.add(_SuggestedActivity(
        name: 'Padel Match',
        time: '10:00 AM – 11:30 AM',
        type: ActivityType.bookable,
        sportType: 'Padel',
        venues: _getVenues('Padel', location),
      ));
    }

    if (hasOutdoors) {
      _planTags.add('Outdoor');
      _activities.add(_SuggestedActivity(
        name: 'Park Walk & Explore',
        time: hasSports ? '12:00 PM – 1:00 PM' : '10:00 AM – 11:30 AM',
        type: ActivityType.general,
        location: 'Zabeel Park, $location',
        imageUrl:
            'https://images.unsplash.com/photo-1506905925346-21bda4d32df4?w=400',
      ));
    }

    if (hasFood) {
      _planTags.add('Food');
      _activities.add(_SuggestedActivity(
        name: hasSports || hasOutdoors ? 'Lunch' : 'Brunch',
        time: hasSports || hasOutdoors
            ? '1:30 PM – 3:00 PM'
            : '11:00 AM – 12:30 PM',
        type: ActivityType.general,
        location: 'Salt, $location',
        imageUrl:
            'https://images.unsplash.com/photo-1504674900247-0877df9cc836?w=400',
      ));
    }

    if (hasNightlife) {
      _planTags.add('Nightlife');
      _activities.add(_SuggestedActivity(
        name: 'Evening Drinks',
        time: '8:00 PM – 10:00 PM',
        type: ActivityType.general,
        location: 'Treehouse, $location',
        imageUrl:
            'https://images.unsplash.com/photo-1529543544282-ea99407407c1?w=400',
      ));
    }

    if (hasWellness) {
      _planTags.add('Wellness');
      _activities.add(_SuggestedActivity(
        name: 'Spa & Relaxation',
        time: '2:00 PM – 4:00 PM',
        type: ActivityType.bookable,
        sportType: 'Spa',
        venues: _getVenues('Spa', location),
      ));
    }

    // If nothing was selected or only shopping, add defaults
    if (_activities.isEmpty) {
      _planTags = ['Explore', 'Social'];
      _activities = [
        _SuggestedActivity(
          name: 'Coffee & Catch-up',
          time: '10:00 AM – 11:00 AM',
          type: ActivityType.general,
          location: '%Arabica, $location',
          imageUrl:
              'https://images.unsplash.com/photo-1509042239860-f550ce710b93?w=400',
        ),
        _SuggestedActivity(
          name: 'Explore the Area',
          time: '11:30 AM – 1:00 PM',
          type: ActivityType.general,
          location: '$location area',
          imageUrl:
              'https://images.unsplash.com/photo-1512453979798-5ea266f8880c?w=400',
        ),
        _SuggestedActivity(
          name: 'Lunch',
          time: '1:30 PM – 3:00 PM',
          type: ActivityType.general,
          location: 'The Maine, $location',
          imageUrl:
              'https://images.unsplash.com/photo-1414235077428-338989a2e8c0?w=400',
        ),
      ];
    }
  }

  List<_Venue> _getVenues(String type, String location) {
    if (type == 'Padel') {
      return [
        const _Venue(
          name: 'Urban Padel Club',
          address: 'Near Mall of Emirates, Al Barsha',
          rating: 4.7,
          imageUrl:
              'https://images.unsplash.com/photo-1554068865-24cecd4e34b8?w=400',
          slots: [
            _TimeSlot(time: '9:00 AM', occupancy: 0.3),
            _TimeSlot(time: '10:00 AM', occupancy: 0.6),
            _TimeSlot(time: '11:00 AM', occupancy: 0.85),
            _TimeSlot(time: '12:00 PM', occupancy: 0.4),
            _TimeSlot(time: '1:00 PM', occupancy: 0.2),
            _TimeSlot(time: '2:00 PM', occupancy: 0.5),
            _TimeSlot(time: '4:00 PM', occupancy: 0.9),
            _TimeSlot(time: '6:00 PM', occupancy: 1.0),
          ],
        ),
        _Venue(
          name: 'Padel Pro Academy',
          address: 'Business Bay, $location',
          rating: 4.5,
          imageUrl:
              'https://images.unsplash.com/photo-1526232761682-d26e03ac148e?w=400',
          slots: [
            const _TimeSlot(time: '8:00 AM', occupancy: 0.1),
            const _TimeSlot(time: '9:00 AM', occupancy: 0.4),
            const _TimeSlot(time: '10:00 AM', occupancy: 0.7),
            const _TimeSlot(time: '11:00 AM', occupancy: 0.55),
            const _TimeSlot(time: '1:00 PM', occupancy: 0.3),
            const _TimeSlot(time: '3:00 PM', occupancy: 0.65),
            const _TimeSlot(time: '5:00 PM', occupancy: 0.95),
            const _TimeSlot(time: '7:00 PM', occupancy: 1.0),
          ],
        ),
        _Venue(
          name: 'PlayHub Sports',
          address: 'JLT Cluster D, $location',
          rating: 4.3,
          imageUrl:
              'https://images.unsplash.com/photo-1587280501635-68a0e82cd5ff?w=400',
          slots: [
            const _TimeSlot(time: '9:00 AM', occupancy: 0.15),
            const _TimeSlot(time: '10:00 AM', occupancy: 0.35),
            const _TimeSlot(time: '11:00 AM', occupancy: 0.5),
            const _TimeSlot(time: '12:00 PM', occupancy: 0.7),
            const _TimeSlot(time: '2:00 PM', occupancy: 0.4),
            const _TimeSlot(time: '4:00 PM', occupancy: 0.8),
            const _TimeSlot(time: '6:00 PM', occupancy: 0.95),
          ],
        ),
      ];
    } else {
      // Spa
      return [
        _Venue(
          name: 'Serenity Spa',
          address: 'Jumeirah Beach Road, $location',
          rating: 4.8,
          imageUrl:
              'https://images.unsplash.com/photo-1544161515-4ab6ce6db874?w=400',
          slots: [
            const _TimeSlot(time: '10:00 AM', occupancy: 0.2),
            const _TimeSlot(time: '11:30 AM', occupancy: 0.5),
            const _TimeSlot(time: '1:00 PM', occupancy: 0.7),
            const _TimeSlot(time: '2:30 PM', occupancy: 0.4),
            const _TimeSlot(time: '4:00 PM', occupancy: 0.85),
          ],
        ),
        _Venue(
          name: 'The Retreat',
          address: 'DIFC Gate Village, $location',
          rating: 4.6,
          imageUrl:
              'https://images.unsplash.com/photo-1540555700478-4be289fbec6e?w=400',
          slots: [
            const _TimeSlot(time: '9:00 AM', occupancy: 0.1),
            const _TimeSlot(time: '11:00 AM', occupancy: 0.45),
            const _TimeSlot(time: '1:00 PM', occupancy: 0.6),
            const _TimeSlot(time: '3:00 PM', occupancy: 0.3),
            const _TimeSlot(time: '5:00 PM', occupancy: 0.75),
          ],
        ),
      ];
    }
  }

  Future<void> _openHostPlan() async {
    if (widget.user == null) return;
    HapticFeedback.lightImpact();
    final u = widget.user!;
    try {
      final status = await PlanService().getHostingStatus(u.uid);
      if (!mounted) return;
      if (!status.canHostNew && status.blockingPlanId != null) {
        await showHostingBlockedDialog(
          context,
          user: u,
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

    final parts = _activities.map((a) {
      final timeParts = a.time.split(' \u2013 ');
      final start = timeParts.isNotEmpty ? timeParts.first : '';
      final end = timeParts.length > 1 ? timeParts.last : start;
      return PlanActivity(
        name: a.name,
        time: start,
        endTime: end,
        location: a.location ?? '',
        imageUrl: a.imageUrl,
        needsReservation: a.type == ActivityType.bookable,
      );
    }).toList();
    final template = PlanTemplate(
      title: _planTitle,
      description: 'Based on your preferences.',
      tags: _planTags,
      imageUrl: _activities.isNotEmpty && _activities.first.imageUrl != null
          ? _activities.first.imageUrl!
          : '',
      activities: parts,
    );
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => HostPlanChoiceScreen(
          user: u,
          template: template,
        ),
      ),
    );
  }

  void _savePlan() {
    HapticFeedback.mediumImpact();
    final plan = {
      'title': _planTitle,
      'tags': _planTags,
      'date': widget.answers['date'],
      'groupSize': widget.answers['groupSize'],
      'location': widget.answers['location'],
      'activities': _activities
          .map((a) => {
                'name': a.name,
                'time': a.time,
                'location': a.selectedVenue?.name ?? a.location ?? '',
                'slot': a.selectedSlot?.time ?? '',
              })
          .toList(),
    };
    widget.onPlanSaved(plan);
    Navigator.of(context).pop();
  }

  void _openVenueSelection(_SuggestedActivity activity) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _VenueSelectionSheet(
        activity: activity,
        onVenueSelected: (venue, slot) {
          setState(() {
            activity.selectedVenue = venue;
            activity.selectedSlot = slot;
          });
          Navigator.of(ctx).pop();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final secondaryColor = isDark ? Colors.grey.shade400 : Colors.grey.shade600;

    if (_isLoading) {
      return const InnSuggestedPlanSkeleton();
    }

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            // Top bar
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 20, 0),
              child: Row(
                children: [
                  IconButton(
                    icon: Icon(Icons.arrow_back_rounded,
                        color: textColor, size: 22),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const Spacer(),
                  Text(
                    'Your Plan',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: textColor,
                    ),
                  ),
                  const Spacer(),
                  const SizedBox(width: 48), // Balance
                ],
              ),
            ),

            // Content
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 22),

                    // Plan title + tags
                    Text(
                      _planTitle,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: textColor,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ..._planTags.map((t) => _TagChip(label: t)),
                        _TagChip(
                          label: widget.answers['location'] as String? ?? '',
                          isSecondary: true,
                        ),
                        _TagChip(
                          label: widget.answers['groupSize'] as String? ?? '',
                          isSecondary: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Based on your preferences, here\'s what we suggest:',
                      style: TextStyle(
                        fontSize: 13,
                        color: secondaryColor,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Activities
                    ...List.generate(_activities.length, (index) {
                      final a = _activities[index];
                      return _SuggestedActivityCard(
                        activity: a,
                        index: index,
                        isLast: index == _activities.length - 1,
                        isDark: isDark,
                        textColor: textColor,
                        secondaryColor: secondaryColor,
                        onSelectVenue: a.type == ActivityType.bookable
                            ? () => _openVenueSelection(a)
                            : null,
                      );
                    }),

                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),

            // Bottom bar
            Container(
              padding: EdgeInsets.only(
                left: 24,
                right: 24,
                top: 14,
                bottom: MediaQuery.of(context).padding.bottom + 14,
              ),
              decoration: BoxDecoration(
                color: Theme.of(context).scaffoldBackgroundColor,
                border: Border(
                  top: BorderSide(
                    color:
                        isDark ? const Color(0xFF2B2B2B) : Colors.grey.shade200,
                  ),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.user != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: GestureDetector(
                        onTap: _openHostPlan,
                        child: Container(
                          width: double.infinity,
                          height: 54,
                          decoration: BoxDecoration(
                            color: Theme.of(context).cardColor,
                            borderRadius: BorderRadius.circular(29),
                            border: Border.all(
                              color: isDark
                                  ? const Color(0xFF2B2B2B)
                                  : Colors.grey.shade200,
                            ),
                          ),
                          child: Center(
                            child: Text(
                              'Host this plan',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: textColor,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  GestureDetector(
                    onTap: _savePlan,
                    child: Container(
                      width: double.infinity,
                      height: 54,
                      decoration: BoxDecoration(
                        color: innGreen,
                        borderRadius: BorderRadius.circular(29),
                      ),
                      child: const Center(
                        child: Text(
                          'Save Plan',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Data classes ───

enum ActivityType { general, bookable }

class _SuggestedActivity {
  final String name;
  final String time;
  final ActivityType type;
  final String? location;
  final String? imageUrl;
  final String? sportType;
  final List<_Venue>? venues;
  _Venue? selectedVenue;
  _TimeSlot? selectedSlot;

  _SuggestedActivity({
    required this.name,
    required this.time,
    required this.type,
    this.location,
    this.imageUrl,
    this.sportType,
    this.venues,
  });
}

class _Venue {
  final String name;
  final String address;
  final double rating;
  final String imageUrl;
  final List<_TimeSlot> slots;

  const _Venue({
    required this.name,
    required this.address,
    required this.rating,
    required this.imageUrl,
    required this.slots,
  });
}

class _TimeSlot {
  final String time;
  final double occupancy; // 0.0 to 1.0

  const _TimeSlot({required this.time, required this.occupancy});

  bool get isFull => occupancy >= 1.0;
  String get label {
    if (occupancy < 0.5) return 'Available';
    if (occupancy < 0.8) return 'Filling up';
    if (occupancy < 1.0) return 'Almost full';
    return 'Full';
  }
}

// ─── Activity card ───

class _SuggestedActivityCard extends StatelessWidget {
  final _SuggestedActivity activity;
  final int index;
  final bool isLast;
  final bool isDark;
  final Color textColor;
  final Color secondaryColor;
  final VoidCallback? onSelectVenue;

  const _SuggestedActivityCard({
    required this.activity,
    required this.index,
    required this.isLast,
    required this.isDark,
    required this.textColor,
    required this.secondaryColor,
    this.onSelectVenue,
  });

  @override
  Widget build(BuildContext context) {
    final cardBg = Theme.of(context).cardColor;
    final hasVenueSelected = activity.selectedVenue != null;

    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 2),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Timeline
            SizedBox(
              width: 40,
              child: Column(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: hasVenueSelected ||
                              activity.type == ActivityType.general
                          ? innGreen.withValues(alpha: 0.1)
                          : Colors.transparent,
                      shape: BoxShape.circle,
                      border: Border.all(color: innGreen, width: 2),
                    ),
                    child: hasVenueSelected ||
                            activity.type == ActivityType.general
                        ? const Icon(Icons.check, size: 14, color: innGreen)
                        : null,
                  ),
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
            const SizedBox(width: 6),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 18),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Name + time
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
                          const Icon(Icons.access_time_rounded,
                              size: 14, color: innGreen),
                          const SizedBox(width: 4),
                          Text(
                            activity.time,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: innGreen,
                            ),
                          ),
                        ],
                      ),

                      // Location for general activities
                      if (activity.type == ActivityType.general &&
                          activity.location != null) ...[
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            Icon(Icons.location_on_outlined,
                                size: 14, color: secondaryColor),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                activity.location!,
                                style: TextStyle(
                                    fontSize: 12, color: secondaryColor),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        // Image
                        if (activity.imageUrl != null) ...[
                          const SizedBox(height: 10),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: AspectRatio(
                              aspectRatio: 2.4,
                              child: Image.network(
                                activity.imageUrl!,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Container(
                                  color: isDark
                                      ? const Color(0xFF252525)
                                      : Colors.grey.shade200,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],

                      // Bookable: venue selection button or selected venue info
                      if (activity.type == ActivityType.bookable) ...[
                        const SizedBox(height: 10),
                        if (hasVenueSelected) ...[
                          // Show selected venue
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: innGreen.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: innGreen.withValues(alpha: 0.15),
                              ),
                            ),
                            child: Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: SizedBox(
                                    width: 44,
                                    height: 44,
                                    child: Image.network(
                                      activity.selectedVenue!.imageUrl,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => Container(
                                        color: Colors.grey.shade200,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        activity.selectedVenue!.name,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: textColor,
                                        ),
                                      ),
                                      Text(
                                        activity.selectedSlot?.time ?? '',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: innGreen,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                GestureDetector(
                                  onTap: onSelectVenue,
                                  child: const Text(
                                    'Change',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: innGreen,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ] else ...[
                          GestureDetector(
                            onTap: onSelectVenue,
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                color: innGreen.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: innGreen.withValues(alpha: 0.2),
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.place_rounded,
                                      size: 16, color: innGreen),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Select ${activity.sportType ?? "Venue"} Venue & Time',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: innGreen,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ],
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

// ─── Venue selection bottom sheet ───

class _VenueSelectionSheet extends StatefulWidget {
  final _SuggestedActivity activity;
  final void Function(_Venue venue, _TimeSlot slot) onVenueSelected;

  const _VenueSelectionSheet({
    required this.activity,
    required this.onVenueSelected,
  });

  @override
  State<_VenueSelectionSheet> createState() => _VenueSelectionSheetState();
}

class _VenueSelectionSheetState extends State<_VenueSelectionSheet> {
  int? _selectedVenueIndex;
  int? _selectedSlotIndex;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final secondaryColor = isDark ? Colors.grey.shade400 : Colors.grey.shade600;
    final venues = widget.activity.venues ?? [];
    final screenHeight = MediaQuery.of(context).size.height;

    return Container(
      constraints: BoxConstraints(maxHeight: screenHeight * 0.85),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: isDark ? Colors.grey.shade700 : Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          // Title
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 18, 24, 4),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Select ${widget.activity.sportType ?? ""} Venue',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${venues.length} venues available near you',
                        style: TextStyle(
                          fontSize: 13,
                          color: secondaryColor,
                        ),
                      ),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: () => Navigator.of(context).pop(),
                  child: Icon(Icons.close_rounded,
                      color: secondaryColor, size: 24),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          // Venue list
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
              itemCount: venues.length,
              itemBuilder: (context, vIndex) {
                final venue = venues[vIndex];
                final isVenueSelected = _selectedVenueIndex == vIndex;

                return Padding(
                  padding: EdgeInsets.only(
                      bottom: vIndex < venues.length - 1 ? 14 : 0),
                  child: GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _selectedVenueIndex = vIndex;
                        _selectedSlotIndex = null;
                      });
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color:
                              isVenueSelected ? innGreen : Colors.transparent,
                          width: 1.5,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Venue header
                          Padding(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: SizedBox(
                                    width: 56,
                                    height: 56,
                                    child: Image.network(
                                      venue.imageUrl,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => Container(
                                        color: isDark
                                            ? const Color(0xFF252525)
                                            : Colors.grey.shade200,
                                        child: Icon(Icons.image_rounded,
                                            size: 22,
                                            color: Colors.grey.shade400),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        venue.name,
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: textColor,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        venue.address,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: secondaryColor,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 3),
                                      Row(
                                        children: [
                                          Icon(Icons.star_rounded,
                                              size: 14,
                                              color: Colors.amber.shade600),
                                          const SizedBox(width: 3),
                                          Text(
                                            venue.rating.toString(),
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: textColor,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                if (isVenueSelected)
                                  const Icon(Icons.check_circle_rounded,
                                      size: 22, color: innGreen),
                              ],
                            ),
                          ),

                          // Time slots (shown when venue is selected)
                          if (isVenueSelected) ...[
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              child: Divider(
                                height: 1,
                                color: isDark
                                    ? const Color(0xFF2B2B2B)
                                    : Colors.grey.shade200,
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
                              child: Text(
                                'Available Times',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: textColor,
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                              child: Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: List.generate(
                                  venue.slots.length,
                                  (sIndex) {
                                    final slot = venue.slots[sIndex];
                                    final isSlotSelected =
                                        _selectedSlotIndex == sIndex;
                                    return _TimeSlotChip(
                                      slot: slot,
                                      isSelected: isSlotSelected,
                                      isDark: isDark,
                                      textColor: textColor,
                                      onTap: slot.isFull
                                          ? null
                                          : () {
                                              HapticFeedback.selectionClick();
                                              setState(() =>
                                                  _selectedSlotIndex = sIndex);
                                            },
                                    );
                                  },
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          // Confirm button
          Padding(
            padding: EdgeInsets.only(
              left: 24,
              right: 24,
              top: 8,
              bottom: MediaQuery.of(context).padding.bottom + 16,
            ),
            child: GestureDetector(
              onTap: (_selectedVenueIndex != null && _selectedSlotIndex != null)
                  ? () {
                      final venue = venues[_selectedVenueIndex!];
                      final slot = venue.slots[_selectedSlotIndex!];
                      widget.onVenueSelected(venue, slot);
                    }
                  : null,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: double.infinity,
                height: 52,
                decoration: BoxDecoration(
                  color: (_selectedVenueIndex != null &&
                          _selectedSlotIndex != null)
                      ? innGreen
                      : (isDark
                          ? const Color(0xFF1E1E1E)
                          : Colors.grey.shade200),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Center(
                  child: Text(
                    'Confirm Selection',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: (_selectedVenueIndex != null &&
                              _selectedSlotIndex != null)
                          ? Colors.white
                          : (isDark
                              ? Colors.grey.shade600
                              : Colors.grey.shade400),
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
}

// ─── Time slot chip ───

class _TimeSlotChip extends StatelessWidget {
  final _TimeSlot slot;
  final bool isSelected;
  final bool isDark;
  final Color textColor;
  final VoidCallback? onTap;

  const _TimeSlotChip({
    required this.slot,
    required this.isSelected,
    required this.isDark,
    required this.textColor,
    this.onTap,
  });

  Color _occupancyColor() {
    if (slot.isFull) return Colors.grey;
    if (slot.occupancy < 0.5) return innGreen;
    if (slot.occupancy < 0.8) return Colors.orange;
    return Colors.red.shade400;
  }

  @override
  Widget build(BuildContext context) {
    final color = _occupancyColor();

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? innGreen.withValues(alpha: 0.1)
              : (isDark ? const Color(0xFF1E1E1E) : Colors.grey.shade100),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? innGreen : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              slot.time,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: slot.isFull
                    ? (isDark ? Colors.grey.shade600 : Colors.grey.shade400)
                    : textColor,
              ),
            ),
            const SizedBox(height: 4),
            // Occupancy bar
            SizedBox(
              width: 50,
              height: 4,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: LinearProgressIndicator(
                  value: slot.occupancy,
                  backgroundColor:
                      isDark ? const Color(0xFF2B2B2B) : Colors.grey.shade200,
                  valueColor: AlwaysStoppedAnimation(color),
                ),
              ),
            ),
            const SizedBox(height: 3),
            Text(
              slot.label,
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Tag chip ───

class _TagChip extends StatelessWidget {
  final String label;
  final bool isSecondary;

  const _TagChip({required this.label, this.isSecondary = false});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (label.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: isSecondary
            ? (isDark ? Colors.white.withValues(alpha: 0.06) : Colors.grey.shade100)
            : innGreen.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: isSecondary
              ? (isDark ? Colors.grey.shade400 : Colors.grey.shade600)
              : innGreen,
        ),
      ),
    );
  }
}
