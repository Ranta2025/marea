import 'cycle_status.dart';
import 'day.dart';
import 'journal.dart';

class Reminder {
  const Reminder(this.id, this.at, this.body, {this.exact = false, this.dose});

  final int id;

  /// Local wall-clock time.
  final DateTime at;
  final String body;

  /// A dose cannot wait for the phone to wake up on its own.
  final bool exact;

  /// The dose it is about, which she can tick from the notification.
  final ({int medicine, DateTime at})? dose;
}

/// Reminders still ahead of [now]. All of them are planned again after every
/// change, so none survives a date that is no longer true.
List<Reminder> planReminders(Journal journal, DateTime now) => [
  ..._periodReminders(journal, now),
  ..._doseReminders(journal, now),
];

/// Android allows a few hundred alarms per app; this leaves plenty of room.
const _maxDoses = 100;

List<Reminder> _doseReminders(Journal journal, DateTime now) {
  final horizon = DateTime(now.year, now.month, now.day + _maxDoses + 40);
  final ahead = [
    for (final m in journal.medicines)
      for (final at
          in m
              .dosesBetween(now, horizon)
              .where((at) => at.isAfter(now) && !journal.isTaken(m.id, at))
              .take(_maxDoses + 1))
        (medicine: m, at: at),
  ]..sort((a, b) => a.at.compareTo(b.at));
  return [
    for (final (:medicine, :at) in ahead.take(_maxDoses))
      Reminder(
        doseReminderId(medicine.id, at),
        at,
        !medicine.showName
            ? 'Es hora de tu recordatorio.'
            : medicine.amount.isEmpty
            ? medicine.name
            : '${medicine.name}, ${medicine.amount}',
        exact: true,
        dose: (medicine: medicine.id, at: at),
      ),
    if (ahead.length > _maxDoses)
      Reminder(
        _openAppId,
        ahead[_maxDoses].at,
        'Abre Marea para seguir recibiendo avisos.',
        exact: true,
      ),
  ];
}

const _openAppId = 10;

/// Always the same for a dose, and different from every other one: Android
/// ids have 31 bits, enough for the minute and 60 medicines.
int doseReminderId(int medicine, DateTime at) {
  final minute = DateTime.utc(
    at.year,
    at.month,
    at.day,
    at.hour,
    at.minute,
  ).difference(DateTime.utc(2025)).inMinutes;
  return 1000 + (medicine % 60) * 35000000 + minute % 35000000;
}

List<Reminder> _periodReminders(Journal journal, DateTime now) {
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
