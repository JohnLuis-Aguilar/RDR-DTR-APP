import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/time/app_time.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/loading_view.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/stat_tile.dart';
import '../../core/widgets/status_chip.dart';
import '../../data/models/app_settings.dart';
import '../../data/models/attendance_record.dart';
import '../../data/models/dashboard_data.dart';
import '../../data/providers.dart';
import 'admin_widgets.dart';

class AdminDashboardScreen extends ConsumerWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboard = ref.watch(dashboardProvider);
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(dashboardProvider);
        try {
          await ref.read(dashboardProvider.future);
        } catch (_) {}
      },
      child: dashboard.when(
        loading: () =>
            const Center(child: LoadingView(message: 'Loading dashboard')),
        error: (error, _) => AdminErrorView(
          error: error,
          onRetry: () => ref.invalidate(dashboardProvider),
        ),
        data: (data) => _DashboardContent(data: data),
      ),
    );
  }
}

class _DashboardContent extends StatelessWidget {
  const _DashboardContent({required this.data});

  final DashboardData data;

  @override
  Widget build(BuildContext context) {
    final records = [...data.records]
      ..sort(
        (a, b) => (a.profile?.fullName ?? '').toLowerCase().compareTo(
          (b.profile?.fullName ?? '').toLowerCase(),
        ),
      );
    return ListView(
      padding: const EdgeInsets.all(20),
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        PageHeader(
          title: 'Dashboard',
          subtitle: AppTime.dateLabel(AppTime.now()),
        ),
        const SizedBox(height: 18),
        _StatsGrid(data: data),
        const SizedBox(height: 18),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
                child: SectionHeader(
                  title: "Today's attendance",
                  subtitle: records.isEmpty
                      ? 'No records yet'
                      : '${records.length} '
                            'employee${records.length == 1 ? '' : 's'} recorded',
                ),
              ),
              const Divider(),
              if (records.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 18),
                  child: EmptyState(
                    title: 'No attendance yet',
                    message: 'Records will appear here as employees clock in.',
                    icon: Icons.fact_check_outlined,
                  ),
                )
              else
                for (var i = 0; i < records.length; i++) ...[
                  if (i > 0)
                    const Divider(height: 1, indent: 20, endIndent: 20),
                  _TodayRow(record: records[i], settings: data.settings),
                ],
            ],
          ),
        ),
        const SizedBox(height: 18),
        _ScheduleCard(settings: data.settings),
      ],
    );
  }
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.data});

  final DashboardData data;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 1000 ? 4 : 2;
        const gap = 12.0;
        final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            SizedBox(
              width: width,
              child: StatTile(
                label: 'Headcount',
                value: '${data.headcount}',
                icon: Icons.groups_outlined,
                color: AppColors.navy700,
                hint: 'Active employees',
              ),
            ),
            SizedBox(
              width: width,
              child: StatTile(
                label: 'Present',
                value: '${data.present}',
                icon: Icons.how_to_reg_outlined,
                color: AppColors.success,
                hint: 'Clocked in today',
              ),
            ),
            SizedBox(
              width: width,
              child: StatTile(
                label: 'Late',
                value: '${data.late}',
                icon: Icons.schedule_outlined,
                color: AppColors.warning,
                hint: 'Past grace period',
              ),
            ),
            SizedBox(
              width: width,
              child: StatTile(
                label: 'On leave',
                value: '${data.onLeave}',
                icon: Icons.beach_access_outlined,
                color: AppColors.royal600,
                hint: 'Approved leave today',
              ),
            ),
            SizedBox(
              width: width,
              child: StatTile(
                label: 'Absent',
                value: '${data.absent}',
                icon: Icons.person_off_outlined,
                color: AppColors.danger,
                hint: 'No clock-in, not on leave',
              ),
            ),
          ],
        );
      },
    );
  }
}

class _TodayRow extends StatelessWidget {
  const _TodayRow({required this.record, required this.settings});

  final AttendanceRecord record;
  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    final profile = record.profile;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Row(
        children: [
          if (profile != null)
            EmployeeAvatar(profile: profile)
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
                Text(
                  profile?.fullName ?? 'Unknown employee',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.strong(size: 14),
                ),
                const SizedBox(height: 2),
                Text(
                  [profile?.employeeCode, profile?.position]
                      .where((value) => value != null && value.isNotEmpty)
                      .join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.caption(size: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              _statusChip(),
              const SizedBox(height: 4),
              Text(
                '${AppTime.timeLabel(record.timeIn)} → '
                '${AppTime.timeLabel(record.timeOut)}',
                style: AppTypography.number(size: 11),
              ),
            ],
          ),
        ],
      ),
    );
  }

  StatusChip _statusChip() {
    if (record.timeIn == null) {
      return const StatusChip(label: 'Absent', color: AppColors.danger);
    }
    if (record.isOpen) return StatusChip.open;
    if (settings.isLate(record.timeIn!)) return StatusChip.late;
    return StatusChip.completed;
  }
}

class _ScheduleCard extends StatelessWidget {
  const _ScheduleCard({required this.settings});

  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(
            title: 'Work rules',
            subtitle: 'Applied to all employees',
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 28,
            runSpacing: 14,
            children: [
              _Info(
                label: 'Schedule',
                value: '${settings.workStartLabel} – ${settings.workEndLabel}',
              ),
              _Info(
                label: 'Grace period',
                value: '${settings.graceMinutes} minutes',
              ),
              const _Info(label: 'Cut-off', value: 'Semi-monthly'),
              _Info(label: 'Time zone', value: settings.timezone),
            ],
          ),
        ],
      ),
    );
  }
}

class _Info extends StatelessWidget {
  const _Info({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label.toUpperCase(), style: AppTypography.label(size: 10)),
        const SizedBox(height: 3),
        Text(value, style: AppTypography.strong(size: 13)),
      ],
    );
  }
}
