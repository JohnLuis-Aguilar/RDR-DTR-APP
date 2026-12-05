Duration workedDuration(DateTime? timeIn, DateTime? timeOut) {
  if (timeIn == null || timeOut == null) return Duration.zero;
  var duration = timeOut.difference(timeIn);
  if (duration.isNegative) {
    duration += const Duration(hours: 24);
  }
  return duration;
}

String formatHours(Duration duration) {
  final hours = duration.inHours;
  final minutes = duration.inMinutes.remainder(60);
  return '${hours}h ${minutes.toString().padLeft(2, '0')}m';
}

String formatClock(Duration duration) {
  final hours = duration.inHours.toString().padLeft(2, '0');
  final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
  return '$hours:$minutes';
}

String decimalHours(Duration duration) =>
    (duration.inMinutes / 60).toStringAsFixed(2);
