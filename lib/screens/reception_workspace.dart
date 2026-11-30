import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../models/auth_user.dart';
import '../models/slot.dart';
import '../models/visit.dart';
import '../services/clinic_repository.dart';
import '../theme/app_theme.dart';

class ReceptionWorkspace extends StatefulWidget {
  final ClinicRepository repository;

  const ReceptionWorkspace({super.key, required this.repository});

  @override
  State<ReceptionWorkspace> createState() => _ReceptionWorkspaceState();
}

class _ReceptionWorkspaceState extends State<ReceptionWorkspace> {
  static const _uuid = Uuid();
  int _selectedFilterTab = 0; // 0: All, 1: Scheduled, 2: Waiting, 3: In consultation, 4: Completed
  String _searchQuery = '';
  final _searchController = TextEditingController();

  DateTime _toIst(DateTime utcTime) {
    return utcTime.add(const Duration(hours: 5, minutes: 30));
  }

  String _formatTime(DateTime utcTime) {
    return DateFormat('hh:mm a').format(_toIst(utcTime));
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showAddWalkInDialog(BuildContext context, ClinicRepository repo) async {
    final accounts = repo.allAccounts.where((a) => a.role == UserRole.patient).toList();
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();

    String? selectedPatientId;
    bool isCreatingNew = false;
    Slot? nextAvailableSlot;
    bool isLoadingSlot = true;

    // Fetch next available slot
    nextAvailableSlot = await repo.getNextAvailableSlot();
    isLoadingSlot = false;

    if (!context.mounted) return;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            // Check if selected patient already has a booking today
            Visit? existingTodayBooking;
            if (selectedPatientId != null) {
              existingTodayBooking = repo.allVisits.where((v) =>
                  v.patientId == selectedPatientId &&
                  v.status == VisitStatus.booked).firstOrNull;
            }

            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: const Row(
                children: [
                  Icon(Icons.person_add_alt_1, color: AppColors.primaryTeal),
                  SizedBox(width: 8),
                  Text('Add Walk-in Patient', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
                ],
              ),
              content: SizedBox(
                width: 500,
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Route walk-ins into the authoritative clinic slot inventory. Confirming a walk-in will never displace scheduled patients.',
                        style: TextStyle(fontSize: 12, color: AppColors.inkMuted),
                      ),
                      const SizedBox(height: 16),

                      // Toggle: Existing Patient vs New Walk-in Profile
                      Row(
                        children: [
                          ChoiceChip(
                            label: const Text('Existing Patient'),
                            selected: !isCreatingNew,
                            onSelected: (val) {
                              if (val) setDialogState(() => isCreatingNew = false);
                            },
                          ),
                          const SizedBox(width: 8),
                          ChoiceChip(
                            label: const Text('+ New Walk-in Profile'),
                            selected: isCreatingNew,
                            onSelected: (val) {
                              if (val) {
                                setDialogState(() {
                                  isCreatingNew = true;
                                  selectedPatientId = null;
                                });
                              }
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      if (!isCreatingNew) ...[
                        const Text('Select Registered Patient:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<String>(
                          initialValue: selectedPatientId,
                          hint: const Text('Choose patient...'),
                          isExpanded: true,
                          decoration: InputDecoration(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          items: accounts.map((p) => DropdownMenuItem(
                            value: p.id,
                            child: Text('${p.displayName} (${p.email})'),
                          )).toList(),
                          onChanged: (val) {
                            setDialogState(() => selectedPatientId = val);
                          },
                        ),
                      ] else ...[
                        TextField(
                          controller: nameCtrl,
                          decoration: const InputDecoration(labelText: 'Patient Full Name *', hintText: 'e.g. Anita Sharma'),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: emailCtrl,
                          decoration: const InputDecoration(labelText: 'Email Address *', hintText: 'e.g. anita@example.com'),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: phoneCtrl,
                          decoration: const InputDecoration(labelText: 'Phone Number (optional)', hintText: 'e.g. +91 98765 43210'),
                        ),
                      ],

                      const SizedBox(height: 16),

                      // Surface existing booking if present!
                      if (existingTodayBooking != null) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.amberSurface,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.amberBorder),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Row(
                                children: [
                                  Icon(Icons.info_outline, size: 18, color: AppColors.amberDark),
                                  SizedBox(width: 6),
                                  Text('Existing Booking Found', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.amberDark)),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Patient already has an active appointment scheduled today with ${repo.clinicianName}. Check in their existing booking instead of creating a duplicate.',
                                style: const TextStyle(fontSize: 12, color: AppColors.amberDark),
                              ),
                              const SizedBox(height: 8),
                              FilledButton.icon(
                                style: FilledButton.styleFrom(backgroundColor: AppColors.amberDark),
                                icon: const Icon(Icons.check, size: 16),
                                label: const Text('Check In Existing Booking'),
                                onPressed: () {
                                  repo.checkInPatient(existingTodayBooking!.id);
                                  Navigator.pop(ctx);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('Existing appointment for ${existingTodayBooking.patientName} checked in.'),
                                      backgroundColor: AppColors.greenSuccess,
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],

                      // Available Slot Guidance
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.tealSurface,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Clinician: ${repo.clinicianName}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.primaryTeal)),
                            const SizedBox(height: 2),
                            if (isLoadingSlot)
                              const Text('Checking real-time slot inventory...', style: TextStyle(fontSize: 12))
                            else if (nextAvailableSlot != null)
                              Text(
                                'Next Available Slot: ${_formatTime(nextAvailableSlot.startsAt)} (Today)',
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF047857)),
                              )
                            else
                              const Text(
                                'Schedule is full. No walk-in slots available today.',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.red),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
                if (existingTodayBooking == null && nextAvailableSlot != null)
                  FilledButton(
                    onPressed: () async {
                      String patId;
                      if (!isCreatingNew) {
                        if (selectedPatientId == null) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Please select an existing patient.')),
                          );
                          return;
                        }
                        patId = selectedPatientId!;
                      } else {
                        final n = nameCtrl.text.trim();
                        final e = emailCtrl.text.trim();
                        if (n.isEmpty || e.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Please enter patient name and email.')),
                          );
                          return;
                        }
                        // Create patient profile in repo
                        patId = _uuid.v4();
                        final res = repo.registerPatient(
                          fullName: n,
                          email: e,
                          password: 'WalkIn#2026',
                          phone: phoneCtrl.text.trim(),
                        );
                        if (!res.success && res.user == null) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(res.message)),
                          );
                          return;
                        }
                        patId = res.user?.id ?? patId;
                      }

