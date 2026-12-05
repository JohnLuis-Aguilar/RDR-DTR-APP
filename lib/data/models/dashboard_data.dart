import 'app_settings.dart';
import 'attendance_record.dart';

class DashboardData {
  const DashboardData({
    required this.headcount,
    required this.present,
    required this.late,
    required this.absent,
    required this.clockedIn,
    required this.records,
    required this.settings,
    this.onLeave = 0,
  });

  final int headcount;
  final int present;
  final int late;
  final int absent;
  final int clockedIn;
  final List<AttendanceRecord> records;
  final AppSettings settings;
  final int onLeave;
}
