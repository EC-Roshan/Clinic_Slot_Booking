import 'package:flutter/material.dart';
import '../models/auth_user.dart';
import '../services/clinic_repository.dart';
import '../services/clinic_scope.dart';
import '../theme/app_theme.dart';
import '../widgets/isometric_clinic_illustration.dart';
import '../router/app_router.dart';

class LandingPage extends StatelessWidget {
  const LandingPage({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = ClinicScope.of(context);
    final isDesktop = MediaQuery.of(context).size.width >= 900;

    return Scaffold(
      backgroundColor: AppColors.warmWhite,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeader(context, repo),
              _buildHero(context, repo, isDesktop),
              const SizedBox(height: 32),
              _buildThreeSteps(context),
              const SizedBox(height: 48),
              _buildFooter(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, ClinicRepository repo) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppColors.cardBorder)),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 8,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.tealSurface,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.local_hospital_rounded, color: AppColors.primaryTeal, size: 24),
              ),
              const SizedBox(width: 12),
              Text(
                'Apollo Clinic',
                style: AppTypography.heading2.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (repo.isAuthenticated) ...[
                Text(
                  '${repo.currentUser!.displayName} (${repo.currentUser!.role.name})',
                  style: AppTypography.captionMedium.copyWith(color: AppColors.mutedInk),
                ),
                const SizedBox(width: 12),
                OutlinedButton(
                  onPressed: () => _goToDashboard(context, repo),
                  child: const Text('My Workspace'),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: () => repo.signOut(),
                  child: const Text('Sign out'),
                ),
              ] else ...[
                FilledButton.tonal(
                  onPressed: () => Navigator.pushNamed(context, AppRoutes.patientLogin),
                  child: const Text('Patient sign in'),
                ),
                const SizedBox(width: 8),
                PopupMenuButton<String>(
                  tooltip: 'Staff sign in',
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Staff sign in',
                          style: AppTypography.bodySmall.copyWith(
                            color: AppColors.mutedInk,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Icon(Icons.arrow_drop_down, color: AppColors.mutedInk),
                      ],
                    ),
                  ),
                  onSelected: (value) {
                    if (value == 'reception') {
                      Navigator.pushNamed(context, AppRoutes.receptionLogin);
                    } else if (value == 'doctor') {
                      Navigator.pushNamed(context, AppRoutes.doctorLogin);
                    }
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: 'reception',
                      child: Row(
                        children: [
                          Icon(Icons.desk_rounded, color: AppColors.primaryTeal, size: 20),
                          SizedBox(width: 10),
                          Text('Reception Desk'),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'doctor',
                      child: Row(
                        children: [
                          Icon(Icons.medical_services_outlined, color: AppColors.primaryTeal, size: 20),
                          SizedBox(width: 10),
                          Text('Doctor Portal'),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  void _goToDashboard(BuildContext context, ClinicRepository repo) {
    switch (repo.currentRole) {
      case UserRole.patient:
        Navigator.pushNamed(context, AppRoutes.patientDashboard);
        break;
      case UserRole.reception:
        Navigator.pushNamed(context, AppRoutes.receptionWorkspace);
        break;
      case UserRole.doctor:
        Navigator.pushNamed(context, AppRoutes.doctorWorkspace);
        break;
      default:
        break;
    }
  }

  Widget _buildHero(BuildContext context, ClinicRepository repo, bool isDesktop) {
    final heroTextContent = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.tealSurface,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            'Outpatient Care, Built Around Your Time',
            style: AppTypography.captionMedium.copyWith(
              color: AppColors.primaryTeal,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'Plan your clinic visit around your day.',
          style: (isDesktop ? AppTypography.heading1.copyWith(fontSize: 42, height: 1.15) : AppTypography.heading1),
        ),
        const SizedBox(height: 16),
        Text(
          'Clear consultation windows, live wait-time updates, and post-visit doctor instructions without crowded waiting rooms.',
          style: AppTypography.bodyMedium.copyWith(
            color: AppColors.mutedInk,
            fontSize: isDesktop ? 18 : 15,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 28),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilledButton.icon(
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 18),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.calendar_today_rounded, size: 20),
              label: const Text(
                'Book an appointment',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              onPressed: () {
                if (!repo.isAuthenticated) {
                  Navigator.pushNamed(
                    context,
                    AppRoutes.patientLogin,
                    arguments: {'destination': AppRoutes.patientBooking},
                  );
                } else if (repo.currentRole == UserRole.patient) {
                  Navigator.pushNamed(context, AppRoutes.patientBooking);
                } else {
                  _goToDashboard(context, repo);
                }
              },
            ),
            if (!repo.isAuthenticated)
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () => Navigator.pushNamed(context, AppRoutes.patientRegister),
                child: const Text('Create patient account'),
              ),
          ],
        ),
      ],
    );

    final heroIllustration = Container(
      alignment: Alignment.center,
      padding: const EdgeInsets.all(16),
      child: IsometricClinicIllustration(
        width: isDesktop ? 460 : 320,
        height: isDesktop ? 300 : 210,
        compact: !isDesktop,
      ),
    );

    if (isDesktop) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 40),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(flex: 6, child: heroTextContent),
            const SizedBox(width: 32),
            Expanded(flex: 5, child: heroIllustration),
          ],
        ),
      );
    } else {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Column(
          children: [
            heroIllustration,
            const SizedBox(height: 16),
            heroTextContent,
          ],
        ),
      );
    }
  }

  Widget _buildThreeSteps(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24),
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A152B3C),
            blurRadius: 16,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'How your care journey works',
            style: AppTypography.heading2,
          ),
          const SizedBox(height: 8),
          Text(
            'Three steps designed to respect your schedule from booking to recovery.',
            style: AppTypography.bodySmall.copyWith(color: AppColors.mutedInk),
          ),
          const SizedBox(height: 28),
          LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 700;
              final steps = [
                _buildStepItem(
                  number: '1',
                  icon: Icons.event_available_rounded,
                  title: 'Choose a slot',
                  description:
                      'Select your preferred morning or afternoon consultation time with Dr Meera, with an optional deadline for when you must leave.',
                ),
                _buildStepItem(
                  number: '2',
                  icon: Icons.access_time_rounded,
                  title: 'Track your visit',
                  description:
                      'See live arrival guidance and estimated consultation times. If emergency delays happen, get clear conflicts and 1-tap rebooking.',
                ),
                _buildStepItem(
                  number: '3',
                  icon: Icons.assignment_turned_in_outlined,
                  title: 'Review instructions',
                  description:
                      'Doctor-approved prescriptions, follow-up instructions, and care guidance released directly to your personal visit tracker.',
                ),
              ];

              if (isWide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: steps[0]),
                    const SizedBox(width: 24),
                    Expanded(child: steps[1]),
                    const SizedBox(width: 24),
                    Expanded(child: steps[2]),
                  ],
                );
              } else {
                return Column(
                  children: [
                    steps[0],
                    const Divider(height: 36),
                    steps[1],
                    const Divider(height: 36),
                    steps[2],
                  ],
                );
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildStepItem({
    required String number,
    required IconData icon,
    required String title,
    required String description,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.primaryTeal,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                number,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Icon(icon, color: AppColors.primaryTeal, size: 24),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          title,
          style: AppTypography.heading3.copyWith(fontSize: 17),
        ),
        const SizedBox(height: 8),
        Text(
          description,
          style: AppTypography.bodySmall.copyWith(
            color: AppColors.mutedInk,
            height: 1.45,
          ),
        ),
      ],
    );
  }

  Widget _buildFooter(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.cardBorder)),
      ),
      child: const Wrap(
        alignment: WrapAlignment.spaceBetween,
        runSpacing: 8,
        children: [
          Text(
            'Apollo Clinic • Outpatient Scheduling System',
            style: AppTypography.captionMedium,
          ),
          Text(
            'Milestone 1 • Built with Flutter & Dart',
            style: AppTypography.captionMedium,
          ),
        ],
      ),
    );
  }
}
