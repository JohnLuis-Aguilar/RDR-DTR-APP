import 'dart:convert';

import 'package:csv/csv.dart';
import 'package:excel/excel.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import '../../core/time/app_time.dart';
import '../../core/utils/hours.dart';
import '../../data/models/attendance_record.dart';
import '../../data/models/cutoff.dart';
import '../../data/models/profile.dart';

class ExportSummaryRow {
  const ExportSummaryRow({
    required this.profile,
    required this.days,
    required this.total,
  });

  final Profile profile;
  final int days;
  final Duration total;
}

class _Accumulator {
  _Accumulator(this.profile);

  final Profile profile;
  int days = 0;
  Duration total = Duration.zero;
}

class ExportService {
  const ExportService._();

  static List<ExportSummaryRow> buildSummary(
    List<AttendanceRecord> records,
    List<Profile> employees,
  ) {
    final byId = {for (final employee in employees) employee.id: employee};
    final map = {
      for (final employee in employees) employee.id: _Accumulator(employee),
    };
    for (final record in records) {
      final profile = record.profile ?? byId[record.userId];
      if (profile == null) continue;
      final accumulator = map.putIfAbsent(
        profile.id,
        () => _Accumulator(profile),
      );
      if (record.timeIn != null) accumulator.days += 1;
      accumulator.total += record.worked;
    }
    final rows =
        map.values
            .map(
              (accumulator) => ExportSummaryRow(
                profile: accumulator.profile,
                days: accumulator.days,
                total: accumulator.total,
              ),
            )
            .toList()
          ..sort(
            (a, b) => a.profile.fullName.toLowerCase().compareTo(
              b.profile.fullName.toLowerCase(),
            ),
          );
    return rows;
  }

  static List<List<String>> dailyRows(List<AttendanceRecord> records) {
    final sorted = [...records]
      ..sort((a, b) {
        final byDate = a.workDate.compareTo(b.workDate);
        if (byDate != 0) return byDate;
        return (a.profile?.fullName ?? '').compareTo(b.profile?.fullName ?? '');
      });
    return sorted
        .map(
          (record) => [
            record.profile?.fullName ?? 'Unknown',
            record.profile?.employeeCode ?? '',
            DateFormat('yyyy-MM-dd').format(record.workDate),
            AppTime.timeLabel(record.timeIn),
            AppTime.timeLabel(record.timeOut),
            decimalHours(record.worked),
            formatHours(record.worked),
            record.statusLabel,
            record.note ?? '',
          ],
        )
        .toList();
  }

  static Uint8List csvBytes({
    required List<AttendanceRecord> records,
    required List<Profile> employees,
  }) {
    final summary = buildSummary(records, employees);
    final rows = <List<dynamic>>[
      [
        'Employee',
        'Code',
        'Days Worked',
        'Total Hours (decimal)',
        'Total Hours (h:mm)',
      ],
      for (final row in summary)
        [
          row.profile.fullName,
          row.profile.employeeCode,
          row.days,
          decimalHours(row.total),
          formatHours(row.total),
        ],
    ];
    final encoded = Csv(addBom: true).encode(rows);
    return Uint8List.fromList(utf8.encode(encoded));
  }

  static Uint8List xlsxBytes({
    required List<AttendanceRecord> records,
    required List<Profile> employees,
  }) {
    final summary = buildSummary(records, employees);
    final excel = Excel.createExcel();
    const summarySheet = 'Summary';
    const dailySheet = 'Daily';

    excel.appendRow(summarySheet, [
      TextCellValue('Employee'),
      TextCellValue('Code'),
      TextCellValue('Days Worked'),
      TextCellValue('Total Hours (decimal)'),
      TextCellValue('Total Hours (h:mm)'),
    ]);
    for (final row in summary) {
      excel.appendRow(summarySheet, [
        TextCellValue(row.profile.fullName),
        TextCellValue(row.profile.employeeCode),
        IntCellValue(row.days),
        DoubleCellValue(double.tryParse(decimalHours(row.total)) ?? 0),
        TextCellValue(formatHours(row.total)),
      ]);
    }

    excel.appendRow(dailySheet, [
      TextCellValue('Employee'),
      TextCellValue('Code'),
      TextCellValue('Date'),
      TextCellValue('Time In'),
      TextCellValue('Time Out'),
      TextCellValue('Hours (decimal)'),
      TextCellValue('Hours (h:mm)'),
      TextCellValue('Status'),
      TextCellValue('Note'),
    ]);
    for (final row in dailyRows(records)) {
      excel.appendRow(dailySheet, [
        TextCellValue(row[0]),
        TextCellValue(row[1]),
        TextCellValue(row[2]),
        TextCellValue(row[3]),
        TextCellValue(row[4]),
        DoubleCellValue(double.tryParse(row[5]) ?? 0),
        TextCellValue(row[6]),
        TextCellValue(row[7]),
        TextCellValue(row[8]),
      ]);
    }

    final defaultSheet = excel.getDefaultSheet();
    if (defaultSheet != null &&
        defaultSheet != summarySheet &&
        defaultSheet != dailySheet) {
      excel.delete(defaultSheet);
    }

    final bytes = excel.encode();
    if (bytes == null) {
      throw StateError('Could not generate the Excel file.');
    }
    return Uint8List.fromList(bytes);
  }

  static String baseName(Cutoff cutoff) => 'RDR_DTR_${cutoff.fileLabel}';

  static Future<String?> save({
    required String baseName,
    required Uint8List bytes,
    required String extension,
    required MimeType mimeType,
  }) async {
    if (kIsWeb) {
      await FileSaver.instance.saveFile(
        name: baseName,
        bytes: bytes,
        fileExtension: extension,
        mimeType: mimeType,
      );
      return null;
    }
    return FileSaver.instance.saveAs(
      name: baseName,
      bytes: bytes,
      fileExtension: extension,
      mimeType: mimeType,
    );
  }
}
