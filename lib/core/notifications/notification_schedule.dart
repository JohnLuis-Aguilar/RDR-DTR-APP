import 'package:flutter/material.dart';

enum ReminderKind { timeIn, clockOut }

class ReminderSlot {
  const ReminderSlot({
    required this.id,
    required this.kind,
    required this.at,
  });

  final int id;
  final ReminderKind kind;
  final DateTime at;
}

class NotificationSchedule {
  const NotificationSchedule._();

  static const int timeInBase = 10000;
  static const int clockOutBase = 20000;
  static const int timeInLeadMinutes = 15;
  static const int clockOutStepMinutes = 30;
  static const int clockOutLastHour = 23;

  static List<ReminderSlot> slots({
    required DateTime now,
    required TimeOfDay workStart,
    required TimeOfDay workEnd,
    DateTime? timeIn,
    DateTime? timeOut,
    Set<DateTime> leaveDates = const <DateTime>{},
    int horizonDays = 7,
  }) {
    final today = DateTime(now.year, now.month, now.day);
    final normalizedLeaves = {
      for (final date in leaveDates)
        DateTime(date.year, date.month, date.day),
    };
    final clockedInToday = timeIn != null && _sameDay(timeIn, today);
    final clockedOutToday = timeOut != null && _sameDay(timeOut, today);
    final result = <ReminderSlot>[];

    for (var offset = 0; offset < horizonDays; offset++) {
      final day = DateTime(today.year, today.month, today.day + offset);
      if (day.weekday == DateTime.saturday || day.weekday == DateTime.sunday) {
        continue;
      }
      if (normalizedLeaves.contains(day)) continue;

      final timeInAt = DateTime(
        day.year,
        day.month,
        day.day,
        workStart.hour,
        workStart.minute,
      ).subtract(const Duration(minutes: timeInLeadMinutes));
      if (offset == 0) {
        if (!clockedInToday && timeInAt.isAfter(now)) {
          result.add(
            ReminderSlot(
              id: timeInBase + offset,
              kind: ReminderKind.timeIn,
              at: timeInAt,
            ),
          );
        }
      } else {
        result.add(
          ReminderSlot(
            id: timeInBase + offset,
            kind: ReminderKind.timeIn,
            at: timeInAt,
          ),
        );
      }

      if (offset == 0 && !(clockedInToday && !clockedOutToday)) continue;

      final end = DateTime(
        day.year,
        day.month,
        day.day,
        workEnd.hour,
        workEnd.minute,
      );
      final limit = DateTime(
        day.year,
        day.month,
        day.day,
        clockOutLastHour,
      );
      var index = 0;
      for (
        var slot = end;
        !slot.isAfter(limit);
        slot = slot.add(const Duration(minutes: clockOutStepMinutes))
      ) {
        final current = index++;
        if (offset == 0 && !slot.isAfter(now)) continue;
        result.add(
          ReminderSlot(
            id: clockOutBase + offset * 100 + current,
            kind: ReminderKind.clockOut,
            at: slot,
          ),
        );
      }
    }
    return result;
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
