class Slot {
  final String id;
  final String clinicId;
  final String clinicianId;
  final DateTime startsAt;
  final DateTime endsAt;
  final bool isBooked;

  const Slot({
    required this.id,
    required this.clinicId,
    required this.clinicianId,
    required this.startsAt,
    required this.endsAt,
    this.isBooked = false,
  });

  Slot copyWith({bool? isBooked}) {
    return Slot(
      id: id,
      clinicId: clinicId,
      clinicianId: clinicianId,
      startsAt: startsAt,
      endsAt: endsAt,
      isBooked: isBooked ?? this.isBooked,
    );
  }

  factory Slot.fromJson(Map<String, dynamic> json) {
    return Slot(
      id: json['id'] as String,
      clinicId: json['clinic_id'] as String,
      clinicianId: json['clinician_id'] as String,
      startsAt: DateTime.parse(json['starts_at'] as String).toUtc(),
      endsAt: DateTime.parse(json['ends_at'] as String).toUtc(),
      isBooked: json['is_booked'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'clinic_id': clinicId,
    'clinician_id': clinicianId,
    'starts_at': startsAt.toIso8601String(),
    'ends_at': endsAt.toIso8601String(),
    'is_booked': isBooked,
  };
}
