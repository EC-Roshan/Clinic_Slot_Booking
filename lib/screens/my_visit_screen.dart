import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/slot.dart';
import '../models/visit.dart';
import '../services/clinic_repository.dart';
import '../theme/app_theme.dart';
import 'patient_prescriptions_screen.dart';

class MyVisitScreen extends StatefulWidget {
  final Visit visit;
  final ClinicRepository repository;
  final VoidCallback onFindAnotherTime;
  final VoidCallback onSignOut;

  const MyVisitScreen({
    super.key,
    required this.visit,
    required this.repository,
    required this.onFindAnotherTime,
    required this.onSignOut,
  });

  @override
  State<MyVisitScreen> createState() => _MyVisitScreenState();
}

class _MyVisitScreenState extends State<MyVisitScreen> {
  DateTime _toIst(DateTime utcTime) {
    return utcTime.add(const Duration(hours: 5, minutes: 30));
  }

  String _formatTime(DateTime utcTime) {
    final ist = _toIst(utcTime);
    return DateFormat('hh:mm a').format(ist);
  }

  // Reschedule Bottom Sheet with Date Selection & Slot Booking
  void _openRescheduleSheet(Visit currentVisit) async {
    final bookedSlot = widget.repository.getSlotById(currentVisit.slotId);
    // Milestone 1: Open on booked slot's clinic-local appointment date, not creation date
    DateTime selectedDate = bookedSlot?.startsAt ?? currentVisit.createdAt;

    List<Slot> slots = await widget.repository.getAvailableSlots(date: selectedDate);
    List<Slot> alternatives = slots.where((s) => s.id != currentVisit.slotId && !s.isBooked).toList();

    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            void changeDate(DateTime newDate) async {
              final newSlots = await widget.repository.getAvailableSlots(date: newDate);
              setSheetState(() {
                selectedDate = newDate;
                slots = newSlots;
                alternatives = newSlots.where((s) => s.id != currentVisit.slotId && !s.isBooked).toList();
              });
            }

            return Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Find Another Time',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.inkBlue),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Your original booking is preserved until you successfully confirm a replacement slot.',
                    style: TextStyle(fontSize: 12, color: AppColors.inkMuted),
                  ),
                  const SizedBox(height: AppSpacing.sm),

                  // Date selector (7 days around the appointment date)
                  SizedBox(
                    height: 52,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: 7,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final date = (bookedSlot?.startsAt ?? currentVisit.createdAt).add(Duration(days: index));
                        final isSelected = date.year == selectedDate.year &&
                            date.month == selectedDate.month &&
                            date.day == selectedDate.day;

                        return ChoiceChip(
                          selected: isSelected,
                          selectedColor: AppColors.tealSurface,
                          label: Text(
                            DateFormat('EEE, MMM d').format(date),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                              color: isSelected ? AppColors.primaryTeal : AppColors.inkBlue,
                            ),
                          ),
                          onSelected: (_) => changeDate(date),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),

