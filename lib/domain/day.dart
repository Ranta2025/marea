/// Calendar days are UTC midnights, so daylight saving never shifts them.
DateTime dayOf(DateTime date) => DateTime.utc(date.year, date.month, date.day);

int daysBetween(DateTime from, DateTime to) =>
    dayOf(to).difference(dayOf(from)).inDays;

extension DayMath on DateTime {
  DateTime plusDays(int days) => add(Duration(days: days));
}

String dayText(DateTime day) => day.toIso8601String().substring(0, 10);

/// Throws [FormatException] unless [text] is a real `yyyy-mm-dd` date.
DateTime parseDay(Object? text) {
  if (text is! String || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(text)) {
    throw FormatException('Not a day: $text');
  }
  final day = DateTime.parse('${text}T00:00:00Z');
  if (dayText(day) != text) throw FormatException('Not a day: $text');
  return day;
}

const _months = [
  'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', //
  'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre',
];
const _weekdays = [
  'lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo', //
];

String monthName(DateTime day) => _months[day.month - 1];
String weekdayName(DateTime day) => _weekdays[day.weekday - 1];

/// "2 de enero"
String shortDate(DateTime day) => '${day.day} de ${monthName(day)}';

/// "sábado 2 de enero"
String longDate(DateTime day) => '${weekdayName(day)} ${shortDate(day)}';

/// "1 día", "4 días"
String countDays(int days) => days == 1 ? '1 día' : '$days días';
