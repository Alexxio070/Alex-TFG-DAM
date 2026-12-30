// Formato de números y fechas en español, usado por todas las pantallas.

/// Número con coma decimal y [decimals] decimales (1 por defecto).
String formatNumber(double value, [int decimals = 1]) =>
    value.toStringAsFixed(decimals).replaceAll('.', ',');

/// Número con los decimales que necesite, hasta 2: `90`, `0,5`.
String formatShortNumber(double value) => formatNumber(value, 2).replaceFirst(RegExp(r',?0+$'), '');

/// Lee un número con coma o punto decimal; `null` si no lo es.
double? parseNumber(String text) => double.tryParse(text.trim().replaceAll(',', '.'));

/// Fecha relativa a [now]: «ahora», «hace N min», «hoy», «ayer», el día de la semana o
/// `dd/mm/aaaa`.
String formatRelativeDate(DateTime date, DateTime now) {
  final difference = now.difference(date);
  if (difference.inMinutes < 1) return 'ahora';
  if (difference.inHours < 1) return 'hace ${difference.inMinutes} min';
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(date.year, date.month, date.day);
  final days = today.difference(day).inDays;
  if (days == 0) return 'hoy';
  if (days == 1) return 'ayer';
  if (days < 7) return const ['lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom'][date.weekday - 1];
  return _formatDate(date);
}

String _twoDigits(int value) => value.toString().padLeft(2, '0');

String _formatDate(DateTime date) =>
    '${_twoDigits(date.day)}/${_twoDigits(date.month)}/${date.year}';

/// Duración en segundos (`0,4 s`) o, desde un minuto, `2 min 5 s`.
String formatDuration(Duration duration) => duration.inMinutes < 1
    ? '${formatNumber(duration.inMilliseconds / 1000)} s'
    : '${duration.inMinutes} min ${duration.inSeconds % 60} s';

/// Fecha y hora exactas: `dd/mm/aaaa hh:mm:ss`.
String formatDateTime(DateTime date) =>
    '${_formatDate(date)} ${_twoDigits(date.hour)}:${_twoDigits(date.minute)}:'
    '${_twoDigits(date.second)}';