                  if (alternatives.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Text(
                        'No other slots available on ${DateFormat("EEE, MMM d").format(selectedDate)}.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: AppColors.inkMuted),
                      ),
                    )
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: alternatives.map((slot) {
                        final timeStr = _formatTime(slot.startsAt);
                        return OutlinedButton(
                          key: Key('reschedule_slot_${slot.id}'),
                          onPressed: () async {
                            final res = await widget.repository.rescheduleVisit(
                              visitId: currentVisit.id,
                              targetSlotId: slot.id,
                            );

                            if (!context.mounted) return;
                            Navigator.pop(ctx);

                            if (res.success) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Rescheduled to $timeStr successfully!'),
                                  backgroundColor: AppColors.deepTeal,
                                ),
                              );
                            } else {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('${res.message}. Original booking was kept.'),
                                  backgroundColor: AppColors.amberDark,
                                ),
                              );
                            }
                          },
                          child: Text(timeStr),
                        );
                      }).toList(),
                    ),
                  const SizedBox(height: AppSpacing.lg),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // Cancel Appointment Confirmation Dialog
  void _confirmCancelVisit(Visit currentVisit) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel Appointment?'),
        content: const Text(
          'Are you sure you want to cancel your visit? This will free your scheduled slot for other waiting patients.',
          style: TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Keep Appointment'),
          ),
          FilledButton(
            key: const Key('confirm_cancel_button'),
            onPressed: () {
              Navigator.pop(ctx);
              widget.repository.cancelVisit(currentVisit.id);
              widget.onFindAnotherTime(); // Returns to booking screen
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Appointment cancelled. Slot freed.')),
              );
            },
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
            child: const Text('Confirm Cancellation'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.repository,
      builder: (context, _) {
        final repo = widget.repository;
        // Always fetch latest authoritative visit state
        final visit = repo.getVisitById(widget.visit.id) ?? widget.visit;
        final patient = repo.currentPatient;

        final bool isPaused = repo.isQueuePaused;
        final slot = repo.getSlotById(visit.slotId);

        // Milestone 1: Remove fabricated fallback appointment and arrival times
        final String bookedTimeStr = slot != null ? _formatTime(slot.startsAt) : 'Timing pending';
        final String arrivalGuidanceStr = slot != null
            ? _formatTime(slot.startsAt.subtract(const Duration(minutes: 10)))
            : 'Timing pending';

        // Queue Delay Calculations (15-min nominal consultation duration)
        // Milestone 1: Calculate displayed consultation and finish windows once and use the exact same values for both UI and warning
        final int delay = repo.queueDelayMinutes;
        final bool hasValidTiming = slot != null && !isPaused;

        DateTime? consultWindowStart;
        DateTime? consultWindowEnd;
        DateTime? finishWindowStart;
        DateTime? finishWindowEnd;

        if (hasValidTiming) {
          consultWindowStart = slot.startsAt.add(Duration(minutes: delay));
          consultWindowEnd = consultWindowStart.add(const Duration(minutes: 15));
          finishWindowStart = consultWindowEnd;
          finishWindowEnd = consultWindowEnd.add(const Duration(minutes: 10));
        }

        final String consultWindowStr = (consultWindowStart != null && consultWindowEnd != null)
            ? '${_formatTime(consultWindowStart)}–${_formatTime(consultWindowEnd)}'
            : 'Timing pending';

        final String finishWindowStr = (finishWindowStart != null && finishWindowEnd != null)
            ? '${_formatTime(finishWindowStart)}–${_formatTime(finishWindowEnd)}'
            : 'Timing pending';

        // Milestone 1: Show a deadline warning ONLY when the upper end of the estimated finish window is later than leave-by.
        // A positive delay by itself is a normal schedule update.
        final bool isDeadlineConflict = visit.leaveBy != null &&
            finishWindowEnd != null &&
            finishWindowEnd.isAfter(visit.leaveBy!);

        final bool isNormalDelayUpdate = delay > 0 && !isDeadlineConflict && !isPaused;

    return Scaffold(
      backgroundColor: AppColors.surfaceWhite,
      appBar: AppBar(
        title: const Text(
          'My Visit',
          style: TextStyle(
            color: AppColors.inkBlue,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          TextButton.icon(
            key: const Key('sign_out_button'),
            onPressed: widget.onSignOut,
            icon: const Icon(Icons.logout_rounded, size: 16, color: AppColors.inkMuted),
            label: const Text(
              'Sign Out',
              style: TextStyle(color: AppColors.inkMuted, fontSize: 13),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. LEADING HERO TIME DISPLAY
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceSubtle,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.surfaceBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: AppColors.greenSurface,
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(color: AppColors.greenBorder),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.check_circle_rounded, size: 12, color: AppColors.greenSuccess),
                                    const SizedBox(width: 4),
                                    Flexible(
                                      child: Text(
                                        visit.status == VisitStatus.completed
                                            ? 'Consultation Completed'
                                            : (visit.status == VisitStatus.inConsultation
                                                ? 'In Consultation with Dr Meera'
                                                : (visit.status == VisitStatus.checkedIn
                                                    ? 'Checked In (Waiting)'
                                                    : 'Confirmed Appointment')),
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: AppColors.greenSuccess,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Text(
                              'ID: ${visit.id.length >= 8 ? visit.id.substring(0, 8) : visit.id}',
                              style: const TextStyle(
                                color: AppColors.inkLight,
                                fontSize: 12,
                                fontFamily: 'monospace',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),

                        const Text(
                          'PLEASE ARRIVE BY',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.0,
                            color: AppColors.deepTeal,
                          ),
                        ),
                        const SizedBox(height: 2),

                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          runSpacing: AppSpacing.xs,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                Text(
                                  arrivalGuidanceStr,
                                  key: const Key('arrival_time_text'),
                                  style: const TextStyle(
                                    color: AppColors.inkBlue,
                                    fontSize: 32,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.5,
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.xs),
                                const Text(
                                  'IST',
                                  style: TextStyle(
                                    color: AppColors.inkMuted,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                const Text(
                                  'Booked slot',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: AppColors.inkMuted,
                                  ),
                                ),
                                Text(
                                  bookedTimeStr,
                                  key: const Key('my_visit_time_text'),
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.inkBlue,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: AppSpacing.sm),

                  // 2. LIVE QUEUE ESTIMATES WITH "UPDATED AT" TIMESTAMP & PAUSE STATE
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceWhite,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.surfaceBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.schedule_rounded, size: 16, color: AppColors.deepTeal),
                            const SizedBox(width: 6),
                            const Expanded(
                              child: Text(
                                'Live Queue Timing',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.inkBlue,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Updated ${DateFormat("hh:mm a").format(_toIst(repo.lastQueueUpdateTime))}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.inkLight,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),

                        if (repo.isQueuePaused) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.amberSurface,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.amberBorder),
                            ),
                            child: const Row(
                              children: [
                                Icon(Icons.pause_circle_outline, color: AppColors.amberWarning, size: 20),
                                SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Timing pending',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13,
                                          color: AppColors.amberDark,
                                        ),
                                      ),
                                      SizedBox(height: 2),
                                      Text(
                                        'Queue is currently paused. Reception will update this screen shortly.',
                                        style: TextStyle(fontSize: 11, color: AppColors.amberDark),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ] else ...[
                          _buildTimingRow(
                            label: 'Estimated consultation',
                            timeWindow: consultWindowStr,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          _buildTimingRow(
                            label: 'Estimated finish',
                            timeWindow: finishWindowStr,
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: AppSpacing.sm),

                  // 2b. NORMAL SCHEDULE UPDATE (POSITIVE DELAY WITHOUT DEADLINE CONFLICT)
                  if (isNormalDelayUpdate) ...[
                    Container(
                      key: const Key('normal_delay_notice'),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: AppColors.tealSurface,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.primaryTeal.withValues(alpha: 0.2)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.info_outline, size: 16, color: AppColors.primaryTeal),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Schedule update: Clinic running ~+${delay}m behind. Your visit is estimated at $consultWindowStr.',
                              style: const TextStyle(fontSize: 12, color: AppColors.primaryTeal, fontWeight: FontWeight.w500),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],

                  // 3. WARM AMBER PANEL FOR DEADLINE OVERLAP / CONFLICT
                  if (isDeadlineConflict && !repo.isQueuePaused) ...[
                    Container(
                      key: const Key('deadline_warning_panel'),
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.amberSurface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.amberBorder, width: 1.5),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                Icons.warning_amber_rounded,
                                color: AppColors.amberWarning,
                                size: 20,
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'You may miss your ${_formatTime(visit.leaveBy!)} departure',
                                      style: const TextStyle(
                                        color: AppColors.amberDark,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Clinic delay (+${repo.queueDelayMinutes}m) extends finish to $finishWindowStr. You can keep this slot or find another available time.',
                                      style: const TextStyle(
                                        color: AppColors.amberDark,
                                        fontSize: 12,
                                        height: 1.35,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  key: const Key('keep_visit_button'),
                                  onPressed: () {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('Your appointment is kept as scheduled.'),
                                        backgroundColor: AppColors.deepTeal,
                                      ),
                                    );
                                  },
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.amberDark,
                                    side: const BorderSide(color: AppColors.amberBorder),
                                    backgroundColor: AppColors.surfaceWhite,
                                  ),
                                  child: const Text('Keep my visit'),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Expanded(
                                child: FilledButton(
                                  key: const Key('find_another_time_button'),
                                  onPressed: () => _openRescheduleSheet(visit),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppColors.amberDark,
                                  ),
                                  child: const Text('Find another time'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],

                  // 4. APPROVED CLINICIAN INSTRUCTIONS (When released by Doctor)
                  if (visit.approvedInstructions != null) ...[
                    Container(
                      key: const Key('patient_instructions_panel'),
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.greenSurface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.greenBorder, width: 1.5),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.medical_services_rounded, color: AppColors.greenSuccess, size: 18),
                              SizedBox(width: 8),
                              Text(
                                'Dr Meera · Care Instructions & Prescription',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.greenSuccess,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            visit.approvedInstructions!,
                            style: const TextStyle(fontSize: 13, color: AppColors.inkBlue, height: 1.4),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],

                  // 5. VISIT DETAILS & ACTIONS
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceWhite,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.surfaceBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'CLINICAL DETAILS',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.0,
                            color: AppColors.inkMuted,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        _buildInfoLine('Clinic', '${repo.clinic.name} · ${repo.clinic.location}'),
                        const Divider(color: AppColors.surfaceBorder, height: AppSpacing.md),
                        _buildInfoLine('Clinician', '${repo.clinicianName} (Outpatient General)'),
                        const Divider(color: AppColors.surfaceBorder, height: AppSpacing.md),
                        _buildInfoLine('Date', DateFormat('EEEE, dd MMM yyyy').format(visit.createdAt)),
                        if (visit.leaveBy != null) ...[
                          const Divider(color: AppColors.surfaceBorder, height: AppSpacing.md),
                          _buildInfoLine(
                            'Departure deadline',
                            _formatTime(visit.leaveBy!),
                            valueKey: const Key('my_visit_leave_by_text'),
                          ),
                        ],
                        if (patient != null) ...[
                          const Divider(color: AppColors.surfaceBorder, height: AppSpacing.md),
                          _buildInfoLine('Patient', '${visit.patientName} (${visit.patientEmail})'),
                        ],
                      ],
                    ),
                  ),

                  // Milestone 3: Completed visit shows released instructions, linked prescription and revisions, and follow-up
                  if (visit.status == VisitStatus.completed) ...[
                    Builder(builder: (context) {
                      final linkedRx = repo.getPrescriptionForVisit(visit.id);
                      return Container(
                        margin: const EdgeInsets.only(top: AppSpacing.md),
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: AppColors.tealSurface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.primaryTeal.withValues(alpha: 0.3)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.verified_outlined, color: AppColors.primaryTeal, size: 20),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Completed Consultation Summary',
                                    style: AppTypography.heading3.copyWith(fontSize: 15, color: AppColors.primaryTeal),
                                  ),
                                ),
                              ],
                            ),
                            if (visit.approvedInstructions != null) ...[
                              const SizedBox(height: 8),
                              Text(visit.approvedInstructions!, style: const TextStyle(fontSize: 13, height: 1.4)),
                            ],
                            if (linkedRx != null && linkedRx.isReleased) ...[
                              const SizedBox(height: 12),
                              OutlinedButton.icon(
                                icon: const Icon(Icons.receipt_long, size: 16),
                                label: Text(
                                  linkedRx.revision > 1
                                      ? 'View Prescription (Revision ${linkedRx.revision})'
                                      : 'View Prescription Document',
                                ),
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: AppColors.primaryTeal,
                                ),
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => PatientPrescriptionsScreen(
                                        initialPrescriptionId: linkedRx.id,
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ],
                        ),
                      );
                    }),
                  ],

                  if (visit.status == VisitStatus.cancelled) ...[
                    Container(
                      margin: const EdgeInsets.only(top: AppSpacing.md),
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.red.shade200),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.cancel_outlined, color: Colors.red.shade700, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'This appointment was cancelled. Slot released to clinic inventory.',
                              style: TextStyle(fontSize: 13, color: Colors.red.shade800, fontWeight: FontWeight.w500),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: AppSpacing.md),

                  // Bottom Action buttons: Reschedule & Cancel (ONLY for eligible upcoming visits)
                  if (visit.status == VisitStatus.booked)
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _openRescheduleSheet(visit),
                            icon: const Icon(Icons.edit_calendar_rounded, size: 16),
                            label: const Text('Reschedule'),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: AppColors.surfaceBorder),
                              minimumSize: const Size.fromHeight(44),
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: OutlinedButton.icon(
                            key: const Key('cancel_appointment_button'),
                            onPressed: () => _confirmCancelVisit(visit),
                            icon: const Icon(Icons.cancel_outlined, size: 16, color: Color(0xFFDC2626)),
                            label: const Text('Cancel Visit', style: TextStyle(color: Color(0xFFDC2626))),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: Color(0xFFFECACA)),
                              minimumSize: const Size.fromHeight(44),
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
      },
    );
  }

  Widget _buildTimingRow({required String label, required String timeWindow}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 13, color: AppColors.inkMuted),
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Text(
          timeWindow,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.inkBlue),
        ),
      ],
    );
  }

  Widget _buildInfoLine(String label, String value, {Key? valueKey}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 120,
          child: Text(
            label,
            style: const TextStyle(fontSize: 13, color: AppColors.inkMuted),
          ),
        ),
        Expanded(
          child: Text(
            value,
            key: valueKey,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.inkBlue,
            ),
          ),
        ),
      ],
    );
  }
}
