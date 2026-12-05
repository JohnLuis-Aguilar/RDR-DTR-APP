import 'package:flutter/material.dart';

import '../../core/config/app_config.dart';

class AppSettings {
  const AppSettings({
    required this.companyName,
    required this.timezone,
    required this.workStart,
    required this.workEnd,
    required this.graceMinutes,
    required this.cutOffType,
  });

  final String companyName;
  final String timezone;
  final TimeOfDay workStart;
  final TimeOfDay workEnd;
  final int graceMinutes;
  final String cutOffType;

  factory AppSettings.defaults() {
    return const AppSettings(
      companyName: AppConfig.companyName,
      timezone: AppConfig.timezone,
      workStart: TimeOfDay(hour: 8, minute: 0),
      workEnd: TimeOfDay(hour: 17, minute: 0),
      graceMinutes: 10,
      cutOffType: 'semi_monthly',
    );
  }

  factory AppSettings.fromMap(Map<String, dynamic> map) {
    TimeOfDay parseTime(String? value, TimeOfDay fallback) {
      if (value == null || value.isEmpty) return fallback;
      final parts = value.split(':');
      return TimeOfDay(
        hour: int.tryParse(parts.first) ?? fallback.hour,
        minute: parts.length > 1
            ? int.tryParse(parts[1]) ?? fallback.minute
            : fallback.minute,
      );
    }

    return AppSettings(
      companyName: (map['company_name'] as String?) ?? AppConfig.companyName,
      timezone: (map['timezone'] as String?) ?? AppConfig.timezone,
      workStart: parseTime(
        map['work_start'] as String?,
        const TimeOfDay(hour: 8, minute: 0),
      ),
      workEnd: parseTime(
        map['work_end'] as String?,
        const TimeOfDay(hour: 17, minute: 0),
      ),
      graceMinutes: (map['grace_minutes'] as num?)?.toInt() ?? 10,
      cutOffType: (map['cut_off_type'] as String?) ?? 'semi_monthly',
    );
  }

  Map<String, dynamic> toMap() {
    String format(TimeOfDay time) =>
        '${time.hour.toString().padLeft(2, '0')}:'
        '${time.minute.toString().padLeft(2, '0')}:00';

    return {
      'id': 1,
      'company_name': companyName,
      'timezone': timezone,
      'work_start': format(workStart),
      'work_end': format(workEnd),
      'grace_minutes': graceMinutes,
      'cut_off_type': cutOffType,
    };
  }

  String get workStartLabel => _label(workStart);
  String get workEndLabel => _label(workEnd);

  static String _label(TimeOfDay time) {
    final hour = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.period == DayPeriod.am ? 'AM' : 'PM';
    return '$hour:$minute $period';
  }

  bool isLate(DateTime timeIn) {
    final startMinutes = workStart.hour * 60 + workStart.minute;
    final graceEnd = startMinutes + graceMinutes;
    final inMinutes = timeIn.hour * 60 + timeIn.minute;
    return inMinutes > graceEnd;
  }

  AppSettings copyWith({
    String? companyName,
    String? timezone,
    TimeOfDay? workStart,
    TimeOfDay? workEnd,
    int? graceMinutes,
    String? cutOffType,
  }) {
    return AppSettings(
      companyName: companyName ?? this.companyName,
      timezone: timezone ?? this.timezone,
      workStart: workStart ?? this.workStart,
      workEnd: workEnd ?? this.workEnd,
      graceMinutes: graceMinutes ?? this.graceMinutes,
      cutOffType: cutOffType ?? this.cutOffType,
    );
  }
}
