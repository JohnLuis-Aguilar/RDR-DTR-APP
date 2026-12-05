import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdr_dtr/core/notifications/notification_schedule.dart';

void main() {
  const workStart = TimeOfDay(hour: 8, minute: 0);
  const workEnd = TimeOfDay(hour: 17, minute: 0);

  List<ReminderSlot> build({
    required DateTime now,
    DateTime? timeIn,
    DateTime? timeOut,
    Set<DateTime> leaveDates = const {},
  }) {
    return NotificationSchedule.slots(
      now: now,
      workStart: workStart,
      workEnd: workEnd,
      timeIn: timeIn,
      timeOut: timeOut,
      leaveDates: leaveDates,
    );
  }

  List<ReminderSlot> withKind(
    List<ReminderSlot> slots,
    ReminderKind kind,
  ) => slots.where((slot) => slot.kind == kind).toList();

  group('NotificationSchedule.slots', () {
    test('schedules today and future weekday time-in reminders', () {
      final monday = DateTime(2026, 12, 7, 7, 0);
      final slots = build(now: monday);
      final timeIn = withKind(slots, ReminderKind.timeIn);

      expect(timeIn, hasLength(5));
      expect(timeIn.first.at, DateTime(2026, 12, 7, 7, 45));
      expect(timeIn.last.at, DateTime(2026, 12, 11, 7, 45));
    });

    test('skips today time-in once the reminder time has passed', () {
      final monday = DateTime(2026, 12, 7, 8, 0);
      final timeIn = withKind(build(now: monday), ReminderKind.timeIn);

      expect(timeIn, hasLength(4));
      expect(timeIn.first.at, DateTime(2026, 12, 8, 7, 45));
    });

    test('skips time-in reminder when already clocked in today', () {
      final monday = DateTime(2026, 12, 7, 9, 0);
      final slots = build(
        now: monday,
        timeIn: DateTime(2026, 12, 7, 7, 55),
      );
      final timeIn = withKind(slots, ReminderKind.timeIn);

      expect(timeIn, hasLength(4));
      expect(
        timeIn.any((slot) => slot.at == DateTime(2026, 12, 7, 7, 45)),
        isFalse,
      );
    });

    test('schedules 30-minute clock-out reminders up to 11 PM', () {
      final monday = DateTime(2026, 12, 7, 9, 0);
      final slots = build(
        now: monday,
        timeIn: DateTime(2026, 12, 7, 7, 55),
      );
      final today = slots
          .where(
            (slot) =>
                slot.kind == ReminderKind.clockOut &&
                slot.at.day == 7,
          )
          .toList();

      expect(today, hasLength(13));
      expect(today.first.at, DateTime(2026, 12, 7, 17, 0));
      expect(today[1].at, DateTime(2026, 12, 7, 17, 30));
      expect(today.last.at, DateTime(2026, 12, 7, 23, 0));
    });

    test('does not schedule clock-out reminders before clocking in', () {
      final monday = DateTime(2026, 12, 7, 9, 0);
      final clockOut = withKind(build(now: monday), ReminderKind.clockOut);

      expect(clockOut, hasLength(4 * 13));
      expect(
        clockOut.any((slot) => slot.at == DateTime(2026, 12, 7, 17, 0)),
        isFalse,
      );
    });

    test('drops clock-out reminders once clocked out', () {
      final monday = DateTime(2026, 12, 7, 18, 0);
      final clockOut = withKind(
        build(
          now: monday,
          timeIn: DateTime(2026, 12, 7, 7, 55),
          timeOut: DateTime(2026, 12, 7, 17, 30),
        ),
        ReminderKind.clockOut,
      );

      expect(
        clockOut.any((slot) => slot.at == DateTime(2026, 12, 7, 18, 0)),
        isFalse,
      );
    });

    test('skips weekends', () {
      final saturday = DateTime(2026, 12, 5, 10, 0);
      final slots = build(now: saturday);
      final timeIn = withKind(slots, ReminderKind.timeIn);

      expect(timeIn.first.at, DateTime(2026, 12, 7, 7, 45));
      expect(
        slots.any(
          (slot) =>
              slot.at.weekday == DateTime.saturday ||
              slot.at.weekday == DateTime.sunday,
        ),
        isFalse,
      );
    });

    test('skips approved leave days', () {
      final monday = DateTime(2026, 12, 7, 7, 0);
      final slots = build(
        now: monday,
        leaveDates: {DateTime(2026, 12, 8)},
      );
      final timeIn = withKind(slots, ReminderKind.timeIn);

      expect(timeIn, hasLength(4));
      expect(
        slots.any(
          (slot) =>
              slot.at.year == 2026 &&
              slot.at.month == 12 &&
              slot.at.day == 8,
        ),
        isFalse,
      );
    });

    test('produces unique notification ids', () {
      final monday = DateTime(2026, 12, 7, 0, 0);
      final ids = build(
        now: monday,
        timeIn: DateTime(2026, 12, 7, 7, 55),
      ).map((slot) => slot.id).toList();

      expect(ids.toSet(), hasLength(ids.length));
    });
  });
}
