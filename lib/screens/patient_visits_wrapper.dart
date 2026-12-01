import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/visit.dart';
import '../services/clinic_repository.dart';
import '../services/clinic_scope.dart';
import '../router/app_router.dart';
import '../theme/app_theme.dart';
import 'my_visit_screen.dart';
import 'patient_prescriptions_screen.dart';

class PatientVisitsRouteWrapper extends StatelessWidget {
  final String? requestedVisitId;

  const PatientVisitsRouteWrapper({super.key, this.requestedVisitId});

  @override
  Widget build(BuildContext context) {
    final repo = ClinicScope.of(context);
    final user = repo.currentUser;
    final patientId = user?.id ?? repo.currentPatient?.id ?? '';
    final visits = repo.getVisitsForPatient(patientId);

    // If an explicit visit ID was requested (e.g. /patient/visits?id=xyz)
    if (requestedVisitId != null && requestedVisitId!.isNotEmpty) {
      final targetVisit = repo.getVisitById(requestedVisitId!);

      // Enforce patient ID ownership: Another patient cannot access this visit!
      if (targetVisit == null || targetVisit.patientId != patientId) {
        return Scaffold(
          backgroundColor: AppColors.warmWhite,
          appBar: AppBar(
            title: const Text('Visit Unavailable'),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () => Navigator.pushReplacementNamed(context, AppRoutes.patientVisits),
            ),
          ),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.lock_outline, size: 40, color: Colors.red.shade700),
                    ),
                    const SizedBox(height: 16),
                    const Text('Visit Unavailable or Inaccessible', style: AppTypography.heading2, textAlign: TextAlign.center),
                    const SizedBox(height: 8),
                    const Text(
                      'This visit could not be found, was cancelled, or belongs to a different patient account.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.mutedInk, fontSize: 13),
                    ),
                    const SizedBox(height: 24),
                    FilledButton.icon(
                      icon: const Icon(Icons.list_alt),
                      label: const Text('View All My Visits'),
                      onPressed: () => Navigator.pushReplacementNamed(context, AppRoutes.patientVisits),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }

      // Open the exact requested visit
      return MyVisitScreen(
        visit: targetVisit,
        repository: repo,
        onFindAnotherTime: () {
          Navigator.pushReplacementNamed(context, AppRoutes.patientBooking);
        },
        onSignOut: () {
          repo.signOut();
          Navigator.pushReplacementNamed(context, AppRoutes.landing);
        },
      );
    }

    // No specific visit requested: show My Visits list organized into Upcoming and Past
    final upcomingVisits = visits.where((v) =>
        v.status == VisitStatus.booked ||
        v.status == VisitStatus.checkedIn ||
        v.status == VisitStatus.inConsultation).toList();

    final pastVisits = visits.where((v) =>
        v.status == VisitStatus.completed ||
        v.status == VisitStatus.cancelled).toList();

