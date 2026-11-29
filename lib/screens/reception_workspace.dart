import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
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
  DateTime _toIst(DateTime utcTime) {
    return utcTime.add(const Duration(hours: 5, minutes: 30));
  }

  String _formatTime(DateTime utcTime) {
    return DateFormat('hh:mm a').format(_toIst(utcTime));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.repository,
      builder: (context, _) {
        final repo = widget.repository;
        final allVisits = repo.allVisits;

        final scheduled = allVisits.where((v) => v.status == VisitStatus.booked).toList();
        final waiting = allVisits.where((v) => v.status == VisitStatus.checkedIn).toList();
        final inConsultation = allVisits.where((v) => v.status == VisitStatus.inConsultation).toList();
        final completed = allVisits.where((v) => v.status == VisitStatus.completed).toList();

        return Scaffold(
      backgroundColor: AppColors.surfaceSubtle,
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Reception Desk',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.inkBlue),
            ),
            Text(
              "Today's Live Queue Management",
              style: TextStyle(fontSize: 12, color: AppColors.inkMuted),
            ),
          ],
        ),
        actions: [
          Container(
            margin: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: repo.isQueuePaused ? AppColors.amberSurface : AppColors.greenSurface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: repo.isQueuePaused ? AppColors.amberBorder : AppColors.greenBorder,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  repo.isQueuePaused ? Icons.pause_circle_filled_rounded : Icons.play_circle_filled_rounded,
                  size: 14,
                  color: repo.isQueuePaused ? AppColors.amberWarning : AppColors.greenSuccess,
                ),
                const SizedBox(width: 4),
                Text(
                  repo.isQueuePaused ? 'Queue Paused' : 'Queue Active',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: repo.isQueuePaused ? AppColors.amberDark : AppColors.greenSuccess,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Queue Control Station Panel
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
                      const Row(
                        children: [
                          Icon(Icons.tune_rounded, size: 18, color: AppColors.deepTeal),
                          SizedBox(width: 8),
                          Text(
                            'Queue Delay & Flow Controls',
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.inkBlue),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      const Text(
                        'Delay adjustments and queue pauses instantly update patients\' My Visit screen in real time.',
                        style: TextStyle(fontSize: 12, color: AppColors.inkMuted),
                      ),
                      const SizedBox(height: AppSpacing.sm),

                      // Delay Presets
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            const Text('Announce Delay: ', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                            const SizedBox(width: 8),
                            _DelayChip(
                              label: 'On Time (0m)',
                              minutes: 0,
                              currentDelay: repo.queueDelayMinutes,
                              onSelected: () => repo.setQueueDelay(0),
                            ),
                            const SizedBox(width: 6),
                            _DelayChip(
                              label: '+10 min',
                              minutes: 10,
                              currentDelay: repo.queueDelayMinutes,
                              onSelected: () => repo.setQueueDelay(10),
                            ),
                            const SizedBox(width: 6),
                            _DelayChip(
                              label: '+15 min',
                              minutes: 15,
                              currentDelay: repo.queueDelayMinutes,
                              onSelected: () => repo.setQueueDelay(15),
                            ),
                            const SizedBox(width: 6),
                            _DelayChip(
                              label: '+30 min',
                              minutes: 30,
                              currentDelay: repo.queueDelayMinutes,
                              onSelected: () => repo.setQueueDelay(30),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),

                      // Pause & Resume Queue Buttons
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.xs,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (!repo.isQueuePaused)
                            OutlinedButton.icon(
                              key: const Key('pause_queue_button'),
                              onPressed: () {
                                repo.pauseQueue();
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Queue paused. Patients now see "Timing pending".'),
                                    backgroundColor: AppColors.amberDark,
                                  ),
                                );
                              },
                              icon: const Icon(Icons.pause_circle_outline, size: 18, color: AppColors.amberWarning),
                              label: const Text('Pause Queue (Unknown restart)', style: TextStyle(color: AppColors.amberDark)),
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
                            'Active delay: +${repo.queueDelayMinutes} min',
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
                ),

                const SizedBox(height: AppSpacing.md),

                // 2. Scheduled Appointments (Booked, awaiting arrival)
                _QueueSection(
                  title: 'Scheduled Bookings (Awaiting Arrival)',
                  count: scheduled.length,
                  badgeColor: AppColors.deepTealLight,
                  badgeTextColor: AppColors.deepTeal,
                  emptyMessage: 'No scheduled arrivals pending. New bookings will appear here.',
                  children: scheduled.map((visit) {
                    final slot = repo.getSlotById(visit.slotId);
                    final timeStr = slot != null ? _formatTime(slot.startsAt) : '10:45 AM';

                    return _ReceptionVisitCard(
                      visit: visit,
                      timeLabel: timeStr,
                      statusLabel: 'Booked',
                      statusColor: AppColors.deepTeal,
                      actionLabel: 'Check in ${visit.patientName.split(" ").first}',
                      actionKey: Key('check_in_${visit.id}'),
                      onAction: () {
                        repo.checkInPatient(visit.id);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('${visit.patientName} checked in. Moved to waiting queue.'),
                            backgroundColor: AppColors.greenSuccess,
                          ),
                        );
                      },
                    );
                  }).toList(),
                ),

                const SizedBox(height: AppSpacing.md),

                // 3. Waiting Room Queue (Checked in)
                _QueueSection(
                  title: 'Waiting in Clinic',
                  count: waiting.length,
                  badgeColor: AppColors.greenSurface,
                  badgeTextColor: AppColors.greenSuccess,
                  emptyMessage: 'No patients waiting in clinic.',
                  children: waiting.map((visit) {
                    final slot = repo.getSlotById(visit.slotId);
                    final timeStr = slot != null ? _formatTime(slot.startsAt) : '10:45 AM';
                    final checkedInStr = visit.checkedInAt != null
                        ? DateFormat('hh:mm a').format(_toIst(visit.checkedInAt!))
                        : 'Just now';

                    return _ReceptionVisitCard(
                      visit: visit,
                      timeLabel: timeStr,
                      statusLabel: 'Waiting (Arrived $checkedInStr)',
                      statusColor: AppColors.greenSuccess,
                      isWaiting: true,
                    );
                  }).toList(),
                ),

                const SizedBox(height: AppSpacing.md),

                // 4. In Consultation
                _QueueSection(
                  title: 'In Consultation with Dr Meera',
                  count: inConsultation.length,
                  badgeColor: const Color(0xFFEDE9FE),
                  badgeTextColor: const Color(0xFF6D28D9),
                  emptyMessage: 'Doctor is ready for the next patient.',
                  children: inConsultation.map((visit) {
                    final slot = repo.getSlotById(visit.slotId);
                    final timeStr = slot != null ? _formatTime(slot.startsAt) : '10:45 AM';

                    return _ReceptionVisitCard(
                      visit: visit,
                      timeLabel: timeStr,
                      statusLabel: 'In Progress',
                      statusColor: const Color(0xFF6D28D9),
                      isReadOnly: true,
                    );
                  }).toList(),
                ),

                const SizedBox(height: AppSpacing.md),

                // 5. Completed Visits
                _QueueSection(
                  title: 'Completed Today',
                  count: completed.length,
                  badgeColor: AppColors.surfaceBorderSubtle,
                  badgeTextColor: AppColors.inkMuted,
                  emptyMessage: 'Completed consultations will be cataloged here.',
                  children: completed.map((visit) {
                    final slot = repo.getSlotById(visit.slotId);
                    final timeStr = slot != null ? _formatTime(slot.startsAt) : '10:45 AM';

                    return _ReceptionVisitCard(
                      visit: visit,
                      timeLabel: timeStr,
                      statusLabel: 'Completed',
                      statusColor: AppColors.inkLight,
                      isReadOnly: true,
                    );
                  }).toList(),
                ),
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

class _DelayChip extends StatelessWidget {
  final String label;
  final int minutes;
  final int currentDelay;
  final VoidCallback onSelected;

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
      key: Key('delay_chip_$minutes'),
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => onSelected(),
      labelStyle: TextStyle(
        fontSize: 11,
        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
        color: isSelected ? AppColors.surfaceWhite : AppColors.inkBlue,
      ),
      selectedColor: AppColors.amberDark,
      backgroundColor: AppColors.surfaceWhite,
      visualDensity: VisualDensity.compact,
    );
  }
}

