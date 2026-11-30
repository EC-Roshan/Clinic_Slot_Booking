import 'dart:convert';

enum PrescriptionStatus {
  draft,
  released,
  revised,
}

class MedicineItem {
  final String id;
  final String name; // Name and strength, e.g. "Amoxicillin 500mg"
  final String dosage; // e.g. "1 tablet", "5 ml"
  final String route; // e.g. "Oral", "Topical", "Inhalation"
  final String frequency; // e.g. "Twice daily after meals"
  final String duration; // e.g. "5 days"
  final String? instructions; // e.g. "Finish entire course, drink plenty of water"

  const MedicineItem({
    required this.id,
    required this.name,
    required this.dosage,
    this.route = 'Oral',
    required this.frequency,
    required this.duration,
    this.instructions,
  });

  MedicineItem copyWith({
    String? id,
    String? name,
    String? dosage,
    String? route,
    String? frequency,
    String? duration,
    String? instructions,
  }) {
    return MedicineItem(
      id: id ?? this.id,
      name: name ?? this.name,
      dosage: dosage ?? this.dosage,
      route: route ?? this.route,
      frequency: frequency ?? this.frequency,
      duration: duration ?? this.duration,
      instructions: instructions ?? this.instructions,
    );
  }

  factory MedicineItem.fromJson(Map<String, dynamic> json) {
    return MedicineItem(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      dosage: json['dosage'] as String? ?? '',
      route: json['route'] as String? ?? 'Oral',
      frequency: json['frequency'] as String? ?? '',
      duration: json['duration'] as String? ?? '',
      instructions: json['instructions'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'dosage': dosage,
    'route': route,
    'frequency': frequency,
    'duration': duration,
    if (instructions != null) 'instructions': instructions,
  };
}

class Prescription {
  final String id;
  final String visitId;
  final String patientId;
  final String patientName;
  final String doctorId;
  final String doctorName;
  final DateTime issuedAt;
  final List<MedicineItem> medicines;
  final String? generalAdvice;
  final DateTime? followUpDate;
  final PrescriptionStatus status;
  final int revision; // 1 for first release, 2+ for corrections
  final String? previousVersionId; // links to prior revision

  const Prescription({
    required this.id,
    required this.visitId,
    required this.patientId,
    required this.patientName,
    required this.doctorId,
    required this.doctorName,
    required this.issuedAt,
    this.medicines = const [],
    this.generalAdvice,
    this.followUpDate,
    this.status = PrescriptionStatus.draft,
    this.revision = 1,
    this.previousVersionId,
  });

  bool get isDraft => status == PrescriptionStatus.draft;
  bool get isReleased => status == PrescriptionStatus.released;
  bool get isRevised => status == PrescriptionStatus.revised;

  Prescription copyWith({
    String? id,
    String? visitId,
    String? patientId,
    String? patientName,
    String? doctorId,
    String? doctorName,
    DateTime? issuedAt,
    List<MedicineItem>? medicines,
    String? generalAdvice,
    DateTime? followUpDate,
    PrescriptionStatus? status,
    int? revision,
    String? previousVersionId,
  }) {
    return Prescription(
      id: id ?? this.id,
      visitId: visitId ?? this.visitId,
      patientId: patientId ?? this.patientId,
      patientName: patientName ?? this.patientName,
      doctorId: doctorId ?? this.doctorId,
      doctorName: doctorName ?? this.doctorName,
      issuedAt: issuedAt ?? this.issuedAt,
      medicines: medicines ?? this.medicines,
      generalAdvice: generalAdvice ?? this.generalAdvice,
      followUpDate: followUpDate ?? this.followUpDate,
      status: status ?? this.status,
      revision: revision ?? this.revision,
      previousVersionId: previousVersionId ?? this.previousVersionId,
    );
  }

  factory Prescription.fromJson(Map<String, dynamic> json) {
    return Prescription(
      id: json['id'] as String,
      visitId: json['visit_id'] as String,
      patientId: json['patient_id'] as String,
      patientName: json['patient_name'] as String? ?? 'Patient',
      doctorId: json['doctor_id'] as String,
      doctorName: json['doctor_name'] as String? ?? 'Dr Meera',
      issuedAt: DateTime.parse(json['issued_at'] as String),
      medicines: (json['medicines'] as List<dynamic>?)
              ?.map((m) => MedicineItem.fromJson(m as Map<String, dynamic>))
              .toList() ??
          const [],
      generalAdvice: json['general_advice'] as String?,
      followUpDate: json['follow_up_date'] != null
          ? DateTime.parse(json['follow_up_date'] as String)
          : null,
      status: PrescriptionStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => PrescriptionStatus.draft,
      ),
      revision: json['revision'] as int? ?? 1,
      previousVersionId: json['previous_version_id'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'visit_id': visitId,
    'patient_id': patientId,
    'patient_name': patientName,
    'doctor_id': doctorId,
    'doctor_name': doctorName,
    'issued_at': issuedAt.toIso8601String(),
    'medicines': medicines.map((m) => m.toJson()).toList(),
    if (generalAdvice != null) 'general_advice': generalAdvice,
    if (followUpDate != null) 'follow_up_date': followUpDate!.toIso8601String(),
    'status': status.name,
    'revision': revision,
    if (previousVersionId != null) 'previous_version_id': previousVersionId,
  };

  String toJsonString() => jsonEncode(toJson());
  static Prescription fromJsonString(String source) =>
      Prescription.fromJson(jsonDecode(source) as Map<String, dynamic>);
}
