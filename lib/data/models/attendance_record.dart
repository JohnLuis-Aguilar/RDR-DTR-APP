import '../../core/time/app_time.dart';
import '../../core/utils/hours.dart';
import 'profile.dart';

class AttendanceRecord {
  const AttendanceRecord({
    required this.id,
    required this.userId,
    required this.workDate,
    required this.status,
    this.timeIn,
    this.timeOut,
    this.note,
    this.profile,
  });

  final String id;
  final String userId;
  final DateTime workDate;
  final DateTime? timeIn;
  final DateTime? timeOut;
  final String status;
  final String? note;
  final Profile? profile;

  Duration get worked => workedDuration(timeIn, timeOut);
  bool get isOpen => timeOut == null && timeIn != null;
  bool get isComplete => timeIn != null && timeOut != null;

  String get statusLabel {
    switch (status) {
      case 'completed':
        return 'Completed';
      case 'missing_out':
        return 'Missing out';
      case 'edited':
        return 'Edited';
      default:
        return timeOut == null ? 'Clocked in' : 'Completed';
    }
  }

  factory AttendanceRecord.fromMap(Map<String, dynamic> map) {
    final profileData = map['profiles'];
    return AttendanceRecord(
      id: map['id'] as String,
      userId: map['user_id'] as String,
      workDate: DateTime.parse(map['work_date'] as String),
      timeIn: AppTime.parseManila(map['time_in'] as String?),
      timeOut: AppTime.parseManila(map['time_out'] as String?),
      status: (map['status'] as String?) ?? 'open',
      note: map['note'] as String?,
      profile: profileData is Map<String, dynamic>
          ? Profile.fromMap(profileData)
          : null,
    );
  }
}
