import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/prescription.dart';
import '../services/clinic_repository.dart';
import '../services/clinic_scope.dart';
import '../theme/app_theme.dart';

class PatientPrescriptionsScreen extends StatefulWidget {
  final String? initialPrescriptionId;

  const PatientPrescriptionsScreen({super.key, this.initialPrescriptionId});

  @override
  State<PatientPrescriptionsScreen> createState() => _PatientPrescriptionsScreenState();
}

class _PatientPrescriptionsScreenState extends State<PatientPrescriptionsScreen> {
  Prescription? _selectedPrescription;
  bool _initializedSelection = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initializedSelection) {
      final repo = ClinicScope.of(context);
      final user = repo.currentUser;
      final patientId = user?.id ?? repo.currentPatient?.id ?? '';
      final prescriptions = repo.getPrescriptionsForPatient(patientId);

      if (widget.initialPrescriptionId != null) {
        _selectedPrescription = prescriptions.where((p) => p.id == widget.initialPrescriptionId).firstOrNull;
      }
      _initializedSelection = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = ClinicScope.of(context);
    final user = repo.currentUser;
    final patientId = user?.id ?? repo.currentPatient?.id ?? '';
    final prescriptions = repo.getPrescriptionsForPatient(patientId);

    return Scaffold(
      backgroundColor: AppColors.warmWhite,
      appBar: AppBar(
        title: const Text('My Prescriptions'),
      ),
      body: SafeArea(
        child: prescriptions.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: const BoxDecoration(
                          color: AppColors.tealSurface,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.medication_outlined, size: 40, color: AppColors.primaryTeal),
                      ),
                      const SizedBox(height: 16),
                      const Text('No Prescriptions Yet', style: AppTypography.heading2),
                      const SizedBox(height: 8),
                      Text(
                        'Prescriptions issued by Dr Meera following your consultation will appear here automatically.',
                        style: AppTypography.bodySmall.copyWith(color: AppColors.mutedInk),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              )
            : LayoutBuilder(
                builder: (context, constraints) {
                  final isWide = constraints.maxWidth >= 800;

                  if (isWide) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Left List
                        SizedBox(
                          width: 320,
                          child: Container(
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              border: Border(right: BorderSide(color: AppColors.cardBorder)),
                            ),
                            child: _buildPrescriptionsList(
                              prescriptions,
                              onSelect: (p) => setState(() => _selectedPrescription = p),
                              selectedId: _selectedPrescription?.id ?? prescriptions.first.id,
                            ),
                          ),
                        ),
                        // Right Document View
                        Expanded(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.all(28),
                            child: _buildPrescriptionDocument(
                              _selectedPrescription ?? prescriptions.first,
                              repo,
                            ),
                          ),
                        ),
                      ],
                    );
                  } else {
                    if (_selectedPrescription != null) {
                      return SingleChildScrollView(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TextButton.icon(
                              icon: const Icon(Icons.arrow_back, size: 18),
                              label: const Text('Back to prescriptions list'),
                              onPressed: () => setState(() => _selectedPrescription = null),
                            ),
                            const SizedBox(height: 12),
                            _buildPrescriptionDocument(_selectedPrescription!, repo),
                          ],
                        ),
                      );
                    } else {
                      return _buildPrescriptionsList(
                        prescriptions,
                        onSelect: (p) => setState(() => _selectedPrescription = p),
                      );
                    }
                  }
                },
              ),
      ),
    );
  }

  Widget _buildPrescriptionsList(
    List<Prescription> list, {
    required ValueChanged<Prescription> onSelect,
    String? selectedId,
  }) {
    final dateFormat = DateFormat('MMM d, yyyy');

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: list.length,
      itemBuilder: (context, index) {
        final p = list[index];
        final isSelected = p.id == selectedId;

        return Card(
          elevation: isSelected ? 2 : 0,
          margin: const EdgeInsets.only(bottom: 12),
          color: isSelected ? AppColors.tealSurface : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: isSelected ? AppColors.primaryTeal : AppColors.cardBorder),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            leading: CircleAvatar(
              backgroundColor: isSelected ? AppColors.primaryTeal : AppColors.warmWhite,
              child: Icon(
                Icons.receipt_long,
                color: isSelected ? Colors.white : AppColors.primaryTeal,
                size: 20,
              ),
            ),
            title: Text(
              'Issued on ${dateFormat.format(p.issuedAt)}',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            subtitle: Text(
              '${p.doctorName} • ${p.medicines.length} medicine(s)${p.revision > 1 ? " (Rev ${p.revision})" : ""}',
              style: const TextStyle(fontSize: 12),
            ),
            trailing: const Icon(Icons.chevron_right, size: 20),
            onTap: () => onSelect(p),
          ),
        );
      },
    );
  }

  Widget _buildPrescriptionDocument(Prescription p, ClinicRepository repo) {
    final dateFormat = DateFormat('EEEE, MMMM d, yyyy');
    final timeFormat = DateFormat('hh:mm a');

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: Container(
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.cardBorder),
            boxShadow: const [
              BoxShadow(
                color: Color(0x08000000),
                blurRadius: 18,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Clinic Letterhead Banner
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.tealSurface,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.local_hospital_rounded, color: AppColors.primaryTeal, size: 32),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Apollo Clinic', style: AppTypography.heading2.copyWith(fontSize: 22)),
                        const Text(
                          'Indiranagar Clinic • General Outpatient Department',
                          style: TextStyle(color: AppColors.mutedInk, fontSize: 13),
                        ),
                        const Text(
                          'Phone: +91 80 2345 6789 • clinic@apolloclinic.com',
                          style: TextStyle(color: AppColors.mutedInk, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  // Print / Save Action Button
                  OutlinedButton.icon(
                    icon: const Icon(Icons.print_outlined, size: 18),
                    label: const Text('Print / Save'),
                    onPressed: () => _openPrintPreviewDialog(context, p),
                  ),
                ],
              ),

              const SizedBox(height: 20),
              const Divider(thickness: 1.5),
              const SizedBox(height: 12),

              // Patient & Doctor Metadata Grid
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.warmWhite,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Wrap(
                  spacing: 32,
                  runSpacing: 12,
                  children: [
                    _buildMetaField('Patient Name', p.patientName),
                    _buildMetaField('Doctor', p.doctorName),
                    _buildMetaField('Issue Date', '${dateFormat.format(p.issuedAt)} at ${timeFormat.format(p.issuedAt)}'),
                    _buildMetaField('Status', p.revision > 1 ? 'Released (Revision ${p.revision})' : 'Official Release'),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Rx Symbol & Prescribed Medications Table (Wide table on desktop, stacked on mobile)
              Row(
                children: [
                  const Text(
                    '℞',
                    style: TextStyle(
                      fontFamily: 'serif',
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      color: AppColors.deepTeal,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text('Prescribed Medications', style: AppTypography.heading3.copyWith(fontSize: 18)),
                ],
              ),
              const SizedBox(height: 12),

              LayoutBuilder(
                builder: (context, constraints) {
                  final isNarrow = constraints.maxWidth < 540;
                  if (p.medicines.isEmpty) {
                    return Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text('No medicines prescribed. Non-pharmacological recovery advice only.', style: TextStyle(fontStyle: FontStyle.italic)),
                    );
                  }
                  if (isNarrow) {
                    return Column(
                      children: p.medicines.map((m) => Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceSubtle,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.cardBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(m.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                            const SizedBox(height: 4),
                            Text('${m.dosage} (${m.route}) • ${m.frequency} for ${m.duration}', style: const TextStyle(fontSize: 12)),
                            if (m.instructions != null && m.instructions!.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(m.instructions!, style: const TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: AppColors.mutedInk)),
                            ],
                          ],
                        ),
                      )).toList(),
                    );
                  }
                  return Table(
                    border: TableBorder.all(color: AppColors.cardBorder, width: 1, borderRadius: BorderRadius.circular(8)),
                    columnWidths: const {
                      0: FlexColumnWidth(4),
                      1: FlexColumnWidth(3),
                      2: FlexColumnWidth(3),
                    },
                    children: [
                      const TableRow(
                        decoration: BoxDecoration(color: Color(0xFFF1F5F9)),
                        children: [
                          Padding(padding: EdgeInsets.all(10), child: Text('Medicine', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13))),
                          Padding(padding: EdgeInsets.all(10), child: Text('Dosage & Route', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13))),
                          Padding(padding: EdgeInsets.all(10), child: Text('Frequency & Duration', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13))),
                        ],
                      ),
                      ...p.medicines.map((m) {
                        return TableRow(
                          children: [
                            Padding(
                              padding: const EdgeInsets.all(10),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(m.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                  if (m.instructions != null && m.instructions!.isNotEmpty)
                                    Text(m.instructions!, style: const TextStyle(fontSize: 11, color: AppColors.mutedInk, fontStyle: FontStyle.italic)),
                                ],
                              ),
                            ),
                            Padding(padding: const EdgeInsets.all(10), child: Text('${m.dosage} (${m.route})', style: const TextStyle(fontSize: 12))),
                            Padding(padding: const EdgeInsets.all(10), child: Text('${m.frequency} for ${m.duration}', style: const TextStyle(fontSize: 12))),
                          ],
                        );
                      }),
                    ],
                  );
                },
              ),

              // General Advice Section
              if (p.generalAdvice != null && p.generalAdvice!.isNotEmpty) ...[
                const SizedBox(height: 24),
                Text('Doctor Advice & Care Instructions', style: AppTypography.heading3.copyWith(fontSize: 16)),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.warmWhite,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.cardBorder),
                  ),
                  child: Text(
                    p.generalAdvice!,
                    style: const TextStyle(fontSize: 13, height: 1.45, color: AppColors.inkBlue),
                  ),
                ),
              ],

              // Follow-up recommendation
              if (p.followUpDate != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFECFDF5),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFA7F3D0)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.event_repeat, color: Color(0xFF047857), size: 18),
                      const SizedBox(width: 10),
                      Text(
                        'Follow-up in clinic on: ${DateFormat('EEEE, MMMM d, yyyy').format(p.followUpDate!)}',
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF047857)),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 36),
              const Divider(),
              const SizedBox(height: 12),

              // Sign-off signature footer
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 8,
                children: [
                  const Text('Digitally Verified Consultation Record', style: TextStyle(fontSize: 11, color: AppColors.mutedInk)),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(p.doctorName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      const Text('General Outpatient Physician', style: TextStyle(fontSize: 11, color: AppColors.mutedInk)),
                      const Text('Reg: MCI-849204-BLR', style: TextStyle(fontSize: 10, color: AppColors.mutedInk)),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMetaField(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 11, color: AppColors.mutedInk, fontWeight: FontWeight.w500)),
        const SizedBox(height: 2),
        Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.inkBlue)),
      ],
    );
  }

  void _openPrintPreviewDialog(BuildContext context, Prescription p) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.print_outlined, color: AppColors.primaryTeal),
            const SizedBox(width: 8),
            Expanded(child: Text('Print Document — ${p.patientName}')),
          ],
        ),
        content: SizedBox(
          width: 500,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('APOLLO CLINIC OUTPATIENT PRESCRIPTION', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, letterSpacing: 0.5)),
                Text('Issued: ${DateFormat("EEEE, MMMM d, yyyy").format(p.issuedAt)}'),
                Text('Doctor: ${p.doctorName}'),
                Text('Patient: ${p.patientName} (ID: ${p.patientId})'),
                const Divider(height: 20),
                const Text('MEDICATIONS:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                const SizedBox(height: 6),
                ...p.medicines.map((m) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text('• ${m.name} — ${m.dosage} (${m.route}), ${m.frequency} for ${m.duration}${m.instructions != null ? " [${m.instructions}]" : ""}'),
                )),
                if (p.generalAdvice != null && p.generalAdvice!.isNotEmpty) ...[
                  const Divider(height: 20),
                  const Text('ADVICE:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  Text(p.generalAdvice!),
                ],
                if (p.followUpDate != null) ...[
                  const SizedBox(height: 8),
                  Text('Follow-up Date: ${DateFormat("MMM d, yyyy").format(p.followUpDate!)}', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF047857))),
                ],
                const Divider(height: 20),
                const Text('Digitally Verified & Encrypted Clinic Record', style: TextStyle(fontSize: 11, color: AppColors.mutedInk)),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
          FilledButton.icon(
            icon: const Icon(Icons.print, size: 16),
            label: const Text('Print Now'),
            onPressed: () {
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Prescription for ${p.patientName} formatted for clean PDF/print output.'),
                  backgroundColor: AppColors.deepTeal,
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
