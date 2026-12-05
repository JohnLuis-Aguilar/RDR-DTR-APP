import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/time/app_time.dart';
import '../../core/utils/hours.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/loading_view.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/status_chip.dart';
import '../../data/models/app_settings.dart';
import '../../data/models/attendance_record.dart';
import '../../data/models/cutoff.dart';
import '../../data/providers.dart';
import 'admin_widgets.dart';

class AdminAttendanceScreen extends ConsumerStatefulWidget {
  const AdminAttendanceScreen({super.key});

  @override
  ConsumerState<AdminAttendanceScreen> createState() =>
      _AdminAttendanceScreenState();
}

class _AdminAttendanceScreenState extends ConsumerState<AdminAttendanceScreen> {
  Cutoff _cutoff = Cutoff.current();
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final records = ref.watch(adminAttendanceProvider(_cutoff));
    final settings = ref.watch(settingsProvider).valueOrNull;
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(adminAttendanceProvider(_cutoff));
        try {
          await ref.read(adminAttendanceProvider(_cutoff).future);
        } catch (_) {}
      },
      child: ListView(
        padding: const EdgeInsets.all(20),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          PageHeader(
            title: 'Attendance',
            subtitle: 'Review and correct daily records',
            actions: [
              SizedBox(
                width: 250,
                child: CutoffSelector(
                  value: _cutoff,
                  options: Cutoff.current().recent(count: 12),
                  onChanged: (cutoff) => setState(() => _cutoff = cutoff),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            decoration: const InputDecoration(
              hintText: 'Search by employee or ID',
              prefixIcon: Icon(Icons.search, size: 18),
            ),
            onChanged: (value) =>
                setState(() => _query = value.trim().toLowerCase()),
          ),
          const SizedBox(height: 14),
          records.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: LoadingView(message: 'Loading attendance'),
            ),
            error: (error, _) => AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Could not load attendance',
                    style: AppTypography.strong(size: 15),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    error.toString().replaceFirst('Exception: ', ''),
                    style: AppTypography.body(size: 13, color: AppColors.muted),
                  ),
                ],
              ),
            ),
            data: (list) {
              final filtered = list.where((record) {
                if (_query.isEmpty) return true;
                final name = record.profile?.fullName.toLowerCase() ?? '';
                final code = record.profile?.employeeCode.toLowerCase() ?? '';
                return name.contains(_query) || code.contains(_query);
              }).toList();
              if (filtered.isEmpty) {
                return AppCard(
                  padding: EdgeInsets.zero,
                  child: EmptyState(
                    title: _query.isEmpty
                        ? 'No records in this cut-off'
                        : 'No matching records',
                    message: _query.isEmpty
                        ? 'Attendance records will appear here once employees clock in.'
                        : 'Try a different name or employee ID.',
                    icon: Icons.fact_check_outlined,
                  ),
                );
              }
              return Column(
                children: [
                  for (final record in filtered)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _AttendanceRow(
                        record: record,
                        settings: settings,
                        onEdit: () => _edit(record),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Future<void> _edit(AttendanceRecord record) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => _AttendanceEditDialog(record: record),
    );
    if (!mounted || saved != true) return;
    ref.invalidate(adminAttendanceProvider(_cutoff));
    ref.invalidate(dashboardProvider);
  }
}

class _AttendanceRow extends StatelessWidget {
  const _AttendanceRow({
    required this.record,
    required this.settings,
    required this.onEdit,
  });

  final AttendanceRecord record;
  final AppSettings? settings;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final profile = record.profile;
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (profile != null)
            EmployeeAvatar(profile: profile, size: 38)
          else
            const CircleAvatar(
              radius: 19,
              backgroundColor: AppColors.blue50,
              child: Icon(
                Icons.person_outline,
                size: 18,
                color: AppColors.royal600,
              ),
            ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        profile?.fullName ?? 'Unknown employee',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.strong(size: 14),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _chip(),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  '${profile?.employeeCode ?? '—'}  ·  '
                  '${AppTime.dateLabel(record.workDate)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.caption(size: 12),
                ),
                const SizedBox(height: 3),
                Text(
                  '${AppTime.timeLabel(record.timeIn)} – '
                  '${AppTime.timeLabel(record.timeOut)}  ·  '
                  '${formatHours(record.worked)}',
                  style: AppTypography.number(size: 12),
                ),
                if (record.note != null && record.note!.trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Note: ${record.note}',
                    style: AppTypography.caption(size: 11),
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            onPressed: onEdit,
            tooltip: 'Edit record',
            icon: const Icon(Icons.edit_outlined, size: 18),
          ),
        ],
      ),
    );
  }

  StatusChip _chip() {
    if (record.status == 'edited') return StatusChip.edited;
    if (record.timeIn == null) {
      return const StatusChip(label: 'Absent', color: AppColors.danger);
    }
    if (record.timeOut == null) return StatusChip.open;
    if (settings?.isLate(record.timeIn!) ?? false) return StatusChip.late;
    return StatusChip.completed;
  }
}

