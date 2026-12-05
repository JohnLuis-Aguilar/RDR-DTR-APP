import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/time/app_time.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/loading_view.dart';
import '../../core/widgets/primary_button.dart';
import '../../data/models/leave_request.dart';
import '../../data/providers.dart';
import '../leave/leave_status_chip.dart';

class LeaveScreen extends ConsumerStatefulWidget {
  const LeaveScreen({super.key});

  @override
  ConsumerState<LeaveScreen> createState() => _LeaveScreenState();
}

class _LeaveScreenState extends ConsumerState<LeaveScreen> {
  String? _statusFilter;

  @override
  Widget build(BuildContext context) {
    final leaves = ref.watch(myLeaveProvider);
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(myLeaveProvider);
        try {
          await ref.read(myLeaveProvider.future);
        } catch (_) {}
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          Text('Leave', style: AppTypography.h1()),
          const SizedBox(height: 4),
          Text(
            'File absence requests and track their approval.',
            style: AppTypography.body(size: 13, color: AppColors.muted),
          ),
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Need time off?', style: AppTypography.h3()),
                const SizedBox(height: 4),
                Text(
                  'Pick your dates and reason. An administrator will review '
                  'the request.',
                  style: AppTypography.body(size: 13, color: AppColors.muted),
                ),
                const SizedBox(height: 14),
                PrimaryButton(
                  label: 'Request leave',
                  icon: Icons.add_circle_outline,
                  onPressed: _openRequest,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            children: [
              _FilterChip(
                label: 'All',
                selected: _statusFilter == null,
                onSelected: () => setState(() => _statusFilter = null),
              ),
              _FilterChip(
                label: 'Pending',
                selected: _statusFilter == 'pending',
                onSelected: () => setState(() => _statusFilter = 'pending'),
              ),
              _FilterChip(
                label: 'Approved',
                selected: _statusFilter == 'approved',
                onSelected: () => setState(() => _statusFilter = 'approved'),
              ),
              _FilterChip(
                label: 'Rejected',
                selected: _statusFilter == 'rejected',
                onSelected: () => setState(() => _statusFilter = 'rejected'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          leaves.when(
            loading: () => const SizedBox(
              height: 180,
              child: LoadingView(message: 'Loading leave requests'),
            ),
            error: (error, _) => AppCard(
              child: Text(
                'Could not load your leave requests. '
                '${error.toString().replaceFirst('Exception: ', '')}',
                style: AppTypography.body(size: 13, color: AppColors.danger),
              ),
            ),
            data: (list) {
              final filtered = _statusFilter == null
                  ? list
                  : list.where((leave) => leave.status == _statusFilter).toList();
              if (filtered.isEmpty) {
                return AppCard(
                  child: EmptyState(
                    title: _statusFilter == null
                        ? 'No leave requests yet'
                        : 'Nothing here',
                    message: _statusFilter == null
                        ? 'File a request to keep your attendance record accurate.'
                        : 'No leave requests match this filter.',
                    icon: Icons.beach_access_outlined,
                  ),
                );
              }
              return Column(
                children: [
                  for (final leave in filtered)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _LeaveCard(
                        leave: leave,
                        onCancel: leave.isPending
                            ? () => _cancel(leave)
                            : null,
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Future<void> _openRequest() async {
    final created = await showDialog<bool>(
      context: context,
      builder: (context) => const _LeaveRequestDialog(),
    );
    if (!mounted || created != true) return;
    ref.invalidate(myLeaveProvider);
    ref.invalidate(dashboardProvider);
    ref.invalidate(reminderSyncProvider);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Leave request submitted.')),
    );
  }

  Future<void> _cancel(LeaveRequest leave) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel leave request?'),
        content: Text(
          '${leave.reasonLabel} from ${AppTime.monthDay(leave.startDate)} '
          'to ${AppTime.monthDay(leave.endDate)} will be withdrawn.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Cancel request'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(leaveRepositoryProvider).cancel(leave.id);
      ref.invalidate(myLeaveProvider);
      ref.invalidate(dashboardProvider);
      ref.invalidate(reminderSyncProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Leave request cancelled.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Could not cancel: ${error.toString().replaceFirst('Exception: ', '')}',
          ),
        ),
      );
    }
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: AppColors.blue50,
      side: const BorderSide(color: AppColors.hairline),
      onSelected: (_) => onSelected(),
    );
  }
}

class _LeaveCard extends StatelessWidget {
  const _LeaveCard({required this.leave, this.onCancel});

  final LeaveRequest leave;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(leave.reasonLabel, style: AppTypography.strong(size: 15)),
              ),
              LeaveStatusChip(status: leave.status, label: leave.statusLabel),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(
                Icons.date_range_outlined,
                size: 15,
                color: AppColors.muted,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${AppTime.monthDay(leave.startDate)} – '
                  '${AppTime.monthDay(leave.endDate)}',
                  style: AppTypography.body(size: 13),
                ),
              ),
              Text(
                '${leave.dayCount} day${leave.dayCount == 1 ? '' : 's'}',
                style: AppTypography.caption(size: 12),
              ),
            ],
          ),
          if (leave.note != null && leave.note!.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              leave.note!,
              style: AppTypography.body(size: 12, color: AppColors.muted),
            ),
          ],
          if (leave.reviewNote != null &&
              leave.reviewNote!.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.canvasSoft,
                borderRadius: BorderRadius.circular(7),
              ),
              child: Text(
                'Reviewer: ${leave.reviewNote}',
                style: AppTypography.body(size: 12, color: AppColors.muted),
              ),
            ),
          ],
          if (onCancel != null) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: SecondaryButton(
                label: 'Cancel request',
                icon: Icons.close,
                expand: false,
                height: 38,
                color: AppColors.danger,
                onPressed: onCancel,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _LeaveRequestDialog extends ConsumerStatefulWidget {
  const _LeaveRequestDialog();

  @override
  ConsumerState<_LeaveRequestDialog> createState() =>
      _LeaveRequestDialogState();
}

class _LeaveRequestDialogState extends ConsumerState<_LeaveRequestDialog> {
  DateTimeRange? _range;
  String? _reason;
  final _note = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickRange() async {
    final today = AppTime.dateOnly(AppTime.now());
    final picked = await showDateRangePicker(
      context: context,
      firstDate: today,
      lastDate: DateTime(today.year + 1, today.month, today.day),
      initialDateRange: _range,
      helpText: 'Select leave dates',
    );
    if (picked != null && mounted) setState(() => _range = picked);
  }

  Future<void> _submit() async {
    final range = _range;
    if (range == null) {
      setState(() => _error = 'Pick the dates for your leave.');
      return;
    }
    if (_reason == null) {
      setState(() => _error = 'Choose a reason.');
      return;
    }
    if (_reason == 'other' && _note.text.trim().isEmpty) {
      setState(() => _error = 'Describe the reason for "Other".');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(leaveRepositoryProvider).fileLeave(
        start: range.start,
        end: range.end,
        reason: _reason!,
        note: _note.text,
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
    final range = _range;
    return AlertDialog(
      title: const Text('Request leave'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                onTap: _busy ? null : _pickRange,
                borderRadius: BorderRadius.circular(6),
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Dates',
                    suffixIcon: Icon(Icons.date_range, size: 18),
                  ),
                  child: Text(
                    range == null
                        ? 'Select a date range'
                        : '${AppTime.monthDay(range.start)} – '
                              '${AppTime.monthDay(range.end)} '
                              '(${range.duration.inDays + 1} days)',
                    style: AppTypography.body(
                      size: 14,
                      color: range == null ? AppColors.muted : AppColors.ink,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _reason,
                decoration: const InputDecoration(labelText: 'Reason'),
                items: [
                  for (final reason in LeaveRequest.reasonValues)
                    DropdownMenuItem(
                      value: reason,
                      child: Text(LeaveRequest.reasonLabelFor(reason)),
                    ),
                ],
                onChanged: _busy
                    ? null
                    : (value) => setState(() => _reason = value),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _note,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: _reason == 'other'
                      ? 'Details (required)'
                      : 'Note (optional)',
                  hintText: 'Anything your reviewer should know',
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
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Submit request'),
        ),
      ],
    );
  }
}
