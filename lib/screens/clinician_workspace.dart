import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../models/diagnostic.dart';
import '../models/prescription.dart';
import '../models/visit.dart';
import '../services/clinic_repository.dart';
import '../theme/app_theme.dart';

enum NoteSummaryStatus { idle, loading, review, approved, unavailable }

class ClinicianWorkspace extends StatefulWidget {
  final ClinicRepository repository;

  const ClinicianWorkspace({super.key, required this.repository});

  @override
  State<ClinicianWorkspace> createState() => _ClinicianWorkspaceState();
}

class _ClinicianWorkspaceState extends State<ClinicianWorkspace> with SingleTickerProviderStateMixin {
  static const _uuid = Uuid();
  late TabController _tabController;

  Visit? _selectedVisit;
  final _notesController = TextEditingController();
  bool _isNotesDraftSaved = true;

  // Private Clinical Summary State (Milestone 6)
  NoteSummaryStatus _summaryStatus = NoteSummaryStatus.idle;
  final _summaryDraftController = TextEditingController();
  String _sourceNoteAtSummary = '';

  // Prescription Form State
  Prescription? _activeDraft;
  final List<MedicineItem> _medicineItems = [];
  final _adviceController = TextEditingController();
  DateTime? _followUpDate;

  // Medicine Inline Editor State
  bool _isAddingMedicine = false;
  int? _editingMedicineIndex;
  final _medNameController = TextEditingController();
  final _medDosageController = TextEditingController();
  String _medRoute = 'Oral';
  final _medFreqController = TextEditingController();
  final _medDurationController = TextEditingController();
  final _medNotesController = TextEditingController();

  DateTime _toIst(DateTime utcTime) {
    return utcTime.add(const Duration(hours: 5, minutes: 30));
  }

  String _formatTime(DateTime utcTime) {
    return DateFormat('hh:mm a').format(_toIst(utcTime));
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _notesController.dispose();
    _summaryDraftController.dispose();
    _adviceController.dispose();
    _medNameController.dispose();
    _medDosageController.dispose();
    _medFreqController.dispose();
    _medDurationController.dispose();
    _medNotesController.dispose();
    super.dispose();
  }

  void _loadVisitData(Visit visit) {
    _selectedVisit = visit;
    // New consultation must open with blank clinical notes unless that exact visit has saved notes
    _notesController.text = visit.privateNotes ?? '';
    _isNotesDraftSaved = true;

    // Load private summary if saved
    if (visit.privateSummary != null && visit.privateSummary!.isNotEmpty) {
      _summaryStatus = NoteSummaryStatus.approved;
      _summaryDraftController.text = visit.privateSummary!;
      _sourceNoteAtSummary = _notesController.text;
    } else {
      _summaryStatus = NoteSummaryStatus.idle;
      _summaryDraftController.clear();
      _sourceNoteAtSummary = '';
    }

    // Load or initialize prescription draft for this exact visit (no default/fallback sample medicines)
    final existingRx = widget.repository.getPrescriptionForVisit(visit.id);
    if (existingRx != null) {
      _activeDraft = existingRx;
      _medicineItems.clear();
      _medicineItems.addAll(existingRx.medicines);
      _adviceController.text = existingRx.generalAdvice ?? '';
      _followUpDate = existingRx.followUpDate;
    } else {
      _activeDraft = null;
      _medicineItems.clear();
      _adviceController.clear();
      _followUpDate = null;
    }
    _isAddingMedicine = false;
    _editingMedicineIndex = null;
  }

  void _saveNotesDraft() {
    if (_selectedVisit == null) return;
    widget.repository.savePrivateNotes(_selectedVisit!.id, _notesController.text);
    setState(() => _isNotesDraftSaved = true);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Consultation draft notes saved locally.'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  void _savePrescriptionDraft() {
    if (_selectedVisit == null) return;
    final visit = _selectedVisit!;
    final draft = _activeDraft ??
        Prescription(
          id: _uuid.v4(),
          visitId: visit.id,
          patientId: visit.patientId,
          patientName: visit.patientName,
          doctorId: widget.repository.clinicianId,
          doctorName: widget.repository.clinicianName,
          issuedAt: widget.repository.clock(),
          status: PrescriptionStatus.draft,
        );

    final updated = draft.copyWith(
      medicines: List.from(_medicineItems),
      generalAdvice: _adviceController.text.trim().isNotEmpty ? _adviceController.text.trim() : null,
      followUpDate: _followUpDate,
      status: PrescriptionStatus.draft,
    );
    _activeDraft = updated;
    widget.repository.savePrescriptionDraft(updated);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Prescription draft saved locally.'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  void _commitMedicineItem() {
    final name = _medNameController.text.trim();
    final dosage = _medDosageController.text.trim();
    final freq = _medFreqController.text.trim();
    final duration = _medDurationController.text.trim();

    if (name.isEmpty || dosage.isEmpty || freq.isEmpty || duration.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill all required medicine fields (Name, Dose, Frequency, Duration).')),
      );
      return;
    }

