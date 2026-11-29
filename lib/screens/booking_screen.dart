import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/clinic.dart';
import '../models/slot.dart';
import '../models/visit.dart';
import '../services/clinic_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/isometric_clinic_illustration.dart';

class BookingScreen extends StatefulWidget {
  final ClinicRepository repository;
  final void Function(Visit visit) onBookingConfirmed;

  const BookingScreen({
    super.key,
    required this.repository,
    required this.onBookingConfirmed,
  });

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  late DateTime _selectedDate;
  Slot? _selectedSlot;
  TimeOfDay? _leaveByTime;
  List<Slot> _slots = [];
  bool _isLoading = true;
  bool _isSubmitting = false;
  String? _conflictMessage;

  final FocusNode _conflictFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    // Seven-day selector based on today
    final now = widget.repository.clock();
    _selectedDate = DateTime.utc(now.year, now.month, now.day);
    _fetchSlots();

    // Default leave by time for Roshan scenario if preferred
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

  List<Slot> get _morningSlots {
    return _slots.where((s) => _toIst(s.startsAt).hour < 12).toList();
  }

  List<Slot> get _afternoonSlots {
    return _slots.where((s) => _toIst(s.startsAt).hour >= 12).toList();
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

    DateTime? leaveByUtc;
    if (_leaveByTime != null) {
      final istDateTime = DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day,
        _leaveByTime!.hour,
        _leaveByTime!.minute,
      );
      leaveByUtc = istDateTime.subtract(const Duration(hours: 5, minutes: 30)).toUtc();
    }

    final result = await widget.repository.bookAppointment(
      slotId: _selectedSlot!.id,
      patientId: patient.id,
      leaveBy: leaveByUtc,
    );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (result.success && result.visit != null) {
      widget.onBookingConfirmed(result.visit!);
    } else if (result.conflict) {
      // Keep patient entered date and leave-by deadline, focus conflict banner, present alternatives
      setState(() {
        final failedSlotTime = _formatSlotTime(_selectedSlot!.startsAt);
        _conflictMessage = '$failedSlotTime was just booked';
        _selectedSlot = null;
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

    final bottomButtonLabel = _selectedSlot != null
        ? 'Confirm ${_formatSlotTime(_selectedSlot!.startsAt)}'
        : 'Select an available time';

    return Scaffold(
      backgroundColor: AppColors.surfaceWhite,
      body: SafeArea(
        child: isDesktop
            ? Row(
                children: [
                  // Desktop Side Column with Isometric 3D Illustration & Clinic Context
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
                  // Booking Content Form
                  Expanded(
                    flex: 6,
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: _buildBookingContent(bottomButtonLabel, patient, isPhone: false),
                      ),
                    ),
                  ),
                ],
              )
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: _buildBookingContent(bottomButtonLabel, patient, isPhone: true),
                ),
              ),
      ),
    );
  }

  Widget _buildBookingContent(String bottomButtonLabel, PatientUser? patient, {required bool isPhone}) {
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
                                  overflow: TextOverflow.ellipsis,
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

                      // Compact Isometric Building on mobile (Compact so slots stay in 1st viewport)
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

              // Pinned Bottom Confirmation Button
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
                    onPressed: (_selectedSlot == null || _isSubmitting) ? null : _handleConfirmBooking,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.deepTeal,
                      disabledBackgroundColor: AppColors.surfaceBorder,
                      disabledForegroundColor: AppColors.inkLight,
                    ),
                    child: _isSubmitting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(color: AppColors.surfaceWhite, strokeWidth: 2),
                          )
                        : Text(
                            bottomButtonLabel,
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                          ),
                  ),
                ),
              ),
            ],
          );
  }

  Widget _buildSevenDaySelector() {
    final now = widget.repository.clock();
    final today = DateTime.utc(now.year, now.month, now.day);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Flexible(
              child: Text(
                'Select appointment date',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.inkBlue),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              DateFormat('MMM yyyy').format(_selectedDate),
              style: const TextStyle(fontSize: 12, color: AppColors.inkMuted, fontWeight: FontWeight.w500),
            ),
          ],
        ),
        const SizedBox(height: 6),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: List.generate(7, (i) {
              final d = today.add(Duration(days: i));
              final isSelected = d.year == _selectedDate.year &&
                  d.month == _selectedDate.month &&
                  d.day == _selectedDate.day;

              return Padding(
                padding: const EdgeInsets.only(right: 8.0),
                child: InkWell(
                  onTap: () {
                    setState(() => _selectedDate = d);
                    _fetchSlots();
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      color: isSelected ? AppColors.deepTeal : AppColors.surfaceSubtle,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isSelected ? AppColors.deepTeal : AppColors.surfaceBorder,
                        width: isSelected ? 2 : 1,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          i == 0 ? 'Today' : DateFormat('EEE').format(d),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: isSelected ? AppColors.surfaceWhite : AppColors.inkMuted,
                          ),
                        ),
                        Text(
                          DateFormat('d').format(d),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: isSelected ? AppColors.surfaceWhite : AppColors.inkBlue,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ],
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
        const SizedBox(width: AppSpacing.xs),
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
      children: slots.map((slot) {
        final isSelected = _selectedSlot?.id == slot.id;
        final isBooked = slot.isBooked;
        final timeText = _formatSlotTime(slot.startsAt);

        return Semantics(
          button: true,
          label: isBooked ? '$timeText booked' : '$timeText available',
          selected: isSelected,
          child: SizedBox(
            width: 106,
            height: AppSpacing.xxl,
            child: Material(
              color: isSelected
                  ? AppColors.deepTeal
                  : (isBooked ? AppColors.surfaceBorderSubtle : AppColors.surfaceWhite),
              borderRadius: BorderRadius.circular(6),
              child: InkWell(
                key: Key('slot_${slot.id}'),
                onTap: isBooked
                    ? null
                    : () {
                        setState(() {
                          _selectedSlot = slot;
                          _conflictMessage = null;
                        });
                      },
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: isSelected
                          ? AppColors.deepTeal
                          : (isBooked ? AppColors.surfaceBorder : AppColors.surfaceBorder),
                      width: isSelected ? 2 : 1,
                    ),
                  ),
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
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
                              timeText,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                                color: isSelected
                                    ? AppColors.surfaceWhite
                                    : (isBooked ? AppColors.inkLight : AppColors.inkBlue),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}
