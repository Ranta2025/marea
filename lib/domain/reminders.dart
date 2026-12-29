import 'cycle_status.dart';
import 'day.dart';
import 'journal.dart';

class Reminder {
  const Reminder(this.id, this.at, this.body);

  final int id;

  /// Local wall-clock time.
  final DateTime at;
  final String body;
}

/// Reminders still ahead of [now]. All of them are planned again after every
/// change, so none survives a date that is no longer true.
List<Reminder> planReminders(Journal journal, DateTime now) {
  final settings = journal.settings;
  final status = CycleStatus.of(journal, now);
  final prediction = status.prediction;
  if (!settings.notify || prediction == null) return const [];

  Reminder make(int id, DateTime day, String open, String quiet) => Reminder(
    id,
    DateTime(day.year, day.month, day.day, settings.noticeHour),
    settings.discreet ? quiet : open,
  );

  final current = status.current;
  return [
    make(
      1,
      prediction.noticeOn,
      'Tu período puede llegar en unos ${countDays(prediction.noticeDays)}.',
      'Se acerca una fecha. Toca para verla.',
    ),
    for (final (i, wait) in const [0, 2, 5].indexed)
      make(
        2 + i,
        prediction.expected.plusDays(wait),
        '¿Ya te llegó? Anótalo para afinar la próxima fecha.',
        '¿Algo que anotar hoy?',
      ),
    if (current != null)
      make(
        5,
        current.start.plusDays(settings.periodLength),
        '¿Ya se te fue? Anota el último día.',
        '¿Algo que anotar hoy?',
      ),
  ].where((r) => r.at.isAfter(now)).toList();
}
