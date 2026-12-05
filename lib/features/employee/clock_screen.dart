import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/time/app_time.dart';
import '../../core/utils/hours.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/loading_view.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/status_chip.dart';
import '../../data/models/attendance_record.dart';
import '../../data/models/cutoff.dart';
import '../../data/providers.dart';

class ClockScreen extends ConsumerStatefulWidget {
  const ClockScreen({super.key});

  @override
  ConsumerState<ClockScreen> createState() => _ClockScreenState();
}

class _ClockScreenState extends ConsumerState<ClockScreen> {
  Timer? _timer;
  DateTime _now = AppTime.now();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = AppTime.now());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _clockIn() => _runClock(
    () => ref.read(attendanceRepositoryProvider).clockIn(),
    'Timed in successfully.',
  );

  Future<void> _clockOut() => _runClock(
    () => ref.read(attendanceRepositoryProvider).clockOut(),
    'Timed out successfully.',
  );

  Future<void> _runClock(
    Future<void> Function() action,
    String successMessage,
  ) async {
    setState(() => _busy = true);
    try {
      await action();
      ref.invalidate(currentAttendanceProvider);
      ref.invalidate(attendanceForCutoffProvider);
      _showMessage(successMessage);
    } catch (error) {
      _showMessage(
        error.toString().replaceFirst('Exception: ', ''),
        error: true,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showMessage(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? AppColors.danger : AppColors.navy900,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cutoff = ref.watch(currentCutoffProvider);
    final today = ref.watch(currentAttendanceProvider);
    final cutoffAttendance = ref.watch(attendanceForCutoffProvider(cutoff));
    final profile = ref.watch(currentProfileProvider);

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(currentAttendanceProvider);
        ref.invalidate(attendanceForCutoffProvider);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          _HeaderCard(now: _now, name: profile?.fullName ?? ''),
          const SizedBox(height: 14),
          today.when(
            loading: () => const AppCard(
              child: SizedBox(
                height: 150,
                child: LoadingView(message: 'Checking today'),
              ),
            ),
            error: (error, stackTrace) => AppCard(
              child: Text(
                'Could not load today\'s record. Pull down to refresh.',
                style: AppTypography.body(size: 14, color: AppColors.danger),
              ),
            ),
            data: (record) => _TodayCard(
              record: record,
              busy: _busy,
              onClockIn: _clockIn,
              onClockOut: _clockOut,
            ),
          ),
          const SizedBox(height: 14),
          _CutoffCard(cutoff: cutoff, attendance: cutoffAttendance),
        ],
      ),
    );
  }
}

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({required this.now, required this.name});

  final DateTime now;
  final String name;

  String get _greeting {
    if (now.hour < 12) return 'Good morning';
    if (now.hour < 18) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final firstName = name.trim().isEmpty ? '' : name.trim().split(' ').first;
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.navy900, AppColors.navy700],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.calendar_today_outlined,
                size: 14,
                color: Colors.white70,
              ),
              const SizedBox(width: 7),
              Text(
                AppTime.dateLabel(now),
                style: AppTypography.caption(size: 12, color: Colors.white70),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                DateFormat('h:mm').format(now),
                style: AppTypography.display(46, color: Colors.white),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 8, bottom: 8),
                child: Text(
                  '${DateFormat('ss').format(now)} ${DateFormat('a').format(now)}',
                  style: AppTypography.strong(size: 14, color: Colors.white54),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            firstName.isEmpty ? _greeting : '$_greeting, $firstName',
            style: AppTypography.body(size: 14, color: Colors.white70),
          ),
        ],
      ),
    );
  }
}

class _TodayCard extends StatelessWidget {
  const _TodayCard({
    required this.record,
    required this.busy,
    required this.onClockIn,
    required this.onClockOut,
  });

  final AttendanceRecord? record;
  final bool busy;
  final Future<void> Function() onClockIn;
  final Future<void> Function() onClockOut;

