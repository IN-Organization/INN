/// Represents one option in a questionnaire question (from admin dashboard).
class QuestionnaireOption {
  final String? icon; // optional icon name, e.g. "restaurant", "sports_tennis"
  final String label;

  const QuestionnaireOption({this.icon, required this.label});

  factory QuestionnaireOption.fromJson(Map<String, dynamic> json) {
    return QuestionnaireOption(
      icon: json['icon'] as String?,
      label: (json['label'] ?? json['title'] ?? '').toString(),
    );
  }
}

/// One question in the create-plan questionnaire.
class QuestionnaireQuestion {
  final String id;
  final int orderIndex;
  final String title;
  final String? subtitle;
  final String questionType; // 'single' | 'multi'
  final List<QuestionnaireOption> options;

  const QuestionnaireQuestion({
    required this.id,
    required this.orderIndex,
    required this.title,
    this.subtitle,
    required this.questionType,
    required this.options,
  });

  bool get isMulti => questionType == 'multi';

  factory QuestionnaireQuestion.fromJson(Map<String, dynamic> json) {
    final opts = json['options'];
    final list = opts is List
        ? (opts).map((e) {
            if (e is Map<String, dynamic>) return QuestionnaireOption.fromJson(e);
            return QuestionnaireOption(label: e?.toString() ?? '');
          }).toList()
        : <QuestionnaireOption>[];
    return QuestionnaireQuestion(
      id: (json['id'] ?? '').toString(),
      orderIndex: (json['orderIndex'] ?? json['order_index'] ?? 0) as int,
      title: (json['title'] ?? '').toString(),
      subtitle: json['subtitle']?.toString(),
      questionType: (json['questionType'] ?? json['question_type'] ?? 'single').toString(),
      options: list,
    );
  }
}

/// Active questionnaire for the create-plan flow (from API).
class Questionnaire {
  final String id;
  final String title;
  final bool isActive;
  final List<QuestionnaireQuestion> questions;

  const Questionnaire({
    required this.id,
    required this.title,
    required this.isActive,
    required this.questions,
  });

  factory Questionnaire.fromJson(Map<String, dynamic> json) {
    final qList = json['questions'];
    final questions = qList is List
        ? (qList)
            .map((e) => QuestionnaireQuestion.fromJson(
                e is Map<String, dynamic> ? e : <String, dynamic>{}))
            .toList()
        : <QuestionnaireQuestion>[];
    return Questionnaire(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? 'Create your plan').toString(),
      isActive: json['isActive'] == true || json['is_active'] == true,
      questions: questions,
    );
  }
}
