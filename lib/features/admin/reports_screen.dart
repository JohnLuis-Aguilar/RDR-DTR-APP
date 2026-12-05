import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/hours.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/loading_view.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/section_header.dart';
import '../../data/models/attendance_record.dart';
import '../../data/models/cutoff.dart';
import '../../data/models/leave_request.dart';
import '../../data/models/profile.dart';
import '../../data/providers.dart';
import '../reports/export_service.dart';
import 'admin_widgets.dart';

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  Cutoff _cutoff = Cutoff.current();
  bool _busy = false;
  String? _format;

  @override
  Widget build(BuildContext context) {
    final records = ref.watch(adminAttendanceProvider(_cutoff));
    final employees = ref.watch(employeesProvider);
    final leaves = ref.watch(adminLeavesForCutoffProvider(_cutoff));
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        PageHeader(
          title: 'Reports',
          subtitle: 'Semi-monthly totals ready for payroll',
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
        const SizedBox(height: 18),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              const SectionHeader(
                title: 'Export',
                subtitle: 'Download the selected cut-off',
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  SecondaryButton(
                    label: _busy && _format == 'CSV'
                        ? 'Preparing…'
                        : 'Download CSV',
                    icon: Icons.table_view_outlined,
                    expand: false,
                    onPressed: _busy ? null : () => _export('csv'),
                  ),
                  SecondaryButton(
                    label: _busy && _format == 'XLSX'
                        ? 'Preparing…'
                        : 'Download Excel',
                    icon: Icons.grid_on_outlined,
                    expand: false,
                    onPressed: _busy ? null : () => _export('xlsx'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'CSV contains cut-off totals per employee. '
                'Excel adds daily detail and leave sheets.',
                style: AppTypography.caption(size: 12),
              ),
              if (records.hasValue)
                Text(
                  '${records.value!.length} daily '
                  'record${records.value!.length == 1 ? '' : 's'} '
                  'in this cut-off.',
                  style: AppTypography.caption(size: 12),
                ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _SummaryPreview(
          cutoff: _cutoff,
          records: records,
          employees: employees,
          leaves: leaves,
        ),
      ],
    );
  }

  Future<void> _export(String format) async {
    setState(() {
      _busy = true;
      _format = format.toUpperCase();
    });
    try {
      final records = await ref.read(adminAttendanceProvider(_cutoff).future);
      final employees = await ref.read(employeesProvider.future);
      final leaves = await ref
          .read(adminLeavesForCutoffProvider(_cutoff).future);
      final base = ExportService.baseName(_cutoff);
      final path = format == 'csv'
          ? await ExportService.save(
              baseName: base,
              bytes: ExportService.csvBytes(
                records: records,
                employees: employees,
                leaves: leaves,
                cutoff: _cutoff,
              ),
              extension: 'csv',
              mimeType: MimeType.csv,
            )
          : await ExportService.save(
              baseName: base,
              bytes: ExportService.xlsxBytes(
                records: records,
                employees: employees,
                leaves: leaves,
                cutoff: _cutoff,
              ),
              extension: 'xlsx',
              mimeType: MimeType.microsoftExcel,
            );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            path == null || path.trim().isEmpty
                ? 'Export complete.'
                : 'Saved to $path',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Export failed: $error')));
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _format = null;
        });
      }
    }
  }
}

class _SummaryPreview extends StatelessWidget {
  const _SummaryPreview({
    required this.cutoff,
    required this.records,
    required this.employees,
    required this.leaves,
  });

  final Cutoff cutoff;
  final AsyncValue<List<AttendanceRecord>> records;
  final AsyncValue<List<Profile>> employees;
  final AsyncValue<List<LeaveRequest>> leaves;

  @override
  Widget build(BuildContext context) {
    return records.when(
      loading: () => const AppCard(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 30),
          child: LoadingView(message: 'Loading summary'),
        ),
      ),
      error: (error, _) => AppCard(
        child: Text(
          'Could not load summary: '
          '${error.toString().replaceFirst('Exception: ', '')}',
          style: AppTypography.body(size: 13, color: AppColors.danger),
        ),
      ),
      data: (recordList) => employees.when(
        loading: () => const AppCard(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 30),
            child: LoadingView(message: 'Loading employees'),
          ),
        ),
        error: (error, _) => AppCard(
          child: Text(
            'Could not load employees: '
            '${error.toString().replaceFirst('Exception: ', '')}',
            style: AppTypography.body(size: 13, color: AppColors.danger),
          ),
        ),
        data: (employeeList) => leaves.when(
          loading: () => const AppCard(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 30),
              child: LoadingView(message: 'Loading leave'),
            ),
          ),
          error: (error, _) => AppCard(
            child: Text(
              'Could not load leave: '
              '${error.toString().replaceFirst('Exception: ', '')}',
              style: AppTypography.body(size: 13, color: AppColors.danger),
            ),
          ),
          data: (leaveList) {
            final summary = ExportService.buildSummary(
              recordList,
              employeeList,
              leaves: leaveList,
              cutoff: cutoff,
            );
            return AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
                    child: SectionHeader(
                      title: 'Cut-off summary',
                      subtitle:
                          '${cutoff.label} · '
                          '${recordList.length} daily '
                          'record${recordList.length == 1 ? '' : 's'}',
                    ),
                  ),
                  const Divider(),
                  if (summary.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 18),
                      child: EmptyState(
                        title: 'Nothing to summarize',
                        message: 'Add employees and attendance records first.',
                        icon: Icons.bar_chart_outlined,
                      ),
                    )
                  else ...[
                    const Padding(
                      padding: EdgeInsets.fromLTRB(20, 10, 20, 10),
                      child: _SummaryHeader(),
                    ),
                    const Divider(),
                    for (var i = 0; i < summary.length; i++) ...[
                      if (i > 0)
                        const Divider(height: 1, indent: 20, endIndent: 20),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 10,
                        ),
                        child: _SummaryRow(row: summary[i]),
                      ),
                    ],
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _SummaryHeader extends StatelessWidget {
  const _SummaryHeader();

  @override
  Widget build(BuildContext context) {
    final style = AppTypography.label(size: 10);
    return Row(
      children: [
        Expanded(child: Text('EMPLOYEE', style: style)),
        SizedBox(
          width: 52,
          child: Text('DAYS', textAlign: TextAlign.right, style: style),
        ),
        SizedBox(
          width: 52,
          child: Text('LEAVE', textAlign: TextAlign.right, style: style),
        ),
        SizedBox(
          width: 92,
          child: Text('HOURS', textAlign: TextAlign.right, style: style),
        ),
      ],
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.row});

  final ExportSummaryRow row;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        EmployeeAvatar(profile: row.profile, size: 32),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                row.profile.fullName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.strong(size: 13),
              ),
              Text(
                row.profile.employeeCode,
                style: AppTypography.caption(size: 11),
              ),
            ],
          ),
        ),
        SizedBox(
          width: 52,
          child: Text(
            '${row.days}',
            textAlign: TextAlign.right,
            style: AppTypography.number(size: 13),
          ),
        ),
        SizedBox(
          width: 52,
          child: Text(
            '${row.leaveDays}',
            textAlign: TextAlign.right,
            style: AppTypography.number(size: 13),
          ),
        ),
        SizedBox(
          width: 92,
          child: Text(
            formatHours(row.total),
            textAlign: TextAlign.right,
            style: AppTypography.number(size: 13),
          ),
        ),
      ],
    );
  }
}
