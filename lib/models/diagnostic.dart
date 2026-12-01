enum DiagnosticStatus {
  ordered,
  scheduled,
  arrived,
  collected,
  released,
}

class DiagnosticTest {
  final String id;
  final String name;
  final String category;
  final int price;
  final int collectionDurationMinutes;
  final String preparationInstructions;

  const DiagnosticTest({
    required this.id,
    required this.name,
    required this.category,
    required this.price,
    required this.collectionDurationMinutes,
    required this.preparationInstructions,
  });

  static List<DiagnosticTest> catalog() {
    return const [
      DiagnosticTest(
        id: 'diag-cbc',
        name: 'Complete Blood Count (CBC)',
        category: 'Hematology',
        price: 250,
        collectionDurationMinutes: 10,
        preparationInstructions: 'No special fasting needed. Stay well hydrated with water prior to blood draw.',
      ),
      DiagnosticTest(
        id: 'diag-lipid',
        name: 'Lipid Profile Screen',
        category: 'Biochemistry',
        price: 450,
        collectionDurationMinutes: 10,
        preparationInstructions: '10–12 hours overnight fasting mandatory. Only water is permitted. Avoid alcohol for 24h.',
      ),
      DiagnosticTest(
        id: 'diag-fbg',
        name: 'Fasting Blood Glucose (FBG)',
        category: 'Metabolic',
        price: 150,
        collectionDurationMinutes: 10,
        preparationInstructions: 'Minimum 8 hours overnight fast required before morning collection. Water allowed.',
      ),
      DiagnosticTest(
        id: 'diag-tsh',
        name: 'Thyroid Stimulating Hormone (TSH)',
        category: 'Endocrinology',
        price: 350,
        collectionDurationMinutes: 10,
        preparationInstructions: 'Best collected in morning hours (08:00–11:00 AM). Take thyroid medication after sample collection.',
      ),
      DiagnosticTest(
        id: 'diag-hba1c',
        name: 'HbA1c Glycated Hemoglobin',
        category: 'Metabolic',
        price: 400,
        collectionDurationMinutes: 10,
        preparationInstructions: 'Fasting not required. Reflects 3-month average blood glucose level.',
      ),
    ];
  }
}

class DiagnosticOrder {
  final String id;
  final String visitId;
  final String patientId;
  final String patientName;
  final String testId;
  final String testName;
  final int price;
  final DiagnosticStatus status;
  final DateTime orderedAt;
  final DateTime? scheduledAt;
  final DateTime? arrivedAt;
  final DateTime? collectedAt;
  final DateTime? releasedAt;
  final String? reportSummary;
  final Map<String, String>? testMetrics;
  final String? labTechnicianNotes;

  const DiagnosticOrder({
    required this.id,
    required this.visitId,
    required this.patientId,
    required this.patientName,
    required this.testId,
    required this.testName,
    required this.price,
    this.status = DiagnosticStatus.ordered,
    required this.orderedAt,
    this.scheduledAt,
    this.arrivedAt,
    this.collectedAt,
    this.releasedAt,
    this.reportSummary,
    this.testMetrics,
    this.labTechnicianNotes,
  });

  DiagnosticOrder copyWith({
    DiagnosticStatus? status,
    DateTime? scheduledAt,
    DateTime? arrivedAt,
    DateTime? collectedAt,
    DateTime? releasedAt,
    String? reportSummary,
    Map<String, String>? testMetrics,
    String? labTechnicianNotes,
  }) {
    return DiagnosticOrder(
      id: id,
      visitId: visitId,
      patientId: patientId,
      patientName: patientName,
      testId: testId,
      testName: testName,
      price: price,
      status: status ?? this.status,
      orderedAt: orderedAt,
      scheduledAt: scheduledAt ?? this.scheduledAt,
      arrivedAt: arrivedAt ?? this.arrivedAt,
      collectedAt: collectedAt ?? this.collectedAt,
      releasedAt: releasedAt ?? this.releasedAt,
      reportSummary: reportSummary ?? this.reportSummary,
      testMetrics: testMetrics ?? this.testMetrics,
      labTechnicianNotes: labTechnicianNotes ?? this.labTechnicianNotes,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'visit_id': visitId,
    'patient_id': patientId,
    'patient_name': patientName,
    'test_id': testId,
    'test_name': testName,
    'price': price,
    'status': status.name,
    'ordered_at': orderedAt.toIso8601String(),
    'scheduled_at': scheduledAt?.toIso8601String(),
    'arrived_at': arrivedAt?.toIso8601String(),
    'collected_at': collectedAt?.toIso8601String(),
    'released_at': releasedAt?.toIso8601String(),
    'report_summary': reportSummary,
    'test_metrics': testMetrics,
    'lab_technician_notes': labTechnicianNotes,
  };

  factory DiagnosticOrder.fromJson(Map<String, dynamic> json) {
    return DiagnosticOrder(
      id: json['id'] as String,
      visitId: json['visit_id'] as String,
      patientId: json['patient_id'] as String,
      patientName: json['patient_name'] as String? ?? 'Patient',
      testId: json['test_id'] as String,
      testName: json['test_name'] as String,
      price: json['price'] as int? ?? 0,
      status: DiagnosticStatus.values.firstWhere(
        (s) => s.name == json['status'],
        orElse: () => DiagnosticStatus.ordered,
      ),
      orderedAt: DateTime.parse(json['ordered_at'] as String),
      scheduledAt: json['scheduled_at'] != null ? DateTime.parse(json['scheduled_at'] as String) : null,
      arrivedAt: json['arrived_at'] != null ? DateTime.parse(json['arrived_at'] as String) : null,
      collectedAt: json['collected_at'] != null ? DateTime.parse(json['collected_at'] as String) : null,
      releasedAt: json['released_at'] != null ? DateTime.parse(json['released_at'] as String) : null,
      reportSummary: json['report_summary'] as String?,
      testMetrics: (json['test_metrics'] as Map<String, dynamic>?)?.map((k, v) => MapEntry(k, v.toString())),
      labTechnicianNotes: json['lab_technician_notes'] as String?,
    );
  }
}
