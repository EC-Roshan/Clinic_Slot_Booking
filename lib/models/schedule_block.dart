class ScheduleBlock {
  final String id;
  final String clinicianId;
  final DateTime startTime;
  final DateTime endTime;
  final String reason;
  final DateTime createdAt;

  const ScheduleBlock({
    required this.id,
    required this.clinicianId,
    required this.startTime,
    required this.endTime,
    required this.reason,
    required this.createdAt,
  });

  bool overlapsWith(DateTime start, DateTime end) {
    return startTime.isBefore(end) && endTime.isAfter(start);
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'clinician_id': clinicianId,
    'start_time': startTime.toIso8601String(),
    'end_time': endTime.toIso8601String(),
    'reason': reason,
    'created_at': createdAt.toIso8601String(),
  };

  factory ScheduleBlock.fromJson(Map<String, dynamic> json) {
    return ScheduleBlock(
      id: json['id'] as String,
      clinicianId: json['clinician_id'] as String,
      startTime: DateTime.parse(json['start_time'] as String),
      endTime: DateTime.parse(json['end_time'] as String),
      reason: json['reason'] as String? ?? 'Unavailable',
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}

class AuditEntry {
  final String id;
  final String visitId;
  final String actor;
  final String action;
  final DateTime timestamp;
  final String details;

  const AuditEntry({
    required this.id,
    required this.visitId,
    required this.actor,
    required this.action,
    required this.timestamp,
    required this.details,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'visit_id': visitId,
    'actor': actor,
    'action': action,
    'timestamp': timestamp.toIso8601String(),
    'details': details,
  };

  factory AuditEntry.fromJson(Map<String, dynamic> json) {
    return AuditEntry(
      id: json['id'] as String,
      visitId: json['visit_id'] as String,
      actor: json['actor'] as String,
      action: json['action'] as String,
      timestamp: DateTime.parse(json['timestamp'] as String),
      details: json['details'] as String? ?? '',
    );
  }
}
