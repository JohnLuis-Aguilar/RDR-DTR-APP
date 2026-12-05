import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:rdr_dtr/data/models/attendance_record.dart';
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

  group('ExportService.buildSummary', () {
    test('includes employees with no records', () {
      final summary = ExportService.buildSummary(records, employees);
      expect(summary, hasLength(2));
      expect(summary.first.profile.fullName, 'Ana Reyes');
      expect(summary.first.days, 0);
      expect(summary.first.total, Duration.zero);
    });

    test('totals days and hours per employee', () {
      final summary = ExportService.buildSummary(records, employees);
      final jane = summary.firstWhere((row) => row.profile.id == 'u1');
      expect(jane.days, 2);
      expect(jane.total, const Duration(hours: 17, minutes: 30));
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
  });

  group('XLSX export', () {
    test('produces a non-empty zip workbook', () {
      final bytes = ExportService.xlsxBytes(
        records: records,
        employees: employees,
      );
      expect(bytes.length, greaterThan(100));
      expect(bytes[0], 0x50);
      expect(bytes[1], 0x4B);
    });
  });
}
