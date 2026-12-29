import 'cycle_status.dart';
import 'day.dart';
import 'journal.dart';
import 'medicine.dart';

/// What the home screen widget says on one day.
typedef WidgetDay = ({
  /// The one thing to read: "4 días".
  String big,

  /// What [big] counts. Empty when she wants it discreet.
  String caption,
  String date,
  String range,

  /// In order. The widget shows the first that is still to come.
  List<({int minutes, String text})> doses,
});

const _daysOfDoses = 14;

/// From [today] on. It is worked out here for many days at once, so the widget
/// keeps counting without opening the app and without repeating these rules in
/// Kotlin.
List<WidgetDay> widgetDays(Journal journal, DateTime today, {int count = 60}) {
  return [
    for (var i = 0; i < count; i++)
      _widgetDay(
        journal,
        today.plusDays(i),
        i < _daysOfDoses ? _doses(journal, today.plusDays(i)) : const [],
      ),
  ];
}

WidgetDay _widgetDay(
  Journal journal,
  DateTime day,
  List<({int minutes, String text})> doses,
) {
  final status = CycleStatus.of(journal, day);
  final p = status.prediction;
  if (p == null) {
    return (
      big: 'Marea',
      caption: '',
      date: 'Anota tu última fecha',
      range: '',
      doses: doses,
    );
  }
  final (big, caption) = switch (status.stage) {
    Stage.period => ('Día ${status.day}', 'de tu período'),
    Stage.empty ||
    Stage.waiting => (countDays(status.daysLeft), 'para tu período'),
    Stage.due => ('Hoy', 'puede llegarte'),
    Stage.late => ('+${countDays(-status.daysLeft)}', 'de retraso'),
  };
  final (date, range) = switch (status.stage) {
    Stage.period => ('Siguiente: ${_short(p.expected)}', ''),
    Stage.late => ('Se esperaba el ${_short(p.expected)}', ''),
    _ => (
      '${weekdayName(p.expected).substring(0, 3)} ${shortDate(p.expected)}',
      'Del ${_short(p.earliest)} al ${_short(p.latest)}',
    ),
  };
  return (
    big: big,
    caption: journal.settings.discreet ? '' : caption,
    date: date,
    range: range,
    doses: doses,
  );
}

/// "2 ene"
String _short(DateTime day) => '${day.day} ${monthName(day).substring(0, 3)}';

List<({int minutes, String text})> _doses(Journal journal, DateTime day) {
  final from = DateTime(day.year, day.month, day.day);
  return [
    for (final m in journal.medicines)
      for (final at in m.dosesBetween(
        from,
        DateTime(day.year, day.month, day.day + 1),
      ))
        if (!journal.isTaken(m.id, at))
          (
            minutes: at.hour * 60 + at.minute,
            text: m.showName
                ? '${clockText(at)} · ${m.name}'
                : '${clockText(at)} · Recordatorio',
          ),
  ]..sort((a, b) => a.minutes.compareTo(b.minutes));
}