  @override
  Widget build(BuildContext context) {
    final canClockIn = record == null;
    final canClockOut = record != null && record!.timeOut == null;
    final label = canClockIn
        ? 'Time in'
        : canClockOut
        ? 'Time out'
        : 'Completed';

    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Today\'s record', style: AppTypography.h3()),
              const Spacer(),
              _RecordChip(record: record),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _TimeBlock(
                  label: 'Time in',
                  value: AppTime.timeLabel(record?.timeIn),
                  icon: Icons.login,
                ),
              ),
              Container(width: 1, height: 42, color: AppColors.hairline),
              const SizedBox(width: 16),
              Expanded(
                child: _TimeBlock(
                  label: 'Time out',
                  value: AppTime.timeLabel(record?.timeOut),
                  icon: Icons.logout,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            decoration: BoxDecoration(
              color: AppColors.blue50,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.timelapse,
                  size: 17,
                  color: AppColors.royal600,
                ),
                const SizedBox(width: 8),
                Text(
                  'Hours worked',
                  style: AppTypography.body(size: 13, color: AppColors.navy800),
                ),
                const Spacer(),
                Text(
                  formatHours(record?.worked ?? Duration.zero),
                  style: AppTypography.number(size: 15),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          PrimaryButton(
            label: label,
            icon: canClockIn
                ? Icons.login
                : canClockOut
                ? Icons.logout
                : Icons.check_circle_outline,
            loading: busy,
            background: canClockOut ? AppColors.navy900 : AppColors.royal600,
            onPressed: canClockIn
                ? onClockIn
                : canClockOut
                ? onClockOut
                : null,
          ),
          const SizedBox(height: 10),
          Center(
            child: Text(
              'Clock times are recorded by the server.',
              style: AppTypography.caption(size: 11),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecordChip extends StatelessWidget {
  const _RecordChip({required this.record});

  final AttendanceRecord? record;

  @override
  Widget build(BuildContext context) {
    if (record == null) {
      return const StatusChip(label: 'Not timed in', color: AppColors.muted);
    }
    if (record!.isOpen) return StatusChip.open;
    if (record!.status == 'missing_out') return StatusChip.missing;
    if (record!.status == 'edited') return StatusChip.edited;
    return StatusChip.completed;
  }
}

class _TimeBlock extends StatelessWidget {
  const _TimeBlock({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 13, color: AppColors.muted),
            const SizedBox(width: 5),
            Text(label.toUpperCase(), style: AppTypography.label(size: 10)),
          ],
        ),
        const SizedBox(height: 5),
        Text(value, style: AppTypography.number(size: 17)),
      ],
    );
  }
}

class _CutoffCard extends StatelessWidget {
  const _CutoffCard({required this.cutoff, required this.attendance});

  final Cutoff cutoff;
  final AsyncValue<List<AttendanceRecord>> attendance;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('This cut-off', style: AppTypography.h3()),
                    const SizedBox(height: 3),
                    Text(cutoff.label, style: AppTypography.caption(size: 12)),
                  ],
                ),
              ),
              const StatusChip(label: 'Semi-monthly', color: AppColors.navy700),
            ],
          ),
          const SizedBox(height: 16),
          attendance.when(
            loading: () => const SizedBox(
              height: 60,
              child: LoadingView(message: 'Loading summary'),
            ),
            error: (error, stackTrace) => Text(
              'Could not load cut-off totals.',
              style: AppTypography.body(size: 13, color: AppColors.danger),
            ),
            data: (records) {
              final total = records.fold<Duration>(
                Duration.zero,
                (sum, record) => sum + record.worked,
              );
              final days = records
                  .where((record) => record.timeIn != null)
                  .length;
              final open = records.where((record) => record.isOpen).length;
              return Row(
                children: [
                  Expanded(
                    child: _CutoffStat(
                      label: 'HOURS',
                      value: formatClock(total),
                    ),
                  ),
                  Expanded(
                    child: _CutoffStat(label: 'DAYS', value: '$days'),
                  ),
                  Expanded(
                    child: _CutoffStat(label: 'OPEN', value: '$open'),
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

class _CutoffStat extends StatelessWidget {
  const _CutoffStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTypography.label(size: 10)),
        const SizedBox(height: 4),
        Text(value, style: AppTypography.number(size: 20)),
      ],
    );
  }
}
