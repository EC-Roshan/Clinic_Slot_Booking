import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/clinic.dart';
import '../models/slot.dart';
import '../models/visit.dart';
import '../models/visit_type.dart';
import '../services/clinic_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/isometric_clinic_illustration.dart';

class BookingScreen extends StatefulWidget {
  final ClinicRepository repository;
  final void Function(Visit visit) onBookingConfirmed;
  final DateTime? initialDate;
  final String? preselectedClinicianId;

  const BookingScreen({
    super.key,
    required this.repository,
    required this.onBookingConfirmed,
    this.initialDate,
    this.preselectedClinicianId,
  });

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  late DateTime _selectedDate;
  Slot? _selectedSlot;
  TimeOfDay? _leaveByTime;
  VisitType _selectedVisitType = VisitType.firstConsultation;
  List<Slot> _slots = [];
  bool _isLoading = true;
  bool _isSubmitting = false;
  bool _isReviewStep = false;
  String? _conflictMessage;

  final FocusNode _conflictFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    final now = widget.repository.clock();
    final baseDate = widget.initialDate ?? now;
    _selectedDate = DateTime.utc(baseDate.year, baseDate.month, baseDate.day);
    _fetchSlots();

    if (widget.repository.currentPatient?.id == ClinicRepository.roshan.id) {
      _leaveByTime = const TimeOfDay(hour: 11, minute: 30);
    }
  }

  @override
  void dispose() {
    _conflictFocusNode.dispose();
    super.dispose();
  }

  Future<void> _fetchSlots() async {
    setState(() => _isLoading = true);
    final slots = await widget.repository.getAvailableSlots(date: _selectedDate);
    if (!mounted) return;
    setState(() {
      _slots = slots;
      _isLoading = false;
      if (_selectedSlot != null) {
        final match = _slots.firstWhere(
          (s) => s.id == _selectedSlot!.id,
          orElse: () => _selectedSlot!,
        );
        _selectedSlot = match;
      }
    });
  }

  DateTime _toIst(DateTime utcTime) {
    return utcTime.add(const Duration(hours: 5, minutes: 30));
  }

  String _formatSlotTime(DateTime utcTime) {
    final ist = _toIst(utcTime);
    return DateFormat('hh:mm a').format(ist);
  }

  String _formatCutoffTime(DateTime cutoffUtc) {
    final ist = _toIst(cutoffUtc);
    return DateFormat('hh:mm a').format(ist);
  }

  List<Slot> get _morningSlots {
    return _slots.where((s) => _toIst(s.startsAt).hour < 12).toList();
  }

  List<Slot> get _afternoonSlots {
    return _slots.where((s) => _toIst(s.startsAt).hour >= 12).toList();
  }

  DateTime? get _leaveByUtc {
    if (_leaveByTime == null) return null;
    final istDateTime = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      _leaveByTime!.hour,
      _leaveByTime!.minute,
    );
    return istDateTime.subtract(const Duration(hours: 5, minutes: 30)).toUtc();
  }

  DateTime get _cancellationCutoffTime {
    if (_selectedSlot == null) return widget.repository.clock();
    return _selectedSlot!.startsAt.subtract(Duration(hours: widget.repository.cancellationCutoffHours));
  }

  bool get _isCutoffPassedAtBooking {
    final now = widget.repository.clock();
    return now.isAfter(_cancellationCutoffTime);
  }

  Future<void> _handleConfirmBooking() async {
    if (_selectedSlot == null) return;

    final patient = widget.repository.currentPatient;
    if (patient == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select or sign in as a patient first')),
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
      _conflictMessage = null;
    });

    final result = await widget.repository.bookAppointment(
      slotId: _selectedSlot!.id,
      patientId: patient.id,
      leaveBy: _leaveByUtc,
      visitType: _selectedVisitType,
      applyDeposit: true,
    );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (result.success && result.visit != null) {
      widget.onBookingConfirmed(result.visit!);
    } else if (result.conflict) {
      setState(() {
        final failedSlotTime = _formatSlotTime(_selectedSlot!.startsAt);
        _conflictMessage = '$failedSlotTime was just booked';
        _selectedSlot = null;
        _isReviewStep = false;
        if (result.alternatives.isNotEmpty) {
          _slots = result.alternatives;
        } else {
          _fetchSlots();
        }
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _conflictFocusNode.requestFocus();
      });
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.message)),
      );
    }
  }

  Future<void> _pickLeaveByTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _leaveByTime ?? const TimeOfDay(hour: 11, minute: 30),
      helpText: 'Select your departure deadline',
    );
    if (picked != null && mounted) {
      setState(() => _leaveByTime = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final patient = widget.repository.currentPatient;
    final isDesktop = MediaQuery.of(context).size.width >= 820;

    return Scaffold(
      backgroundColor: AppColors.surfaceWhite,
      body: SafeArea(
        child: isDesktop
            ? Row(
                children: [
                  Expanded(
                    flex: 5,
                    child: Container(
                      color: AppColors.surfaceSubtle,
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const IsometricClinicIllustration(width: 320, height: 240),
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            widget.repository.clinic.name,
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              color: AppColors.inkBlue,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${widget.repository.clinicianName} · Outpatient General Clinic',
                            style: const TextStyle(fontSize: 14, color: AppColors.deepTeal, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            widget.repository.clinic.location,
                            style: const TextStyle(fontSize: 13, color: AppColors.inkMuted),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              color: AppColors.deepTealLight,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Text(
                              'Fixed 15-Minute Grid · Asia/Kolkata',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.deepTeal),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 6,
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: _isReviewStep
                            ? _buildReviewContent(patient, isPhone: false)
                            : _buildBookingContent(patient, isPhone: false),
                      ),
                    ),
                  ),
                ],
              )
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: _isReviewStep
                      ? _buildReviewContent(patient, isPhone: true)
                      : _buildBookingContent(patient, isPhone: true),
                ),
              ),
      ),
    );
  }

  Widget _buildBookingContent(PatientUser? patient, {required bool isPhone}) {
    return _isLoading
        ? const Center(child: CircularProgressIndicator(color: AppColors.deepTeal))
        : Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Header info
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Apollo Clinic',
                                  style: TextStyle(
                                    color: AppColors.inkBlue,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  '${widget.repository.clinicianName} · General Outpatient',
                                  style: const TextStyle(
                                    color: AppColors.inkMuted,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (patient != null)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: AppColors.deepTealLight,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.person_outline_rounded, size: 14, color: AppColors.deepTeal),
                                  const SizedBox(width: 4),
                                  Text(
                                    patient.fullName.split(' ').first,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.deepTeal,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),

                      if (isPhone) ...[
                        const SizedBox(height: AppSpacing.xs),
                        const Center(
                          child: IsometricClinicIllustration(
                            width: 140,
                            height: 80,
                            compact: true,
                          ),
                        ),
                      ],

                      const SizedBox(height: AppSpacing.xs),

                      // Visit Type Selector
                      _buildVisitTypeSelector(),

                      const SizedBox(height: AppSpacing.sm),

                      // 1. Seven-Day Date Selector Based on Today
                      _buildSevenDaySelector(),

                      const SizedBox(height: AppSpacing.sm),

                      // Conflict banner when slot was just taken
                      if (_conflictMessage != null) ...[
                        Focus(
                          focusNode: _conflictFocusNode,
                          child: Semantics(
                            focused: true,
                            liveRegion: true,
                            child: Container(
                              key: const Key('conflict_banner'),
                              padding: const EdgeInsets.all(AppSpacing.sm),
                              decoration: BoxDecoration(
                                color: AppColors.amberSurface,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: AppColors.amberBorder),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(
                                    Icons.error_outline_rounded,
                                    color: AppColors.amberWarning,
                                    size: 20,
                                  ),
                                  const SizedBox(width: AppSpacing.xs),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _conflictMessage!,
                                          style: const TextStyle(
                                            color: AppColors.amberDark,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 14,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        const Text(
                                          'Another patient just booked this slot. Your departure deadline was kept. Please select another time.',
                                          style: TextStyle(
                                            color: AppColors.amberDark,
                                            fontSize: 12,
                                            height: 1.3,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                      ],

                      // Morning Slots Group
                      if (_morningSlots.isNotEmpty) ...[
                        _buildSlotGroupHeader(
                          title: 'Morning slots',
                          subtitle: '15-min intervals',
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        _buildSlotsWrap(_morningSlots),
                        const SizedBox(height: AppSpacing.sm),
                      ],

                      // Afternoon Slots Group
                      if (_afternoonSlots.isNotEmpty) ...[
                        _buildSlotGroupHeader(
                          title: 'Afternoon slots',
                          subtitle: 'Later appointments',
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        _buildSlotsWrap(_afternoonSlots),
                        const SizedBox(height: AppSpacing.sm),
                      ],

                      // Selected slot indicator feedback
                      if (_selectedSlot != null) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: AppSpacing.xs,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.deepTealLight,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.check_circle_rounded,
                                color: AppColors.deepTeal,
                                size: 16,
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Expanded(
                                child: Text(
                                  'Selected slot · ${_formatSlotTime(_selectedSlot!.startsAt)} IST',
                                  key: const Key('selected_slot_text'),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.deepTeal,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                      ],

                      // Optional "I need to leave by..." control below slots
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceWhite,
                          borderRadius: BorderRadius.circular(8),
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
                                    'I need to leave by (optional)',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.inkBlue,
                                    ),
                                  ),
                                ),
                                if (_leaveByTime != null)
                                  TextButton(
                                    onPressed: () => setState(() => _leaveByTime = null),
                                    style: TextButton.styleFrom(
                                      padding: EdgeInsets.zero,
                                      visualDensity: VisualDensity.compact,
                                      foregroundColor: AppColors.inkMuted,
                                    ),
                                    child: const Text('Clear', style: TextStyle(fontSize: 12)),
                                  ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            InkWell(
                              onTap: _pickLeaveByTime,
                              borderRadius: BorderRadius.circular(6),
                              child: Container(
                                constraints: const BoxConstraints(minHeight: AppSpacing.xxl),
                                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceSubtle,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: AppColors.surfaceBorder),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.alarm_rounded,
                                      size: 18,
                                      color: AppColors.inkMuted,
                                    ),
                                    const SizedBox(width: AppSpacing.xs),
                                    Expanded(
                                      child: Text(
                                        _leaveByTime != null
                                            ? _leaveByTime!.format(context)
                                            : 'Set a deadline (e.g. 11:30 AM)',
                                        key: const Key('leave_by_text'),
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: _leaveByTime != null ? FontWeight.w700 : FontWeight.w400,
                                          color: _leaveByTime != null ? AppColors.inkBlue : AppColors.inkLight,
                                        ),
                                      ),
                                    ),
                                    const Icon(Icons.arrow_drop_down, color: AppColors.inkLight),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'If queue delays threaten your departure, My Visit will alert you with options.',
                              style: TextStyle(fontSize: 11, color: AppColors.inkMuted),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                    ],
                  ),
                ),
              ),

              // Pinned Bottom Button: Proceeds to Review & Deposit Breakdown
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: const BoxDecoration(
                  color: AppColors.surfaceWhite,
                  border: Border(top: BorderSide(color: AppColors.surfaceBorder, width: 1)),
                ),
                child: SizedBox(
                  height: AppSpacing.xxl,
                  width: double.infinity,
                  child: FilledButton(
                    key: const Key('confirm_booking_button'),
                    onPressed: _selectedSlot == null
                        ? null
                        : () {
                            setState(() => _isReviewStep = true);
                          },
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.deepTeal,
                      disabledBackgroundColor: AppColors.surfaceBorder,
                      disabledForegroundColor: AppColors.inkLight,
                    ),
                    child: Text(
                      _selectedSlot != null
                          ? 'Review & Confirm · ${_formatSlotTime(_selectedSlot!.startsAt)}'
                          : 'Select an available time',
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
            ],
          );
  }

  // --- Visit Type Selector ---
  Widget _buildVisitTypeSelector() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'VISIT TYPE',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: AppColors.inkMuted),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _buildVisitTypeOption(
                  type: VisitType.firstConsultation,
                  title: 'First Consultation',
                  subtitle: '15 min · ₹500',
                  isSelected: _selectedVisitType == VisitType.firstConsultation,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildVisitTypeOption(
                  type: VisitType.followUp,
                  title: 'Follow-Up',
                  subtitle: '15 min · ₹300',
                  isSelected: _selectedVisitType == VisitType.followUp,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildVisitTypeOption({
    required VisitType type,
    required String title,
    required String subtitle,
    required bool isSelected,
  }) {
    return InkWell(
      onTap: () => setState(() => _selectedVisitType = type),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.surfaceWhite : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? AppColors.deepTeal : AppColors.surfaceBorder,
            width: isSelected ? 1.5 : 1.0,
          ),
          boxShadow: isSelected
              ? [const BoxShadow(color: Color(0x0A000000), blurRadius: 4, offset: Offset(0, 2))]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
                  size: 14,
                  color: isSelected ? AppColors.deepTeal : AppColors.inkMuted,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                      color: isSelected ? AppColors.deepTeal : AppColors.inkBlue,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Padding(
              padding: const EdgeInsets.only(left: 20),
              child: Text(
                subtitle,
                style: const TextStyle(fontSize: 11, color: AppColors.inkMuted),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- Step 2: Booking Review Content ---
  Widget _buildReviewContent(PatientUser? patient, {required bool isPhone}) {
    final slot = _selectedSlot!;
    final feeConfig = VisitTypeConfig.forType(_selectedVisitType);
    final dep = widget.repository.depositAmount;
    final remaining = feeConfig.fee - dep;
    final cutoffStr = _formatCutoffTime(_cancellationCutoffTime);
    final isCutoffPassed = _isCutoffPassedAtBooking;

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Back to slot selection
                Row(
                  children: [
                    IconButton(
                      key: const Key('back_from_review_button'),
                      icon: const Icon(Icons.arrow_back_rounded, color: AppColors.inkBlue),
                      onPressed: () => setState(() => _isReviewStep = false), // Retains all selections!
                      tooltip: 'Back to slot picker',
                    ),
                    const SizedBox(width: 4),
                    const Text(
                      'Review Your Booking',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppColors.inkBlue,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // Appointment Overview Card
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
                      const Text(
                        'APPOINTMENT DETAILS',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: AppColors.inkMuted),
                      ),
                      const SizedBox(height: 10),
                      _buildReviewRow('Clinician', '${widget.repository.clinicianName} (Outpatient General)'),
                      const Divider(height: 16, color: AppColors.surfaceBorder),
                      _buildReviewRow('Visit Type', '${feeConfig.name} (${feeConfig.durationMinutes} min)'),
                      const Divider(height: 16, color: AppColors.surfaceBorder),
                      _buildReviewRow('Date & Time', '${DateFormat('EEE, dd MMM yyyy').format(_selectedDate)} at ${_formatSlotTime(slot.startsAt)} (Asia/Kolkata)'),
                      const Divider(height: 16, color: AppColors.surfaceBorder),
                      _buildReviewRow('Location', '${widget.repository.clinic.name} · ${widget.repository.clinic.location}'),
                      if (_leaveByTime != null) ...[
                        const Divider(height: 16, color: AppColors.surfaceBorder),
                        _buildReviewRow('Leave-by deadline', _leaveByTime!.format(context)),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Fee Breakdown Card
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
                        'FEE BREAKDOWN',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: AppColors.inkMuted),
                      ),
                      const SizedBox(height: 12),
                      _buildPriceRow('Consultation fee', '₹${feeConfig.fee}'),
                      const SizedBox(height: 6),
                      _buildPriceRow('Simulated deposit at booking', '₹$dep', isHighlight: true),
                      const Divider(height: 16, color: AppColors.surfaceBorder),
                      _buildPriceRow('Remaining at clinic after attendance', '₹$remaining', isBold: true),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Cancellation Cutoff & Refund Terms
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: isCutoffPassed ? AppColors.amberSurface : AppColors.tealSurface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isCutoffPassed ? AppColors.amberBorder : AppColors.primaryTeal.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        isCutoffPassed ? Icons.warning_amber_rounded : Icons.info_outline_rounded,
                        size: 20,
                        color: isCutoffPassed ? AppColors.amberDark : AppColors.primaryTeal,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isCutoffPassed
                                  ? 'Late-Cancellation Window Active'
                                  : 'Cancellation Policy (Asia/Kolkata)',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: isCutoffPassed ? AppColors.amberDark : AppColors.deepTeal,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              isCutoffPassed
                                  ? 'The 2-hour cutoff has already passed. If cancelled, your ₹$dep deposit is held pending refill and refunded if another patient attends.'
                                  : 'Cancel by $cutoffStr for a full deposit refund.',
                              key: const Key('cancellation_cutoff_notice'),
                              style: TextStyle(
                                fontSize: 12,
                                color: isCutoffPassed ? AppColors.amberDark : AppColors.deepTeal,
                                height: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        // Action: Confirm booking · ₹50 simulated deposit
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: const BoxDecoration(
            color: AppColors.surfaceWhite,
            border: Border(top: BorderSide(color: AppColors.surfaceBorder, width: 1)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: AppSpacing.xxl,
                width: double.infinity,
                child: FilledButton(
                  key: const Key('confirm_booking_deposit_action'),
                  onPressed: _isSubmitting ? null : _handleConfirmBooking,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.deepTeal,
                  ),
                  child: _isSubmitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(color: AppColors.surfaceWhite, strokeWidth: 2),
                        )
                      : const Text(
                          'Confirm booking · ₹50 simulated deposit',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                        ),
                ),
              ),
              const SizedBox(height: 6),
              TextButton(
                onPressed: () => setState(() => _isReviewStep = false),
                child: const Text('Back to choose another time', style: TextStyle(fontSize: 13, color: AppColors.inkMuted)),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildReviewRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 110,
          child: Text(label, style: const TextStyle(fontSize: 12, color: AppColors.inkMuted)),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.inkBlue),
          ),
        ),
      ],
    );
  }

  Widget _buildPriceRow(String label, String price, {bool isHighlight = false, bool isBold = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: isBold ? 14 : 13,
              fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
              color: isHighlight ? AppColors.deepTeal : AppColors.inkBlue,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          price,
          style: TextStyle(
            fontSize: isBold ? 15 : 13,
            fontWeight: FontWeight.w700,
            color: isHighlight ? AppColors.deepTeal : AppColors.inkBlue,
          ),
        ),
      ],
    );
  }

  Widget _buildSevenDaySelector() {
    final now = widget.repository.clock();
    final today = DateTime.utc(now.year, now.month, now.day);
    final days = List.generate(7, (i) => today.add(Duration(days: i)));

    return SizedBox(
      height: 72,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: days.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.xs),
        itemBuilder: (context, index) {
          final date = days[index];
          final isSelected = date.year == _selectedDate.year &&
              date.month == _selectedDate.month &&
              date.day == _selectedDate.day;

          return InkWell(
            onTap: () {
              setState(() {
                _selectedDate = date;
                _selectedSlot = null;
                _conflictMessage = null;
              });
              _fetchSlots();
            },
            borderRadius: BorderRadius.circular(8),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 58,
              decoration: BoxDecoration(
                color: isSelected ? AppColors.deepTeal : AppColors.surfaceWhite,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: isSelected ? AppColors.deepTeal : AppColors.surfaceBorder,
                  width: isSelected ? 1.5 : 1.0,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    DateFormat('E').format(date).toUpperCase(),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: isSelected ? AppColors.surfaceWhite : AppColors.inkMuted,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    DateFormat('d').format(date),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: isSelected ? AppColors.surfaceWhite : AppColors.inkBlue,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSlotGroupHeader({required String title, required String subtitle}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.inkBlue,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          subtitle,
          style: const TextStyle(
            fontSize: 11,
            color: AppColors.inkMuted,
          ),
        ),
      ],
    );
  }

  Widget _buildSlotsWrap(List<Slot> slots) {
    return Wrap(
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      children: slots.map((slot) => _buildSlotChip(slot)).toList(),
    );
  }

  Widget _buildSlotChip(Slot slot) {
    final isSelected = _selectedSlot?.id == slot.id;
    final isOccupied = slot.isBooked;

    return Semantics(
      button: true,
      enabled: !isOccupied,
      selected: isSelected,
      label: 'Slot at ${_formatSlotTime(slot.startsAt)} ${isOccupied ? "Unavailable" : "Available"}',
      child: InkWell(
        key: Key('slot_${slot.id}'),
        onTap: isOccupied
            ? null
            : () {
                setState(() {
                  _selectedSlot = slot;
                  _conflictMessage = null;
                });
              },
        borderRadius: BorderRadius.circular(6),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: isSelected
                ? AppColors.deepTeal
                : (isOccupied ? AppColors.surfaceSubtle : AppColors.surfaceWhite),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: isSelected
                  ? AppColors.deepTeal
                  : (isOccupied ? AppColors.surfaceBorder : AppColors.deepTeal.withValues(alpha: 0.3)),
              width: isSelected ? 1.5 : 1.0,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isSelected) ...[
                const Icon(
                  Icons.check_rounded,
                  size: 14,
                  color: AppColors.surfaceWhite,
                ),
                const SizedBox(width: 4),
              ],
              Text(
                _formatSlotTime(slot.startsAt),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected
                      ? AppColors.surfaceWhite
                      : (isOccupied ? AppColors.inkLight : AppColors.inkBlue),
                  decoration: isOccupied ? TextDecoration.lineThrough : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
