import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class AppTime {
  const AppTime._();

  static const Duration manilaOffset = Duration(hours: 8);

  static DateTime now() => DateTime.now().toUtc().add(manilaOffset);

  static DateTime toManila(DateTime value) => value.toUtc().add(manilaOffset);

  static DateTime? parseManila(String? value) {
    if (value == null || value.isEmpty) return null;
    return toManila(DateTime.parse(value));
  }

  static String dateKey(DateTime value) =>
      DateFormat('yyyy-MM-dd').format(value);

  static String timeLabel(DateTime? value) =>
      value == null ? '—' : DateFormat('h:mm a').format(value);

  static String dateLabel(DateTime value) =>
      DateFormat('EEE, MMM d, yyyy').format(value);

  static String shortDate(DateTime value) => DateFormat('MMM d').format(value);

  static String monthDay(DateTime value) =>
      DateFormat('MMM d, yyyy').format(value);

  static String toDbIso(DateTime manilaWall) =>
      '${DateFormat("yyyy-MM-dd'T'HH:mm:ss").format(manilaWall)}+08:00';

  static DateTime combine(DateTime date, TimeOfDay time) =>
      DateTime(date.year, date.month, date.day, time.hour, time.minute);

  static DateTime dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);
}
