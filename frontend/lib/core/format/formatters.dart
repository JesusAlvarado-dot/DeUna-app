/// Formatos para Costa Rica: colones, horas y fechas en español.
///
/// Costa Rica usa UTC−6 todo el año (sin horario de verano), así que la conversión desde
/// los instantes UTC de la API es una resta fija. Si DEUNA sale de Costa Rica, esto debe
/// pasar a una librería de zonas horarias.
library;

const _crOffset = Duration(hours: 6);

const _days = ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'];
const _daysShort = ['lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom'];
const _months = [
  'enero',
  'febrero',
  'marzo',
  'abril',
  'mayo',
  'junio',
  'julio',
  'agosto',
  'septiembre',
  'octubre',
  'noviembre',
  'diciembre',
];
const _monthsShort = [
  'ene',
  'feb',
  'mar',
  'abr',
  'may',
  'jun',
  'jul',
  'ago',
  'sep',
  'oct',
  'nov',
  'dic',
];

/// Hora "de pared" en Costa Rica para un instante (el resultado se usa solo para mostrar).
DateTime toCostaRica(DateTime instant) => instant.toUtc().subtract(_crOffset);

/// Fecha de hoy en Costa Rica (sin hora).
DateTime todayInCostaRica() {
  final now = toCostaRica(DateTime.now());
  return DateTime(now.year, now.month, now.day);
}

/// ₡4.000 — colones enteros con punto de miles.
String formatColones(int amount) {
  final negative = amount < 0;
  final digits = amount.abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('.');
    buffer.write(digits[i]);
  }
  return '${negative ? '−' : ''}₡$buffer';
}

/// 9:30 a. m. — minutos desde la medianoche.
String formatMinuteOfDay(int minutes) {
  final h24 = (minutes ~/ 60) % 24;
  final m = minutes % 60;
  final suffix = h24 < 12 ? 'a. m.' : 'p. m.';
  final h12 = h24 % 12 == 0 ? 12 : h24 % 12;
  return '$h12:${m.toString().padLeft(2, '0')} $suffix';
}

/// 9:30 a. m. — hora de Costa Rica de un instante.
String formatTime(DateTime instant) {
  final cr = toCostaRica(instant);
  return formatMinuteOfDay(cr.hour * 60 + cr.minute);
}

/// "martes 2 de diciembre"
String formatLongDate(DateTime date) =>
    '${_days[date.weekday - 1]} ${date.day} de ${_months[date.month - 1]}';

/// "mar 2 dic"
String formatShortDate(DateTime date) =>
    '${_daysShort[date.weekday - 1]} ${date.day} ${_monthsShort[date.month - 1]}';

String weekdayShort(DateTime date) => _daysShort[date.weekday - 1];

String monthShort(DateTime date) => _monthsShort[date.month - 1];

String weekdayName(int isoDay) => _days[isoDay - 1];

/// "Hoy", "Mañana" o la fecha larga, para un instante en hora de Costa Rica.
String formatRelativeDay(DateTime instant) {
  final cr = toCostaRica(instant);
  final day = DateTime(cr.year, cr.month, cr.day);
  final today = todayInCostaRica();
  final diff = day.difference(today).inDays;
  if (diff == 0) return 'Hoy';
  if (diff == 1) return 'Mañana';
  if (diff == -1) return 'Ayer';
  return _capitalize(formatLongDate(day));
}

/// 2025-12-02 para la API.
String isoDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

String formatDistance(double? km) {
  if (km == null) return '';
  if (km < 1) return '${(km * 1000).round()} m';
  return '${km.toStringAsFixed(km < 10 ? 1 : 0).replaceAll('.', ',')} km';
}

String formatDuration(int minutes) {
  if (minutes < 60) return '$minutes min';
  final h = minutes ~/ 60;
  final m = minutes % 60;
  return m == 0 ? '$h h' : '$h h $m min';
}

String formatRating(double? rating) =>
    rating == null ? 'Nuevo' : rating.toStringAsFixed(1).replaceAll('.', ',');

String initials(String name) {
  // Solo palabras que empiezan con letra: «Esmalte & Co.» da «EC», no «E&».
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty && RegExp(r'^\p{L}', unicode: true).hasMatch(p))
      .toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
  return (parts[0].substring(0, 1) + parts[1].substring(0, 1)).toUpperCase();
}

String _capitalize(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

String capitalize(String s) => _capitalize(s);