                      // Book the slot
                      final bResult = await repo.bookAppointment(
                        slotId: nextAvailableSlot!.id,
                        patientId: patId,
                      );

                      if (!bResult.success || bResult.visit == null) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(bResult.message)),
                          );
                        }
                        return;
                      }

                      // Check patient in immediately
                      repo.checkInPatient(bResult.visit!.id);

                      if (context.mounted) {
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Walk-in patient confirmed for ${_formatTime(nextAvailableSlot!.startsAt)} and checked in.'),
                            backgroundColor: AppColors.greenSuccess,
                          ),
                        );
                      }
                    },
                    child: const Text('Confirm Walk-In & Check In'),
                  ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.repository,
      builder: (context, _) {
        final repo = widget.repository;
        final allVisits = repo.allVisits;
        final isDesktop = MediaQuery.of(context).size.width >= 960;

        final scheduled = allVisits.where((v) => v.status == VisitStatus.booked).toList();
        final waiting = allVisits.where((v) => v.status == VisitStatus.checkedIn).toList();
        final inConsultation = allVisits.where((v) => v.status == VisitStatus.inConsultation).toList();
        final completed = allVisits.where((v) => v.status == VisitStatus.completed).toList();

        // Apply tab filter & search query
        List<Visit> displayedVisits;
        switch (_selectedFilterTab) {
          case 1:
            displayedVisits = scheduled;
            break;
          case 2:
            displayedVisits = waiting;
            break;
          case 3:
            displayedVisits = inConsultation;
            break;
          case 4:
            displayedVisits = completed;
            break;
          case 0:
          default:
            displayedVisits = allVisits;
            break;
        }

        if (_searchQuery.trim().isNotEmpty) {
          final query = _searchQuery.trim().toLowerCase();
          displayedVisits = displayedVisits.where((v) =>
              v.patientName.toLowerCase().contains(query) ||
              v.patientEmail.toLowerCase().contains(query)).toList();
        }

        final controlsWidget = _buildQueueControlStation(repo);
        final queueListWidget = _buildQueueListView(repo, displayedVisits, allVisits, scheduled, waiting, inConsultation, completed);

        return Scaffold(
          backgroundColor: AppColors.surfaceSubtle,
          appBar: AppBar(
            title: const Text('Reception Queue Station'),
            actions: [
              FilledButton.icon(
                key: const Key('add_walk_in_button'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primaryTeal,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                ),
                icon: const Icon(Icons.person_add_alt_1, size: 18),
                label: const Text('+ Add walk-in'),
                onPressed: () => _showAddWalkInDialog(context, repo),
              ),
              const SizedBox(width: 16),
            ],
          ),
          body: isDesktop
              ? Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Desktop Left Column: Queue Controls, Delay, Schedule overview
                      Expanded(
                        flex: 2,
                        child: SingleChildScrollView(
                          child: controlsWidget,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      // Desktop Right Column: Queue Patients, Search, Filter Tabs
                      Expanded(
                        flex: 3,
                        child: SingleChildScrollView(
                          child: queueListWidget,
                        ),
                      ),
                    ],
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 880),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          controlsWidget,
                          const SizedBox(height: AppSpacing.md),
                          queueListWidget,
                        ],
                      ),
                    ),
                  ),
                ),
        );
      },
    );
  }

  Widget _buildQueueControlStation(ClinicRepository repo) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.tune_rounded, size: 20, color: AppColors.deepTeal),
                  SizedBox(width: 8),
                  Text(
                    'Operational Controls',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.inkBlue),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: repo.isQueuePaused ? AppColors.amberSurface : AppColors.greenSurface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: repo.isQueuePaused ? AppColors.amberBorder : AppColors.greenBorder,
                  ),
                ),
                child: Text(
                  repo.isQueuePaused ? 'Queue Paused' : 'Queue Active',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: repo.isQueuePaused ? AppColors.amberDark : AppColors.greenSuccess,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Adjust clinic-wide delay to broadcast live timing updates to waiting patients in real-time.',
            style: TextStyle(fontSize: 12, color: AppColors.inkMuted),
          ),
          const SizedBox(height: AppSpacing.sm),

          // Delay adjustment preset pills
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _DelayChip(label: 'On Schedule (+0m)', minutes: 0, currentDelay: repo.queueDelayMinutes, onSelected: repo.setQueueDelay),
              _DelayChip(label: '+10 min', minutes: 10, currentDelay: repo.queueDelayMinutes, onSelected: repo.setQueueDelay),
              _DelayChip(label: '+15 min', minutes: 15, currentDelay: repo.queueDelayMinutes, onSelected: repo.setQueueDelay),
              _DelayChip(label: '+30 min', minutes: 30, currentDelay: repo.queueDelayMinutes, onSelected: repo.setQueueDelay),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),

          // Pause / Resume Control
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              if (!repo.isQueuePaused)
                OutlinedButton.icon(
                  key: const Key('pause_queue_button'),
                  onPressed: () {
                    repo.pauseQueue();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Queue paused. Patient screens display Timing Pending.'),
                        backgroundColor: AppColors.amberDark,
                      ),
                    );
                  },
                  icon: const Icon(Icons.pause_circle_outline, size: 18, color: AppColors.amberWarning),
                  label: const Text('Pause (Unknown restart)', style: TextStyle(color: AppColors.amberDark)),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.amberBorder),
                    backgroundColor: AppColors.amberSurface,
                  ),
                )
              else
                FilledButton.icon(
                  key: const Key('resume_queue_button'),
                  onPressed: () {
                    repo.resumeQueue();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Queue resumed. Timing estimates restored.'),
                        backgroundColor: AppColors.deepTeal,
                      ),
                    );
                  },
                  icon: const Icon(Icons.play_circle_fill, size: 18),
                  label: const Text('Resume Queue'),
                  style: FilledButton.styleFrom(backgroundColor: AppColors.deepTeal),
                ),
              Text(
                'Active: +${repo.queueDelayMinutes}m',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: repo.queueDelayMinutes > 0 ? AppColors.amberDark : AppColors.inkMuted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildQueueListView(
    ClinicRepository repo,
    List<Visit> displayedVisits,
    List<Visit> allVisits,
    List<Visit> scheduled,
    List<Visit> waiting,
    List<Visit> inConsultation,
    List<Visit> completed,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 2. Patient Search Bar
        TextField(
          controller: _searchController,
          decoration: InputDecoration(
            hintText: 'Search patients by name or email...',
            prefixIcon: const Icon(Icons.search, color: AppColors.primaryTeal),
            suffixIcon: _searchQuery.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear, size: 18),
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _searchQuery = '');
                    },
                  )
                : null,
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: AppColors.cardBorder),
            ),
          ),
          onChanged: (val) => setState(() => _searchQuery = val),
        ),

        const SizedBox(height: AppSpacing.md),

        // 3. Queue Filter Tabs with Real Record Counts
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildFilterTab(0, 'All Today', allVisits.length),
                _buildFilterTab(1, 'Scheduled', scheduled.length),
                _buildFilterTab(2, 'Waiting', waiting.length),
                _buildFilterTab(3, 'In Consultation', inConsultation.length),
                _buildFilterTab(4, 'Completed', completed.length),
              ],
            ),
          ),
        ),

        const SizedBox(height: AppSpacing.md),

        // 4. Queue List View
        if (displayedVisits.isEmpty)
          Container(
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Center(
              child: Column(
                children: [
                  const Icon(Icons.inbox_outlined, size: 36, color: AppColors.mutedInk),
                  const SizedBox(height: 8),
                  Text(
                    _searchQuery.isNotEmpty
                        ? 'No patients matching "$_searchQuery"'
                        : 'No appointments in this queue category',
                    style: const TextStyle(fontSize: 14, color: AppColors.mutedInk),
                  ),
                ],
              ),
            ),
          )
        else
          ...displayedVisits.map((visit) {
            final slot = repo.findSlot(visit.slotId);
            final timeStr = slot != null ? _formatTime(slot.startsAt) : '10:45 AM';

            return _ReceptionVisitRow(
              visit: visit,
              repository: repo,
              bookedTime: timeStr,
              onCheckIn: () {
                repo.checkInPatient(visit.id);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('${visit.patientName} checked in. Moved to waiting queue.'),
                    backgroundColor: AppColors.greenSuccess,
                  ),
                );
              },
            );
          }),
      ],
    );
  }

  Widget _buildFilterTab(int index, String label, int count) {
    final isSelected = _selectedFilterTab == index;
    return InkWell(
      onTap: () => setState(() => _selectedFilterTab = index),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        margin: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.tealSurface : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? AppColors.primaryTeal : AppColors.mutedInk,
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: isSelected ? AppColors.primaryTeal : Colors.grey.shade200,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: isSelected ? Colors.white : AppColors.mutedInk,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DelayChip extends StatelessWidget {
  final String label;
  final int minutes;
  final int currentDelay;
  final ValueChanged<int> onSelected;

  const _DelayChip({
    required this.label,
    required this.minutes,
    required this.currentDelay,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final isSelected = currentDelay == minutes;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => onSelected(minutes),
      selectedColor: AppColors.tealSurface,
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: isSelected ? FontWeight.w700 : FontWeight.normal,
        color: isSelected ? AppColors.primaryTeal : AppColors.inkBlue,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: isSelected ? AppColors.deepTeal : AppColors.surfaceBorder),
      ),
    );
  }
}

