import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/notifications/notification_service.dart';
import '../core/time/app_time.dart';
import '../features/auth/auth_controller.dart';
import 'models/app_settings.dart';
import 'models/attendance_record.dart';
import 'models/cutoff.dart';
import 'models/dashboard_data.dart';
import 'models/leave_request.dart';
import 'models/profile.dart';
import 'repositories/admin_repository.dart';
import 'repositories/attendance_repository.dart';
import 'repositories/auth_repository.dart';
import 'repositories/avatar_repository.dart';
import 'repositories/leave_repository.dart';
import 'repositories/settings_repository.dart';

final supabaseProvider = Provider<SupabaseClient>(
  (ref) => Supabase.instance.client,
);

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.watch(supabaseProvider)),
);

final attendanceRepositoryProvider = Provider<AttendanceRepository>(
  (ref) => AttendanceRepository(ref.watch(supabaseProvider)),
);

final adminRepositoryProvider = Provider<AdminRepository>(
  (ref) => AdminRepository(ref.watch(supabaseProvider)),
);

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => SettingsRepository(ref.watch(supabaseProvider)),
);

final leaveRepositoryProvider = Provider<LeaveRepository>(
  (ref) => LeaveRepository(ref.watch(supabaseProvider)),
);

final avatarRepositoryProvider = Provider<AvatarRepository>(
  (ref) => AvatarRepository(ref.watch(supabaseProvider)),
);

final notificationServiceProvider = Provider<NotificationService>(
  (ref) => NotificationService.instance,
);

final authControllerProvider =
    StateNotifierProvider<AuthController, AppAuthState>(
      (ref) => AuthController(ref.watch(authRepositoryProvider)),
    );

final currentProfileProvider = Provider<Profile?>(
  (ref) => ref.watch(authControllerProvider).profile,
);

final settingsProvider = FutureProvider<AppSettings>(
  (ref) => ref.watch(settingsRepositoryProvider).fetch(),
);

final currentAttendanceProvider = FutureProvider.autoDispose<AttendanceRecord?>(
  (ref) async {
    final map = await ref.watch(attendanceRepositoryProvider).todayRecord();
    return map == null ? null : AttendanceRecord.fromMap(map);
  },
);

final currentCutoffProvider = Provider<Cutoff>((ref) => Cutoff.current());

final attendanceForCutoffProvider = FutureProvider.autoDispose
    .family<List<AttendanceRecord>, Cutoff>((ref, cutoff) async {
      final profile = ref.watch(currentProfileProvider);
      if (profile == null) return const [];
      final maps = await ref
          .watch(attendanceRepositoryProvider)
          .recordsBetween(
            userId: profile.id,
            start: cutoff.start,
            end: cutoff.end,
          );
      return maps.map(AttendanceRecord.fromMap).toList();
    });

final employeesProvider = FutureProvider.autoDispose<List<Profile>>((
  ref,
) async {
  final maps = await ref.watch(adminRepositoryProvider).listEmployees();
  return maps.map(Profile.fromMap).toList();
});

final myLeaveProvider = FutureProvider.autoDispose<List<LeaveRequest>>((
  ref,
) async {
  final maps = await ref.watch(leaveRepositoryProvider).myLeaves();
  return maps.map(LeaveRequest.fromMap).toList();
});

final adminLeavesProvider = FutureProvider.autoDispose
    .family<List<LeaveRequest>, String?>((ref, status) async {
      final maps = await ref
          .watch(leaveRepositoryProvider)
          .allLeaves(status: status);
      return maps.map(LeaveRequest.fromMap).toList();
    });

final adminLeavesForCutoffProvider = FutureProvider.autoDispose
    .family<List<LeaveRequest>, Cutoff>((ref, cutoff) async {
      final maps = await ref
          .watch(leaveRepositoryProvider)
          .approvedBetween(cutoff.start, cutoff.end);
      return maps.map(LeaveRequest.fromMap).toList();
    });

final avatarUrlProvider = FutureProvider.autoDispose
    .family<String?, String>((ref, path) async {
      if (path.trim().isEmpty) return null;
      return ref.watch(avatarRepositoryProvider).signedUrl(path);
    });

final reminderSyncProvider = FutureProvider.autoDispose<void>((ref) async {
  final profile = ref.watch(currentProfileProvider);
  if (profile == null || profile.isAdmin) return;
  final settings = await ref.watch(settingsProvider.future);
  final today = await ref.watch(currentAttendanceProvider.future);
  final leaveMaps = await ref.watch(myLeaveProvider.future);
  final leaveDates = <DateTime>{};
  for (final leave in leaveMaps.where((leave) => leave.isApproved)) {
    for (
      var day = leave.startDate;
      !day.isAfter(leave.endDate);
      day = day.add(const Duration(days: 1))
    ) {
      leaveDates.add(DateTime(day.year, day.month, day.day));
    }
  }
  try {
    await ref
        .read(notificationServiceProvider)
        .sync(settings: settings, today: today, leaveDates: leaveDates);
  } catch (_) {}
});

final adminAttendanceProvider = FutureProvider.autoDispose
    .family<List<AttendanceRecord>, Cutoff>((ref, cutoff) async {
      final maps = await ref
          .watch(adminRepositoryProvider)
          .attendanceBetween(start: cutoff.start, end: cutoff.end);
      return maps.map(AttendanceRecord.fromMap).toList();
    });

final dashboardProvider = FutureProvider.autoDispose<DashboardData>((
  ref,
) async {
  final repository = ref.watch(adminRepositoryProvider);
  final settings = await ref.watch(settingsProvider.future);
  final employeeMaps = await repository.listEmployees();
  final activeProfiles = employeeMaps
      .map(Profile.fromMap)
      .where((profile) => profile.isActive)
      .toList();
  final today = AppTime.now();
  final attendanceMaps = await repository.attendanceBetween(
    start: today,
    end: today,
  );
  final records = attendanceMaps.map(AttendanceRecord.fromMap).toList();
  final presentIds = records
      .where((record) => record.timeIn != null)
      .map((record) => record.userId)
      .toSet();
  final leaveMaps = await ref
      .watch(leaveRepositoryProvider)
      .approvedOn(today);
  final onLeaveIds = leaveMaps
      .map((leave) => (leave['user_id'] as String?) ?? '')
      .where((id) => id.isNotEmpty)
      .toSet();
  final late = records
      .where(
        (record) => record.timeIn != null && settings.isLate(record.timeIn!),
      )
      .length;
  return DashboardData(
    headcount: activeProfiles.length,
    present: activeProfiles
        .where((profile) => presentIds.contains(profile.id))
        .length,
    late: late,
    absent: activeProfiles
        .where(
          (profile) =>
              !presentIds.contains(profile.id) &&
              !onLeaveIds.contains(profile.id),
        )
        .length,
    onLeave: activeProfiles
        .where(
          (profile) =>
              onLeaveIds.contains(profile.id) &&
              !presentIds.contains(profile.id),
        )
        .length,
    clockedIn: records.where((record) => record.isOpen).length,
    records: records,
    settings: settings,
  );
});
