import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/time/app_time.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/loading_view.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/section_header.dart';
import '../../data/models/leave_request.dart';
import '../../data/providers.dart';
import '../leave/leave_status_chip.dart';
import 'admin_widgets.dart';

class AdminLeaveScreen extends ConsumerStatefulWidget {
  const AdminLeaveScreen({super.key});

  @override
  ConsumerState<AdminLeaveScreen> createState() => _AdminLeaveScreenState();
}

class _AdminLeaveScreenState extends ConsumerState<AdminLeaveScreen> {
  String _status = 'pending';

  static const _options = <({String value, String label})>[
    (value: 'pending', label: 'Pending'),
    (value: 'approved', label: 'Approved'),
    (value: 'rejected', label: 'Rejected'),
    (value: 'cancelled', label: 'Cancelled'),
    (value: 'all', label: 'All requests'),
  ];

  String? get _statusFilter => _status == 'all' ? null : _status;

  @override
  Widget build(BuildContext context) {
    final leaves = ref.watch(adminLeavesProvider(_statusFilter));
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(adminLeavesProvider(_statusFilter));
        try {
          await ref.read(adminLeavesProvider(_statusFilter).future);
        } catch (_) {}
      },
      child: ListView(
        padding: const EdgeInsets.all(20),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          PageHeader(
            title: 'Leave',
            subtitle: 'Review absence requests from employees',
            actions: [
              SizedBox(
                width: 200,
                child: _StatusSelector(
                  value: _status,
                  options: _options,
                  onChanged: (value) => setState(() => _status = value),
                ),
              ),

            ],
          ),
          const SizedBox(height: 16),
          leaves.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: LoadingView(message: 'Loading leave requests'),
            ),
            error: (error, _) => AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Could not load leave requests',
                    style: AppTypography.strong(size: 15),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    error.toString().replaceFirst('Exception: ', ''),
                    style: AppTypography.body(size: 13, color: AppColors.muted),
                  ),
                  const SizedBox(height: 12),
                  SecondaryButton(
                    label: 'Try again',
                    icon: Icons.refresh,
                    expand: false,
                    onPressed: () =>
                        ref.invalidate(adminLeavesProvider(_statusFilter)),
                  ),
                ],
              ),
            ),
            data: (list) {
              if (list.isEmpty) {
                return AppCard(
                  padding: EdgeInsets.zero,
                  child: EmptyState(
                    title: _status == 'pending'
                        ? 'No pending requests'
                        : 'No leave requests',
                    message: _status == 'pending'
                        ? 'New absence requests from employees will appear here.'
                        : 'Try another status filter.',
                    icon: Icons.beach_access_outlined,
                  ),
                );
              }
              return Column(
                children: [
                  for (final leave in list)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _LeaveRow(
                        leave: leave,
                        onApprove: leave.isPending
                            ? () => _review(leave, approve: true)
                            : null,
                        onReject: leave.isPending
                            ? () => _review(leave, approve: false)
                            : null,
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

  Future<void> _review(LeaveRequest leave, {required bool approve}) async {
    final done = await showDialog<bool>(
      context: context,
      builder: (context) => _ReviewDialog(leave: leave, approve: approve),
    );
    if (!mounted || done != true) return;
    ref.invalidate(adminLeavesProvider);
    ref.invalidate(adminLeavesForCutoffProvider);
    ref.invalidate(dashboardProvider);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(approve ? 'Leave approved.' : 'Leave rejected.'),
      ),
    );
  }
}

class _StatusSelector extends StatelessWidget {
  const _StatusSelector({
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String value;
  final List<({String value, String label})> options;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: AppColors.canvas,
        border: Border.all(color: AppColors.hairline),
        borderRadius: BorderRadius.circular(8),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isExpanded: true,
          borderRadius: BorderRadius.circular(10),
          icon: const Icon(
            Icons.keyboard_arrow_down,
            size: 18,
            color: AppColors.muted,
          ),
          style: AppTypography.body(size: 13, color: AppColors.ink),
          items: [
            for (final option in options)
              DropdownMenuItem(value: option.value, child: Text(option.label)),
          ],
          onChanged: (value) {
            if (value != null) onChanged(value);
          },
        ),
      ),
    );
  }
}

class _LeaveRow extends StatelessWidget {
  const _LeaveRow({
    required this.leave,
    this.onApprove,
    this.onReject,
  });

  final LeaveRequest leave;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;

  @override
  Widget build(BuildContext context) {
    final profile = leave.profile;
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (profile != null)
                EmployeeAvatar(profile: profile, size: 40)
              else
                const CircleAvatar(
                  radius: 20,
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
                        LeaveStatusChip(
                          status: leave.status,
                          label: leave.statusLabel,
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      profile?.employeeCode ?? '—',
                      style: AppTypography.caption(size: 12),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${AppTime.monthDay(leave.startDate)} – '
                      '${AppTime.monthDay(leave.endDate)}  ·  '
                      '${leave.dayCount} day${leave.dayCount == 1 ? '' : 's'}',
                      style: AppTypography.body(size: 13),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      leave.reasonLabel,
                      style: AppTypography.strong(
                        size: 12,
                        color: AppColors.royal600,
                      ),
                    ),
                    if (leave.note != null &&
                        leave.note!.trim().isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        leave.note!,
                        style: AppTypography.caption(size: 12),
                      ),
                    ],
                    if (leave.reviewNote != null &&
                        leave.reviewNote!.trim().isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Reviewer note: ${leave.reviewNote}',
                        style: AppTypography.caption(size: 12),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (onApprove != null || onReject != null) ...[
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (onReject != null)
                  SecondaryButton(
                    label: 'Reject',
                    icon: Icons.close,
                    expand: false,
                    height: 38,
                    color: AppColors.danger,
                    onPressed: onReject,
                  ),
                if (onReject != null && onApprove != null)
                  const SizedBox(width: 8),
                if (onApprove != null)
                  PrimaryButton(
                    label: 'Approve',
                    icon: Icons.check,
                    expand: false,
                    height: 38,
                    background: AppColors.success,
                    onPressed: onApprove,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ReviewDialog extends ConsumerStatefulWidget {
  const _ReviewDialog({required this.leave, required this.approve});

  final LeaveRequest leave;
  final bool approve;

  @override
  ConsumerState<_ReviewDialog> createState() => _ReviewDialogState();
}

class _ReviewDialogState extends ConsumerState<_ReviewDialog> {
  final _note = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(leaveRepositoryProvider).review(
        id: widget.leave.id,
        status: widget.approve ? 'approved' : 'rejected',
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
    final leave = widget.leave;
    return AlertDialog(
      title: Text(widget.approve ? 'Approve leave' : 'Reject leave'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${leave.profile?.fullName ?? 'Employee'} · '
              '${leave.reasonLabel}',
              style: AppTypography.strong(size: 14),
            ),
            const SizedBox(height: 2),
            Text(
              '${AppTime.monthDay(leave.startDate)} – '
              '${AppTime.monthDay(leave.endDate)} '
              '(${leave.dayCount} day${leave.dayCount == 1 ? '' : 's'})',
              style: AppTypography.caption(size: 12),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _note,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: 'Note to employee (optional)',
                hintText: widget.approve
                    ? 'Approved as requested'
                    : 'Explain the rejection',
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
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy ? null : _submit,
          style: FilledButton.styleFrom(
            backgroundColor: widget.approve
                ? AppColors.success
                : AppColors.danger,
          ),
          child: _busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(widget.approve ? 'Approve' : 'Reject'),
        ),
      ],
    );
  }
}
