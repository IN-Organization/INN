import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';
import 'package:app/user/pages/suggested_plan_screen.dart';

class CreatePlanScreen extends StatefulWidget {
  final AppUser? user;
  final void Function(Map<String, dynamic> plan) onPlanCreated;

  const CreatePlanScreen({Key? key, this.user, required this.onPlanCreated})
      : super(key: key);

  @override
  State<CreatePlanScreen> createState() => _CreatePlanScreenState();
}

class _CreatePlanScreenState extends State<CreatePlanScreen> {
  final PageController _pageController = PageController();
  int _currentStep = 0;
  static const int _totalSteps = 5;

  // Answers
  final Set<int> _selectedActivities = {};
  int? _selectedGroupSize;
  int? _selectedLocation;
  int? _selectedBudget;
  int? _selectedDate;

  // Step data
  static const _activityOptions = [
    _Option(icon: Icons.restaurant_rounded, label: 'Food & Dining'),
    _Option(icon: Icons.sports_tennis_rounded, label: 'Sports & Activity'),
    _Option(icon: Icons.park_rounded, label: 'Outdoors'),
    _Option(icon: Icons.nightlife_rounded, label: 'Nightlife'),
    _Option(icon: Icons.spa_rounded, label: 'Wellness & Chill'),
    _Option(icon: Icons.shopping_bag_rounded, label: 'Shopping'),
  ];

  static const _groupOptions = [
    _Option(icon: Icons.person_rounded, label: 'Just me'),
    _Option(icon: Icons.people_rounded, label: '2 people'),
    _Option(icon: Icons.group_rounded, label: '3 – 5 people'),
    _Option(icon: Icons.groups_rounded, label: '6+ people'),
  ];

  static const _locationOptions = [
    _Option(icon: Icons.location_city_rounded, label: 'Downtown'),
    _Option(icon: Icons.beach_access_rounded, label: 'JBR & Marina'),
    _Option(icon: Icons.landscape_rounded, label: 'Al Barsha'),
    _Option(icon: Icons.storefront_rounded, label: 'Deira'),
    _Option(icon: Icons.villa_rounded, label: 'Jumeirah'),
    _Option(icon: Icons.explore_rounded, label: 'Anywhere'),
  ];

  static const _budgetOptions = [
    _Option(icon: Icons.money_off_rounded, label: 'Free'),
    _Option(icon: Icons.attach_money_rounded, label: 'Under 100 AED'),
    _Option(icon: Icons.paid_rounded, label: '100 – 300 AED'),
    _Option(icon: Icons.diamond_rounded, label: '300+ AED'),
  ];

  static const _dateOptions = [
    _Option(icon: Icons.today_rounded, label: 'Today'),
    _Option(icon: Icons.event_rounded, label: 'Tomorrow'),
    _Option(icon: Icons.weekend_rounded, label: 'This weekend'),
    _Option(icon: Icons.date_range_rounded, label: 'Next week'),
    _Option(icon: Icons.edit_calendar_rounded, label: 'Pick a date'),
  ];

  bool get _canProceed {
    switch (_currentStep) {
      case 0:
        return _selectedActivities.isNotEmpty;
      case 1:
        return _selectedGroupSize != null;
      case 2:
        return _selectedLocation != null;
      case 3:
        return _selectedBudget != null;
      case 4:
        return _selectedDate != null;
      default:
        return false;
    }
  }

  void _next() {
    if (!_canProceed) return;
    HapticFeedback.lightImpact();

    if (_currentStep < _totalSteps - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
      setState(() => _currentStep++);
    } else {
      _generatePlan();
    }
  }

  void _back() {
    if (_currentStep > 0) {
      _pageController.previousPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
      setState(() => _currentStep--);
    } else {
      Navigator.of(context).pop();
    }
  }

