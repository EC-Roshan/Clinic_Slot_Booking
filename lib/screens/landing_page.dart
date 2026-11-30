import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/auth_user.dart';
import '../models/slot.dart';
import '../services/clinic_repository.dart';
import '../services/clinic_scope.dart';
import '../theme/app_theme.dart';
import '../widgets/isometric_clinic_illustration.dart';
import '../router/app_router.dart';

class LandingPage extends StatefulWidget {
  const LandingPage({super.key});

  @override
  State<LandingPage> createState() => _LandingPageState();
}

class _LandingPageState extends State<LandingPage> {
  DateTime? _finderDate;
  String? _selectedClinicianId;
  Slot? _nextSlot;
  bool _isLoadingSlot = false;

  @override
  void initState() {
    super.initState();
    _finderDate = DateTime.now();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_nextSlot == null && !_isLoadingSlot) {
      _loadNextSlot();
    }
  }

  Future<void> _loadNextSlot() async {
    setState(() => _isLoadingSlot = true);
    final repo = ClinicScope.of(context);
    final slot = await repo.getNextAvailableSlot();
    if (mounted) {
      setState(() {
        _nextSlot = slot;
        _isLoadingSlot = false;
      });
    }
  }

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
              _buildAppointmentFinder(context, repo, isDesktop),
              const SizedBox(height: 32),
              _buildCliniciansSection(context, repo, isDesktop),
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
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (repo.isAuthenticated) ...[
                Text(
                  '${repo.currentUser!.displayName} (${repo.currentUser!.role.name})',
                  style: AppTypography.captionMedium.copyWith(color: AppColors.mutedInk),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () => _goToDashboard(context, repo),
                  child: const Text('My Workspace'),
                ),
                const SizedBox(width: 4),
                TextButton(
                  onPressed: () => repo.signOut(),
                  child: const Text('Sign out'),
                ),
              ] else ...[
                FilledButton.tonal(
                  onPressed: () => Navigator.pushNamed(context, AppRoutes.patientLogin),
                  child: const Text('Patient sign in'),
                ),
                const SizedBox(width: 4),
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
              onPressed: () => _handleBookingNavigation(context, repo),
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

  void _handleBookingNavigation(BuildContext context, ClinicRepository repo) {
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
  }

  // --- Compact Appointment Finder ---
  Widget _buildAppointmentFinder(BuildContext context, ClinicRepository repo, bool isDesktop) {
    final dateFormat = DateFormat('EEE, MMM d');
    final selectedDateStr = dateFormat.format(_finderDate ?? DateTime.now());

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.primaryTeal.withValues(alpha: 0.2), width: 1.5),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A006B63),
            blurRadius: 16,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.search_rounded, color: AppColors.primaryTeal, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Find an available consultation slot',
                  style: AppTypography.heading3.copyWith(color: AppColors.inkBlue),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 16,
            runSpacing: 16,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              // Clinician selector
              Container(
                constraints: const BoxConstraints(maxWidth: 240),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.warmWhite,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.cardBorder),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.person_pin, size: 18, color: AppColors.primaryTeal),
                    const SizedBox(width: 8),
                    Flexible(
                      child: DropdownButton<String>(
                        isDense: true,
                        isExpanded: true,
                        value: _selectedClinicianId ?? repo.clinicianId,
                        underline: const SizedBox.shrink(),
                        items: [
                          DropdownMenuItem(
                            value: repo.clinicianId,
                            child: Text(
                              '${repo.clinicianName} (General Physician)',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _selectedClinicianId = v);
                        },
                      ),
                    ),
                  ],
                ),
              ),

              // Date picker button
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.event, size: 18, color: AppColors.primaryTeal),
                label: Text(selectedDateStr),
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _finderDate ?? DateTime.now(),
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 14)),
                  );
                  if (picked != null) {
                    setState(() => _finderDate = picked);
                  }
                },
              ),

              // Action button: See available times
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.access_time_rounded, size: 18),
                label: const Text('See available times'),
                onPressed: () => _handleBookingNavigation(context, repo),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // --- Clinicians Section Populated from Actual Schedule ---
  Widget _buildCliniciansSection(BuildContext context, ClinicRepository repo, bool isDesktop) {
    final timeFormat = DateFormat('hh:mm a');
    final dateFormat = DateFormat('EEE, MMM d');

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24),
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              const Text(
                'Available Clinicians Today',
                style: AppTypography.heading2,
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.tealSurface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'Active Schedule',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primaryTeal),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: AppColors.cardBorder),
            ),
            color: AppColors.warmWhite,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final isNarrow = constraints.maxWidth < 460;
                  if (isNarrow) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: AppColors.tealSurface,
                                shape: BoxShape.circle,
                                border: Border.all(color: AppColors.primaryTeal, width: 1.5),
                              ),
                              child: const Icon(Icons.medical_services_rounded, color: AppColors.primaryTeal, size: 24),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    repo.clinicianName,
                                    style: AppTypography.heading3.copyWith(fontSize: 16),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'General Outpatient Physician • MBBS, MD',
                                    style: AppTypography.captionMedium.copyWith(color: AppColors.mutedInk),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            const Icon(Icons.schedule_rounded, size: 14, color: AppColors.primaryTeal),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                _nextSlot != null
                                    ? 'Next: ${dateFormat.format(_nextSlot!.startsAt)} at ${timeFormat.format(_nextSlot!.startsAt)}'
                                    : 'Next available: 09:30 AM today',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.primaryTeal,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: () => _handleBookingNavigation(context, repo),
                          child: const Text('Book visit'),
                        ),
                      ],
                    );
                  }

                  return Row(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: AppColors.tealSurface,
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.primaryTeal, width: 1.5),
                        ),
                        child: const Icon(Icons.medical_services_rounded, color: AppColors.primaryTeal, size: 28),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              repo.clinicianName,
                              style: AppTypography.heading3.copyWith(fontSize: 17),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'General Outpatient Physician • MBBS, MD',
                              style: AppTypography.bodySmall.copyWith(color: AppColors.mutedInk),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                const Icon(Icons.schedule_rounded, size: 14, color: AppColors.primaryTeal),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: _isLoadingSlot
                                      ? const Text('Checking availability...', style: TextStyle(fontSize: 12))
                                      : Text(
                                          _nextSlot != null
                                              ? 'Next available: ${dateFormat.format(_nextSlot!.startsAt)} at ${timeFormat.format(_nextSlot!.startsAt)}'
                                              : 'Next available: 09:30 AM today',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.primaryTeal,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      FilledButton(
                        onPressed: () => _handleBookingNavigation(context, repo),
                        child: const Text('Book visit'),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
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
