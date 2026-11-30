import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/visit.dart';
import '../services/clinic_repository.dart';
import '../services/clinic_scope.dart';
import '../theme/app_theme.dart';
import '../router/app_router.dart';

class PatientDashboardScreen extends StatelessWidget {
  const PatientDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = ClinicScope.of(context);
    final user = repo.currentUser;
    final patientId = user?.id ?? repo.currentPatient?.id ?? '';
    final patientVisits = repo.getVisitsForPatient(patientId);

    // Active or upcoming visit (booked, checkedIn, inConsultation)
    final upcomingVisit = patientVisits.where((v) =>
        v.status == VisitStatus.booked ||
        v.status == VisitStatus.checkedIn ||
        v.status == VisitStatus.inConsultation).firstOrNull;

    final completedVisits = patientVisits.where((v) => v.status == VisitStatus.completed).toList();

    return Scaffold(
      backgroundColor: AppColors.warmWhite,
      appBar: AppBar(
        title: Text('Welcome, ${user?.displayName ?? "Patient"}'),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.logout, size: 18),
            label: const Text('Sign out'),
            onPressed: () {
              repo.signOut();
              Navigator.pushReplacementNamed(context, AppRoutes.landing);
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 800),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Action / Status Banner
                  if (upcomingVisit != null) ...[
                    _buildActiveVisitCard(context, repo, upcomingVisit),
                    const SizedBox(height: 24),
                  ] else ...[
                    _buildEmptyStateBookingCard(context),
                    const SizedBox(height: 24),
                  ],

                  // Quick Action Buttons
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          icon: const Icon(Icons.add_circle_outline, color: AppColors.primaryTeal),
                          label: const Text('Book Another Slot'),
                          onPressed: () => Navigator.pushNamed(context, AppRoutes.patientBooking),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          icon: const Icon(Icons.history_rounded, color: AppColors.primaryTeal),
                          label: const Text('My Visit Tracker'),
                          onPressed: () => Navigator.pushNamed(context, AppRoutes.patientVisits),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),

                  // Completed Visits & Care Instructions history
                  const Text(
                    'Past Consultations & Instructions',
                    style: AppTypography.heading3,
                  ),
                  const SizedBox(height: 12),
                  if (completedVisits.isEmpty)
                    Card(
                      color: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: const BorderSide(color: AppColors.cardBorder),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Row(
                          children: [
                            const Icon(Icons.info_outline, color: AppColors.mutedInk),
                            const SizedBox(width: 12),
                            Text(
                              'No completed visits yet. Instructions will appear here after consultation.',
                              style: AppTypography.bodySmall.copyWith(color: AppColors.mutedInk),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    ...completedVisits.map((v) => _buildPastVisitItem(v)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyStateBookingCard(BuildContext context) {
    return const Card(
      color: Colors.white,
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(16)),
        side: BorderSide(color: AppColors.cardBorder),
      ),
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Column(
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.tealSurface,
                shape: BoxShape.circle,
              ),
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Icon(Icons.calendar_month_rounded, color: AppColors.primaryTeal, size: 40),
              ),
            ),
            SizedBox(height: 16),
            Text(
              'No upcoming appointments scheduled',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.inkBlue),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 8),
            Text(
              'Schedule a consultation with Dr Meera to receive an exact arrival window and timely care.',
              style: TextStyle(fontSize: 13, color: AppColors.mutedInk),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActiveVisitCard(BuildContext context, ClinicRepository repo, Visit visit) {
    final slot = repo.findSlot(visit.slotId);
    final isPaused = repo.isQueuePaused;
    final delay = repo.queueDelayMinutes;
    final timeFormat = DateFormat('h:mm a');
    final dateFormat = DateFormat('EEEE, MMM d');

    return Card(
      color: Colors.white,
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.primaryTeal, width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.tealSurface,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Upcoming Appointment',
                    style: AppTypography.captionMedium.copyWith(
                      color: AppColors.primaryTeal,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  dateFormat.format(slot?.startsAt ?? DateTime.now()),
                  style: AppTypography.captionMedium.copyWith(color: AppColors.mutedInk),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  slot != null ? timeFormat.format(slot.startsAt) : 'Scheduled',
                  style: AppTypography.heading1.copyWith(fontSize: 32, color: AppColors.primaryTeal),
                ),
                const SizedBox(width: 8),
                Text(
                  'with ${repo.clinicianName}',
                  style: AppTypography.bodyMedium.copyWith(color: AppColors.mutedInk),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (isPaused)
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.amberSurface,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.pause_circle_outline, color: AppColors.warningAmber, size: 18),
                    const SizedBox(width: 8),
                    Text(
                      'Queue paused for urgent care • Timing pending',
                      style: AppTypography.bodySmall.copyWith(color: AppColors.warningAmber, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              )
            else if (delay > 0)
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.amberSurface,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.schedule, color: AppColors.warningAmber, size: 18),
                    const SizedBox(width: 8),
                    Text(
                      'Clinic running +$delay min behind schedule',
                      style: AppTypography.bodySmall.copyWith(color: AppColors.warningAmber, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 20),
            Row(
              children: [
                FilledButton(
                  onPressed: () => Navigator.pushNamed(context, AppRoutes.patientVisits),
                  child: const Text('Open My Visit Tracker'),
                ),
                const SizedBox(width: 12),
                Text(
                  'Status: ${visit.status.name.toUpperCase()}',
                  style: AppTypography.captionMedium.copyWith(fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPastVisitItem(Visit visit) {
    final dateFormat = DateFormat('MMM d, yyyy');
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.cardBorder),
      ),
      child: ExpansionTile(
        title: Text(
          'Visit on ${dateFormat.format(visit.completedAt ?? DateTime.now())}',
          style: AppTypography.bodyMedium.copyWith(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          visit.approvedInstructions ?? 'Consultation concluded',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.captionMedium.copyWith(color: AppColors.mutedInk),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Doctor Care Instructions:',
                  style: AppTypography.bodySmall.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Text(
                  visit.approvedInstructions ??
                      'No written instructions recorded for this visit.',
                  style: AppTypography.bodySmall.copyWith(color: AppColors.inkBlue),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
