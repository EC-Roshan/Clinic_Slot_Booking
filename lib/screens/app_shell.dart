import 'package:flutter/material.dart';
import '../services/clinic_repository.dart';
import '../theme/app_theme.dart';
import 'booking_screen.dart';
import 'clinician_workspace.dart';
import 'my_visit_screen.dart';
import 'reception_workspace.dart';
import 'sign_in_screen.dart';

class AppShell extends StatefulWidget {
  final ClinicRepository repository;

  const AppShell({super.key, required this.repository});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _selectedWorkspace = 0; // 0: Patient, 1: Reception, 2: Clinician
  bool _forceShowBooking = false; // When patient wants to book another visit

  @override
  void initState() {
    super.initState();
    // Default to Roshan if no patient active
    if (widget.repository.currentPatient == null) {
      widget.repository.signIn(ClinicRepository.roshan);
    }
  }

  void _showProfileSwitchModal() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surfaceWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Switch Active Patient Profile',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.inkBlue),
              ),
              const SizedBox(height: 4),
              const Text(
                'Reviewer shortcut to test competing booking and deadline scenarios.',
                style: TextStyle(fontSize: 12, color: AppColors.inkMuted),
              ),
              const SizedBox(height: AppSpacing.md),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: AppColors.deepTealLight,
                  child: Text('RM', style: TextStyle(color: AppColors.deepTeal, fontWeight: FontWeight.bold)),
                ),
                title: const Text('Roshan Maddeshiya', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text('10:30 booking · 11:30 presentation leave-by deadline', style: TextStyle(fontSize: 11)),
                onTap: () {
                  widget.repository.signIn(ClinicRepository.roshan);
                  setState(() => _forceShowBooking = false);
                  Navigator.pop(ctx);
                },
              ),
              const Divider(),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: AppColors.surfaceBorderSubtle,
                  child: Text('AK', style: TextStyle(color: AppColors.inkMuted, fontWeight: FontWeight.bold)),
                ),
                title: const Text('Aman Kumar', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text('Competing patient for race/collision verification', style: TextStyle(fontSize: 11)),
                onTap: () {
                  widget.repository.signIn(ClinicRepository.aman);
                  setState(() => _forceShowBooking = false);
                  Navigator.pop(ctx);
                },
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = widget.repository;
    final patient = repo.currentPatient;
    final isWideScreen = MediaQuery.of(context).size.width >= 720;

    // Check if active patient has a visit
    final activeVisit = patient != null ? repo.getActiveVisitForPatient(patient.id) : null;

    Widget patientBody;
    if (patient == null) {
      patientBody = SignInScreen(
        repository: repo,
        onSignedIn: () => setState(() {}),
      );
    } else if (activeVisit != null && !_forceShowBooking) {
      patientBody = MyVisitScreen(
        visit: activeVisit,
        repository: repo,
        onFindAnotherTime: () {
          setState(() => _forceShowBooking = true);
        },
        onSignOut: () {
          repo.signOut();
          setState(() {});
        },
      );
    } else {
      patientBody = BookingScreen(
        repository: repo,
        onBookingConfirmed: (visit) {
          setState(() => _forceShowBooking = false);
        },
      );
    }

    final workspaces = [
      patientBody,
      ReceptionWorkspace(repository: repo),
      ClinicianWorkspace(repository: repo),
    ];

    return Scaffold(
      backgroundColor: AppColors.surfaceSubtle,
      // Top Unified Banner with Workspace Title and Profile Quick Switch
      appBar: AppBar(
        titleSpacing: AppSpacing.xs,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AppColors.deepTeal,
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Icon(Icons.local_hospital_rounded, size: 14, color: Colors.white),
            ),
            const SizedBox(width: 6),
            const Flexible(
              child: Text(
                'Apollo Clinic',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.inkBlue),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          // Profile Pill with switcher
          InkWell(
            onTap: _showProfileSwitchModal,
            borderRadius: BorderRadius.circular(20),
            child: Container(
              margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.surfaceWhite,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.surfaceBorder),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleAvatar(
                    radius: 10,
                    backgroundColor: AppColors.deepTealLight,
                    child: Text(
                      patient != null && patient.fullName.isNotEmpty ? patient.fullName[0] : '?',
                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.deepTeal),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    patient != null ? patient.fullName.split(' ').first : 'Sign In',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.inkBlue),
                  ),
                  const Icon(Icons.arrow_drop_down, size: 14, color: AppColors.inkLight),
                ],
              ),
            ),
          ),
          if (_selectedWorkspace == 0 && activeVisit != null && !_forceShowBooking)
            IconButton(
              tooltip: 'Book Another',
              onPressed: () => setState(() => _forceShowBooking = true),
              icon: const Icon(Icons.add_circle_outline_rounded, size: 20, color: AppColors.deepTeal),
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: isWideScreen
          ? Row(
              children: [
                // Navigation Rail for Wide Screens / Desktop
                NavigationRail(
                  selectedIndex: _selectedWorkspace,
                  onDestinationSelected: (index) {
                    setState(() => _selectedWorkspace = index);
                  },
                  labelType: NavigationRailLabelType.all,
                  backgroundColor: AppColors.surfaceWhite,
                  selectedIconTheme: const IconThemeData(color: AppColors.deepTeal),
                  selectedLabelTextStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.deepTeal,
                  ),
                  unselectedLabelTextStyle: const TextStyle(
                    fontSize: 12,
                    color: AppColors.inkMuted,
                  ),
                  destinations: const [
                    NavigationRailDestination(
                      icon: Icon(Icons.event_available_outlined),
                      selectedIcon: Icon(Icons.event_available_rounded),
                      label: Text('Patient'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.how_to_reg_outlined),
                      selectedIcon: Icon(Icons.how_to_reg_rounded),
                      label: Text('Reception'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.medical_services_outlined),
                      selectedIcon: Icon(Icons.medical_services_rounded),
                      label: Text('Clinician'),
                    ),
                  ],
                ),
                const VerticalDivider(width: 1, thickness: 1, color: AppColors.surfaceBorder),
                // Main Workspace Page
                Expanded(child: workspaces[_selectedWorkspace]),
              ],
            )
          : workspaces[_selectedWorkspace],
      // Bottom Navigation Bar for Mobile Phones (< 720px)
      bottomNavigationBar: isWideScreen
          ? null
          : NavigationBar(
              selectedIndex: _selectedWorkspace,
              onDestinationSelected: (index) {
                setState(() => _selectedWorkspace = index);
              },
              backgroundColor: AppColors.surfaceWhite,
              indicatorColor: AppColors.deepTealLight,
              destinations: const [
                NavigationDestination(
                  key: Key('nav_patient'),
                  icon: Icon(Icons.event_available_outlined),
                  selectedIcon: Icon(Icons.event_available_rounded, color: AppColors.deepTeal),
                  label: 'Patient',
                ),
                NavigationDestination(
                  key: Key('nav_reception'),
                  icon: Icon(Icons.how_to_reg_outlined),
                  selectedIcon: Icon(Icons.how_to_reg_rounded, color: AppColors.deepTeal),
                  label: 'Reception',
                ),
                NavigationDestination(
                  key: Key('nav_clinician'),
                  icon: Icon(Icons.medical_services_outlined),
                  selectedIcon: Icon(Icons.medical_services_rounded, color: AppColors.deepTeal),
                  label: 'Clinician',
                ),
              ],
            ),
    );
  }
}