class _ReceptionVisitRow extends StatelessWidget {
  final Visit visit;
  final ClinicRepository repository;
  final String bookedTime;
  final VoidCallback onCheckIn;

  const _ReceptionVisitRow({
    required this.visit,
    required this.repository,
    required this.bookedTime,
    required this.onCheckIn,
  });

  String _formatWaitingGuidance() {
    if (visit.checkedInAt == null) return '';
    final arrTime = DateFormat('hh:mm a').format(visit.checkedInAt!.add(const Duration(hours: 5, minutes: 30)));

    // Milestone 4: Refresh elapsed duration and stop counting when consultation starts!
    final end = visit.consultationStartedAt ?? repository.clock();
    final elapsedMinutes = end.difference(visit.checkedInAt!).inMinutes;
    final waitText = elapsedMinutes <= 0 ? 'Just arrived' : 'Waiting $elapsedMinutes min';

    if (visit.status == VisitStatus.inConsultation) {
      return 'Arrived $arrTime · Waited $elapsedMinutes min (In room)';
    } else if (visit.status == VisitStatus.completed) {
      return 'Arrived $arrTime · Waited $elapsedMinutes min';
    }
    return 'Arrived $arrTime · $waitText';
  }

  @override
  Widget build(BuildContext context) {
    Color statusBg;
    Color statusText;
    String statusLabel;

    switch (visit.status) {
      case VisitStatus.booked:
        statusBg = AppColors.tealSurface;
        statusText = AppColors.primaryTeal;
        statusLabel = 'Booked';
        break;
      case VisitStatus.checkedIn:
        statusBg = const Color(0xFFFEF3C7);
        statusText = const Color(0xFFB45309);
        statusLabel = 'Waiting';
        break;
      case VisitStatus.inConsultation:
        statusBg = const Color(0xFFE0E7FF);
        statusText = const Color(0xFF4338CA);
        statusLabel = 'In Room';
        break;
      case VisitStatus.completed:
        statusBg = const Color(0xFFDCFCE7);
        statusText = const Color(0xFF15803D);
        statusLabel = 'Completed';
        break;
      default:
        statusBg = Colors.grey.shade100;
        statusText = Colors.grey.shade700;
        statusLabel = visit.status.name;
        break;
    }

    final waitGuidance = _formatWaitingGuidance();

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.warmWhite,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.person_outline, size: 20, color: AppColors.primaryTeal),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  visit.patientName,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.inkBlue),
                ),
                const SizedBox(height: 2),
                Wrap(
                  spacing: 12,
                  children: [
                    Text('Booked: $bookedTime', style: const TextStyle(fontSize: 12, color: AppColors.inkMuted)),
                    if (waitGuidance.isNotEmpty)
                      Text(waitGuidance, style: const TextStyle(fontSize: 12, color: Color(0xFF047857), fontWeight: FontWeight.w600)),
                  ],
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: statusBg,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              statusLabel,
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: statusText),
            ),
          ),
          const SizedBox(width: 12),
          if (visit.status == VisitStatus.booked)
            FilledButton(
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                backgroundColor: AppColors.primaryTeal,
              ),
              onPressed: onCheckIn,
              child: const Text('Check In', style: TextStyle(fontSize: 12)),
            )
          else if (visit.status == VisitStatus.checkedIn)
            const Text('Awaiting Dr', style: TextStyle(fontSize: 12, color: AppColors.inkMuted, fontStyle: FontStyle.italic))
          else if (visit.status == VisitStatus.inConsultation)
            const Text('In Room', style: TextStyle(fontSize: 12, color: Color(0xFF4338CA), fontWeight: FontWeight.w600))
          else if (visit.status == VisitStatus.completed)
            const Icon(Icons.check_circle_rounded, color: Color(0xFF15803D), size: 20),
        ],
      ),
    );
  }
}
