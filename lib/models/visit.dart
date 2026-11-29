enum VisitStatus {
  booked,
  checkedIn,
  inConsultation,
  completed,
  cancelled,
  noShow,
}

class Visit {
  final String id;
  final String slotId;
  final String patientId;
  final VisitStatus status;
  final DateTime? leaveBy;
  final DateTime? checkedInAt;
  final int revision;
  final DateTime createdAt;

  const Visit({
    required this.id,
    required this.slotId,
    required this.patientId,
    this.status = VisitStatus.booked,
    this.leaveBy,
    this.checkedInAt,
    this.revision = 1,
    required this.createdAt,
  });

  factory Visit.fromJson(Map<String, dynamic> json) {
    return Visit(
      id: json['id'] as String,
      slotId: json['slot_id'] as String,
      patientId: json['patient_id'] as String,
      status: _parseStatus(json['status'] as String?),
      leaveBy: json['leave_by'] != null ? DateTime.parse(json['leave_by'] as String) : null,
      checkedInAt: json['checked_in_at'] != null ? DateTime.parse(json['checked_in_at'] as String) : null,
      revision: json['revision'] as int? ?? 1,
      createdAt: json['created_at'] != null ? DateTime.parse(json['created_at'] as String) : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'slot_id': slotId,
    'patient_id': patientId,
    'status': status.name,
    'leave_by': leaveBy?.toIso8601String(),
    'checked_in_at': checkedInAt?.toIso8601String(),
    'revision': revision,
    'created_at': createdAt.toIso8601String(),
  };

  static VisitStatus _parseStatus(String? str) {
    switch (str) {
      case 'checked_in':
        return VisitStatus.checkedIn;
      case 'in_consultation':
        return VisitStatus.inConsultation;
      case 'completed':
        return VisitStatus.completed;
      case 'cancelled':
        return VisitStatus.cancelled;
      case 'no_show':
        return VisitStatus.noShow;
      case 'booked':
      default:
        return VisitStatus.booked;
    }
  }
}
