import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';
import 'package:app/models/questionnaire_model.dart';
import 'package:app/services/inn_api_service.dart';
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
  final InnApiService _api = InnApiService();

  bool _loadingQuestionnaire = true;
  Questionnaire? _questionnaire;

  int _currentStep = 0;
  int get _totalSteps =>
      _questionnaire != null && _questionnaire!.questions.isNotEmpty
          ? _questionnaire!.questions.length
          : _fallbackTotalSteps;

  static const int _fallbackTotalSteps = 5;

  // Dynamic flow: questionId -> selected indices (List for multi, single int for single)
  final Map<String, dynamic> _dynamicSelections = {};

  // Fallback static flow
  final Set<int> _selectedActivities = {};
  int? _selectedGroupSize;
  int? _selectedLocation;
  int? _selectedBudget;
  int? _selectedDate;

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
    if (_questionnaire != null && _questionnaire!.questions.isNotEmpty) {
      final q = _questionnaire!.questions[_currentStep];
      final sel = _dynamicSelections[q.id];
      if (q.isMulti) {
        final list = sel is List ? sel as List<int> : <int>[];
        return list.isNotEmpty;
      } else {
        return sel != null && sel is int;
      }
    }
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

  @override
  void initState() {
    super.initState();
    _loadQuestionnaire();
  }

  Future<void> _loadQuestionnaire() async {
    try {
      final data = await _api.getQuestionnaire();
      if (mounted && data != null) {
        final q = Questionnaire.fromJson(data);
        if (q.questions.isNotEmpty) {
          setState(() {
            _questionnaire = q;
            _loadingQuestionnaire = false;
          });
          return;
        }
      }
    } catch (_) {}
    if (mounted) {
      setState(() {
        _questionnaire = null;
        _loadingQuestionnaire = false;
      });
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

  Map<String, dynamic> _buildAnswersFromDynamic() {
    final answers = <String, dynamic>{};
    if (_questionnaire == null) return answers;
    for (final q in _questionnaire!.questions) {
      final sel = _dynamicSelections[q.id];
      final opts = q.options;
      if (q.isMulti && sel is List) {
        final indices = sel as List<int>;
        answers[q.id] = indices.map((i) => i < opts.length ? opts[i].label : '').where((s) => s.isNotEmpty).toList();
      } else if (!q.isMulti && sel is int && sel < opts.length) {
        answers[q.id] = opts[sel].label;
      }
    }
    return answers;
  }

  void _generatePlan() {
    final answers = _questionnaire != null && _questionnaire!.questions.isNotEmpty
        ? _buildAnswersFromDynamic()
        : _buildAnswersFromFallback();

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

  Map<String, dynamic> _buildAnswersFromFallback() {
    final selectedActivityLabels =
        _selectedActivities.map((i) => _activityOptions[i].label).toList();
    return {
      'activities': selectedActivityLabels,
      'groupSize': _selectedGroupSize != null ? _groupOptions[_selectedGroupSize!].label : '',
      'location': _selectedLocation != null ? _locationOptions[_selectedLocation!].label : '',
      'budget': _selectedBudget != null ? _budgetOptions[_selectedBudget!].label : '',
      'date': _selectedDate != null ? _dateOptions[_selectedDate!].label : '',
    };
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loadingQuestionnaire) {
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: const Center(child: CircularProgressIndicator(color: innGreen)),
      );
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 20, 0),
              child: Row(
                children: [
                  IconButton(
                    icon: Icon(Icons.arrow_back_rounded, color: textColor, size: 22),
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
            Expanded(
              child: PageView(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                children: _buildStepPages(isDark, textColor),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
                child: GestureDetector(
                  onTap: _canProceed ? _next : null,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: double.infinity,
                    height: 54,
                    decoration: BoxDecoration(
                      color: _canProceed
                          ? innGreen
                          : (isDark
                              ? const Color(0xFF1E1E1E)
                              : Colors.grey.shade200),
                      borderRadius: BorderRadius.circular(29),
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
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildStepPages(bool isDark, Color textColor) {
    if (_questionnaire != null && _questionnaire!.questions.isNotEmpty) {
      return _questionnaire!.questions.map((q) {
        final opts = q.options
            .map((o) => _Option(
                  icon: _iconFromName(o.icon),
                  label: o.label,
                ))
            .toList();
        final sel = _dynamicSelections[q.id];
        final selectedSet = q.isMulti && sel is List
            ? (sel as List<int>).toSet()
            : (sel is int ? {sel} : <int>{});
        final selectedIndex = sel is int ? sel : null;

        Widget child;
        if (q.isMulti || opts.length > 4) {
          child = _buildGrid(
            options: opts,
            selectedIndices: selectedSet,
            multiSelect: q.isMulti,
            isDark: isDark,
            textColor: textColor,
            onSingleSelect: q.isMulti
                ? null
                : (i) => setState(() => _dynamicSelections[q.id] = i),
            onMultiToggle: q.isMulti
                ? (i) {
                    setState(() {
                      final list = List<int>.from(
                          (_dynamicSelections[q.id] is List
                              ? (_dynamicSelections[q.id] as List).cast<int>()
                              : []));
                      if (list.contains(i)) {
                        list.remove(i);
                      } else {
                        list.add(i);
                      }
                      _dynamicSelections[q.id] = list;
                    });
                  }
                : null,
          );
        } else {
          child = _buildList(
            options: opts,
            selectedIndex: selectedIndex,
            onSelect: (i) => setState(() => _dynamicSelections[q.id] = i),
            isDark: isDark,
            textColor: textColor,
          );
        }
        return _StepPage(
          title: q.title,
          subtitle: q.subtitle ?? '',
          child: child,
        );
      }).toList();
    }

    return [
      _StepPage(
        title: 'What are you in the\nmood for?',
        subtitle: 'Pick one or more',
        child: _buildGrid(
          options: _activityOptions,
          selectedIndices: _selectedActivities,
          multiSelect: true,
          isDark: isDark,
          textColor: textColor,
          onMultiToggle: (i) {
            setState(() {
              if (_selectedActivities.contains(i)) {
                _selectedActivities.remove(i);
              } else {
                _selectedActivities.add(i);
              }
            });
          },
        ),
      ),
      _StepPage(
        title: 'How many people?',
        subtitle: 'Including yourself',
        child: _buildList(
          options: _groupOptions,
          selectedIndex: _selectedGroupSize,
          onSelect: (i) => setState(() => _selectedGroupSize = i),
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
          onSingleSelect: (i) => setState(() => _selectedLocation = i),
        ),
      ),
      _StepPage(
        title: 'What\'s your budget?',
        subtitle: 'Per person',
        child: _buildList(
          options: _budgetOptions,
          selectedIndex: _selectedBudget,
          onSelect: (i) => setState(() => _selectedBudget = i),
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
          onSelect: (i) => setState(() => _selectedDate = i),
          isDark: isDark,
          textColor: textColor,
        ),
      ),
    ];
  }

  static IconData _iconFromName(String? name) {
    if (name == null || name.isEmpty) return Icons.circle_rounded;
    final n = name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '_');
    const map = {
      'restaurant': Icons.restaurant_rounded,
      'sports_tennis': Icons.sports_tennis_rounded,
      'park': Icons.park_rounded,
      'nightlife': Icons.nightlife_rounded,
      'spa': Icons.spa_rounded,
      'shopping_bag': Icons.shopping_bag_rounded,
      'person': Icons.person_rounded,
      'people': Icons.people_rounded,
      'group': Icons.group_rounded,
      'groups': Icons.groups_rounded,
      'location_city': Icons.location_city_rounded,
      'beach_access': Icons.beach_access_rounded,
      'landscape': Icons.landscape_rounded,
      'storefront': Icons.storefront_rounded,
      'villa': Icons.villa_rounded,
      'explore': Icons.explore_rounded,
      'money_off': Icons.money_off_rounded,
      'attach_money': Icons.attach_money_rounded,
      'paid': Icons.paid_rounded,
      'diamond': Icons.diamond_rounded,
      'today': Icons.today_rounded,
      'event': Icons.event_rounded,
      'weekend': Icons.weekend_rounded,
      'date_range': Icons.date_range_rounded,
      'edit_calendar': Icons.edit_calendar_rounded,
    };
    return map[n] ?? Icons.circle_rounded;
  }

  Widget _buildGrid({
    required List<_Option> options,
    required Set<int> selectedIndices,
    required bool multiSelect,
    required bool isDark,
    required Color textColor,
    void Function(int)? onSingleSelect,
    void Function(int)? onMultiToggle,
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
        final iconData = options[index].icon;
        final isDefaultDot = iconData == Icons.circle_rounded;
        return GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            if (multiSelect) {
              onMultiToggle?.call(index);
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
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: selected
                        ? innGreen.withOpacity(0.12)
                        : (isDark ? const Color(0xFF1F1F1F) : Colors.grey.shade100),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: selected
                          ? innGreen
                          : (isDark ? Colors.grey.shade700 : Colors.grey.shade300),
                    ),
                  ),
                  child: Center(
                    child: isDefaultDot
                        ? Text(
                            String.fromCharCode(65 + (index % 26)), // A, B, C...
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: selected
                                  ? innGreen
                                  : (isDark
                                      ? Colors.grey.shade300
                                      : Colors.grey.shade600),
                            ),
                          )
                        : Icon(
                            iconData,
                            size: 18,
                            color: selected
                                ? innGreen
                                : (isDark
                                    ? Colors.grey.shade400
                                    : Colors.grey.shade500),
                          ),
                  ),
                ),
                const SizedBox(width: 10),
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
        final iconData = options[index].icon;
        final isDefaultDot = iconData == Icons.circle_rounded;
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
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: selected
                        ? innGreen.withOpacity(0.12)
                        : (isDark ? const Color(0xFF1F1F1F) : Colors.grey.shade100),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: selected
                          ? innGreen
                          : (isDark ? Colors.grey.shade700 : Colors.grey.shade300),
                    ),
                  ),
                  child: Center(
                    child: isDefaultDot
                        ? Text(
                            String.fromCharCode(65 + (index % 26)),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: selected
                                  ? innGreen
                                  : (isDark
                                      ? Colors.grey.shade300
                                      : Colors.grey.shade600),
                            ),
                          )
                        : Icon(
                            iconData,
                            size: 18,
                            color: selected
                                ? innGreen
                                : (isDark
                                    ? Colors.grey.shade400
                                    : Colors.grey.shade500),
                          ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    options[index].label,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: selected ? innGreen : textColor,
                    ),
                  ),
                ),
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;

    // Adjust question title size based on length so long questions stay readable.
    final length = title.length;
    double titleFontSize;
    if (length <= 40) {
      titleFontSize = 26;
    } else if (length <= 80) {
      titleFontSize = 22;
    } else {
      titleFontSize = 20;
    }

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
                fontSize: titleFontSize,
                fontWeight: FontWeight.w800,
                color: baseColor,
                height: 1.2,
              ),
              textAlign: TextAlign.left,
              softWrap: true,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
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
                    : (isDark ? const Color(0xFF2B2B2B) : Colors.grey.shade200),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        );
      }),
    );
  }
}

class _Option {
  final IconData icon;
  final String label;
  const _Option({required this.icon, required this.label});
}