    final item = MedicineItem(
      id: _editingMedicineIndex != null ? _medicineItems[_editingMedicineIndex!].id : _uuid.v4(),
      name: name,
      dosage: dosage,
      route: _medRoute,
      frequency: freq,
      duration: duration,
      instructions: _medNotesController.text.trim().isNotEmpty ? _medNotesController.text.trim() : null,
    );

    setState(() {
      if (_editingMedicineIndex != null) {
        _medicineItems[_editingMedicineIndex!] = item;
        _editingMedicineIndex = null;
      } else {
        _medicineItems.add(item);
      }
      _isAddingMedicine = false;
      _clearMedicineInputs();
    });
    _savePrescriptionDraft();
  }

  void _clearMedicineInputs() {
    _medNameController.clear();
    _medDosageController.clear();
    _medFreqController.clear();
    _medDurationController.clear();
    _medNotesController.clear();
    _medRoute = 'Oral';
  }

  void _startEditMedicine(int index) {
    final item = _medicineItems[index];
    setState(() {
      _editingMedicineIndex = index;
      _isAddingMedicine = true;
      _medNameController.text = item.name;
      _medDosageController.text = item.dosage;
      _medRoute = item.route;
      _medFreqController.text = item.frequency;
      _medDurationController.text = item.duration;
      _medNotesController.text = item.instructions ?? '';
    });
  }

  void _moveMedicineUp(int index) {
    if (index > 0) {
      setState(() {
        final item = _medicineItems.removeAt(index);
        _medicineItems.insert(index - 1, item);
      });
      _savePrescriptionDraft();
    }
  }

  void _moveMedicineDown(int index) {
    if (index < _medicineItems.length - 1) {
      setState(() {
        final item = _medicineItems.removeAt(index);
        _medicineItems.insert(index + 1, item);
      });
      _savePrescriptionDraft();
    }
  }

  void _openReviewAndReleaseDialog(BuildContext context, ClinicRepository repo) {
    final visit = _selectedVisit;
    if (visit == null) return;

    // Validate required fields across medicines and identify specific incomplete medicine
    for (int i = 0; i < _medicineItems.length; i++) {
      final m = _medicineItems[i];
      if (m.name.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Medicine #${i + 1} is missing a name.')),
        );
        return;
      }
      if (m.dosage.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Medicine #${i + 1} (${m.name}) is missing dosage.')),
        );
        return;
      }
      if (m.frequency.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Medicine #${i + 1} (${m.name}) is missing frequency/timing.')),
        );
        return;
      }
      if (m.duration.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Medicine #${i + 1} (${m.name}) is missing duration.')),
        );
        return;
      }
    }

    final draft = _activeDraft ??
        Prescription(
          id: _uuid.v4(),
          visitId: visit.id,
          patientId: visit.patientId,
          patientName: visit.patientName,
          doctorId: repo.clinicianId,
          doctorName: repo.clinicianName,
          issuedAt: repo.clock(),
          status: PrescriptionStatus.draft,
        );
    _activeDraft = draft;

    final patientName = visit.patientName;
    final doctorName = repo.clinicianName;
    final dateStr = DateFormat('EEE, MMM d, yyyy').format(repo.clock());

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Icon(Icons.verified_user_outlined, color: AppColors.primaryTeal),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Review Prescription for $patientName',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 540,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.tealSurface,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Previewing exactly as the patient will see it. Unreleased notes and private summaries remain confidential.',
                      style: AppTypography.captionMedium.copyWith(color: AppColors.primaryTeal),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text('Prescribing Doctor: $doctorName', style: const TextStyle(fontWeight: FontWeight.bold)),
                  Text('Date: $dateStr'),
                  const Divider(height: 24),
                  const Text('Prescribed Medications:', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  if (_medicineItems.isEmpty)
                    const Text('No medications prescribed (Advice-only consultation).', style: TextStyle(fontStyle: FontStyle.italic))
                  else
                    ..._medicineItems.map((m) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('• ', style: TextStyle(fontWeight: FontWeight.bold)),
                              Expanded(
                                child: Text(
                                  '${m.name} — ${m.dosage} (${m.route}), ${m.frequency} for ${m.duration}${m.instructions != null ? " [${m.instructions}]" : ""}',
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                            ],
                          ),
                        )),
                  if (_adviceController.text.trim().isNotEmpty) ...[
                    const Divider(height: 24),
                    const Text('General Advice:', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text(_adviceController.text.trim(), style: const TextStyle(fontSize: 13)),
                  ],
                  if (_followUpDate != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Follow-up Recommendation: ${DateFormat('MMM d, yyyy').format(_followUpDate!)}',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF047857)),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Back to Editor'),
            ),
            FilledButton.icon(
              icon: const Icon(Icons.send_rounded, size: 18),
              label: const Text('Release to Patient & Complete'),
              onPressed: () {
                Navigator.pop(ctx);
                _releasePrescriptionAndCompleteVisit(repo, visit, draft);
              },
            ),
          ],
        );
      },
    );
  }

  void _releasePrescriptionAndCompleteVisit(ClinicRepository repo, Visit visit, Prescription draft) {
    // Release structured prescription
    repo.releasePrescription(
      prescriptionId: draft.id,
      medicines: List.from(_medicineItems),
      generalAdvice: _adviceController.text.trim().isNotEmpty ? _adviceController.text.trim() : null,
      followUpDate: _followUpDate,
    );

    // Conclude consultation
    repo.completeVisit(visit.id);

    setState(() {
      _selectedVisit = null;
      _activeDraft = null;
      _medicineItems.clear();
      _adviceController.clear();
      _summaryDraftController.clear();
      _summaryStatus = NoteSummaryStatus.idle;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Prescription released to patient and visit completed.'),
        backgroundColor: Color(0xFF047857),
      ),
    );
  }

  void _confirmCompleteConsultation(BuildContext context, ClinicRepository repo) {
    final visit = _selectedVisit;
    if (visit == null) return;

    // Milestone 1: Never silently publish unreleased drafts. Allow doctor to complete with advice only or no prescription.
    if (_medicineItems.isNotEmpty && (_activeDraft == null || _activeDraft!.status == PrescriptionStatus.draft)) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Unreleased Prescription Draft'),
          content: const Text(
            'You have prepared medicine items in draft that have not been officially released.\n\nCompleting the consultation without releasing will leave medicines unpublished for this visit. How would you like to proceed?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            OutlinedButton(
              onPressed: () {
                Navigator.pop(ctx);
                repo.completeVisit(visit.id);
                setState(() {
                  _selectedVisit = null;
                  _activeDraft = null;
                  _medicineItems.clear();
                  _adviceController.clear();
                  _summaryDraftController.clear();
                  _summaryStatus = NoteSummaryStatus.idle;
                });
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Consultation completed without issuing a prescription.')),
                );
              },
              child: const Text('Complete Without Prescription'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx);
                _openReviewAndReleaseDialog(context, repo);
              },
              child: const Text('Review & Release First'),
            ),
          ],
        ),
      );
      return;
    }

    // Complete consultation (advice only or already released)
    repo.completeVisit(visit.id);
    setState(() {
      _selectedVisit = null;
      _activeDraft = null;
      _medicineItems.clear();
      _adviceController.clear();
      _summaryDraftController.clear();
      _summaryStatus = NoteSummaryStatus.idle;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Consultation completed successfully.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = widget.repository;
    final allVisits = repo.allVisits;
    final isDesktop = MediaQuery.of(context).size.width >= 900;

    final inConsultationVisits = allVisits.where((v) => v.status == VisitStatus.inConsultation).toList();
    final waitingVisits = allVisits.where((v) => v.status == VisitStatus.checkedIn).toList();
    final completedVisits = allVisits.where((v) => v.status == VisitStatus.completed).toList();

    // Auto-select active consultation if none selected
    if (inConsultationVisits.isNotEmpty && (_selectedVisit == null || _selectedVisit!.status != VisitStatus.inConsultation)) {
      _loadVisitData(inConsultationVisits.first);
    }

    if (isDesktop) {
      return Scaffold(
        backgroundColor: AppColors.surfaceSubtle,
        body: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Left Column: Compact Queue Panel
            SizedBox(
              width: 320,
              child: Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(right: BorderSide(color: AppColors.cardBorder)),
                ),
                child: _buildQueueSidePanel(repo, waitingVisits, inConsultationVisits, completedVisits),
              ),
            ),

            // Right Column: Active Consultation Workspace
            Expanded(
              child: _selectedVisit != null
                  ? _buildConsultationMainWorkspace(repo)
                  : _buildNoActiveConsultationPlaceholder(waitingVisits),
            ),
          ],
        ),
      );
    } else {
      return Scaffold(
        backgroundColor: AppColors.surfaceSubtle,
        body: _selectedVisit != null
            ? _buildConsultationMainWorkspace(repo)
            : _buildQueueSidePanel(repo, waitingVisits, inConsultationVisits, completedVisits),
      );
    }
  }

  Widget _buildNoActiveConsultationPlaceholder(List<Visit> waiting) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.medical_services_outlined, size: 48, color: AppColors.mutedInk),
            const SizedBox(height: 16),
            const Text('No Active Consultation', style: AppTypography.heading2),
            const SizedBox(height: 8),
            Text(
              waiting.isNotEmpty
                  ? '${waiting.length} checked-in patient(s) waiting. Select "Start Consultation" on the left.'
                  : 'All appointments up to date. Reception will check in new arrivals.',
              style: AppTypography.bodySmall.copyWith(color: AppColors.mutedInk),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQueueSidePanel(
    ClinicRepository repo,
    List<Visit> waiting,
    List<Visit> inConsultation,
    List<Visit> completed,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          color: AppColors.warmWhite,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              const Text(
                'Today\'s Queue',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.inkBlue),
              ),
              Text(
                '${waiting.length} waiting · ${inConsultation.length} in room',
                style: const TextStyle(fontSize: 12, color: AppColors.inkMuted),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              if (inConsultation.isNotEmpty) ...[
                const Text('NOW IN ROOM', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF4338CA))),
                const SizedBox(height: 6),
                ...inConsultation.map((v) => _buildQueuePatientCard(repo, v, isCurrent: true)),
                const SizedBox(height: 16),
              ],
              Text('WAITING QUEUE (${waiting.length})', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.inkMuted)),
              const SizedBox(height: 6),
              if (waiting.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text('No patients currently waiting.', style: TextStyle(fontSize: 12, color: Colors.grey, fontStyle: FontStyle.italic)),
                )
              else
                ...waiting.map((v) => _buildQueuePatientCard(repo, v, isCurrent: false)),
              const SizedBox(height: 16),
              Text('COMPLETED (${completed.length})', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF047857))),
              const SizedBox(height: 6),
              ...completed.map((v) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.check_circle, size: 16, color: Color(0xFF047857)),
                    title: Text(v.patientName, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    subtitle: Text('Completed at ${_formatTime(v.completedAt ?? DateTime.now())}', style: const TextStyle(fontSize: 11)),
                  )),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildQueuePatientCard(ClinicRepository repo, Visit v, {required bool isCurrent}) {
    final slot = repo.findSlot(v.slotId);
    final timeStr = slot != null ? _formatTime(slot.startsAt) : '10:45 AM';

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: isCurrent ? AppColors.tealSurface : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: isCurrent ? AppColors.primaryTeal : AppColors.cardBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    v.patientName,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                ),
                Text(timeStr, style: const TextStyle(fontSize: 12, color: AppColors.inkMuted)),
              ],
            ),
            const SizedBox(height: 8),
            if (!isCurrent)
              FilledButton(
                key: Key('start_consultation_${v.id}'),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  minimumSize: const Size(double.infinity, 36),
                ),
                onPressed: () {
                  repo.startConsultation(v.id);
                  _loadVisitData(v);
                },
                child: const Text('Start Consultation', style: TextStyle(fontSize: 12)),
              )
            else
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 32),
                ),
                onPressed: () => _loadVisitData(v),
                child: const Text('Resume Active', style: TextStyle(fontSize: 12)),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildConsultationMainWorkspace(ClinicRepository repo) {
    final slot = repo.findSlot(_selectedVisit!.slotId);
    final timeStr = slot != null ? _formatTime(slot.startsAt) : '10:45 AM';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Consultation Header with persistent Patient Name, Date, Time
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          color: Colors.white,
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.tealSurface,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.person, color: AppColors.primaryTeal, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _selectedVisit!.patientName,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.inkBlue),
                    ),
                    Text(
                      'Visit Date: ${DateFormat('EEE, MMM d, yyyy').format(DateTime.now())} • Slot: $timeStr',
                      style: const TextStyle(fontSize: 13, color: AppColors.inkMuted),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primaryTeal,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                ),
                icon: const Icon(Icons.done_all_rounded, size: 18),
                label: const Text('Complete visit'),
                onPressed: () => _openReviewAndReleaseDialog(context, repo),
              ),
            ],
          ),
        ),

        // Tabs: Overview | Notes | Prescription Editor
        Container(
          color: Colors.white,
          child: TabBar(
            controller: _tabController,
            labelColor: AppColors.primaryTeal,
            unselectedLabelColor: AppColors.mutedInk,
            indicatorColor: AppColors.primaryTeal,
            indicatorWeight: 3,
            tabs: const [
              Tab(icon: Icon(Icons.info_outline, size: 18), text: 'Overview'),
              Tab(icon: Icon(Icons.edit_note, size: 18), text: 'Clinical Notes'),
              Tab(icon: Icon(Icons.medication_outlined, size: 18), text: 'Prescription Editor'),
              Tab(icon: Icon(Icons.biotech_outlined, size: 18), text: 'Diagnostics'),
            ],
          ),
        ),

        // Tab Views
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildOverviewTab(repo),
              _buildNotesTab(),
              _buildPrescriptionEditorTab(repo),
              _buildDiagnosticsTab(repo),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildOverviewTab(ClinicRepository repo) {
    final patientVisits = repo.getVisitsForPatient(_selectedVisit!.patientId);
    final pastVisits = patientVisits.where((v) => v.id != _selectedVisit!.id && v.status == VisitStatus.completed).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Current Consultation Summary', style: AppTypography.heading3),
          const SizedBox(height: 12),
          Card(
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: AppColors.cardBorder),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Patient: ${_selectedVisit!.patientName}', style: const TextStyle(fontWeight: FontWeight.bold)),
                  Text('Email: ${_selectedVisit!.patientEmail}'),
                  const Text('Status: In Room / Active Consultation'),
                  if (_selectedVisit!.leaveBy != null)
                    Text('Departure Deadline: ${_formatTime(_selectedVisit!.leaveBy!)}', style: const TextStyle(color: AppColors.warningAmber, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text('Previous Completed Visits (${pastVisits.length})', style: AppTypography.heading3),
          const SizedBox(height: 12),
          if (pastVisits.isEmpty)
            const Text('No previous clinic visits recorded for this patient.', style: TextStyle(color: Colors.grey, fontStyle: FontStyle.italic))
          else
            ...pastVisits.map((v) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: const Icon(Icons.history, color: AppColors.primaryTeal),
                    title: Text('Consultation on ${DateFormat('MMM d, yyyy').format(v.completedAt ?? DateTime.now())}'),
                    subtitle: Text(v.approvedInstructions ?? 'Completed'),
                  ),
                )),
        ],
      ),
    );
  }

  void _generateSummaryPreview() async {
    final text = _notesController.text.trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter clinical notes before generating summary.')),
      );
      return;
    }

    setState(() => _summaryStatus = NoteSummaryStatus.loading);
    await Future.delayed(const Duration(milliseconds: 300));

    setState(() {
      _sourceNoteAtSummary = text;
      _summaryDraftController.text =
          'Patient evaluated for presenting symptoms. Clinical examination completed and vitals checked. Outpatient conservative management plan initiated with scheduled follow-up.';
      _summaryStatus = NoteSummaryStatus.review;
    });
  }

  void _approveSummary() {
    if (_selectedVisit == null) return;
    widget.repository.savePrivateSummary(_selectedVisit!.id, _summaryDraftController.text.trim());
    setState(() => _summaryStatus = NoteSummaryStatus.approved);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Private clinical summary approved and saved.'),
        backgroundColor: Color(0xFF047857),
      ),
    );
  }

  Widget _buildNotesTab() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 760;
        final notesEditor = _buildSourceNotesEditor();
        final summaryPanel = _buildSummaryPanel();

        if (isWide) {
          return Padding(
            padding: const EdgeInsets.all(24),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 3, child: notesEditor),
                const SizedBox(width: 20),
                Expanded(flex: 2, child: summaryPanel),
              ],
            ),
          );
        } else {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(height: 380, child: notesEditor),
                const SizedBox(height: 20),
                summaryPanel,
              ],
            ),
          );
        }
      },
    );
  }

  Widget _buildSourceNotesEditor() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('Private Clinical Consultation Notes', style: AppTypography.heading3),
            Row(
              children: [
                Icon(
                  _isNotesDraftSaved ? Icons.check_circle_outline : Icons.edit,
                  size: 16,
                  color: _isNotesDraftSaved ? const Color(0xFF047857) : AppColors.warningAmber,
                ),
                const SizedBox(width: 4),
                Text(
                  _isNotesDraftSaved ? 'Draft saved' : 'Unsaved changes',
                  style: TextStyle(
                    fontSize: 12,
                    color: _isNotesDraftSaved ? const Color(0xFF047857) : AppColors.warningAmber,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(width: 12),
                FilledButton.tonal(
                  onPressed: _saveNotesDraft,
                  child: const Text('Save draft'),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),
        const Text(
          'Confidential doctor-facing notes. These are strictly excluded from patient-facing screens and printouts.',
          style: TextStyle(fontSize: 12, color: AppColors.inkMuted),
        ),
        const SizedBox(height: 16),
        Expanded(
          child: TextField(
            controller: _notesController,
            maxLines: null,
            expands: true,
            textAlignVertical: TextAlignVertical.top,
            decoration: InputDecoration(
              hintText: 'Enter clinical observations, vitals, examination findings, differential diagnosis...',
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: AppColors.cardBorder),
              ),
            ),
            onChanged: (text) {
              if (_isNotesDraftSaved) setState(() => _isNotesDraftSaved = false);
              // Milestone 6: Invalidate draft if its source note version changes!
              if (_summaryStatus == NoteSummaryStatus.review || _summaryStatus == NoteSummaryStatus.approved) {
                if (text.trim() != _sourceNoteAtSummary.trim()) {
                  setState(() {
                    _summaryStatus = NoteSummaryStatus.idle;
                  });
                }
              }
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSummaryPanel() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.auto_awesome, size: 18, color: AppColors.primaryTeal),
                  SizedBox(width: 6),
                  Text('Private Summary', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _summaryStatus == NoteSummaryStatus.approved
                      ? const Color(0xFFECFDF5)
                      : (_summaryStatus == NoteSummaryStatus.review
                          ? AppColors.tealSurface
                          : Colors.grey.shade100),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  _summaryStatus == NoteSummaryStatus.approved
                      ? 'Approved'
                      : (_summaryStatus == NoteSummaryStatus.review ? 'Review Draft' : 'Idle'),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: _summaryStatus == NoteSummaryStatus.approved
                        ? const Color(0xFF047857)
                        : (_summaryStatus == NoteSummaryStatus.review ? AppColors.primaryTeal : Colors.grey.shade700),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Assistant preview (replaceable provider). Kept strictly separate from patient instructions.',
            style: TextStyle(fontSize: 11, color: AppColors.inkMuted),
          ),
          const Divider(height: 20),

          // States: idle, loading, review, approved, unavailable, retry
          if (_summaryStatus == NoteSummaryStatus.idle) ...[
            const Spacer(),
            const Center(
              child: Text(
                'No draft summary generated yet.\nWrite clinical notes and click below to review a draft summary.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: AppColors.inkMuted),
              ),
            ),
            const Spacer(),
            FilledButton.tonalIcon(
              icon: const Icon(Icons.summarize_outlined, size: 18),
              label: const Text('Generate Draft Summary'),
              onPressed: _generateSummaryPreview,
            ),
          ] else if (_summaryStatus == NoteSummaryStatus.loading) ...[
            const Spacer(),
            const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(strokeWidth: 2),
                  SizedBox(height: 12),
                  Text('Generating draft summary...', style: TextStyle(fontSize: 12, color: AppColors.inkMuted)),
                ],
              ),
            ),
            const Spacer(),
          ] else if (_summaryStatus == NoteSummaryStatus.review) ...[
            const Text(
              'Inspect and edit the generated summary below:',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: TextField(
                controller: _summaryDraftController,
                maxLines: null,
                expands: true,
                textAlignVertical: TextAlignVertical.top,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: AppColors.surfaceSubtle,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                TextButton(
                  onPressed: () => setState(() => _summaryStatus = NoteSummaryStatus.idle),
                  child: const Text('Discard'),
                ),
                const Spacer(),
                FilledButton.icon(
                  icon: const Icon(Icons.check, size: 16),
                  label: const Text('Approve Summary'),
                  onPressed: _approveSummary,
                ),
              ],
            ),
          ] else if (_summaryStatus == NoteSummaryStatus.approved) ...[
            Expanded(
              child: SingleChildScrollView(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0FDF4),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFBBF7D0)),
                  ),
                  child: Text(
                    _summaryDraftController.text,
                    style: const TextStyle(fontSize: 13, height: 1.45, color: Color(0xFF166534)),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: const Icon(Icons.edit_note, size: 16),
              label: const Text('Edit Approved Summary'),
              onPressed: () => setState(() => _summaryStatus = NoteSummaryStatus.review),
            ),
          ] else if (_summaryStatus == NoteSummaryStatus.unavailable) ...[
            const Spacer(),
            const Center(
              child: Text(
                'Summary assistant currently unavailable.',
                style: TextStyle(fontSize: 12, color: Colors.red),
              ),
            ),
            const Spacer(),
            OutlinedButton(
              onPressed: _generateSummaryPreview,
              child: const Text('Retry'),
            ),
          ],
        ],
      ),
    );
  }

  // --- 5. PRESCRIPTION EDITOR TAB ---
  Widget _buildPrescriptionEditorTab(ClinicRepository repo) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header Row with Patient Context, Add Medicine & Save Draft
          Container(
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: AppColors.tealSurface,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(Icons.badge_outlined, color: AppColors.primaryTeal, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Prescription for ${_selectedVisit?.patientName ?? "Patient"} (ID: ${_selectedVisit?.patientId}) • Visit Date: ${DateFormat("MMM d, yyyy").format(repo.clock())}',
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AppColors.primaryTeal),
                  ),
                ),
              ],
            ),
          ),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Prescription Medicines (${_medicineItems.length})', style: AppTypography.heading3),
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton.icon(
                    icon: const Icon(Icons.bookmark_border, size: 16),
                    label: const Text('Save draft'),
                    onPressed: _savePrescriptionDraft,
                  ),
                  FilledButton.icon(
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Add medicine'),
                    onPressed: () {
                      _clearMedicineInputs();
                      setState(() {
                        _isAddingMedicine = true;
                        _editingMedicineIndex = null;
                      });
                    },
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Inline Medicine Editor (Expanded Form)
          if (_isAddingMedicine) ...[
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.primaryTeal, width: 1.5),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _editingMedicineIndex != null ? 'Edit Medicine Entry' : 'New Medicine Entry',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 16,
                    runSpacing: 12,
                    children: [
                      SizedBox(
                        width: 240,
                        child: TextField(
                          controller: _medNameController,
                          decoration: const InputDecoration(
                            labelText: 'Medicine Name & Strength *',
                            hintText: 'e.g. Amoxicillin 500mg',
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 140,
                        child: TextField(
                          controller: _medDosageController,
                          decoration: const InputDecoration(
                            labelText: 'Dose per Intake *',
                            hintText: 'e.g. 1 capsule',
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 140,
                        child: DropdownButtonFormField<String>(
                          initialValue: _medRoute,
                          isDense: true,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Route',
                            contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                          ),
                          items: const [
                            DropdownMenuItem(value: 'Oral', child: Text('Oral')),
                            DropdownMenuItem(value: 'Topical', child: Text('Topical')),
                            DropdownMenuItem(value: 'Inhalation', child: Text('Inhalation')),
                            DropdownMenuItem(value: 'Drops', child: Text('Drops')),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _medRoute = v);
                          },
                        ),
                      ),
                      SizedBox(
                        width: 180,
                        child: TextField(
                          controller: _medFreqController,
                          decoration: const InputDecoration(
                            labelText: 'Frequency / Timing *',
                            hintText: 'e.g. Twice daily after meals',
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 120,
                        child: TextField(
                          controller: _medDurationController,
                          decoration: const InputDecoration(
                            labelText: 'Duration *',
                            hintText: 'e.g. 5 days',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _medNotesController,
                    decoration: const InputDecoration(
                      labelText: 'Additional Instructions (optional)',
                      hintText: 'e.g. Finish entire course; drink plenty of water',
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () {
                          setState(() {
                            _isAddingMedicine = false;
                            _editingMedicineIndex = null;
                          });
                        },
                        child: const Text('Cancel'),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: _commitMedicineItem,
                        child: Text(_editingMedicineIndex != null ? 'Update Medicine' : 'Add to Prescription'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Medicines List (Collapsed summaries with reorder & remove actions)
          if (_medicineItems.isEmpty && !_isAddingMedicine)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: const Center(
                child: Text('No medicines added yet. Click "+ Add medicine" above or proceed with advice only.'),
              ),
            )
          else
            // Medicines List (Collapsed summaries with edit & remove actions)
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _medicineItems.length,
              itemBuilder: (context, index) {
                final item = _medicineItems[index];
                return Card(
                  key: ValueKey(item.id),
                  margin: const EdgeInsets.only(bottom: 8),
                  color: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: const BorderSide(color: AppColors.cardBorder),
                  ),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: AppColors.tealSurface,
                      child: Text('${index + 1}', style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primaryTeal)),
                    ),
                    title: Text(item.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                    subtitle: Text(
                      '${item.dosage} (${item.route}) • ${item.frequency} for ${item.duration}${item.instructions != null ? " • Note: ${item.instructions}" : ""}',
                      style: const TextStyle(fontSize: 12),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Move up',
                          icon: const Icon(Icons.arrow_upward, size: 18),
                          onPressed: index > 0 ? () => _moveMedicineUp(index) : null,
                        ),
                        IconButton(
                          tooltip: 'Move down',
                          icon: const Icon(Icons.arrow_downward, size: 18),
                          onPressed: index < _medicineItems.length - 1 ? () => _moveMedicineDown(index) : null,
                        ),
                        IconButton(
                          tooltip: 'Edit entry',
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          onPressed: () => _startEditMedicine(index),
                        ),
                        IconButton(
                          tooltip: 'Remove',
                          icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red),
                          onPressed: () {
                            setState(() => _medicineItems.removeAt(index));
                            _savePrescriptionDraft();
                          },
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),

          const SizedBox(height: 24),
          const Divider(),
          const SizedBox(height: 12),

          // General Advice & Follow-Up Date Section
          const Text('General Advice & Follow-Up', style: AppTypography.heading3),
          const SizedBox(height: 12),
          TextField(
            controller: _adviceController,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: 'General Advice & Recovery Guidance',
              hintText: 'e.g. Rest well, hydrate with warm water, avoid cold beverages.',
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              OutlinedButton.icon(
                icon: const Icon(Icons.calendar_month, color: AppColors.primaryTeal, size: 18),
                label: Text(
                  _followUpDate != null
                      ? 'Follow-up: ${DateFormat('MMM d, yyyy').format(_followUpDate!)}'
                      : 'Add Follow-up Date (Optional)',
                ),
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: DateTime.now().add(const Duration(days: 5)),
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 60)),
                  );
                  if (picked != null) {
                    setState(() => _followUpDate = picked);
                    _savePrescriptionDraft();
                  }
                },
              ),
              if (_followUpDate != null) ...[
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Clear follow-up',
                  icon: const Icon(Icons.close, size: 16),
                  onPressed: () {
                    setState(() => _followUpDate = null);
                    _savePrescriptionDraft();
                  },
                ),
              ],
            ],
          ),

          const SizedBox(height: 32),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                ),
                icon: const Icon(Icons.rate_review_outlined),
                label: const Text('Review Prescription & Complete Visit'),
                onPressed: () => _openReviewAndReleaseDialog(context, repo),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                ),
                icon: const Icon(Icons.check_circle_outline),
                label: const Text('Complete Consultation Only'),
                onPressed: () => _confirmCompleteConsultation(context, repo),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // --- Diagnostics Tab ---
  Widget _buildDiagnosticsTab(ClinicRepository repo) {
    final visit = _selectedVisit;
    if (visit == null) return const Center(child: Text('Select an active consultation.'));

    final orders = repo.getDiagnosticsForVisit(visit.id);
    final catalog = repo.diagnosticCatalog;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('In-Clinic Diagnostics (${orders.length})', style: AppTypography.heading3),
              PopupMenuButton<DiagnosticTest>(
                tooltip: 'Attach diagnostic test request',
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.primaryTeal,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.add, size: 18, color: Colors.white),
                      SizedBox(width: 6),
                      Text('Order Test Request', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                    ],
                  ),
                ),
                onSelected: (test) {
                  repo.orderDiagnosticTest(
                    visitId: visit.id,
                    patientId: visit.patientId,
                    patientName: visit.patientName,
                    testId: test.id,
                  );
                  setState(() {});
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Ordered ${test.name} for ${visit.patientName}.')),
                  );
                },
                itemBuilder: (ctx) => catalog.map((t) => PopupMenuItem(
                  value: t,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      Text('${t.category} • ₹${t.price} • ${t.collectionDurationMinutes}m', style: const TextStyle(fontSize: 11, color: AppColors.mutedInk)),
                    ],
                  ),
                )).toList(),
              ),
            ],
          ),
          const SizedBox(height: 16),

          if (orders.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.cardBorder)),
              child: const Center(
                child: Text('No diagnostic tests ordered for this consultation yet.\nUse "Order Test Request" above to prescribe in-clinic diagnostics.', textAlign: TextAlign.center, style: TextStyle(color: AppColors.mutedInk)),
              ),
            )
          else
            ...orders.map((o) {
              final cat = catalog.firstWhere((t) => t.id == o.testId);
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.cardBorder)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(o.testName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                        Chip(label: Text(o.status.name.toUpperCase()), visualDensity: VisualDensity.compact),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text('Prep: ${cat.preparationInstructions}', style: const TextStyle(fontSize: 12, color: AppColors.mutedInk)),
                    if (o.reportSummary != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(color: AppColors.tealSurface, borderRadius: BorderRadius.circular(8)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('RELEASED LAB REPORT:', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.primaryTeal)),
                            const SizedBox(height: 4),
                            Text(o.reportSummary!, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                            if (o.testMetrics != null) ...[
                              const SizedBox(height: 6),
                              ...o.testMetrics!.entries.map((e) => Text('• ${e.key}: ${e.value}', style: const TextStyle(fontSize: 12))),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}