    if (visits.isEmpty) {
      return Scaffold(
        backgroundColor: AppColors.warmWhite,
        appBar: AppBar(
          title: const Text('My Visits'),
          actions: [
            TextButton.icon(
              icon: const Icon(Icons.logout, size: 18),
              label: const Text('Sign out'),
              onPressed: () {
                repo.signOut();
                Navigator.pushReplacementNamed(context, AppRoutes.landing);
              },
            ),
          ],
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.event_busy, size: 48, color: AppColors.mutedInk),
                const SizedBox(height: 16),
                const Text('No visits booked yet', style: AppTypography.heading2),
                const SizedBox(height: 8),
                Text(
                  'Book an appointment with Dr Meera to receive live tracking and instructions.',
                  style: AppTypography.bodySmall.copyWith(color: AppColors.mutedInk),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  icon: const Icon(Icons.add),
                  label: const Text('Book an appointment'),
                  onPressed: () => Navigator.pushReplacementNamed(context, AppRoutes.patientBooking),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.warmWhite,
      appBar: AppBar(
        title: const Text('My Visits'),
        actions: [
          IconButton(
            tooltip: 'Book New Appointment',
            icon: const Icon(Icons.add, color: AppColors.primaryTeal),
            onPressed: () => Navigator.pushNamed(context, AppRoutes.patientBooking),
          ),
          TextButton.icon(
            icon: const Icon(Icons.logout, size: 18),
            label: const Text('Sign out'),
            onPressed: () {
              repo.signOut();
              Navigator.pushReplacementNamed(context, AppRoutes.landing);
            },
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. UPCOMING APPOINTMENTS
                  if (upcomingVisits.isNotEmpty) ...[
                    Row(
                      children: [
                        const Icon(Icons.upcoming_outlined, size: 20, color: AppColors.primaryTeal),
                        const SizedBox(width: 8),
                        Text('Upcoming Appointments (${upcomingVisits.length})', style: AppTypography.heading3),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ...upcomingVisits.map((v) => _buildVisitCard(context, repo, v)),
                    const SizedBox(height: 24),
                  ],

                  // 2. PAST & COMPLETED VISITS
                  Row(
                    children: [
                      const Icon(Icons.history, size: 20, color: AppColors.mutedInk),
                      const SizedBox(width: 8),
                      Text('Past & Completed Consultations (${pastVisits.length})', style: AppTypography.heading3),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (pastVisits.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.cardBorder),
                      ),
                      child: const Text('No past visits on record.', style: TextStyle(fontStyle: FontStyle.italic, color: AppColors.mutedInk)),
                    )
                  else
                    ...pastVisits.map((v) => _buildVisitCard(context, repo, v)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildVisitCard(BuildContext context, ClinicRepository repo, Visit v) {
    final slot = repo.findSlot(v.slotId);
    final slotTime = slot != null
        ? DateFormat('hh:mm a').format(slot.startsAt.add(const Duration(hours: 5, minutes: 30)))
        : 'Time pending';
    final dateStr = DateFormat('EEE, MMM d, yyyy').format(slot?.startsAt ?? v.createdAt);

    final isUpcoming = v.status == VisitStatus.booked ||
        v.status == VisitStatus.checkedIn ||
        v.status == VisitStatus.inConsultation;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: isUpcoming ? AppColors.primaryTeal.withValues(alpha: 0.4) : AppColors.cardBorder),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          // Stable direct navigation to this exact visit ID!
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => PatientVisitsRouteWrapper(requestedVisitId: v.id),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(dateStr, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.inkBlue)),
                  ),
                  const SizedBox(width: 8),
                  _buildStatusChip(v.status),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Clinician: ${repo.clinicianName} • Slot: $slotTime',
                style: const TextStyle(fontSize: 13, color: AppColors.inkMuted),
              ),
              if (v.leaveBy != null) ...[
                const SizedBox(height: 4),
                Text(
                  'Departure deadline: ${DateFormat("hh:mm a").format(v.leaveBy!.add(const Duration(hours: 5, minutes: 30)))}',
                  style: const TextStyle(fontSize: 11, color: AppColors.warningAmber, fontWeight: FontWeight.w600),
                ),
              ],
              const Divider(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (v.status == VisitStatus.completed) ...[
                    TextButton.icon(
                      icon: const Icon(Icons.receipt_long, size: 16, color: AppColors.primaryTeal),
                      label: const Text('Prescription', style: TextStyle(color: AppColors.primaryTeal)),
                      onPressed: () {
                        final rx = repo.getPrescriptionForVisit(v.id);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => PatientPrescriptionsScreen(initialPrescriptionId: rx?.id),
                          ),
                        );
                      },
                    ),
                    const SizedBox(width: 8),
                  ],
                  TextButton.icon(
                    icon: const Icon(Icons.chevron_right, size: 18),
                    label: Text(isUpcoming ? 'Track Visit' : 'View Details'),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => PatientVisitsRouteWrapper(requestedVisitId: v.id),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusChip(VisitStatus status) {
    Color bg;
    Color fg;
    String label;

    switch (status) {
      case VisitStatus.booked:
        bg = AppColors.tealSurface;
        fg = AppColors.primaryTeal;
        label = 'Confirmed';
        break;
      case VisitStatus.checkedIn:
        bg = const Color(0xFFFEF3C7);
        fg = const Color(0xFFB45309);
        label = 'Waiting';
        break;
      case VisitStatus.inConsultation:
        bg = const Color(0xFFEEF2FF);
        fg = const Color(0xFF4338CA);
        label = 'In Consultation';
        break;
      case VisitStatus.completed:
        bg = const Color(0xFFECFDF5);
        fg = const Color(0xFF047857);
        label = 'Completed';
        break;
      case VisitStatus.cancelled:
        bg = Colors.red.shade50;
        fg = Colors.red.shade700;
        label = 'Cancelled';
        break;
      case VisitStatus.noShow:
        bg = Colors.grey.shade100;
        fg = Colors.grey.shade700;
        label = 'No Show';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: fg)),
    );
  }
}
