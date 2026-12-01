import 'visit_type.dart';

enum WaitlistOfferStatus {
  pending,
  accepted,
  declined,
  expired,
}

class WaitlistEntry {
  final String id;
  final String patientId;
  final String patientName;
  final String clinicianId;
  final VisitType visitType;
  final List<String> acceptableDays; // 'YYYY-MM-DD'
  final int timeWindowStartHour;     // e.g. 9 for 09:00 AM
  final int timeWindowEndHour;       // e.g. 13 for 01:00 PM
  final String currentVisitId;
  final DateTime createdAt;
  final bool isActive;

  const WaitlistEntry({
    required this.id,
    required this.patientId,
    required this.patientName,
    required this.clinicianId,
    required this.visitType,
    required this.acceptableDays,
    required this.timeWindowStartHour,
    required this.timeWindowEndHour,
    required this.currentVisitId,
    required this.createdAt,
    this.isActive = true,
  });

  bool matchesSlot(DateTime slotTime, String targetClinicianId, VisitType targetVisitType) {
    if (!isActive) return false;
    if (clinicianId != targetClinicianId) return false;
    if (visitType != targetVisitType) return false;

    // Check date (IST equivalent or UTC date)
    final istDate = slotTime.add(const Duration(hours: 5, minutes: 30));
    final dateStr = '${istDate.year.toString().padLeft(4, '0')}-${istDate.month.toString().padLeft(2, '0')}-${istDate.day.toString().padLeft(2, '0')}';
    if (!acceptableDays.contains(dateStr)) return false;

    // Check time window in IST hours
    final hour = istDate.hour;
    if (hour < timeWindowStartHour || hour >= timeWindowEndHour) return false;

    return true;
  }

  WaitlistEntry copyWith({bool? isActive}) {
    return WaitlistEntry(
      id: id,
      patientId: patientId,
      patientName: patientName,
      clinicianId: clinicianId,
      visitType: visitType,
      acceptableDays: acceptableDays,
      timeWindowStartHour: timeWindowStartHour,
      timeWindowEndHour: timeWindowEndHour,
      currentVisitId: currentVisitId,
      createdAt: createdAt,
      isActive: isActive ?? this.isActive,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'patient_id': patientId,
    'patient_name': patientName,
    'clinician_id': clinicianId,
    'visit_type': visitType.name,
    'acceptable_days': acceptableDays,
    'time_window_start_hour': timeWindowStartHour,
    'time_window_end_hour': timeWindowEndHour,
    'current_visit_id': currentVisitId,
    'created_at': createdAt.toIso8601String(),
    'is_active': isActive,
  };

  factory WaitlistEntry.fromJson(Map<String, dynamic> json) {
    return WaitlistEntry(
      id: json['id'] as String,
      patientId: json['patient_id'] as String,
      patientName: json['patient_name'] as String? ?? 'Patient',
      clinicianId: json['clinician_id'] as String,
      visitType: VisitType.values.firstWhere(
        (v) => v.name == json['visit_type'],
        orElse: () => VisitType.firstConsultation,
      ),
      acceptableDays: List<String>.from(json['acceptable_days'] as List? ?? []),
      timeWindowStartHour: json['time_window_start_hour'] as int? ?? 9,
      timeWindowEndHour: json['time_window_end_hour'] as int? ?? 17,
      currentVisitId: json['current_visit_id'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
      isActive: json['is_active'] as bool? ?? true,
    );
  }
}

class WaitlistOffer {
  final String id;
  final String waitlistEntryId;
  final String patientId;
  final String targetSlotId;
  final DateTime offeredAt;
  final DateTime expiresAt;
  final WaitlistOfferStatus status;

  const WaitlistOffer({
    required this.id,
    required this.waitlistEntryId,
    required this.patientId,
    required this.targetSlotId,
    required this.offeredAt,
    required this.expiresAt,
    this.status = WaitlistOfferStatus.pending,
  });

  bool isExpired(DateTime now) {
    return status == WaitlistOfferStatus.pending && now.isAfter(expiresAt);
  }

  WaitlistOffer copyWith({WaitlistOfferStatus? status}) {
    return WaitlistOffer(
      id: id,
      waitlistEntryId: waitlistEntryId,
      patientId: patientId,
      targetSlotId: targetSlotId,
      offeredAt: offeredAt,
      expiresAt: expiresAt,
      status: status ?? this.status,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'waitlist_entry_id': waitlistEntryId,
    'patient_id': patientId,
    'target_slot_id': targetSlotId,
    'offered_at': offeredAt.toIso8601String(),
    'expires_at': expiresAt.toIso8601String(),
    'status': status.name,
  };

  factory WaitlistOffer.fromJson(Map<String, dynamic> json) {
    return WaitlistOffer(
      id: json['id'] as String,
      waitlistEntryId: json['waitlist_entry_id'] as String,
      patientId: json['patient_id'] as String,
      targetSlotId: json['target_slot_id'] as String,
      offeredAt: DateTime.parse(json['offered_at'] as String),
      expiresAt: DateTime.parse(json['expires_at'] as String),
      status: WaitlistOfferStatus.values.firstWhere(
        (s) => s.name == json['status'],
        orElse: () => WaitlistOfferStatus.pending,
      ),
    );
  }
}
