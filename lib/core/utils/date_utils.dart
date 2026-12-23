/// Date display for the whole app: `dd/MM/yyyy`, and `dd/MM/yyyy HH:mm` when the time matters.
/// These don't convert time zones: pass `.toLocal()` where the value is UTC.
library;

String _two(int v) => v.toString().padLeft(2, '0');

/// `05/01/2026`.
String formatDate(DateTime d) => '${_two(d.day)}/${_two(d.month)}/${d.year}';

/// `05/01/2026 09:30`.
String formatDateTime(DateTime d) => '${formatDate(d)} ${_two(d.hour)}:${_two(d.minute)}';
