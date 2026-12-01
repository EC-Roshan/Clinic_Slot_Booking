import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../models/auth_user.dart';
import '../models/deposit.dart';
import '../models/diagnostic.dart';
import '../models/preparation.dart';
import '../models/slot.dart';
import '../models/visit.dart';
import '../models/visit_type.dart';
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
  int _selectedFilterTab = 0; // 0: All, 1: Scheduled, 2: Waiting, 3: In consultation, 4: Completed, 5: Prep Help, 6: Diagnostics, 7: Audit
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

  // --- Add Walk-in Modal ---
  void _showAddWalkInDialog(BuildContext context, ClinicRepository repo) async {
    final accounts = repo.allAccounts.where((a) => a.role == UserRole.patient).toList();
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();

    String? selectedPatientId;
    bool isCreatingNew = false;
    Slot? nextAvailableSlot;
    bool isLoadingSlot = true;

    nextAvailableSlot = await repo.getNextAvailableSlot();
    isLoadingSlot = false;

    if (!context.mounted) return;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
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
                            label: const Text('New Walk-in Profile'),
                            selected: isCreatingNew,
                            onSelected: (val) {
                              if (val) setDialogState(() => isCreatingNew = true);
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
                          decoration: InputDecoration(
                            labelText: 'Full Name *',
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: emailCtrl,
                          decoration: InputDecoration(
                            labelText: 'Email Address *',
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: phoneCtrl,
                          decoration: InputDecoration(
                            labelText: 'Phone Number (optional)',
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      if (existingTodayBooking != null) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF3C7),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFF59E0B)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Row(
                                children: [
                                  Icon(Icons.info_outline, color: Color(0xFFD97706), size: 18),
                                  SizedBox(width: 8),
                                  Text(
                                    'Patient Already Booked Today',
                                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF92400E)),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'This patient already holds a confirmed booking for ${_formatTime(repo.getSlotById(existingTodayBooking.slotId)?.startsAt ?? existingTodayBooking.createdAt)}.',
                                style: const TextStyle(fontSize: 12, color: Color(0xFF78350F)),
                              ),
                              const SizedBox(height: 10),
                              FilledButton.tonal(
                                onPressed: () {
                                  repo.checkInPatient(existingTodayBooking!.id);
                                  Navigator.pop(ctx);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Checked in existing today\'s booking!'),
                                      backgroundColor: AppColors.greenSuccess,
                                    ),
                                  );
                                },
                                child: const Text('Check In Existing Booking Now'),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.tealSurface,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.primaryTeal.withValues(alpha: 0.2)),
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
                        patId = _uuid.v4();
                        final res = repo.registerPatient(
                          fullName: n,
                          email: e,
                          password: 'WalkIn#2026',
                          phone: phoneCtrl.text.trim(),
                        );
                        if (!res.success && res.user == null) {
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(res.message)));
                          return;
                        }
                        patId = res.user?.id ?? patId;
                      }

                      final targetSlot = nextAvailableSlot!;
                      final bResult = await repo.bookAppointment(
                        slotId: targetSlot.id,
                        patientId: patId,
                        applyDeposit: false,
                      );

                      if (!bResult.success || bResult.visit == null) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(bResult.message)));
                        }
                        return;
                      }

                      repo.checkInPatient(bResult.visit!.id);

                      if (context.mounted) {
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Walk-in patient confirmed for ${_formatTime(targetSlot.startsAt)} and checked in.'),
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

  // --- Schedule Block / Unavailable Period Modal ---
  void _showAddBlockModal(BuildContext context, ClinicRepository repo) {
    final now = repo.clock();
    final today = DateTime.utc(now.year, now.month, now.day);
    DateTime selectedDate = today;
    int startHour = 13; // 1:00 PM
    int endHour = 14;   // 2:00 PM
    final reasonCtrl = TextEditingController(text: 'Lunch Break & Staff Meeting');

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          // Compute UTC interval from IST hours
          final istStart = DateTime(selectedDate.year, selectedDate.month, selectedDate.day, startHour, 0);
          final istEnd = DateTime(selectedDate.year, selectedDate.month, selectedDate.day, endHour, 0);
          final startUtc = istStart.subtract(const Duration(hours: 5, minutes: 30)).toUtc();
          final endUtc = istEnd.subtract(const Duration(hours: 5, minutes: 30)).toUtc();

          // Preview affected visits
          final affected = repo.previewAffectedVisitsForBlock(
            start: startUtc,
            end: endUtc,
            clinicianId: repo.clinicianId,
          );

          return AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.event_busy, color: Colors.orange),
                SizedBox(width: 8),
                Text('Schedule Unavailable Period', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ],
            ),
            content: SizedBox(
              width: 480,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Block a period for clinician breaks, meetings, or leave. Prevents new bookings while keeping affected existing visits visible for action.',
                      style: TextStyle(fontSize: 12, color: AppColors.inkMuted),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: reasonCtrl,
                      decoration: const InputDecoration(labelText: 'Reason for Block *', border: OutlineInputBorder()),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<int>(
                            initialValue: startHour,
                            decoration: const InputDecoration(labelText: 'From (IST)', border: OutlineInputBorder()),
                            items: List.generate(8, (i) => i + 9).map((h) => DropdownMenuItem(
                              value: h,
                              child: Text('${h > 12 ? h - 12 : h}:00 ${h >= 12 ? "PM" : "AM"}'),
                            )).toList(),
                            onChanged: (v) {
                              if (v != null) setModalState(() => startHour = v);
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: DropdownButtonFormField<int>(
                            initialValue: endHour,
                            decoration: const InputDecoration(labelText: 'To (IST)', border: OutlineInputBorder()),
                            items: List.generate(8, (i) => i + 10).map((h) => DropdownMenuItem(
                              value: h,
                              child: Text('${h > 12 ? h - 12 : h}:00 ${h >= 12 ? "PM" : "AM"}'),
                            )).toList(),
                            onChanged: (v) {
                              if (v != null) setModalState(() => endHour = v);
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Preview Affected Appointments
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: affected.isEmpty ? AppColors.tealSurface : Colors.amber.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: affected.isEmpty ? AppColors.primaryTeal.withValues(alpha: 0.3) : Colors.amber.shade300),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(affected.isEmpty ? Icons.check_circle_outline : Icons.warning_amber_rounded, size: 16, color: affected.isEmpty ? AppColors.primaryTeal : Colors.amber.shade800),
                              const SizedBox(width: 6),
                              Text(
                                affected.isEmpty ? 'No existing appointments affected' : '${affected.length} Confirmed Appointment(s) Affected!',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: affected.isEmpty ? AppColors.deepTeal : Colors.amber.shade900),
                              ),
                            ],
                          ),
                          if (affected.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            const Text('These visits remain visible for staff action and will not be silently cancelled:', style: TextStyle(fontSize: 11)),
                            const SizedBox(height: 4),
                            ...affected.map((v) => Text('• ${v.patientName} (${_formatTime(repo.getSlotById(v.slotId)?.startsAt ?? v.createdAt)})', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold))),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              FilledButton(
                key: const Key('confirm_schedule_block_button'),
                onPressed: () {
                  repo.addScheduleBlock(
                    clinicianId: repo.clinicianId,
                    start: startUtc,
                    end: endUtc,
                    reason: reasonCtrl.text.trim().isEmpty ? 'Unavailable' : reasonCtrl.text.trim(),
                  );
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Schedule block saved! Overlapping slots are now blocked.')));
                },
                child: const Text('Save Schedule Block'),
              ),
            ],
          );
        },
      ),
    );
  }

  // --- Confirm No-Show Modal ---
  void _confirmNoShowModal(BuildContext context, Visit visit, ClinicRepository repo) {
    final dep = visit.feeBreakdown?.depositAmount ?? 50;
    final hasDeposit = visit.depositStatus == DepositStatus.held;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Patient No-Show?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Patient: ${visit.patientName}', style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text('Scheduled: ${_formatTime(repo.getSlotById(visit.slotId)?.startsAt ?? visit.createdAt)}'),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.red.shade200)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('DEPOSIT CONSEQUENCE:', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.red)),
                  const SizedBox(height: 4),
                  Text(
                    hasDeposit
                        ? 'The ₹$dep simulated booking deposit will be forfeited and retained by the clinic.'
                        : 'No deposit attached to this visit.',
                    style: TextStyle(fontSize: 12, color: Colors.red.shade900),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            const Text('Note: If this change was made in error, staff can reverse it using the "Correct No-Show" button.', style: TextStyle(fontSize: 11, color: AppColors.inkMuted)),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            key: const Key('confirm_no_show_action_button'),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              repo.confirmNoShow(visit.id, staffName: 'Sunita (Reception)');
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Patient marked as no-show.')));
            },
            child: const Text('Confirm No-Show'),
          ),
        ],
      ),
    );
  }

  // --- Resolve Prep Question Modal ---
  void _showResolveQuestionModal(BuildContext context, Visit visit, ClinicRepository repo) {
    final resCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Resolve Patient Prep Question'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Patient: ${visit.patientName}', style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: AppColors.surfaceSubtle, borderRadius: BorderRadius.circular(6)),
              child: Text('Question: "${visit.preparation?.questionForReception ?? "Need assistance"}"', style: const TextStyle(fontSize: 12)),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: resCtrl,
              decoration: const InputDecoration(labelText: 'Staff Resolution / Guidance *', border: OutlineInputBorder()),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              final r = resCtrl.text.trim();
              if (r.isNotEmpty) {
                repo.resolvePreparationQuestion(visit.id, resolution: r, staffName: 'Sunita (Reception)');
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Resolution sent to patient.')));
              }
            },
            child: const Text('Save & Mark Resolved'),
          ),
        ],
      ),
    );
  }

  // --- Release Lab Report Modal ---
  void _showReleaseReportModal(BuildContext context, DiagnosticOrder order, ClinicRepository repo) {
    final summaryCtrl = TextEditingController(text: 'Routine screening within normal physiological limits.');
    final hbCtrl = TextEditingController(text: '14.2 g/dL');
    final wbcCtrl = TextEditingController(text: '6,400 /mcL');
    final pltCtrl = TextEditingController(text: '240,000 /mcL');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Release Report: ${order.testName}'),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Patient: ${order.patientName}', style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                TextField(
                  controller: summaryCtrl,
                  decoration: const InputDecoration(labelText: 'Clinical Summary *', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                const Text('Lab Test Metrics:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                TextField(controller: hbCtrl, decoration: const InputDecoration(labelText: 'Primary Metric (e.g. Hb / Glucose)', border: OutlineInputBorder())),
                const SizedBox(height: 6),
                TextField(controller: wbcCtrl, decoration: const InputDecoration(labelText: 'Secondary Metric (e.g. WBC / Chol)', border: OutlineInputBorder())),
                const SizedBox(height: 6),
                TextField(controller: pltCtrl, decoration: const InputDecoration(labelText: 'Tertiary Metric (e.g. Platelets)', border: OutlineInputBorder())),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            key: const Key('confirm_release_report_button'),
            onPressed: () {
              repo.releaseDiagnosticReport(
                orderId: order.id,
                summary: summaryCtrl.text.trim(),
                metrics: {
                  'Primary': hbCtrl.text.trim(),
                  'Secondary': wbcCtrl.text.trim(),
                  'Tertiary': pltCtrl.text.trim(),
                },
                labTechnicianNotes: 'Verified by Apollo Diagnostics Lab QC',
              );
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Diagnostic report released to patient!')));
            },
            child: const Text('Release Report to Patient'),
          ),
        ],
      ),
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
        final prepHelp = allVisits.where((v) => v.preparation?.status == PreparationStatus.needHelp).toList();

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
          case 5:
            displayedVisits = prepHelp;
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
        final queueListWidget = _buildQueueListView(repo, displayedVisits, allVisits, scheduled, waiting, inConsultation, completed, prepHelp);

        return Scaffold(
          backgroundColor: AppColors.surfaceSubtle,
          appBar: AppBar(
            title: const Text('Reception Queue Station'),
            actions: [
              TextButton.icon(
                icon: const Icon(Icons.event_busy, color: AppColors.primaryTeal),
                label: const Text('Schedule Blocks', style: TextStyle(color: AppColors.primaryTeal, fontWeight: FontWeight.bold)),
                onPressed: () => _showAddBlockModal(context, repo),
              ),
              FilledButton.icon(
                key: const Key('add_walk_in_button'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primaryTeal,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                ),
                icon: const Icon(Icons.person_add_rounded, size: 18),
                label: const Text('Add Walk-in'),
                onPressed: () => _showAddWalkInDialog(context, repo),
              ),
              const SizedBox(width: 8),
              TextButton.icon(
                onPressed: () => repo.signOut(),
                icon: const Icon(Icons.logout_rounded, size: 16, color: AppColors.mutedInk),
                label: const Text('Sign out', style: TextStyle(color: AppColors.mutedInk)),
              ),
              const SizedBox(width: 12),
            ],
          ),
          body: isDesktop
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 2,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(16),
                        child: controlsWidget,
                      ),
                    ),
                    const VerticalDivider(width: 1, color: AppColors.cardBorder),
                    Expanded(
                      flex: 3,
                      child: queueListWidget,
                    ),
                  ],
                )
              : SingleChildScrollView(
                  child: Column(
                    children: [
                      Padding(padding: const EdgeInsets.all(16), child: controlsWidget),
                      const Divider(height: 1, color: AppColors.cardBorder),
                      SizedBox(height: 700, child: queueListWidget),
                    ],
                  ),
                ),
        );
      },
    );
  }

  // --- Queue Control Station ---
  Widget _buildQueueControlStation(ClinicRepository repo) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Clinic Working Hours & Active Schedule Blocks Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text('CLINIC WORKING HOURS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.mutedInk)),
                  ),
                  SizedBox(width: 8),
                  Text('09:00 AM – 05:00 PM IST', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.primaryTeal)),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text('Active Schedule Blocks:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  ),
                  TextButton.icon(
                    style: TextButton.styleFrom(padding: EdgeInsets.zero, visualDensity: VisualDensity.compact),
                    icon: const Icon(Icons.add, size: 14),
                    label: const Text('New Block', style: TextStyle(fontSize: 11)),
                    onPressed: () => _showAddBlockModal(context, repo),
                  ),
                ],
              ),
              if (repo.scheduleBlocks.isEmpty)
                const Text('No unavailable blocks scheduled today.', style: TextStyle(fontSize: 11, color: AppColors.mutedInk))
              else
                ...repo.scheduleBlocks.map((b) => Container(
                  margin: const EdgeInsets.only(top: 4),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(color: Colors.orange.shade50, borderRadius: BorderRadius.circular(6)),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          '${b.reason}: ${_formatTime(b.startTime)}–${_formatTime(b.endTime)}',
                          style: TextStyle(fontSize: 11, color: Colors.orange.shade900, fontWeight: FontWeight.w600),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, size: 14),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () => repo.removeScheduleBlock(b.id),
                      ),
                    ],
                  ),
                )),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Queue Controls Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('QUEUE FLOW CONTROLS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.mutedInk)),
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(repo.isQueuePaused ? Icons.pause_circle_filled : Icons.play_circle_filled,
                          color: repo.isQueuePaused ? AppColors.warningAmber : AppColors.primaryTeal, size: 20),
                      const SizedBox(width: 8),
                      Text(repo.isQueuePaused ? 'Queue Paused' : 'Queue Running',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    ],
                  ),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: repo.isQueuePaused ? AppColors.primaryTeal : AppColors.warningAmber,
                      side: BorderSide(color: repo.isQueuePaused ? AppColors.primaryTeal : AppColors.warningAmber),
                    ),
                    icon: Icon(repo.isQueuePaused ? Icons.play_arrow_rounded : Icons.pause_rounded, size: 16),
                    label: Text(repo.isQueuePaused ? 'Resume Queue' : 'Pause Queue'),
                    onPressed: () => repo.isQueuePaused ? repo.resumeQueue() : repo.pauseQueue(),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Text('Add Clinic Delay Offset:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _buildDelayChip(repo, 0, 'On time'),
                  _buildDelayChip(repo, 10, '+10m'),
                  _buildDelayChip(repo, 15, '+15m'),
                  _buildDelayChip(repo, 20, '+20m'),
                  _buildDelayChip(repo, 30, '+30m'),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDelayChip(ClinicRepository repo, int minutes, String label) {
    final isSel = repo.queueDelayMinutes == minutes;
    return ChoiceChip(
      label: Text(label, style: TextStyle(fontSize: 11, fontWeight: isSel ? FontWeight.bold : FontWeight.normal)),
      selected: isSel,
      onSelected: (_) => repo.setQueueDelay(minutes),
    );
  }

  // --- Queue List View with Tabs ---
  Widget _buildQueueListView(
    ClinicRepository repo,
    List<Visit> visits,
    List<Visit> all,
    List<Visit> scheduled,
    List<Visit> waiting,
    List<Visit> inConsult,
    List<Visit> completed,
    List<Visit> prepHelp,
  ) {
    return Column(
      children: [
        // Tabs
        Container(
          color: Colors.white,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildFilterTab(0, 'All Today', count: all.length),
                _buildFilterTab(1, 'Scheduled', count: scheduled.length),
                _buildFilterTab(2, 'Waiting', count: waiting.length),
                _buildFilterTab(3, 'In Consult', count: inConsult.length),
                _buildFilterTab(4, 'Completed', count: completed.length),
                _buildFilterTab(5, 'Prep Help', count: prepHelp.length, isAlert: prepHelp.isNotEmpty),
                _buildFilterTab(6, 'Diagnostics', count: repo.allDiagnosticOrders.length),
                _buildFilterTab(7, 'Audit Log', count: repo.allAuditLogs.length),
              ],
            ),
          ),
        ),
        const Divider(height: 1, color: AppColors.cardBorder),

        // Search Bar
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: TextField(
            controller: _searchController,
            decoration: InputDecoration(
              hintText: 'Search patient by name or email...',
              prefixIcon: const Icon(Icons.search, size: 20),
              isDense: true,
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppColors.cardBorder)),
            ),
            onChanged: (v) => setState(() => _searchQuery = v),
          ),
        ),

        // Tab Content
        Expanded(
          child: _selectedFilterTab == 6
              ? _buildDiagnosticsTabView(repo)
              : _selectedFilterTab == 7
                  ? _buildAuditTabView(repo)
                  : visits.isEmpty
                      ? const Center(child: Text('No matching visits found.'))
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          itemCount: visits.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 10),
                          itemBuilder: (context, index) => _buildVisitItemCard(visits[index], repo),
                        ),
        ),
      ],
    );
  }

  Widget _buildFilterTab(int index, String label, {required int count, bool isAlert = false}) {
    final isSel = _selectedFilterTab == index;
    return InkWell(
      onTap: () => setState(() => _selectedFilterTab = index),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: isSel ? AppColors.primaryTeal : Colors.transparent, width: 2)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSel ? FontWeight.bold : FontWeight.w600,
                color: isSel ? AppColors.primaryTeal : (isAlert ? Colors.purple : AppColors.mutedInk),
              ),
            ),
            const SizedBox(width: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: isSel ? AppColors.primaryTeal.withValues(alpha: 0.1) : Colors.grey.shade200,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: isSel ? AppColors.primaryTeal : AppColors.mutedInk,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- Visit Item Card ---
  Widget _buildVisitItemCard(Visit visit, ClinicRepository repo) {
    final slot = repo.getSlotById(visit.slotId);
    final timeStr = slot != null ? _formatTime(slot.startsAt) : _formatTime(visit.createdAt);
    final isNoShow = visit.status == VisitStatus.noShow;
    final isAffectedByBlock = slot != null && repo.getBlockForSlot(slot) != null;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: isNoShow ? Colors.red.shade200 : AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(visit.patientName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              ),
              const SizedBox(width: 8),
              _buildStatusPill(visit.status),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.access_time, size: 14, color: AppColors.mutedInk),
                  const SizedBox(width: 4),
                  Text(timeStr, style: const TextStyle(fontSize: 12, color: AppColors.mutedInk)),
                ],
              ),
              Text('• ${VisitTypeConfig.forType(visit.visitType).name}', style: const TextStyle(fontSize: 12, color: AppColors.mutedInk)),
              if (visit.feeBreakdown != null)
                Text('• Dep: ₹${visit.feeBreakdown!.depositAmount} (${visit.depositStatus.name})', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.deepTeal)),
            ],
          ),

          if (isAffectedByBlock) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(color: Colors.orange.shade50, borderRadius: BorderRadius.circular(4)),
              child: const Text('⚠️ Overlaps with clinician schedule block', style: TextStyle(fontSize: 11, color: Colors.deepOrange, fontWeight: FontWeight.bold)),
            ),
          ],

          if (visit.preparation?.questionForReception != null && visit.preparation?.receptionResolution == null) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: Colors.purple.shade50, borderRadius: BorderRadius.circular(6)),
              child: Row(
                children: [
                  const Icon(Icons.help_outline, size: 16, color: Colors.purple),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text('Patient question: "${visit.preparation!.questionForReception!}"', style: const TextStyle(fontSize: 11, color: Colors.purple)),
                  ),
                  TextButton(
                    onPressed: () => _showResolveQuestionModal(context, visit, repo),
                    child: const Text('Resolve', style: TextStyle(fontSize: 11)),
                  ),
                ],
              ),
            ),
          ],

          const Divider(height: 16, color: AppColors.cardBorder),

          // Action Buttons
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (visit.status == VisitStatus.booked) ...[
                FilledButton.tonal(
                  onPressed: () => repo.checkInPatient(visit.id),
                  child: const Text('Check In / Late Check-in'),
                ),
                OutlinedButton(
                  key: Key('no_show_button_${visit.id}'),
                  style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
                  onPressed: () => _confirmNoShowModal(context, visit, repo),
                  child: const Text('Confirm No-Show'),
                ),
              ],
              if (isNoShow) ...[
                FilledButton.tonal(
                  key: Key('reverse_no_show_button_${visit.id}'),
                  style: FilledButton.styleFrom(backgroundColor: Colors.amber.shade100, foregroundColor: Colors.amber.shade900),
                  onPressed: () => repo.reverseNoShow(visit.id, staffName: 'Sunita (Reception)'),
                  child: const Text('Correct Accidental No-Show'),
                ),
              ],
              if (visit.status == VisitStatus.checkedIn)
                const Chip(label: Text('Waiting for Doctor'), backgroundColor: Color(0xFFEFF6FF)),
              if (visit.status == VisitStatus.inConsultation)
                const Chip(label: Text('In Consultation'), backgroundColor: Color(0xFFF3E8FF)),
            ],
          ),
        ],
      ),
    );
  }

  // --- Diagnostics Tab View ---
  Widget _buildDiagnosticsTabView(ClinicRepository repo) {
    final orders = repo.allDiagnosticOrders;
    if (orders.isEmpty) {
      return const Center(child: Text('No diagnostic orders placed yet.'));
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: orders.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final order = orders[index];
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.cardBorder)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(order.testName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  ),
                  const SizedBox(width: 8),
                  Chip(label: Text(order.status.name.toUpperCase()), visualDensity: VisualDensity.compact),
                ],
              ),
              Text('Patient: ${order.patientName} · Price: ₹${order.price}', style: const TextStyle(fontSize: 12, color: AppColors.mutedInk)),
              const Divider(height: 16),
              Wrap(
                spacing: 8,
                children: [
                  if (order.status == DiagnosticStatus.ordered || order.status == DiagnosticStatus.scheduled)
                    FilledButton.tonal(
                      onPressed: () => repo.recordDiagnosticArrival(order.id),
                      child: const Text('Record Arrival'),
                    ),
                  if (order.status == DiagnosticStatus.arrived)
                    FilledButton(
                      onPressed: () => repo.recordDiagnosticCollection(order.id),
                      child: const Text('Record Sample Collection'),
                    ),
                  if (order.status == DiagnosticStatus.collected)
                    FilledButton(
                      key: Key('release_report_button_${order.id}'),
                      onPressed: () => _showReleaseReportModal(context, order, repo),
                      child: const Text('Release Lab Report'),
                    ),
                  if (order.status == DiagnosticStatus.released)
                    const Text('✓ Report Released', style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  // --- Audit Log Tab View ---
  Widget _buildAuditTabView(ClinicRepository repo) {
    final logs = repo.allAuditLogs;
    if (logs.isEmpty) {
      return const Center(child: Text('No audit events recorded.'));
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: logs.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final log = logs[logs.length - 1 - index];
        return Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8), border: Border.all(color: AppColors.cardBorder)),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.shield_outlined, size: 16, color: AppColors.primaryTeal),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${log.action} · ${log.actor}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                    Text(log.details, style: const TextStyle(fontSize: 11)),
                    Text(_formatTime(log.timestamp), style: const TextStyle(fontSize: 10, color: AppColors.mutedInk)),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStatusPill(VisitStatus status) {
    Color bg;
    Color fg;
    String text;

    switch (status) {
      case VisitStatus.booked:
        bg = const Color(0xFFF3F4F6);
        fg = AppColors.mutedInk;
        text = 'Scheduled';
        break;
      case VisitStatus.checkedIn:
        bg = const Color(0xFFEFF6FF);
        fg = const Color(0xFF2563EB);
        text = 'Waiting';
        break;
      case VisitStatus.inConsultation:
        bg = const Color(0xFFF3E8FF);
        fg = const Color(0xFF7C3AED);
        text = 'In Consultation';
        break;
      case VisitStatus.completed:
        bg = const Color(0xFFECFDF5);
        fg = const Color(0xFF059669);
        text = 'Completed';
        break;
      case VisitStatus.cancelled:
        bg = Colors.red.shade50;
        fg = Colors.red.shade700;
        text = 'Cancelled';
        break;
      case VisitStatus.noShow:
        bg = Colors.red.shade100;
        fg = Colors.red.shade900;
        text = 'No-Show';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Text(text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: fg)),
    );
  }
}
