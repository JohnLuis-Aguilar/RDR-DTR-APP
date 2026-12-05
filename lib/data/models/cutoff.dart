import 'package:intl/intl.dart';

import '../../core/time/app_time.dart';

class Cutoff {
  const Cutoff({required this.start, required this.end});

  final DateTime start;
  final DateTime end;

  String get label =>
      '${DateFormat('MMM d').format(start)} – '
      '${DateFormat('MMM d, yyyy').format(end)}';

  String get fileLabel =>
      '${DateFormat('yyyyMMdd').format(start)}_'
      '${DateFormat('yyyyMMdd').format(end)}';

  bool contains(DateTime date) {
    final day = AppTime.dateOnly(date);
    return !day.isBefore(start) && !day.isAfter(end);
  }

  static Cutoff forDate(DateTime date) {
    final day = AppTime.dateOnly(date);
    if (day.day <= 15) {
      return Cutoff(
        start: DateTime(day.year, day.month, 1),
        end: DateTime(day.year, day.month, 15),
      );
    }
    return Cutoff(
      start: DateTime(day.year, day.month, 16),
      end: DateTime(day.year, day.month + 1, 0),
    );
  }

  static Cutoff current() => forDate(AppTime.now());

  Cutoff previous() => forDate(start.subtract(const Duration(days: 1)));

  Cutoff next() => forDate(end.add(const Duration(days: 1)));

  List<Cutoff> recent({int count = 6}) {
    final cutoffs = <Cutoff>[this];
    var cursor = this;
    for (var i = 1; i < count; i++) {
      cursor = cursor.previous();
      cutoffs.add(cursor);
    }
    return cutoffs;
  }

  @override
  bool operator ==(Object other) =>
      other is Cutoff && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => label;
}