class _AttendanceEditDialog extends ConsumerStatefulWidget {
  const _AttendanceEditDialog({required this.record});

  final AttendanceRecord record;

  @override
  ConsumerState<_AttendanceEditDialog> createState() =>
      _AttendanceEditDialogState();
}

class _AttendanceEditDialogState extends ConsumerState<_AttendanceEditDialog> {
  late TimeOfDay? _timeIn = _toTod(widget.record.timeIn);
  late TimeOfDay? _timeOut = _toTod(widget.record.timeOut);
  late bool _noOut = widget.record.timeOut == null;
  late final _note = TextEditingController(text: widget.record.note ?? '');
  bool _busy = false;
  String? _error;

  static TimeOfDay? _toTod(DateTime? value) =>
      value == null ? null : TimeOfDay(hour: value.hour, minute: value.minute);

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickIn() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _timeIn ?? const TimeOfDay(hour: 8, minute: 0),
    );
    if (picked != null && mounted) setState(() => _timeIn = picked);
  }

  Future<void> _pickOut() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _timeOut ?? _timeIn ?? const TimeOfDay(hour: 17, minute: 0),
    );
    if (picked != null && mounted) {
      setState(() {
        _timeOut = picked;
        _noOut = false;
      });
    }
  }

  Future<void> _save() async {
    final timeIn = _timeIn;
    if (timeIn == null) {
      setState(() => _error = 'Time in is required.');
      return;
    }
    final inDate = AppTime.combine(widget.record.workDate, timeIn);
    DateTime? timeOut;
    if (!_noOut) {
      final out = _timeOut;
      if (out == null) {
        setState(() => _error = 'Pick a time out or mark it as missing.');
        return;
      }
      var candidate = AppTime.combine(widget.record.workDate, out);
      if (!candidate.isAfter(inDate)) {
        candidate = candidate.add(const Duration(days: 1));
      }
      timeOut = candidate;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(adminRepositoryProvider)
          .editAttendance(
            id: widget.record.id,
            timeIn: inDate,
            timeOut: timeOut,
            note: _note.text.trim().isEmpty ? null : _note.text.trim(),
          );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit attendance'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.record.profile?.fullName ?? 'Employee',
                style: AppTypography.strong(size: 15),
              ),
              const SizedBox(height: 2),
              Text(
                AppTime.dateLabel(widget.record.workDate),
                style: AppTypography.caption(size: 12),
              ),
              const SizedBox(height: 16),
              _TimeButton(
                label: 'Time in',
                value: _timeIn,
                onTap: _busy ? null : _pickIn,
              ),
              const SizedBox(height: 12),
              _TimeButton(
                label: 'Time out',
                value: _noOut ? null : _timeOut,
                onTap: _busy ? null : _pickOut,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('No time-out yet'),
                subtitle: const Text('Leave the record open (missing out).'),
                value: _noOut,
                onChanged: _busy
                    ? null
                    : (value) => setState(() => _noOut = value),
              ),
              TextField(
                controller: _note,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Note (optional)',
                  hintText: 'Reason for the correction',
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: AppTypography.body(size: 13, color: AppColors.danger),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: _busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Save changes'),
        ),
      ],
    );
  }
}

class _TimeButton extends StatelessWidget {
  const _TimeButton({required this.label, required this.value, this.onTap});

  final String label;
  final TimeOfDay? value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: const Icon(Icons.schedule, size: 18),
        ),
        child: Text(
          value?.format(context) ?? 'Select time',
          style: AppTypography.body(
            size: 14,
            color: value == null ? AppColors.muted : AppColors.ink,
          ),
        ),
      ),
    );
  }
}
