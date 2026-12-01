enum VisitType {
  firstConsultation,
  followUp,
}

class VisitTypeConfig {
  final VisitType type;
  final String name;
  final int durationMinutes;
  final int fee;
  final String description;

  const VisitTypeConfig({
    required this.type,
    required this.name,
    required this.durationMinutes,
    required this.fee,
    required this.description,
  });

  static const VisitTypeConfig first = VisitTypeConfig(
    type: VisitType.firstConsultation,
    name: 'First Consultation',
    durationMinutes: 15,
    fee: 500,
    description: 'Comprehensive initial evaluation for new health concerns or new patients.',
  );

  static const VisitTypeConfig followUpConfig = VisitTypeConfig(
    type: VisitType.followUp,
    name: 'Follow-Up Consultation',
    durationMinutes: 15,
    fee: 300,
    description: 'Review of ongoing recovery, lab test outcomes, or medication adjustment.',
  );

  static List<VisitTypeConfig> get all => const [first, followUpConfig];

  static VisitTypeConfig forType(VisitType type) {
    return type == VisitType.followUp ? followUpConfig : first;
  }
}
