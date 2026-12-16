/// UTC parsing helpers.
///
/// PHP returns naive UTC strings like "2026-11-03 18:42:00" (no 'Z').
/// DateTime.parse() treats those as LOCAL, which is wrong — it would
/// show 18:42 instead of 22:42 in Dubai. This helper forces UTC.
library;

DateTime? parseUtc(dynamic raw) {
  if (raw == null) return null;
  final s = raw.toString().trim();
  if (s.isEmpty) return null;

  // Already has a timezone marker? Trust it.
  if (s.endsWith('Z') ||
      RegExp(r'[+-]\d{2}:?\d{2}$').hasMatch(s)) {
    return DateTime.tryParse(s);
  }

  // Naive string — treat as UTC
  return DateTime.tryParse('${s}Z');
}

/// Format a UTC string as local HH:mm.
String formatLocalTime(dynamic raw, {String fallback = ''}) {
  final dt = parseUtc(raw)?.toLocal();
  if (dt == null) return fallback;
  return '${dt.hour.toString().padLeft(2, '0')}:'
      '${dt.minute.toString().padLeft(2, '0')}';
}

/// Format a UTC string as local "dd MMM, HH:mm".
String formatLocalDateTime(dynamic raw, {String fallback = ''}) {
  final dt = parseUtc(raw)?.toLocal();
  if (dt == null) return fallback;
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  final m = months[dt.month - 1];
  return '${dt.day.toString().padLeft(2, '0')} $m, '
      '${dt.hour.toString().padLeft(2, '0')}:'
      '${dt.minute.toString().padLeft(2, '0')}';
}