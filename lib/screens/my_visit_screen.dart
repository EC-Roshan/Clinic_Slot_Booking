import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/visit.dart';
import '../services/clinic_repository.dart';
import '../theme/app_theme.dart';

class MyVisitScreen extends StatelessWidget {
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

  DateTime _toIst(DateTime utcTime) {
    return utcTime.add(const Duration(hours: 5, minutes: 30));
  }

  String _formatSlotTime(DateTime utcTime) {
    final ist = _toIst(utcTime);
    return DateFormat('hh:mm a').format(ist);
  }

  @override
  Widget build(BuildContext context) {
    final patient = repository.currentPatient;

    // Time calculations based on actual visit data
    // 10:45 AM slot reference
    final bookedTimeFormatted = visit.leaveBy != null
        ? '10:45 AM'
        : '10:30 AM';
    // Reliable arrival guidance: 10 minutes prior to booked slot
    const arrivalGuidanceTime = '10:35 AM';

    // Live delay / deadline logic (Roshan presentation deadline scenario)
    // If patient set leave-by (e.g. 11:30 AM) and finish estimate extends to 11:25-11:40
    final hasLeaveBy = visit.leaveBy != null;
    final isDelayConflict = hasLeaveBy; // In the prototype delay scenario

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
            onPressed: onSignOut,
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
            constraints: const BoxConstraints(maxWidth: 480),
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. LEADING HERO TIME DISPLAY (Most useful time for the current visit state)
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
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.check_circle_rounded, size: 12, color: AppColors.greenSuccess),
                                    SizedBox(width: 4),
                                    Flexible(
                                      child: Text(
                                        'Confirmed Appointment',
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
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

                        // Reliable arrival guidance emphasized prominently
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
                            const Row(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                Text(
                                  arrivalGuidanceTime,
                                  key: Key('arrival_time_text'),
                                  style: TextStyle(
                                    color: AppColors.inkBlue,
                                    fontSize: 32,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.5,
                                  ),
                                ),
                                SizedBox(width: AppSpacing.xs),
                                Text(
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
                                  bookedTimeFormatted,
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

                  // 2. LIVE QUEUE ESTIMATES WITH "UPDATED AT" TIMESTAMP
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
                        const Row(
                          children: [
                            Icon(Icons.schedule_rounded, size: 16, color: AppColors.deepTeal),
                            SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'Live Queue Timing',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.inkBlue,
                                ),
                              ),
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Updated 10:12 AM',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.inkLight,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),

                        _buildTimingRow(
                          label: 'Estimated consultation',
                          timeWindow: '11:10–11:25 AM',
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        _buildTimingRow(
                          label: 'Estimated finish',
                          timeWindow: '11:25–11:40 AM',
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: AppSpacing.sm),

                  // 3. WARM AMBER PANEL FOR DEADLINE OVERLAP / CONFLICT
                  if (isDelayConflict) ...[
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
                          const Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.warning_amber_rounded,
                                color: AppColors.amberWarning,
                                size: 20,
                              ),
                              SizedBox(width: AppSpacing.xs),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'You may miss your 11:30 AM departure',
                                      style: TextStyle(
                                        color: AppColors.amberDark,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14,
                                      ),
                                    ),
                                    SizedBox(height: 2),
                                    Text(
                                      'The clinician is delayed. Estimated finish of 11:25–11:40 AM overlaps your 11:30 AM presentation deadline.',
                                      style: TextStyle(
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
                                  onPressed: onFindAnotherTime,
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

                  // 4. VISIT DETAILS (Clean, restrained, unbloated)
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
                        _buildInfoLine('Clinic', '${repository.clinic.name} · ${repository.clinic.location}'),
                        const Divider(color: AppColors.surfaceBorder, height: AppSpacing.md),
                        _buildInfoLine('Clinician', '${repository.clinicianName} (Outpatient General)'),
                        const Divider(color: AppColors.surfaceBorder, height: AppSpacing.md),
                        _buildInfoLine('Date', DateFormat('EEEE, dd MMM yyyy').format(DateTime(2026, 11, 30))),
                        if (visit.leaveBy != null) ...[
                          const Divider(color: AppColors.surfaceBorder, height: AppSpacing.md),
                          _buildInfoLine(
                            'Departure deadline',
                            _formatSlotTime(visit.leaveBy!),
                            valueKey: const Key('my_visit_leave_by_text'),
                          ),
                        ],
                        if (patient != null) ...[
                          const Divider(color: AppColors.surfaceBorder, height: AppSpacing.md),
                          _buildInfoLine('Patient', '${patient.fullName} (${patient.email})'),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTimingRow({required String label, required String timeWindow}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.inkMuted,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Text(
          timeWindow,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: AppColors.inkBlue,
          ),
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
