enum DepositStatus {
  none,          // Legacy appointment or no deposit
  held,          // Simulated deposit paid at booking (₹50)
  applied,       // Patient attended, applied towards fee (remaining due)
  refunded,      // Refunded to patient (early cancellation, clinic delay, refill attended)
  pendingRefill, // Late cancellation, waiting to see if slot refilled and attended
  forfeited,     // Retained by clinic (confirmed no-show or unfilled late cancel)
  transferred,   // Transferred to another slot during reschedule
}

enum DepositEventType {
  held,
  applied,
  refunded,
  pendingRefill,
  forfeited,
  transferred,
  reversed,
}

class DepositPolicy {
  final int depositAmount;
  final int cancellationCutoffHours;

  const DepositPolicy({
    this.depositAmount = 50,
    this.cancellationCutoffHours = 2,
  });

  Map<String, dynamic> toJson() => {
    'deposit_amount': depositAmount,
    'cancellation_cutoff_hours': cancellationCutoffHours,
  };

  factory DepositPolicy.fromJson(Map<String, dynamic> json) {
    return DepositPolicy(
      depositAmount: json['deposit_amount'] as int? ?? 50,
      cancellationCutoffHours: json['cancellation_cutoff_hours'] as int? ?? 2,
    );
  }
}

class FeeBreakdown {
  final int consultationFee;
  final int depositAmount;
  final int remainingClinicAmount;
  final DateTime cancellationCutoffTime;

  const FeeBreakdown({
    required this.consultationFee,
    required this.depositAmount,
    required this.remainingClinicAmount,
    required this.cancellationCutoffTime,
  });

  Map<String, dynamic> toJson() => {
    'consultation_fee': consultationFee,
    'deposit_amount': depositAmount,
    'remaining_clinic_amount': remainingClinicAmount,
    'cancellation_cutoff_time': cancellationCutoffTime.toIso8601String(),
  };

  factory FeeBreakdown.fromJson(Map<String, dynamic> json) {
    return FeeBreakdown(
      consultationFee: json['consultation_fee'] as int? ?? 500,
      depositAmount: json['deposit_amount'] as int? ?? 50,
      remainingClinicAmount: json['remaining_clinic_amount'] as int? ?? 450,
      cancellationCutoffTime: json['cancellation_cutoff_time'] != null
          ? DateTime.parse(json['cancellation_cutoff_time'] as String)
          : DateTime.now(),
    );
  }
}

class DepositEvent {
  final String id;
  final String visitId;
  final String patientId;
  final DepositEventType type;
  final int amount;
  final DateTime timestamp;
  final String note;
  final String actor;

  const DepositEvent({
    required this.id,
    required this.visitId,
    required this.patientId,
    required this.type,
    required this.amount,
    required this.timestamp,
    required this.note,
    this.actor = 'system',
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'visit_id': visitId,
    'patient_id': patientId,
    'type': type.name,
    'amount': amount,
    'timestamp': timestamp.toIso8601String(),
    'note': note,
    'actor': actor,
  };

  factory DepositEvent.fromJson(Map<String, dynamic> json) {
    return DepositEvent(
      id: json['id'] as String,
      visitId: json['visit_id'] as String,
      patientId: json['patient_id'] as String,
      type: DepositEventType.values.firstWhere(
        (e) => e.name == json['type'],
        orElse: () => DepositEventType.held,
      ),
      amount: json['amount'] as int? ?? 0,
      timestamp: DateTime.parse(json['timestamp'] as String),
      note: json['note'] as String? ?? '',
      actor: json['actor'] as String? ?? 'system',
    );
  }
}
