import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/visit.dart';
import '../services/clinic_repository.dart';
import '../theme/app_theme.dart';

class ClinicianWorkspace extends StatefulWidget {
  final ClinicRepository repository;

  const ClinicianWorkspace({super.key, required this.repository});

  @override
  State<ClinicianWorkspace> createState() => _ClinicianWorkspaceState();
}

class _ClinicianWorkspaceState extends State<ClinicianWorkspace> {
  final _notesController = TextEditingController();
  final _instructionsController = TextEditingController();
  Visit? _selectedVisit;

  DateTime _toIst(DateTime utcTime) {
    return utcTime.add(const Duration(hours: 5, minutes: 30));
  }

  String _formatTime(DateTime utcTime) {
    return DateFormat('hh:mm a').format(_toIst(utcTime));
  }

  @override
  void dispose() {
    _notesController.dispose();
    _instructionsController.dispose();
    super.dispose();
  }

  void _loadVisitData(Visit visit) {
    _selectedVisit = visit;
    _notesController.text = visit.privateNotes ??
        'Patient reports mild throat irritation and fever for 2 days. Clear chest on auscultation. Vitals stable.';
    _instructionsController.text = visit.approvedInstructions ??
        '1. Paracetamol 500mg as needed for fever (max 3 times daily).\n2. Warm saline gargles twice daily.\n3. Drink plenty of warm fluids.\n4. Follow-up in clinic after 5 days if symptoms persist.';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.repository,
      builder: (context, _) {
        final repo = widget.repository;
        final allVisits = repo.allVisits;

        final inConsultationVisits = allVisits.where((v) => v.status == VisitStatus.inConsultation).toList();
        final waitingVisits = allVisits.where((v) => v.status == VisitStatus.checkedIn).toList();
        final completedVisits = allVisits.where((v) => v.status == VisitStatus.completed).toList();

        // Auto-select current active consultation if none selected
        if (inConsultationVisits.isNotEmpty && (_selectedVisit == null || _selectedVisit!.status != VisitStatus.inConsultation)) {
          _loadVisitData(inConsultationVisits.first);
        }

        return Scaffold(
      backgroundColor: AppColors.surfaceSubtle,
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Dr Meera · Outpatient Workspace',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.inkBlue),
            ),
            Text(
              'Consultation, Clinical Notes & Care Instructions',
              style: TextStyle(fontSize: 12, color: AppColors.inkMuted),
            ),
          ],
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 860),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. ACTIVE CONSULTATION / QUEUE SELECTION BAR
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
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Expanded(
                            child: Row(
                              children: [
                                Icon(Icons.medical_information_rounded, size: 18, color: AppColors.deepTeal),
                                SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    'Patient Queue for Dr Meera',
                                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.inkBlue),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${waitingVisits.length} waiting · ${inConsultationVisits.length} in room',
                            style: const TextStyle(fontSize: 12, color: AppColors.inkMuted, fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),

                      if (waitingVisits.isEmpty && inConsultationVisits.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            'No checked-in patients waiting. Check-in patients at the Reception desk first.',
                            style: TextStyle(fontSize: 12, color: AppColors.inkLight, fontStyle: FontStyle.italic),
                          ),
                        ),

                      // Waiting Patients ready to call into consultation
                      ...waitingVisits.map((v) {
                        final slot = repo.getSlotById(v.slotId);
                        final timeStr = slot != null ? _formatTime(slot.startsAt) : '10:45 AM';

                        return Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: AppColors.greenSurface,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.greenBorder),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.person_pin_rounded, size: 18, color: AppColors.greenSuccess),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${v.patientName} (Scheduled $timeStr · Checked In)',
                                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.inkBlue),
                                ),
                              ),
                              FilledButton(
                                key: Key('start_consultation_${v.id}'),
                                onPressed: inConsultationVisits.isEmpty
                                    ? () {
                                        repo.startConsultation(v.id);
                                        setState(() {
                                          _loadVisitData(repo.getVisitById(v.id)!);
                                        });
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Text('Consultation started with ${v.patientName}.'),
                                            backgroundColor: AppColors.deepTeal,
                                          ),
                                        );
                                      }
                                    : null,
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.deepTeal,
                                  minimumSize: const Size(130, 36),
                                  padding: const EdgeInsets.symmetric(horizontal: 12),
                                ),
                                child: const Text('Start Consultation', style: TextStyle(fontSize: 12)),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),

                const SizedBox(height: AppSpacing.md),

                // 2. CLINICAL CONSULTATION DESK (When consultation is active or selected)
                if (_selectedVisit != null) ...[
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
                        // Patient Banner
                        Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: AppColors.deepTealLight,
                              child: Text(
                                _selectedVisit!.patientName.isNotEmpty ? _selectedVisit!.patientName[0] : 'P',
                                style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.deepTeal),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _selectedVisit!.patientName,
                                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.inkBlue),
                                  ),
                                  Text(
                                    'Status: ${_selectedVisit!.status.name.toUpperCase()} · Revision ${_selectedVisit!.revision}',
                                    style: const TextStyle(fontSize: 12, color: AppColors.inkMuted),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: _selectedVisit!.status == VisitStatus.inConsultation
                                    ? const Color(0xFFEDE9FE)
                                    : AppColors.greenSurface,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Text(
                                _selectedVisit!.status == VisitStatus.inConsultation ? 'In Consultation' : 'Completed',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: _selectedVisit!.status == VisitStatus.inConsultation
                                      ? const Color(0xFF6D28D9)
                                      : AppColors.greenSuccess,
                                ),
                              ),
                            ),
                          ],
                        ),

                        const Divider(height: 28),

                        // Clinician's Private Clinical Notes
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Flexible(
                              child: Text(
                                'Private Clinical Notes (Internal Record)',
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.inkBlue),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'v${_selectedVisit!.notesVersion}',
                              style: const TextStyle(fontSize: 11, color: AppColors.inkLight),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          key: const Key('clinician_notes_field'),
                          controller: _notesController,
                          maxLines: 3,
                          style: const TextStyle(fontSize: 13, color: AppColors.inkBlue),
                          decoration: InputDecoration(
                            hintText: 'Enter clinical observations, examination findings, and diagnosis...',
                            fillColor: AppColors.surfaceSubtle,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerRight,
                          child: OutlinedButton.icon(
                            key: const Key('save_notes_button'),
                            onPressed: () {
                              repo.saveClinicianNotes(_selectedVisit!.id, _notesController.text.trim());
                              setState(() {
                                _selectedVisit = repo.getVisitById(_selectedVisit!.id);
                              });
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Clinical notes saved (version ${_selectedVisit!.notesVersion}).'),
                                  backgroundColor: AppColors.deepTeal,
                                ),
                              );
                            },
                            icon: const Icon(Icons.save_outlined, size: 16),
                            label: const Text('Save draft note'),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(140, 36),
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                            ),
                          ),
                        ),

                        const Divider(height: 28),

                        // Patient-Facing Care Instructions
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Flexible(
                              child: Text(
                                'Patient Care Instructions (Visible in My Visit)',
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.deepTeal),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (_selectedVisit!.approvedInstructions != null)
                              const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.check_circle, size: 14, color: AppColors.greenSuccess),
                                  SizedBox(width: 4),
                                  Text(
                                    'Approved',
                                    style: TextStyle(fontSize: 11, color: AppColors.greenSuccess, fontWeight: FontWeight.w700),
                                  ),
                                ],
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          key: const Key('instructions_field'),
                          controller: _instructionsController,
                          maxLines: 4,
                          style: const TextStyle(fontSize: 13, color: AppColors.inkBlue),
                          decoration: InputDecoration(
                            hintText: 'Enter prescription, dosages, recovery advice, and follow-up plan...',
                            fillColor: AppColors.surfaceSubtle,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                        ),
                        const SizedBox(height: 12),

                        Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.xs,
                          alignment: WrapAlignment.spaceBetween,
                          children: [
                            OutlinedButton.icon(
                              key: const Key('approve_instructions_button'),
                              onPressed: () {
                                repo.approveInstructions(_selectedVisit!.id, _instructionsController.text.trim());
                                setState(() {
                                  _selectedVisit = repo.getVisitById(_selectedVisit!.id);
                                });
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Care instructions approved. Now visible in patient My Visit.'),
                                    backgroundColor: AppColors.greenSuccess,
                                  ),
                                );
                              },
                              icon: const Icon(Icons.check_circle_outline, size: 16, color: AppColors.deepTeal),
                              label: const Text('Approve instructions', style: TextStyle(color: AppColors.deepTeal)),
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(color: AppColors.deepTeal),
                                minimumSize: const Size(160, 40),
                              ),
                            ),
                            if (_selectedVisit!.status == VisitStatus.inConsultation)
                              FilledButton.icon(
                                key: const Key('complete_visit_button'),
                                onPressed: () {
                                  // Save instructions first if not approved yet
                                  if (_selectedVisit!.approvedInstructions == null) {
                                    repo.approveInstructions(_selectedVisit!.id, _instructionsController.text.trim());
                                  }
                                  repo.completeVisit(_selectedVisit!.id);
                                  setState(() {
                                    _selectedVisit = repo.getVisitById(_selectedVisit!.id);
                                  });
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Consultation completed successfully.'),
                                      backgroundColor: AppColors.deepTeal,
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.done_all_rounded, size: 18),
                                label: const Text('Complete visit'),
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.deepTeal,
                                  minimumSize: const Size(140, 40),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: AppSpacing.md),

                // 3. Completed Consultations Today
                if (completedVisits.isNotEmpty) ...[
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
                        Text(
                          'Completed Consultations Today (${completedVisits.length})',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.inkBlue),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        ...completedVisits.map((v) => ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.task_alt, color: AppColors.greenSuccess, size: 20),
                              title: Text(v.patientName, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                              subtitle: Text(
                                v.approvedInstructions != null
                                    ? 'Instructions: ${v.approvedInstructions!.split("\n").first}'
                                    : 'Completed',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11),
                              ),
                              trailing: TextButton(
                                onPressed: () => setState(() => _loadVisitData(v)),
                                child: const Text('Review', style: TextStyle(fontSize: 12)),
                              ),
                            )),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
      },
    );
  }
}