class _QueueSection extends StatelessWidget {
  final String title;
  final int count;
  final Color badgeColor;
  final Color badgeTextColor;
  final String emptyMessage;
  final List<Widget> children;

  const _QueueSection({
    required this.title,
    required this.count,
    required this.badgeColor,
    required this.badgeTextColor,
    required this.emptyMessage,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.inkBlue),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: badgeColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: badgeTextColor),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          if (children.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: Text(
                emptyMessage,
                style: const TextStyle(fontSize: 12, color: AppColors.inkLight, fontStyle: FontStyle.italic),
              ),
            )
          else
            ...children,
        ],
      ),
    );
  }
}

class _ReceptionVisitCard extends StatelessWidget {
  final Visit visit;
  final String timeLabel;
  final String statusLabel;
  final Color statusColor;
  final String? actionLabel;
  final Key? actionKey;
  final VoidCallback? onAction;
  final bool isWaiting;
  final bool isReadOnly;

  const _ReceptionVisitCard({
    required this.visit,
    required this.timeLabel,
    required this.statusLabel,
    required this.statusColor,
    this.actionLabel,
    this.actionKey,
    this.onAction,
    this.isWaiting = false,
    this.isReadOnly = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: AppColors.deepTealLight,
            child: Text(
              visit.patientName.isNotEmpty ? visit.patientName[0] : 'P',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.deepTeal),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  visit.patientName,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.inkBlue),
                ),
                Text(
                  'Scheduled: $timeLabel · $statusLabel',
                  style: TextStyle(fontSize: 12, color: statusColor, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
          if (actionLabel != null && onAction != null)
            FilledButton(
              key: actionKey,
              onPressed: onAction,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.deepTeal,
                minimumSize: const Size(120, 38),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              child: Text(actionLabel!, style: const TextStyle(fontSize: 12)),
            )
          else if (isWaiting)
            const Text(
              'Awaiting Dr Meera',
              style: TextStyle(fontSize: 11, color: AppColors.greenSuccess, fontWeight: FontWeight.w600),
            ),
        ],
      ),
    );
  }
}
