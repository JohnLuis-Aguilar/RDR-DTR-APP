import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/time/app_time.dart';
import '../../core/utils/hours.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/loading_view.dart';
import '../../core/widgets/status_chip.dart';
import '../../data/models/attendance_record.dart';
import '../../data/models/cutoff.dart';
import '../../data/providers.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  final Cutoff _current = Cutoff.current();
  late final Cutoff _previous = _current.previous();
  late Cutoff _selected = _current;

  @override
  Widget build(BuildContext context) {
    final attendance = ref.watch(attendanceForCutoffProvider(_selected));

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(attendanceForCutoffProvider);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          Text('History', style: AppTypography.h1()),
          const SizedBox(height: 4),
          Text(
            'Your daily time records by cut-off period.',
            style: AppTypography.body(size: 13, color: AppColors.muted),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: const Text('This cut-off'),
                selected: _selected == _current,
                selectedColor: AppColors.blue50,
                side: const BorderSide(color: AppColors.hairline),
                onSelected: (_) => setState(() => _selected = _current),
              ),
              ChoiceChip(
                label: const Text('Previous'),
                selected: _selected == _previous,
                selectedColor: AppColors.blue50,
                side: const BorderSide(color: AppColors.hairline),
                onSelected: (_) => setState(() => _selected = _previous),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(_selected.label, style: AppTypography.caption(size: 12)),
          const SizedBox(height: 14),
          attendance.when(
            loading: () => const SizedBox(
              height: 220,
              child: LoadingView(message: 'Loading records'),
            ),
            error: (error, stackTrace) => AppCard(
              child: Text(
                'Could not load your records. Pull down to refresh.',
                style: AppTypography.body(size: 14, color: AppColors.danger),
              ),
            ),
            data: (records) {
              if (records.isEmpty) {
                return const AppCard(
                  child: EmptyState(
                    title: 'No records yet',
                    message: 'Time in from the Clock tab and your records will appear here.',
                    icon: Icons.event_note_outlined,
                  ),
                );
              }
              return Column(
                children: [
                  for (final record in records)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: AttendanceTile(record: record),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class AttendanceTile extends StatelessWidget {
  const AttendanceTile({super.key, required this.record});

  final AttendanceRecord record;

  StatusChip get _chip {
    if (record.isOpen) return StatusChip.open;
    if (record.status == 'missing_out') return StatusChip.missing;
    if (record.status == 'edited') return StatusChip.edited;
    return StatusChip.completed;
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                DateFormat('EEE, MMM d').format(record.workDate),
                style: AppTypography.strong(size: 14),
              ),
              const Spacer(),
              _chip,
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _Field(
                  label: 'TIME IN',
                  value: AppTime.timeLabel(record.timeIn),
                ),
              ),
              Expanded(
                child: _Field(
                  label: 'TIME OUT',
                  value: AppTime.timeLabel(record.timeOut),
                ),
              ),
              Expanded(
                child: _Field(
                  label: 'HOURS',
                  value: formatHours(record.worked),
                ),
              ),
            ],
          ),
          if (record.note != null && record.note!.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.canvasSoft,
                borderRadius: BorderRadius.circular(7),
              ),
              child: Text(
                record.note!,
                style: AppTypography.body(size: 12, color: AppColors.muted),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTypography.label(size: 10)),
        const SizedBox(height: 4),
        Text(value, style: AppTypography.number(size: 14)),
      ],
    );
  }
}
