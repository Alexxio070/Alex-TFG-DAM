// Formato de números y fechas en español, usado por todas las pantallas.

/// Número con coma decimal y [decimals] decimales (1 por defecto).
String formatNumber(double value, [int decimals = 1]) =>
    value.toStringAsFixed(decimals).replaceAll('.', ',');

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

/// Fecha y hora exactas: `dd/mm/aaaa hh:mm:ss`.
String formatDateTime(DateTime date) =>
    '${_formatDate(date)} ${_twoDigits(date.hour)}:${_twoDigits(date.minute)}:'
    '${_twoDigits(date.second)}';
