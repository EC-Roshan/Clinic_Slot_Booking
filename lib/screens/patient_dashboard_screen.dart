import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/diagnostic.dart';
import '../models/prescription.dart';
import '../models/visit.dart';
import '../services/clinic_repository.dart';
import '../services/clinic_scope.dart';
import '../theme/app_theme.dart';
import '../router/app_router.dart';
import 'patient_booking_wrapper.dart';
import 'patient_prescriptions_screen.dart';

class PatientDashboardScreen extends StatefulWidget {
  const PatientDashboardScreen({super.key});

  @override
  State<PatientDashboardScreen> createState() => _PatientDashboardScreenState();
}

class _PatientDashboardScreenState extends State<PatientDashboardScreen> {
  int _currentNavIndex = 0; // 0: Home, 1: Appointments, 2: Prescriptions, 3: Profile

  @override
  Widget build(BuildContext context) {
    final repo = ClinicScope.of(context);
    final user = repo.currentUser;
    final patientId = user?.id ?? repo.currentPatient?.id ?? '';
    final patientVisits = repo.getVisitsForPatient(patientId);
    final patientPrescriptions = repo.getPrescriptionsForPatient(patientId);
    final patientDiagnostics = repo.getDiagnosticsForPatient(patientId);
    final latestPrescription = patientPrescriptions.firstOrNull;

    // Active or upcoming visit (booked, checkedIn, inConsultation)
    final upcomingVisit = patientVisits.where((v) =>
        v.status == VisitStatus.booked ||
        v.status == VisitStatus.checkedIn ||
        v.status == VisitStatus.inConsultation).firstOrNull;

    final completedVisits = patientVisits.where((v) => v.status == VisitStatus.completed).toList();

    return Scaffold(
      backgroundColor: AppColors.warmWhite,
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: AppColors.tealSurface,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.person, color: AppColors.primaryTeal, size: 20),
            ),
            const SizedBox(width: 10),
            Text('Welcome, ${user?.displayName ?? "Patient"}'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'My Prescriptions',
            icon: const Icon(Icons.medication_outlined, color: AppColors.primaryTeal),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const PatientPrescriptionsScreen()),
              );
            },
          ),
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
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentNavIndex,
        onDestinationSelected: (index) {
          if (index == 1) {
            Navigator.pushNamed(context, AppRoutes.patientBooking);
          } else if (index == 2) {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const PatientPrescriptionsScreen()),
            );
          } else if (index == 3) {
            _showProfileModal(context, user);
          } else {
            setState(() => _currentNavIndex = index);
          }
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home, color: AppColors.primaryTeal),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month, color: AppColors.primaryTeal),
            label: 'Appointments',
          ),
          NavigationDestination(
            icon: Icon(Icons.medication_outlined),
            selectedIcon: Icon(Icons.medication, color: AppColors.primaryTeal),
            label: 'Prescriptions',
          ),
          NavigationDestination(
            icon: Icon(Icons.account_circle_outlined),
            selectedIcon: Icon(Icons.account_circle, color: AppColors.primaryTeal),
            label: 'Profile',
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. TOP CARDS ROW (Desktop Side-by-Side: Next Visit + Latest Prescription)
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final isWide = constraints.maxWidth >= 720;
                      final visitCard = upcomingVisit != null
                          ? _buildActiveVisitCard(context, repo, upcomingVisit)
                          : _buildEmptyStateBookingCard(context);

                      final rxCard = _buildLatestPrescriptionCard(context, latestPrescription);

                      if (isWide) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: visitCard),
                            const SizedBox(width: 20),
                            Expanded(child: rxCard),
                          ],
                        );
                      } else {
                        return Column(
                          children: [
                            visitCard,
                            const SizedBox(height: 16),
                            rxCard,
                          ],
                        );
                      }
                    },
                  ),
                  const SizedBox(height: 20),

                  // 2. ACTIONABLE FOLLOW-UP RECOMMENDATION (Milestone 5)
                  if (latestPrescription?.followUpDate != null) ...[
                    _buildFollowUpCard(context, repo, latestPrescription!),
                    const SizedBox(height: 20),
                  ],

                  // 3. QUICK ACTION BAR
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
                          label: const Text('My Visits Tracker'),
                          onPressed: () => Navigator.pushNamed(context, AppRoutes.patientVisits),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),

                  // 3B. IN-CLINIC DIAGNOSTICS & REPORTS
                  if (patientDiagnostics.isNotEmpty) ...[
                    _buildDiagnosticsCard(context, repo, patientDiagnostics),
                    const SizedBox(height: 24),
                  ],

                  // 4. RECENT COMPACT VISITS LIST
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Recent Visits & Consultations',
                        style: AppTypography.heading3,
                      ),
                      TextButton.icon(
                        icon: const Icon(Icons.receipt_long, size: 16, color: AppColors.primaryTeal),
                        label: const Text('All Prescriptions'),
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const PatientPrescriptionsScreen()),
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (completedVisits.isEmpty)
                    Card(
                      color: Colors.white,
                      elevation: 0,
                      shape: const RoundedRectangleBorder(
                        borderRadius: BorderRadius.all(Radius.circular(12)),
                        side: BorderSide(color: AppColors.cardBorder),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Row(
                          children: [
                            const Icon(Icons.info_outline, color: AppColors.mutedInk),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'No completed visits yet. Instructions & prescriptions appear here after consultation.',
                                style: AppTypography.bodySmall.copyWith(color: AppColors.mutedInk),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    ...completedVisits.map((v) => _buildPastVisitItem(context, repo, v)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyStateBookingCard(BuildContext context) {
    return Card(
      color: Colors.white,
      elevation: 1,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(16)),
        side: BorderSide(color: AppColors.cardBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          children: [
            const DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.tealSurface,
                shape: BoxShape.circle,
              ),
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Icon(Icons.calendar_month_rounded, color: AppColors.primaryTeal, size: 36),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'No upcoming appointments scheduled',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.inkBlue),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            const Text(
              'Schedule a consultation with Dr Meera to receive an exact arrival window.',
              style: TextStyle(fontSize: 13, color: AppColors.mutedInk),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              icon: const Icon(Icons.event_available, size: 18),
              label: const Text('Book your first appointment'),
              onPressed: () => Navigator.pushNamed(context, AppRoutes.patientBooking),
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
        padding: const EdgeInsets.all(22),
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
                    'My Next Visit',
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
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  slot != null ? timeFormat.format(slot.startsAt) : 'Scheduled',
                  style: AppTypography.heading1.copyWith(fontSize: 28, color: AppColors.primaryTeal),
                ),
                const SizedBox(width: 8),
                Text(
                  'with ${repo.clinicianName}',
                  style: AppTypography.bodyMedium.copyWith(color: AppColors.mutedInk),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (isPaused)
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.amberSurface,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.pause_circle_outline, color: AppColors.warningAmber, size: 16),
                    const SizedBox(width: 8),
                    Text(
                      'Queue paused • Timing pending',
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
                    const Icon(Icons.schedule, color: AppColors.warningAmber, size: 16),
                    const SizedBox(width: 8),
                    Text(
                      'Clinic delay: +$delay min',
                      style: AppTypography.bodySmall.copyWith(color: AppColors.warningAmber, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 16),
            Row(
              children: [
                FilledButton(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  ),
                  onPressed: () => Navigator.pushNamed(context, AppRoutes.patientVisits),
                  child: const Text('Open Tracker'),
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

  // --- Latest Prescription Card ---
  Widget _buildLatestPrescriptionCard(BuildContext context, Prescription? rx) {
    final dateFormat = DateFormat('MMM d, yyyy');

    if (rx == null) {
      return Card(
        color: Colors.white,
        elevation: 1,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.cardBorder),
        ),
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.warmWhite,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.cardBorder),
                ),
                child: const Icon(Icons.medication_outlined, color: AppColors.mutedInk, size: 36),
              ),
              const SizedBox(height: 14),
              const Text(
                'No active prescriptions',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.inkBlue),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              const Text(
                'Prescriptions released by Dr Meera will appear here automatically.',
                style: TextStyle(fontSize: 13, color: AppColors.mutedInk),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return Card(
      color: Colors.white,
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFF047857), width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFECFDF5),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'Latest Prescription',
                    style: TextStyle(
                      color: Color(0xFF047857),
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  dateFormat.format(rx.issuedAt),
                  style: AppTypography.captionMedium.copyWith(color: AppColors.mutedInk),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Prescribed by ${rx.doctorName}',
              style: AppTypography.heading3.copyWith(fontSize: 17),
            ),
            const SizedBox(height: 6),
            Text(
              rx.medicines.isNotEmpty
                  ? '${rx.medicines.length} medicine(s) • ${rx.medicines.first.name}'
                  : 'Clinical advice recorded',
              style: AppTypography.bodySmall.copyWith(color: AppColors.mutedInk),
            ),
            const SizedBox(height: 18),
            FilledButton.tonalIcon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFECFDF5),
                foregroundColor: const Color(0xFF047857),
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              ),
              icon: const Icon(Icons.visibility_outlined, size: 18),
              label: const Text('View prescription'),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const PatientPrescriptionsScreen()),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  // --- Follow-up Recommendation Card (Milestone 5) ---
  Widget _buildFollowUpCard(BuildContext context, ClinicRepository repo, Prescription rx) {
    if (rx.followUpDate == null) return const SizedBox.shrink();
    final dateStr = DateFormat('EEEE, MMMM d, yyyy').format(rx.followUpDate!);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF86EFAC)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFBBF7D0)),
            ),
            child: const Icon(Icons.event_repeat_rounded, color: Color(0xFF16A34A), size: 28),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Follow-Up Recommendation',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF166534)),
                ),
                const SizedBox(height: 4),
                Text(
                  'Dr Meera recommended a return consultation on $dateStr.',
                  style: const TextStyle(fontSize: 13, color: Color(0xFF14532D)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          FilledButton.icon(
            key: const Key('book_follow_up_button'),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF15803D),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            ),
            icon: const Icon(Icons.calendar_month, size: 18),
            label: const Text('Book follow-up'),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => PatientBookingRouteWrapper(
                    initialDate: rx.followUpDate,
                    preselectedClinicianId: rx.doctorId,
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildPastVisitItem(BuildContext context, ClinicRepository repo, Visit visit) {
    final dateFormat = DateFormat('MMM d, yyyy');
    final linkedRx = repo.getPrescriptionForVisit(visit.id);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: Colors.white,
      elevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
        side: BorderSide(color: AppColors.cardBorder),
      ),
      child: ExpansionTile(
        leading: const Icon(Icons.check_circle_outline, color: Color(0xFF047857)),
        title: Text(
          'Consultation on ${dateFormat.format(visit.completedAt ?? DateTime.now())}',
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
                  visit.approvedInstructions ?? 'No written instructions recorded for this visit.',
                  style: AppTypography.bodySmall.copyWith(color: AppColors.inkBlue),
                ),
                if (linkedRx != null && (linkedRx.isReleased || linkedRx.isRevised)) ...[
                  const Divider(height: 24),
                  Row(
                    children: [
                      const Icon(Icons.medication, size: 18, color: Color(0xFF047857)),
                      const SizedBox(width: 8),
                      Text(
                        'Linked Prescription (${linkedRx.medicines.length} medicines)',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF047857)),
                      ),
                      const Spacer(),
                      FilledButton.tonal(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const PatientPrescriptionsScreen()),
                          );
                        },
                        child: const Text('Read Rx'),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showProfileModal(BuildContext context, user) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Patient Profile', style: AppTypography.heading2),
              const SizedBox(height: 16),
              ListTile(
                leading: const Icon(Icons.person_outline, color: AppColors.primaryTeal),
                title: const Text('Full Name'),
                subtitle: Text(user?.displayName ?? 'Roshan Maddeshiya'),
              ),
              ListTile(
                leading: const Icon(Icons.email_outlined, color: AppColors.primaryTeal),
                title: const Text('Email Address'),
                subtitle: Text(user?.email ?? 'roshan@example.com'),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Close'),
              ),
            ],
          ),
        );
      },
    );
  }

  // --- Diagnostics Card & Report Viewer ---
  Widget _buildDiagnosticsCard(BuildContext context, ClinicRepository repo, List<DiagnosticOrder> diagnostics) {
    return Card(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.cardBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: AppColors.tealSurface, borderRadius: BorderRadius.circular(8)),
                  child: const Icon(Icons.biotech, color: AppColors.primaryTeal, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('In-Clinic Diagnostics & Lab Reports', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                      Text('${diagnostics.length} test order(s) on file', style: const TextStyle(fontSize: 12, color: AppColors.mutedInk)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ...diagnostics.map((d) {
              final isReleased = d.status == DiagnosticStatus.released;
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isReleased ? AppColors.tealSurface : AppColors.surfaceSubtle,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: isReleased ? AppColors.primaryTeal.withValues(alpha: 0.3) : AppColors.surfaceBorder),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(d.testName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          const SizedBox(height: 2),
                          Text(
                            isReleased ? '✓ Report Released' : 'Status: ${d.status.name.toUpperCase()}',
                            style: TextStyle(fontSize: 11, color: isReleased ? AppColors.deepTeal : AppColors.mutedInk, fontWeight: isReleased ? FontWeight.bold : FontWeight.normal),
                          ),
                        ],
                      ),
                    ),
                    if (isReleased)
                      FilledButton.tonal(
                        key: Key('view_report_button_${d.id}'),
                        onPressed: () => _showDiagnosticReportModal(context, repo, d),
                        child: const Text('View Report'),
                      )
                    else
                      Text('₹${d.price}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.mutedInk)),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  void _showDiagnosticReportModal(BuildContext context, ClinicRepository repo, DiagnosticOrder order) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.verified, color: AppColors.primaryTeal, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text(order.testName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
          ],
        ),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Patient: ${order.patientName}', style: const TextStyle(fontWeight: FontWeight.bold)),
                Text('Released: ${DateFormat("MMM d, yyyy · hh:mm a").format(order.releasedAt ?? repo.clock())}', style: const TextStyle(fontSize: 12, color: AppColors.mutedInk)),
                const Divider(height: 20),
                const Text('LAB SUMMARY:', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.primaryTeal)),
                const SizedBox(height: 4),
                Text(order.reportSummary ?? 'Standard biological range.', style: const TextStyle(fontSize: 13, height: 1.3)),
                const SizedBox(height: 12),
                if (order.testMetrics != null) ...[
                  const Text('TEST METRICS:', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.primaryTeal)),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: AppColors.surfaceSubtle, borderRadius: BorderRadius.circular(8)),
                    child: Column(
                      children: order.testMetrics!.entries.map((e) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(e.key, style: const TextStyle(fontSize: 12)),
                              Text(e.value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                const Text('• Verified by Apollo Clinic Diagnostics Laboratory QC', style: TextStyle(fontSize: 11, color: AppColors.mutedInk)),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
          FilledButton.icon(
            key: const Key('report_book_followup_button'),
            icon: const Icon(Icons.calendar_today, size: 16),
            label: const Text('Book Follow-Up'),
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => PatientBookingRouteWrapper(
                    preselectedClinicianId: repo.clinicianId,
                    initialDate: repo.clock().add(const Duration(days: 3)),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
