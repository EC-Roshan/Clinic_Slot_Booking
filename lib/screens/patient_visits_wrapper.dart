import 'package:flutter/material.dart';
import '../models/visit.dart';
import '../services/clinic_scope.dart';
import '../router/app_router.dart';
import '../theme/app_theme.dart';
import 'my_visit_screen.dart';

class PatientVisitsRouteWrapper extends StatelessWidget {
  const PatientVisitsRouteWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = ClinicScope.of(context);
    final user = repo.currentUser;
    final patientId = user?.id ?? repo.currentPatient?.id ?? '';
    final visits = repo.getVisitsForPatient(patientId);

    // Prefer active visit, otherwise the latest visit
    final activeVisit = visits.where((v) =>
        v.status == VisitStatus.booked ||
        v.status == VisitStatus.checkedIn ||
        v.status == VisitStatus.inConsultation).firstOrNull ?? visits.firstOrNull;

    if (activeVisit == null) {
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

    return MyVisitScreen(
      visit: activeVisit,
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
}
