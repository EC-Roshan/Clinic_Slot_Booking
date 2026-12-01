import 'deposit.dart';
import 'preparation.dart';
import 'visit_type.dart';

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
  final String patientName;
  final String patientEmail;
  final VisitStatus status;
  final VisitType visitType;
  final DepositStatus depositStatus;
  final DepositPolicy? depositPolicy;
  final FeeBreakdown? feeBreakdown;
  final VisitPreparation? preparation;
  final DateTime? leaveBy;
  final DateTime? checkedInAt;
  final DateTime? consultationStartedAt;
  final DateTime? completedAt;
  final String? privateNotes;
  final int notesVersion;
  final String? privateSummary;
  final int summaryVersion;
  final String? approvedInstructions;
  final int revision;
  final DateTime createdAt;
  final String? cancellationReason;
  final bool isClinicDelayCancellation;
  final String? linkedPriorVisitId;
  final String? replacementVisitId;
  final DateTime? depositRefundedAt;

  const Visit({
    required this.id,
    required this.slotId,
    required this.patientId,
    this.patientName = 'Roshan Maddeshiya',
    this.patientEmail = 'roshan@example.com',
    this.status = VisitStatus.booked,
    this.visitType = VisitType.firstConsultation,
    this.depositStatus = DepositStatus.none,
    this.depositPolicy,
    this.feeBreakdown,
    this.preparation,
    this.leaveBy,
    this.checkedInAt,
    this.consultationStartedAt,
    this.completedAt,
    this.privateNotes,
    this.notesVersion = 1,
    this.privateSummary,
    this.summaryVersion = 1,
    this.approvedInstructions,
    this.revision = 1,
    required this.createdAt,
    this.cancellationReason,
    this.isClinicDelayCancellation = false,
    this.linkedPriorVisitId,
    this.replacementVisitId,
    this.depositRefundedAt,
  });

  Visit copyWith({
    String? id,
    String? slotId,
    String? patientId,
    String? patientName,
    String? patientEmail,
    VisitStatus? status,
    VisitType? visitType,
    DepositStatus? depositStatus,
    DepositPolicy? depositPolicy,
    FeeBreakdown? feeBreakdown,
    VisitPreparation? preparation,
    DateTime? leaveBy,
    DateTime? checkedInAt,
    DateTime? consultationStartedAt,
    DateTime? completedAt,
    String? privateNotes,
    int? notesVersion,
    String? privateSummary,
    int? summaryVersion,
    String? approvedInstructions,
    int? revision,
    DateTime? createdAt,
    String? cancellationReason,
    bool? isClinicDelayCancellation,
    String? linkedPriorVisitId,
    String? replacementVisitId,
    DateTime? depositRefundedAt,
  }) {
    return Visit(
      id: id ?? this.id,
      slotId: slotId ?? this.slotId,
      patientId: patientId ?? this.patientId,
      patientName: patientName ?? this.patientName,
      patientEmail: patientEmail ?? this.patientEmail,
      status: status ?? this.status,
      visitType: visitType ?? this.visitType,
      depositStatus: depositStatus ?? this.depositStatus,
      depositPolicy: depositPolicy ?? this.depositPolicy,
      feeBreakdown: feeBreakdown ?? this.feeBreakdown,
      preparation: preparation ?? this.preparation,
      leaveBy: leaveBy ?? this.leaveBy,
      checkedInAt: checkedInAt ?? this.checkedInAt,
      consultationStartedAt: consultationStartedAt ?? this.consultationStartedAt,
      completedAt: completedAt ?? this.completedAt,
      privateNotes: privateNotes ?? this.privateNotes,
      notesVersion: notesVersion ?? this.notesVersion,
      privateSummary: privateSummary ?? this.privateSummary,
      summaryVersion: summaryVersion ?? this.summaryVersion,
      approvedInstructions: approvedInstructions ?? this.approvedInstructions,
      revision: revision ?? this.revision,
      createdAt: createdAt ?? this.createdAt,
      cancellationReason: cancellationReason ?? this.cancellationReason,
      isClinicDelayCancellation: isClinicDelayCancellation ?? this.isClinicDelayCancellation,
      linkedPriorVisitId: linkedPriorVisitId ?? this.linkedPriorVisitId,
      replacementVisitId: replacementVisitId ?? this.replacementVisitId,
      depositRefundedAt: depositRefundedAt ?? this.depositRefundedAt,
    );
  }

  factory Visit.fromJson(Map<String, dynamic> json) {
    return Visit(
      id: json['id'] as String,
      slotId: json['slot_id'] as String,
      patientId: json['patient_id'] as String,
      patientName: json['patient_name'] as String? ?? 'Roshan Maddeshiya',
      patientEmail: json['patient_email'] as String? ?? 'roshan@example.com',
      status: _parseStatus(json['status'] as String?),
      visitType: json['visit_type'] != null
          ? VisitType.values.firstWhere(
              (v) => v.name == json['visit_type'],
              orElse: () => VisitType.firstConsultation,
            )
          : VisitType.firstConsultation,
      depositStatus: json['deposit_status'] != null
          ? DepositStatus.values.firstWhere(
              (d) => d.name == json['deposit_status'],
              orElse: () => DepositStatus.none,
            )
          : DepositStatus.none,
      depositPolicy: json['deposit_policy'] != null
          ? DepositPolicy.fromJson(json['deposit_policy'] as Map<String, dynamic>)
          : null,
      feeBreakdown: json['fee_breakdown'] != null
          ? FeeBreakdown.fromJson(json['fee_breakdown'] as Map<String, dynamic>)
          : null,
      preparation: json['preparation'] != null
          ? VisitPreparation.fromJson(json['preparation'] as Map<String, dynamic>)
          : null,
      leaveBy: json['leave_by'] != null ? DateTime.parse(json['leave_by'] as String) : null,
      checkedInAt: json['checked_in_at'] != null ? DateTime.parse(json['checked_in_at'] as String) : null,
      consultationStartedAt: json['consultation_started_at'] != null
          ? DateTime.parse(json['consultation_started_at'] as String)
          : null,
      completedAt: json['completed_at'] != null ? DateTime.parse(json['completed_at'] as String) : null,
      privateNotes: json['private_notes'] as String?,
      notesVersion: json['notes_version'] as int? ?? 1,
      privateSummary: json['private_summary'] as String?,
      summaryVersion: json['summary_version'] as int? ?? 1,
      approvedInstructions: json['approved_instructions'] as String?,
      revision: json['revision'] as int? ?? 1,
      createdAt: json['created_at'] != null ? DateTime.parse(json['created_at'] as String) : DateTime.now(),
      cancellationReason: json['cancellation_reason'] as String?,
      isClinicDelayCancellation: json['is_clinic_delay_cancellation'] as bool? ?? false,
      linkedPriorVisitId: json['linked_prior_visit_id'] as String?,
      replacementVisitId: json['replacement_visit_id'] as String?,
      depositRefundedAt: json['deposit_refunded_at'] != null ? DateTime.parse(json['deposit_refunded_at'] as String) : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'slot_id': slotId,
    'patient_id': patientId,
    'patient_name': patientName,
    'patient_email': patientEmail,
    'status': status.name,
    'visit_type': visitType.name,
    'deposit_status': depositStatus.name,
    'deposit_policy': depositPolicy?.toJson(),
    'fee_breakdown': feeBreakdown?.toJson(),
    'preparation': preparation?.toJson(),
    'leave_by': leaveBy?.toIso8601String(),
    'checked_in_at': checkedInAt?.toIso8601String(),
    'consultation_started_at': consultationStartedAt?.toIso8601String(),
    'completed_at': completedAt?.toIso8601String(),
    'private_notes': privateNotes,
    'notes_version': notesVersion,
    'private_summary': privateSummary,
    'summary_version': summaryVersion,
    'approved_instructions': approvedInstructions,
    'revision': revision,
    'created_at': createdAt.toIso8601String(),
    'cancellation_reason': cancellationReason,
    'is_clinic_delay_cancellation': isClinicDelayCancellation,
    'linked_prior_visit_id': linkedPriorVisitId,
    'replacement_visit_id': replacementVisitId,
    'deposit_refunded_at': depositRefundedAt?.toIso8601String(),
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