  void _generatePlan() {
    // Build the answers map
    final selectedActivityLabels = _selectedActivities
        .map((i) => _activityOptions[i].label)
        .toList();
    final groupLabel =
        _selectedGroupSize != null ? _groupOptions[_selectedGroupSize!].label : '';
    final locationLabel =
        _selectedLocation != null ? _locationOptions[_selectedLocation!].label : '';
    final budgetLabel =
        _selectedBudget != null ? _budgetOptions[_selectedBudget!].label : '';
    final dateLabel =
        _selectedDate != null ? _dateOptions[_selectedDate!].label : '';

    final answers = {
      'activities': selectedActivityLabels,
      'groupSize': groupLabel,
      'location': locationLabel,
      'budget': budgetLabel,
      'date': dateLabel,
    };

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => SuggestedPlanScreen(
          user: widget.user,
          answers: answers,
          onPlanSaved: widget.onPlanCreated,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;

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
                    onPressed: _back,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: _ProgressBar(
                      current: _currentStep,
                      total: _totalSteps,
                      isDark: isDark,
                    ),
                  ),
                ],
              ),
            ),

            // Pages
            Expanded(
              child: PageView(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _StepPage(
                    title: 'What are you in the\nmood for?',
                    subtitle: 'Pick one or more',
                    child: _buildGrid(
                      options: _activityOptions,
                      selectedIndices: _selectedActivities,
                      multiSelect: true,
                      isDark: isDark,
                      textColor: textColor,
                    ),
                  ),
                  _StepPage(
                    title: 'How many people?',
                    subtitle: 'Including yourself',
                    child: _buildList(
                      options: _groupOptions,
                      selectedIndex: _selectedGroupSize,
                      onSelect: (i) =>
                          setState(() => _selectedGroupSize = i),
                      isDark: isDark,
                      textColor: textColor,
                    ),
                  ),
                  _StepPage(
                    title: 'Where do you want\nto go?',
                    subtitle: 'Choose an area',
                    child: _buildGrid(
                      options: _locationOptions,
                      selectedIndices:
                          _selectedLocation != null ? {_selectedLocation!} : {},
                      multiSelect: false,
                      isDark: isDark,
                      textColor: textColor,
                      onSingleSelect: (i) =>
                          setState(() => _selectedLocation = i),
                    ),
                  ),
                  _StepPage(
                    title: 'What\'s your budget?',
                    subtitle: 'Per person',
                    child: _buildList(
                      options: _budgetOptions,
                      selectedIndex: _selectedBudget,
                      onSelect: (i) =>
                          setState(() => _selectedBudget = i),
                      isDark: isDark,
                      textColor: textColor,
                    ),
                  ),
                  _StepPage(
                    title: 'When are you\nplanning to go?',
                    subtitle: 'Pick a day',
                    child: _buildList(
                      options: _dateOptions,
                      selectedIndex: _selectedDate,
                      onSelect: (i) =>
                          setState(() => _selectedDate = i),
                      isDark: isDark,
                      textColor: textColor,
                    ),
                  ),
                ],
              ),
            ),

            // Bottom button
            Padding(
              padding: EdgeInsets.only(
                left: 24,
                right: 24,
                bottom: MediaQuery.of(context).padding.bottom + 16,
                top: 12,
              ),
              child: GestureDetector(
                onTap: _canProceed ? _next : null,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: double.infinity,
                  height: 52,
                  decoration: BoxDecoration(
                    color: _canProceed
                        ? innGreen
                        : (isDark
                            ? const Color(0xFF1E1E1E)
                            : Colors.grey.shade200),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Center(
                    child: Text(
                      _currentStep == _totalSteps - 1
                          ? 'Generate Plan'
                          : 'Continue',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: _canProceed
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
      ),
    );
  }

  // ── Grid layout (activities, locations) ──
  Widget _buildGrid({
    required List<_Option> options,
    required Set<int> selectedIndices,
    required bool multiSelect,
    required bool isDark,
    required Color textColor,
    void Function(int)? onSingleSelect,
  }) {
    return GridView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 2.2,
      ),
      itemCount: options.length,
      itemBuilder: (context, index) {
        final selected = selectedIndices.contains(index);
        return GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            if (multiSelect) {
              setState(() {
                if (selected) {
                  _selectedActivities.remove(index);
                } else {
                  _selectedActivities.add(index);
                }
              });
            } else {
              onSingleSelect?.call(index);
            }
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            decoration: BoxDecoration(
              color: selected
                  ? innGreen.withOpacity(0.1)
                  : Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? innGreen : Colors.transparent,
                width: 1.5,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  options[index].icon,
                  size: 20,
                  color: selected ? innGreen : (isDark ? Colors.grey.shade400 : Colors.grey.shade500),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    options[index].label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: selected ? innGreen : textColor,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ── List layout (group size, budget, date) ──
  Widget _buildList({
    required List<_Option> options,
    required int? selectedIndex,
    required void Function(int) onSelect,
    required bool isDark,
    required Color textColor,
  }) {
    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      itemCount: options.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final selected = selectedIndex == index;
        return GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            onSelect(index);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            decoration: BoxDecoration(
              color: selected
                  ? innGreen.withOpacity(0.1)
                  : Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? innGreen : Colors.transparent,
                width: 1.5,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  options[index].icon,
                  size: 22,
                  color: selected ? innGreen : (isDark ? Colors.grey.shade400 : Colors.grey.shade500),
                ),
                const SizedBox(width: 14),
                Text(
                  options[index].label,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: selected ? innGreen : textColor,
                  ),
                ),
                const Spacer(),
                if (selected)
                  const Icon(Icons.check_circle_rounded,
                      size: 22, color: innGreen),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ── Step page wrapper ──
class _StepPage extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;

  const _StepPage({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 28),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              title,
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: textColor,
                height: 1.2,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              subtitle,
              style: TextStyle(
                fontSize: 14,
                color: isDark ? Colors.grey.shade400 : Colors.grey.shade500,
              ),
            ),
          ),
          const SizedBox(height: 24),
          child,
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}

// ── Progress bar ──
class _ProgressBar extends StatelessWidget {
  final int current;
  final int total;
  final bool isDark;

  const _ProgressBar({
    required this.current,
    required this.total,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(total, (i) {
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: i < total - 1 ? 4 : 0),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              height: 4,
              decoration: BoxDecoration(
                color: i <= current
                    ? innGreen
                    : (isDark
                        ? const Color(0xFF2B2B2B)
                        : Colors.grey.shade200),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        );
      }),
    );
  }
}

// ── Option data ──
class _Option {
  final IconData icon;
  final String label;
  const _Option({required this.icon, required this.label});
}
