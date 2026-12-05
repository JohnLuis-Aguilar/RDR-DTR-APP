import 'package:flutter_test/flutter_test.dart';
import 'package:rdr_dtr/core/utils/hours.dart';
import 'package:rdr_dtr/data/models/cutoff.dart';

void main() {
  group('workedDuration', () {
    test('returns zero when either time is missing', () {
      expect(workedDuration(null, null), Duration.zero);
      expect(workedDuration(DateTime(2026, 1, 1, 8), null), Duration.zero);
      expect(workedDuration(null, DateTime(2026, 1, 1, 17)), Duration.zero);
    });

    test('computes a same-day shift', () {
      expect(
        workedDuration(DateTime(2026, 1, 1, 8), DateTime(2026, 1, 1, 17)),
        const Duration(hours: 9),
      );
    });

    test('rolls over an overnight shift', () {
      expect(
        workedDuration(DateTime(2026, 1, 1, 22), DateTime(2026, 1, 2, 6)),
        const Duration(hours: 8),
      );
    });

    test('treats an earlier end time as next day', () {
      expect(
        workedDuration(DateTime(2026, 1, 1, 22), DateTime(2026, 1, 1, 6)),
        const Duration(hours: 8),
      );
    });
  });

  group('formatting', () {
    test('formatHours pads minutes', () {
      expect(formatHours(const Duration(hours: 9, minutes: 5)), '9h 05m');
    });

    test('decimalHours converts minutes', () {
      expect(decimalHours(const Duration(hours: 8, minutes: 30)), '8.50');
    });
  });

  group('Cutoff', () {
    test('first half is the 1st to the 15th', () {
      final cutoff = Cutoff.forDate(DateTime(2026, 2, 10));
      expect(cutoff.start, DateTime(2026, 2, 1));
      expect(cutoff.end, DateTime(2026, 2, 15));
    });

    test('second half ends on the last day of the month', () {
      final cutoff = Cutoff.forDate(DateTime(2026, 2, 20));
      expect(cutoff.start, DateTime(2026, 2, 16));
      expect(cutoff.end, DateTime(2026, 2, 28));
    });

    test('handles a leap-year February', () {
      final cutoff = Cutoff.forDate(DateTime(2028, 2, 20));
      expect(cutoff.end, DateTime(2028, 2, 29));
    });

    test('previous and next cut-offs connect', () {
      final cutoff = Cutoff.forDate(DateTime(2026, 1, 10));
      expect(cutoff.previous().end, DateTime(2025, 12, 31));
      expect(cutoff.next().start, DateTime(2026, 1, 16));
    });

    test('contains respects boundaries', () {
      final cutoff = Cutoff.forDate(DateTime(2026, 1, 20));
      expect(cutoff.contains(DateTime(2026, 1, 16)), isTrue);
      expect(cutoff.contains(DateTime(2026, 1, 31)), isTrue);
      expect(cutoff.contains(DateTime(2026, 1, 15)), isFalse);
      expect(cutoff.contains(DateTime(2026, 2, 1)), isFalse);
    });
  });
}
