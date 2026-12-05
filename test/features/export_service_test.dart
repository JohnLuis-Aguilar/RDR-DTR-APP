import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:rdr_dtr/data/models/attendance_record.dart';
import 'package:rdr_dtr/data/models/cutoff.dart';
import 'package:rdr_dtr/data/models/leave_request.dart';
import 'package:rdr_dtr/data/models/profile.dart';
import 'package:rdr_dtr/features/reports/export_service.dart';

void main() {
  const employees = [
    Profile(
      id: 'u1',
      fullName: 'Jane Cruz',
      employeeCode: 'EMP-001',
      role: 'employee',
    ),
    Profile(
      id: 'u2',
      fullName: 'Ana Reyes',
      employeeCode: 'EMP-002',
      role: 'employee',
    ),
  ];

  final records = [
    AttendanceRecord(
      id: 'a1',
      userId: 'u1',
      workDate: DateTime(2026, 1, 5),
      status: 'completed',
      timeIn: DateTime(2026, 1, 5, 8),
      timeOut: DateTime(2026, 1, 5, 17),
    ),
    AttendanceRecord(
      id: 'a2',
      userId: 'u1',
      workDate: DateTime(2026, 1, 6),
      status: 'completed',
      timeIn: DateTime(2026, 1, 6, 8),
      timeOut: DateTime(2026, 1, 6, 16, 30),
    ),
  ];

  LeaveRequest leave(String userId, DateTime start, DateTime end) {
    return LeaveRequest(
      id: 'l-$userId-${start.millisecondsSinceEpoch}',
      userId: userId,
      startDate: start,
      endDate: end,
      reason: 'vacation',
      status: 'approved',
      createdAt: start,
    );
  }

  group('ExportService.buildSummary', () {
    test('includes employees with no records', () {
      final summary = ExportService.buildSummary(records, employees);
      expect(summary, hasLength(2));
      expect(summary.first.profile.fullName, 'Ana Reyes');
      expect(summary.first.days, 0);
      expect(summary.first.total, Duration.zero);
      expect(summary.first.leaveDays, 0);
    });

    test('totals days and hours per employee', () {
      final summary = ExportService.buildSummary(records, employees);
      final jane = summary.firstWhere((row) => row.profile.id == 'u1');
      expect(jane.days, 2);
      expect(jane.total, const Duration(hours: 17, minutes: 30));
    });

    test('counts approved leave days inside the cutoff only', () {
      final cutoff = Cutoff.forDate(DateTime(2026, 1, 10));
      final summary = ExportService.buildSummary(
        records,
        employees,
        leaves: [
          leave('u1', DateTime(2026, 1, 5), DateTime(2026, 1, 7)),
          leave('u1', DateTime(2026, 1, 14), DateTime(2026, 1, 20)),
          leave('u2', DateTime(2026, 1, 20), DateTime(2026, 1, 21)),
        ],
        cutoff: cutoff,
      );
      final jane = summary.firstWhere((row) => row.profile.id == 'u1');
      final ana = summary.firstWhere((row) => row.profile.id == 'u2');

      expect(jane.leaveDays, 5);
      expect(ana.leaveDays, 0);
    });
  });

  group('ExportService.leaveDaysInCutoff', () {
    test('clips a leave range to the cutoff and counts weekdays', () {
      final cutoff = Cutoff.forDate(DateTime(2026, 1, 10));
      final days = ExportService.leaveDaysInCutoff(
        leave('u1', DateTime(2026, 1, 12), DateTime(2026, 1, 20)),
        cutoff,
      );

      expect(days, 4);
    });

    test('counts weekdays when no cutoff is supplied', () {
      final days = ExportService.leaveDaysInCutoff(
        leave('u1', DateTime(2026, 1, 12), DateTime(2026, 1, 18)),
        null,
      );

      expect(days, 5);
    });

    test('returns zero for a leave entirely outside the cutoff', () {
      final cutoff = Cutoff.forDate(DateTime(2026, 1, 10));
      final days = ExportService.leaveDaysInCutoff(
        leave('u1', DateTime(2026, 2, 2), DateTime(2026, 2, 4)),
        cutoff,
      );

      expect(days, 0);
    });
  });

  group('CSV export', () {
    test('contains summary totals and a UTF-8 BOM', () {
      final bytes = ExportService.csvBytes(
        records: records,
        employees: employees,
      );
      expect(bytes.sublist(0, 3), [0xEF, 0xBB, 0xBF]);
      final text = utf8.decode(bytes);
      expect(text, contains('Jane Cruz'));
      expect(text, contains('Ana Reyes'));
      expect(text, contains('17.50'));
      expect(text, contains('17h 30m'));
    });

    test('includes leave day totals', () {
      final bytes = ExportService.csvBytes(
        records: records,
        employees: employees,
        leaves: [leave('u1', DateTime(2026, 1, 5), DateTime(2026, 1, 7))],
      );
      final text = utf8.decode(bytes);
      final janeLine = text
          .split('\n')
          .firstWhere((line) => line.contains('Jane Cruz'));

      expect(text, contains('Leave Days'));
      expect(janeLine, contains('EMP-001,2,3,'));
    });
  });

  group('XLSX export', () {
    test('produces a non-empty zip workbook', () {
      final bytes = ExportService.xlsxBytes(
        records: records,
        employees: employees,
        leaves: [leave('u1', DateTime(2026, 1, 5), DateTime(2026, 1, 7))],
        cutoff: Cutoff.forDate(DateTime(2026, 1, 10)),
      );
      expect(bytes.length, greaterThan(100));
      expect(bytes[0], 0x50);
      expect(bytes[1], 0x4B);
    });
  });
}
