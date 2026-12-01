enum PreparationStatus {
  stillPending,
  ready,
  needHelp,
}

class PreparationChecklistItem {
  final String id;
  final String label;
  final bool isCompleted;

  const PreparationChecklistItem({
    required this.id,
    required this.label,
    this.isCompleted = false,
  });

  PreparationChecklistItem copyWith({bool? isCompleted}) {
    return PreparationChecklistItem(
      id: id,
      label: label,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'label': label,
    'is_completed': isCompleted,
  };

  factory PreparationChecklistItem.fromJson(Map<String, dynamic> json) {
    return PreparationChecklistItem(
      id: json['id'] as String,
      label: json['label'] as String,
      isCompleted: json['is_completed'] as bool? ?? false,
    );
  }
}

class VisitPreparation {
  final PreparationStatus status;
  final List<PreparationChecklistItem> checklist;
  final String? reasonForVisit;
  final String? questionForReception;
  final String? receptionResolution;
  final DateTime? resolvedAt;
  final String? resolvedBy;

  const VisitPreparation({
    this.status = PreparationStatus.stillPending,
    this.checklist = const [],
    this.reasonForVisit,
    this.questionForReception,
    this.receptionResolution,
    this.resolvedAt,
    this.resolvedBy,
  });

  static List<PreparationChecklistItem> defaultChecklist() {
    return const [
      PreparationChecklistItem(
        id: 'c1',
        label: 'Carry previous medical records, discharge summaries, or recent lab reports',
      ),
      PreparationChecklistItem(
        id: 'c2',
        label: 'Note down current active medications, dosages, and allergies',
      ),
      PreparationChecklistItem(
        id: 'c3',
        label: 'Carry Government Photo ID & health insurance card (if applicable)',
      ),
      PreparationChecklistItem(
        id: 'c4',
        label: 'Plan to arrive at clinic reception 10 minutes prior to consultation time',
      ),
    ];
  }

  VisitPreparation copyWith({
    PreparationStatus? status,
    List<PreparationChecklistItem>? checklist,
    String? reasonForVisit,
    String? questionForReception,
    String? receptionResolution,
    DateTime? resolvedAt,
    String? resolvedBy,
  }) {
    return VisitPreparation(
      status: status ?? this.status,
      checklist: checklist ?? this.checklist,
      reasonForVisit: reasonForVisit ?? this.reasonForVisit,
      questionForReception: questionForReception ?? this.questionForReception,
      receptionResolution: receptionResolution ?? this.receptionResolution,
      resolvedAt: resolvedAt ?? this.resolvedAt,
      resolvedBy: resolvedBy ?? this.resolvedBy,
    );
  }

  Map<String, dynamic> toJson() => {
    'status': status.name,
    'checklist': checklist.map((i) => i.toJson()).toList(),
    'reason_for_visit': reasonForVisit,
    'question_for_reception': questionForReception,
    'reception_resolution': receptionResolution,
    'resolved_at': resolvedAt?.toIso8601String(),
    'resolved_by': resolvedBy,
  };

  factory VisitPreparation.fromJson(Map<String, dynamic> json) {
    return VisitPreparation(
      status: PreparationStatus.values.firstWhere(
        (s) => s.name == json['status'],
        orElse: () => PreparationStatus.stillPending,
      ),
      checklist: json['checklist'] != null
          ? (json['checklist'] as List)
              .map((i) => PreparationChecklistItem.fromJson(i as Map<String, dynamic>))
              .toList()
          : defaultChecklist(),
      reasonForVisit: json['reason_for_visit'] as String?,
      questionForReception: json['question_for_reception'] as String?,
      receptionResolution: json['reception_resolution'] as String?,
      resolvedAt: json['resolved_at'] != null ? DateTime.parse(json['resolved_at'] as String) : null,
      resolvedBy: json['resolved_by'] as String?,
    );
  }
}
