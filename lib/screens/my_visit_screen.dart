import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/deposit.dart';
import '../models/preparation.dart';
import '../models/slot.dart';
import '../models/visit.dart';
import '../models/visit_type.dart';
import '../models/waitlist.dart';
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
  final TextEditingController _prepQuestionController = TextEditingController();
  final TextEditingController _reasonController = TextEditingController();

  @override
  void dispose() {
    _prepQuestionController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  DateTime _toIst(DateTime utcTime) {
    return utcTime.add(const Duration(hours: 5, minutes: 30));
  }

  String _formatTime(DateTime utcTime) {
    final ist = _toIst(utcTime);
    return DateFormat('hh:mm a').format(ist);
  }

  // Reschedule Bottom Sheet
  void _openRescheduleSheet(Visit currentVisit) async {
    final bookedSlot = widget.repository.getSlotById(currentVisit.slotId);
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

                  SizedBox(
                    height: 52,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: 7,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final base = DateTime.utc(selectedDate.year, selectedDate.month, selectedDate.day);
                        final date = base.add(Duration(days: index - 2));
                        final isSelected = date.year == selectedDate.year &&
                            date.month == selectedDate.month &&
                            date.day == selectedDate.day;

                        return ChoiceChip(
                          label: Text('${DateFormat('E').format(date)} ${date.day}'),
                          selected: isSelected,
                          onSelected: (_) => changeDate(date),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),

                  if (alternatives.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceSubtle,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Center(
                        child: Text(
                          'No other slots available on this date.',
                          style: TextStyle(fontSize: 13, color: AppColors.inkMuted),
                        ),
                      ),
                    )
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: alternatives.map((slot) {
                        final timeStr = _formatTime(slot.startsAt);
                        return OutlinedButton(
                          onPressed: () async {
                            Navigator.pop(ctx);
                            final res = await widget.repository.rescheduleVisit(
                              visitId: currentVisit.id,
                              targetSlotId: slot.id,
                            );
                            if (!context.mounted) return;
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

  // Cancel Appointment Confirmation Dialog with Outcome Preview
  void _confirmCancelVisit(Visit currentVisit) {
    final repo = widget.repository;
    final now = repo.clock();
    final cutoff = currentVisit.feeBreakdown?.cancellationCutoffTime ??
        currentVisit.createdAt.add(const Duration(hours: 1));
    final hasClinicDelay = repo.isVisitAffectedByClinicDelay(currentVisit.id);
    final hasDeposit = currentVisit.depositStatus == DepositStatus.held;
    final depAmount = currentVisit.feeBreakdown?.depositAmount ?? 50;

    String outcomeTitle;
    String outcomeMessage;
    Color alertBg;
    Color alertBorder;

    if (!hasDeposit) {
      outcomeTitle = 'Cancel Appointment?';
      outcomeMessage = 'Your scheduled slot will be freed for other waiting patients.';
      alertBg = AppColors.surfaceSubtle;
      alertBorder = AppColors.surfaceBorder;
    } else if (hasClinicDelay) {
      outcomeTitle = 'Clinic-Caused Delay Exception';
      outcomeMessage = 'Because clinic queue is running behind (+${repo.queueDelayMinutes}m), you are entitled to a full simulated refund of ₹$depAmount immediately.';
      alertBg = AppColors.tealSurface;
      alertBorder = AppColors.primaryTeal.withValues(alpha: 0.3);
    } else if (now.isBefore(cutoff) || now.isAtSameMomentAs(cutoff)) {
      outcomeTitle = 'Full Refund Before Cutoff';
      outcomeMessage = 'You are cancelling on or before the ${_formatTime(cutoff)} cutoff. Your ₹$depAmount simulated deposit will be refunded immediately.';
      alertBg = AppColors.tealSurface;
      alertBorder = AppColors.primaryTeal.withValues(alpha: 0.3);
    } else {
      outcomeTitle = 'Late Cancellation Notice';
      outcomeMessage = 'Cutoff passed at ${_formatTime(cutoff)}. Your ₹$depAmount deposit will be marked "Pending Refill". It will be refunded if another patient takes this slot from the waitlist and attends.';
      alertBg = AppColors.amberSurface;
      alertBorder = AppColors.amberBorder;
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(outcomeTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: alertBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: alertBorder),
              ),
              child: Text(
                outcomeMessage,
                key: const Key('cancellation_outcome_preview_text'),
                style: const TextStyle(fontSize: 13, height: 1.3),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Are you sure you want to proceed with cancellation?',
              style: TextStyle(fontSize: 13, color: AppColors.inkMuted),
            ),
          ],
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
              repo.cancelVisit(currentVisit.id, reason: 'Patient requested cancellation');
              widget.onFindAnotherTime();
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

  // Join Waitlist Modal
  void _openWaitlistModal(Visit currentVisit) {
    int selectedStartHour = 9;
    int selectedEndHour = 13;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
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
                      'Join Waitlist for Earlier Slot',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.inkBlue),
                    ),
                    IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'If an earlier appointment opens up, we will hold it exclusively for you with an expiring offer.',
                  style: TextStyle(fontSize: 12, color: AppColors.inkMuted),
                ),
                const SizedBox(height: 12),
                const Text('Preferred Time Window (IST):', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: selectedStartHour,
                        decoration: const InputDecoration(labelText: 'From', contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8)),
                        items: const [
                          DropdownMenuItem(value: 9, child: Text('09:00 AM')),
                          DropdownMenuItem(value: 10, child: Text('10:00 AM')),
                          DropdownMenuItem(value: 11, child: Text('11:00 AM')),
                        ],
                        onChanged: (v) {
                          if (v != null) setModalState(() => selectedStartHour = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: selectedEndHour,
                        decoration: const InputDecoration(labelText: 'To', contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8)),
                        items: const [
                          DropdownMenuItem(value: 12, child: Text('12:00 PM')),
                          DropdownMenuItem(value: 13, child: Text('01:00 PM')),
                          DropdownMenuItem(value: 17, child: Text('05:00 PM')),
                        ],
                        onChanged: (v) {
                          if (v != null) setModalState(() => selectedEndHour = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                FilledButton(
                  key: const Key('submit_waitlist_button'),
                  onPressed: () {
                    final now = widget.repository.clock();
                    final ist = _toIst(now);
                    final todayStr = '${ist.year.toString().padLeft(4, '0')}-${ist.month.toString().padLeft(2, '0')}-${ist.day.toString().padLeft(2, '0')}';

                    widget.repository.optIntoWaitlist(
                      patientId: currentVisit.patientId,
                      patientName: currentVisit.patientName,
                      clinicianId: widget.repository.clinicianId,
                      visitType: currentVisit.visitType,
                      acceptableDays: [todayStr],
                      timeWindowStartHour: selectedStartHour,
                      timeWindowEndHour: selectedEndHour,
                      currentVisitId: currentVisit.id,
                    );
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Joined waitlist! You will receive an offer if a slot opens.')),
                    );
                  },
                  child: const Text('Confirm Waitlist Signup'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.repository,
      builder: (context, _) {
        final repo = widget.repository;
        final visit = repo.getVisitById(widget.visit.id) ?? widget.visit;
        final patient = repo.currentPatient;

        final bool isPaused = repo.isQueuePaused;
        final slot = repo.getSlotById(visit.slotId);

        final String bookedTimeStr = slot != null ? _formatTime(slot.startsAt) : 'Timing pending';
        final String arrivalGuidanceStr = slot != null
            ? _formatTime(slot.startsAt.subtract(const Duration(minutes: 10)))
            : 'Timing pending';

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

        final bool isDeadlineConflict = visit.leaveBy != null &&
            finishWindowEnd != null &&
            finishWindowEnd.isAfter(visit.leaveBy!);

        final bool isNormalDelayUpdate = delay > 0 && !isDeadlineConflict && !isPaused;

        // Waitlist offer check
        final activeOffer = repo.getActiveOfferForPatient(visit.patientId);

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
                constraints: const BoxConstraints(maxWidth: 540),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // 0. Active Waitlist Offer Banner
                      if (activeOffer != null && visit.status == VisitStatus.booked) ...[
                        _buildWaitlistOfferBanner(activeOffer, visit, repo),
                        const SizedBox(height: AppSpacing.md),
                      ],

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
                                Text(
                                  'ID: ${visit.id.length >= 8 ? visit.id.substring(0, 8) : visit.id}',
                                  style: const TextStyle(
                                    color: AppColors.inkLight,
                                    fontSize: 12,
                                    fontFamily: 'monospace',
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: _statusColor(visit.status).withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    _statusLabel(visit.status),
                                    key: const Key('visit_status_badge'),
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: _statusColor(visit.status),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'PLEASE ARRIVE BY',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 1.0,
                                        color: AppColors.inkMuted,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      arrivalGuidanceStr,
                                      key: const Key('hero_arrival_time_text'),
                                      style: const TextStyle(
                                        fontSize: 28,
                                        fontWeight: FontWeight.w900,
                                        color: AppColors.inkBlue,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const Divider(color: AppColors.surfaceBorder, height: AppSpacing.md),
                            _buildTimingRow(label: 'Booked Appointment', timeWindow: bookedTimeStr),
                            const SizedBox(height: 6),
                            _buildTimingRow(label: 'Estimated Consultation Window', timeWindow: consultWindowStr),
                            const SizedBox(height: 6),
                            _buildTimingRow(label: 'Estimated Finish', timeWindow: finishWindowStr),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),

                      // Schedule Delay Notice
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

                      // Deadline Warning Panel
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
                                  const Icon(Icons.warning_amber_rounded, color: AppColors.amberWarning, size: 20),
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
                                          'With a +${delay}m clinic delay, your visit may finish around $finishWindowStr, after your ${_formatTime(visit.leaveBy!)} deadline.',
                                          style: const TextStyle(color: AppColors.amberDark, fontSize: 12, height: 1.3),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                      ],

                      // 2. PREPARE FOR MY VISIT SECTION
                      _buildPreparationSection(visit, repo),
                      const SizedBox(height: AppSpacing.md),

                      // 3. SIMULATED DEPOSIT & PAYMENT DETAILS (For deposit bookings)
                      if (visit.feeBreakdown != null) ...[
                        _buildDepositCard(visit),
                        const SizedBox(height: AppSpacing.md),
                      ],

                      // 4. WAITLIST OPT-IN (If booked and not on waitlist)
                      if (visit.status == VisitStatus.booked && activeOffer == null) ...[
                        OutlinedButton.icon(
                          key: const Key('join_waitlist_button'),
                          icon: const Icon(Icons.notifications_active_outlined, size: 16),
                          label: const Text('Want an earlier slot? Join Waitlist'),
                          onPressed: () => _openWaitlistModal(visit),
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],

                      // 5. CLINICAL DETAILS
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
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.0, color: AppColors.inkMuted),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            _buildInfoLine('Clinic', '${repo.clinic.name} · ${repo.clinic.location}'),
                            const Divider(color: AppColors.surfaceBorder, height: AppSpacing.md),
                            _buildInfoLine('Clinician', '${repo.clinicianName} (Outpatient General)'),
                            const Divider(color: AppColors.surfaceBorder, height: AppSpacing.md),
                            _buildInfoLine('Visit Type', VisitTypeConfig.forType(visit.visitType).name),
                            const Divider(color: AppColors.surfaceBorder, height: AppSpacing.md),
                            _buildInfoLine('Date', DateFormat('EEEE, dd MMM yyyy').format(visit.createdAt)),
                            if (visit.leaveBy != null) ...[
                              const Divider(color: AppColors.surfaceBorder, height: AppSpacing.md),
                              _buildInfoLine('Departure deadline', _formatTime(visit.leaveBy!), valueKey: const Key('my_visit_leave_by_text')),
                            ],
                            if (visit.linkedPriorVisitId != null) ...[
                              const Divider(color: AppColors.surfaceBorder, height: AppSpacing.md),
                              _buildInfoLine('Prior visit reference', 'Linked (ID: ${visit.linkedPriorVisitId!.substring(0, 8)})'),
                            ],
                            if (patient != null) ...[
                              const Divider(color: AppColors.surfaceBorder, height: AppSpacing.md),
                              _buildInfoLine('Patient', '${visit.patientName} (${visit.patientEmail})'),
                            ],
                          ],
                        ),
                      ),

                      // Completed Summary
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
                                    style: OutlinedButton.styleFrom(backgroundColor: Colors.white, foregroundColor: AppColors.primaryTeal),
                                    onPressed: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => PatientPrescriptionsScreen(initialPrescriptionId: linkedRx.id),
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

                      // Cancelled Banner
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
                                  visit.isClinicDelayCancellation
                                      ? 'Cancelled due to clinic delay. Full simulated deposit refund was issued.'
                                      : 'This appointment was cancelled. Slot released to clinic inventory.',
                                  style: TextStyle(fontSize: 13, color: Colors.red.shade800, fontWeight: FontWeight.w500),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      const SizedBox(height: AppSpacing.md),

                      // 6. CHRONOLOGICAL UPDATES & DEPOSIT LEDGER
                      _buildUpdatesLedger(visit, repo),
                      const SizedBox(height: AppSpacing.md),

                      // Bottom Action buttons: Reschedule & Cancel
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
                      const SizedBox(height: AppSpacing.lg),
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

  // --- Prepare for My Visit Component ---
  Widget _buildPreparationSection(Visit visit, ClinicRepository repo) {
    final prep = visit.preparation ?? VisitPreparation(checklist: VisitPreparation.defaultChecklist());

    return Container(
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
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text(
                  'PREPARE FOR MY VISIT',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: AppColors.inkMuted),
                ),
              ),
              _buildPrepStatusBadge(prep.status),
            ],
          ),
          const SizedBox(height: 8),

          // Checklist items
          ...prep.checklist.map((item) {
            return Material(
              color: Colors.transparent,
              child: CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(item.label, style: TextStyle(fontSize: 12, decoration: item.isCompleted ? TextDecoration.lineThrough : null)),
                value: item.isCompleted,
                onChanged: (val) {
                  if (val != null) repo.toggleChecklistItem(visit.id, item.id, val);
                },
              ),
            );
          }),

          const SizedBox(height: 8),

          // Status Selector Chips
          const Text('Your Readiness Status:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Row(
            children: [
              _buildStatusChip(
                label: 'Still pending',
                status: PreparationStatus.stillPending,
                current: prep.status,
                onTap: () => repo.updateVisitPreparation(visit.id, status: PreparationStatus.stillPending),
              ),
              const SizedBox(width: 6),
              _buildStatusChip(
                label: 'Ready',
                status: PreparationStatus.ready,
                current: prep.status,
                onTap: () => repo.updateVisitPreparation(visit.id, status: PreparationStatus.ready),
              ),
              const SizedBox(width: 6),
              _buildStatusChip(
                label: 'Need help',
                status: PreparationStatus.needHelp,
                current: prep.status,
                onTap: () => repo.updateVisitPreparation(visit.id, status: PreparationStatus.needHelp),
              ),
            ],
          ),

          // Question Input if Need Help is active
          if (prep.status == PreparationStatus.needHelp) ...[
            const SizedBox(height: 10),
            TextField(
              controller: _prepQuestionController,
              decoration: const InputDecoration(
                hintText: 'Type your question for clinic reception...',
                isDense: true,
                border: OutlineInputBorder(),
              ),
              style: const TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonal(
                onPressed: () {
                  final q = _prepQuestionController.text.trim();
                  if (q.isNotEmpty) {
                    repo.updateVisitPreparation(visit.id, questionForReception: q);
                    _prepQuestionController.clear();
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Question sent to reception desk!')));
                  }
                },
                child: const Text('Send Question'),
              ),
            ),
          ],

          // Reception resolution note if resolved
          if (prep.receptionResolution != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: AppColors.tealSurface, borderRadius: BorderRadius.circular(6)),
              child: Row(
                children: [
                  const Icon(Icons.support_agent, size: 16, color: AppColors.primaryTeal),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Reception response: ${prep.receptionResolution} (${prep.resolvedBy ?? "Staff"})',
                      style: const TextStyle(fontSize: 12, color: AppColors.deepTeal),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatusChip({required String label, required PreparationStatus status, required PreparationStatus current, required VoidCallback onTap}) {
    final isSel = status == current;
    return ChoiceChip(
      label: Text(label, style: TextStyle(fontSize: 11, fontWeight: isSel ? FontWeight.bold : FontWeight.normal)),
      selected: isSel,
      onSelected: (_) => onTap(),
    );
  }

  Widget _buildPrepStatusBadge(PreparationStatus status) {
    Color color;
    String label;
    switch (status) {
      case PreparationStatus.ready:
        color = Colors.green;
        label = 'Ready';
        break;
      case PreparationStatus.needHelp:
        color = Colors.purple;
        label = 'Need Help';
        break;
      case PreparationStatus.stillPending:
        color = AppColors.amberDark;
        label = 'Still Pending';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(12)),
      child: Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: color)),
    );
  }

  // --- Deposit Card Component ---
  Widget _buildDepositCard(Visit visit) {
    final b = visit.feeBreakdown!;
    return Container(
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
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text(
                  'SIMULATED DEPOSIT & FEE',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: AppColors.inkMuted),
                ),
              ),
              _buildDepositStatusBadge(visit.depositStatus),
            ],
          ),
          const SizedBox(height: 10),
          _buildInfoLine('Consultation fee', '₹${b.consultationFee}'),
          const Divider(height: 12, color: AppColors.surfaceBorder),
          _buildInfoLine('Simulated deposit', '₹${b.depositAmount}', valueKey: const Key('deposit_amount_text')),
          const Divider(height: 12, color: AppColors.surfaceBorder),
          _buildInfoLine(
            'Remaining after attendance',
            '₹${b.remainingClinicAmount}',
            valueKey: const Key('remaining_fee_text'),
          ),
          const Divider(height: 12, color: AppColors.surfaceBorder),
          _buildInfoLine('Cancellation cutoff', _formatTime(b.cancellationCutoffTime)),
        ],
      ),
    );
  }

  Widget _buildDepositStatusBadge(DepositStatus status) {
    String label;
    Color color;
    switch (status) {
      case DepositStatus.held:
        label = '₹50 Held';
        color = AppColors.deepTeal;
        break;
      case DepositStatus.applied:
        label = '₹50 Applied';
        color = Colors.green;
        break;
      case DepositStatus.refunded:
        label = 'Refunded';
        color = Colors.blue;
        break;
      case DepositStatus.pendingRefill:
        label = 'Pending Refill';
        color = AppColors.amberDark;
        break;
      case DepositStatus.forfeited:
        label = 'Forfeited';
        color = Colors.red;
        break;
      case DepositStatus.transferred:
        label = 'Transferred';
        color = Colors.teal;
        break;
      case DepositStatus.none:
        label = 'No Deposit';
        color = AppColors.inkMuted;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(12)),
      child: Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: color)),
    );
  }

  // --- Side-by-Side Waitlist Offer Comparison Banner ---
  Widget _buildWaitlistOfferBanner(WaitlistOffer offer, Visit currentVisit, ClinicRepository repo) {
    final targetSlot = repo.getSlotById(offer.targetSlotId);
    final targetTimeStr = targetSlot != null ? _formatTime(targetSlot.startsAt) : 'Slot timing pending';

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.tealSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.primaryTeal, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_awesome, color: AppColors.primaryTeal, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Earlier Slot Offered! ($targetTimeStr)',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.deepTeal),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'A released slot matches your preferences. Review side by side and accept before offer expires:',
            style: TextStyle(fontSize: 12, color: AppColors.inkBlue),
          ),
          const SizedBox(height: 10),

          // Side-by-side comparison table
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8)),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('CURRENT', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.inkMuted)),
                      Text(_formatTime(repo.getSlotById(currentVisit.slotId)?.startsAt ?? currentVisit.createdAt), style: const TextStyle(fontWeight: FontWeight.bold)),
                      if (currentVisit.leaveBy != null)
                        Text('Deadline: ${_formatTime(currentVisit.leaveBy!)}', style: const TextStyle(fontSize: 11, color: AppColors.inkMuted)),
                    ],
                  ),
                ),
                const Icon(Icons.arrow_forward, size: 16, color: AppColors.primaryTeal),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('OFFERED', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.primaryTeal)),
                        Text(targetTimeStr, style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primaryTeal)),
                        Text('Finish est: ~${targetSlot != null ? _formatTime(targetSlot.startsAt.add(const Duration(minutes: 25))) : "Timing pending"}', style: const TextStyle(fontSize: 11, color: AppColors.deepTeal)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  key: const Key('accept_waitlist_offer_button'),
                  onPressed: () async {
                    final res = await repo.acceptWaitlistOffer(offer.id);
                    if (!mounted) return;
                    if (res.success) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Accepted! Moved to earlier slot.')));
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${res.message} Original slot kept.')));
                    }
                  },
                  child: const Text('Accept Offer'),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: () => repo.declineWaitlistOffer(offer.id),
                child: const Text('Decline'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // --- Chronological Updates & Deposit Ledger ---
  Widget _buildUpdatesLedger(Visit visit, ClinicRepository repo) {
    final depositEvents = repo.getDepositEventsForVisit(visit.id);
    final auditEntries = repo.getAuditEntriesForVisit(visit.id);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'VISIT UPDATES & DEPOSIT LEDGER',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: AppColors.inkMuted),
          ),
          const SizedBox(height: 8),
          const Text(
            'Chronological record of status changes, queue delays, and simulated deposit events:',
            style: TextStyle(fontSize: 11, color: AppColors.inkMuted),
          ),
          const SizedBox(height: 8),

          if (depositEvents.isEmpty && auditEntries.isEmpty)
            const Text('No updates recorded yet.', style: TextStyle(fontSize: 12, color: AppColors.inkMuted))
          else ...[
            ...depositEvents.map((e) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.currency_rupee_rounded, size: 14, color: AppColors.deepTeal),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(e.note, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                          Text(
                            '${_formatTime(e.timestamp)} · ${e.actor}',
                            style: const TextStyle(fontSize: 10, color: AppColors.inkMuted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),
            ...auditEntries.map((a) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.history_rounded, size: 14, color: AppColors.inkMuted),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(a.details, style: const TextStyle(fontSize: 12)),
                          Text(
                            '${_formatTime(a.timestamp)} · ${a.actor}',
                            style: const TextStyle(fontSize: 10, color: AppColors.inkMuted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget _buildTimingRow({required String label, required String timeWindow}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(label, style: const TextStyle(fontSize: 13, color: AppColors.inkMuted)),
        ),
        const SizedBox(width: AppSpacing.xs),
        Text(timeWindow, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.inkBlue)),
      ],
    );
  }

  Widget _buildInfoLine(String label, String value, {Key? valueKey}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 120,
          child: Text(label, style: const TextStyle(fontSize: 13, color: AppColors.inkMuted)),
        ),
        Expanded(
          child: Text(
            value,
            key: valueKey,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.inkBlue),
          ),
        ),
      ],
    );
  }

  Color _statusColor(VisitStatus status) {
    switch (status) {
      case VisitStatus.booked:
        return AppColors.deepTeal;
      case VisitStatus.checkedIn:
        return const Color(0xFF2563EB);
      case VisitStatus.inConsultation:
        return const Color(0xFF7C3AED);
      case VisitStatus.completed:
        return const Color(0xFF059669);
      case VisitStatus.cancelled:
        return const Color(0xFFDC2626);
      case VisitStatus.noShow:
        return const Color(0xFF991B1B);
    }
  }

  String _statusLabel(VisitStatus status) {
    switch (status) {
      case VisitStatus.booked:
        return 'Confirmed';
      case VisitStatus.checkedIn:
        return 'Checked In';
      case VisitStatus.inConsultation:
        return 'In Consultation';
      case VisitStatus.completed:
        return 'Completed';
      case VisitStatus.cancelled:
        return 'Cancelled';
      case VisitStatus.noShow:
        return 'No-Show';
    }
  }
}
