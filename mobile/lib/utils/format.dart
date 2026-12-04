// Formatting helpers. The API sends local times without a time zone.

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String _two(int n) => n.toString().padLeft(2, '0');

/// 14:05 -> "2:05 PM"
String formatTime(DateTime? d) {
  if (d == null) return '–';
  final hour = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '$hour:${_two(d.minute)} ${d.hour < 12 ? 'AM' : 'PM'}';
}

/// "27 Nov, 2:05 PM"
String formatDateTime(DateTime? d) => d == null ? '–' : '${d.day} ${_months[d.month - 1]}, ${formatTime(d)}';

/// 480 seconds -> "8 min"
String formatMinutes(int? seconds) => seconds == null ? '–' : '${(seconds / 60).round()} min';

/// 125 seconds -> "2:05"
String formatCountdown(int seconds) => seconds <= 0 ? '0:00' : '${seconds ~/ 60}:${_two(seconds % 60)}';

/// "PENDING_APPROVAL" -> "Pending approval"
String humanize(String text) {
  final s = text.toLowerCase().replaceAll('_', ' ');
  return s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

/// "Priya Sharma" -> "PS"
String initials(String name) => name
    .trim()
    .split(RegExp(r'\s+'))
    .where((part) => part.isNotEmpty)
    .take(2)
    .map((part) => part[0].toUpperCase())
    .join();

String greeting() {
  final hour = DateTime.now().hour;
  return hour < 12 ? 'Good morning' : (hour < 17 ? 'Good afternoon' : 'Good evening');
}

/// Date and time in the format the API expects: "2026-11-27T14:30:00".
String toApiDate(DateTime d) =>
    '${d.year}-${_two(d.month)}-${_two(d.day)}T${_two(d.hour)}:${_two(d.minute)}:00';

/// A date as the reports API expects it: "2026-11-27".
String toApiDay(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';

/// "27 Nov"
String formatDay(DateTime d) => '${d.day} ${_months[d.month - 1]}';
