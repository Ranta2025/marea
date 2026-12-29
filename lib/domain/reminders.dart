import 'cycle_status.dart';
import 'day.dart';
import 'journal.dart';
import 'medicine.dart';
import 'patterns.dart';

/// The picture beside the text.
enum NoticeArt { cycle, dose }

class Reminder {
  const Reminder(
    this.id,
    this.at,
    this.title,
    this.body, {
    this.art = NoticeArt.cycle,
    this.exact = false,
    this.dose,
    this.button,
  });

  final int id;

  /// Local wall-clock time.
  final DateTime at;
  final String title;
  final String body;
  final NoticeArt art;

  /// A dose cannot wait for the phone to wake up on its own.
  final bool exact;

  /// The dose it is about, which she can tick from the notification.
  final ({int medicine, DateTime at})? dose;

  /// What the button that ticks [dose] says.
  final String? button;
}

/// Reminders still ahead of [now]. All of them are planned again after every
/// change, so none survives a date that is no longer true.
List<Reminder> planReminders(Journal journal, DateTime now) => [
  ..._periodReminders(journal, now),
  ..._symptomReminders(journal, now),
  ..._supplyReminders(journal, now),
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
      _doseReminder(medicine, at),
    if (ahead.length > _maxDoses)
      Reminder(
        _openAppId,
        ahead[_maxDoses].at,
        'Abre Marea un momento',
        'Con eso puedo seguir avisándote a tiempo.',
        exact: true,
      ),
  ];
}

Reminder _doseReminder(Medicine medicine, DateTime at) {
  final time = clockText(at);
  final shown = medicine.showName;
  return Reminder(
    doseReminderId(medicine.id, at),
    at,
    shown ? medicine.name : 'Es tu hora',
    !shown
        ? 'Tu recordatorio de las $time'
        : medicine.amount.isEmpty
        ? 'Es la hora: $time'
        : '${medicine.amount}, a las $time',
    art: shown ? NoticeArt.dose : NoticeArt.cycle,
    exact: true,
    dose: (medicine: medicine.id, at: at),
    button: shown ? 'Ya la tomé' : 'Hecho',
  );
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

  Reminder make(
    int id,
    DateTime day,
    (String, String) open,
    (String, String) quiet,
  ) => _reminder(settings, id, day, open, quiet);

  final expected = prediction.expected;
  final current = status.current;
  return [
    make(
      1,
      prediction.noticeOn,
      (
        'Tu período se acerca',
        'Puede llegarte el ${longDate(expected)}, en unos '
            '${countDays(prediction.noticeDays)}. Buen momento para tener todo '
            'a mano.',
      ),
      (
        'Se acerca una fecha',
        'Es alrededor del ${longDate(expected)}. Toca para ver los detalles.',
      ),
    ),
    make(
      2,
      expected,
      ('¿Ya te llegó?', 'Hoy es el día más probable. Anótalo en un toque.'),
      (
        '¿Alguna novedad hoy?',
        'Anótala en un toque y sigo afinando tus fechas.',
      ),
    ),
    make(
      3,
      expected.plusDays(2),
      (
        '¿Te llegó estos días?',
        'Un par de días de diferencia es habitual. Si ya te llegó, anótalo.',
      ),
      ('¿Algo que anotar?', 'Si hubo novedades estos días, cuéntamelo aquí.'),
    ),
    make(
      4,
      expected.plusDays(5),
      (
        '¿Cómo va todo?',
        'Van 5 días más de lo esperado. Si ya te llegó, anota la fecha.',
      ),
      ('¿Cómo va todo?', 'Hace días que no anotas nada. ¿Lo ponemos al día?'),
    ),
    if (current != null)
      make(
        5,
        current.start.plusDays(settings.periodLength),
        (
          '¿Ya terminó tu período?',
          'Anota el último día y empiezo a contar para el siguiente.',
        ),
        ('¿Lo ponemos al día?', 'Queda un dato por anotar. Es un toque.'),
      ),
  ].where((r) => r.at.isAfter(now)).toList();
}

/// [quiet] is the discreet text: useful to her, and it tells nothing to whoever
/// looks at the phone.
Reminder _reminder(
  Settings settings,
  int id,
  DateTime day,
  (String, String) open,
  (String, String) quiet,
) {
  final (title, body) = settings.discreet ? quiet : open;
  return Reminder(
    id,
    DateTime(day.year, day.month, day.day, settings.noticeHour),
    title,
    body,
  );
}

/// The day before the symptoms that usually come back.
List<Reminder> _symptomReminders(Journal journal, DateTime now) {
  final settings = journal.settings;
  final status = CycleStatus.of(journal, now);
  final prediction = status.prediction;
  if (!settings.notify || !settings.symptomNotice || prediction == null) {
    return const [];
  }
  final byDay = <DateTime, List<String>>{};
  for (final s in Patterns.of(
    journal,
    missed: prediction.possibleMissed,
  ).symptoms) {
    final day = prediction.expected.plusDays(s.offset - 1);
    byDay.putIfAbsent(day, () => []).add(s.symptom.label.toLowerCase());
  }
  final days = byDay.keys.toList()..sort();
  return [
    for (final (i, day) in days.indexed)
      _reminder(
        settings,
        20 + i,
        day,
        (
          'Mañana conviene ir con calma',
          'Suele empezarte por estos días: ${byDay[day]!.join(', ')}.',
        ),
        (
          'Mañana conviene ir con calma',
          'Lo digo por tus notas de otras veces. Toca para verlas.',
        ),
      ),
  ].where((r) => r.at.isAfter(now)).toList();
}

List<Reminder> _supplyReminders(Journal journal, DateTime now) {
  final supplies = journal.supplies;
  if (supplies == null || !journal.settings.notify) return const [];
  final status = CycleStatus.of(journal, now);
  final day = supplies.noticeDay(journal, status);
  if (day == null) return const [];
  final left = supplies.left(journal, status.today);
  final reminder = _reminder(
    journal.settings,
    40,
    day,
    (
      'Quedan pocas toallas o tampones',
      'Según tus cuentas te quedan unas $left. Buen momento para comprar.',
    ),
    (
      'Algo para la lista de compras',
      'Se está acabando algo que usas. Toca para ver cuánto queda.',
    ),
  );
  return [if (reminder.at.isAfter(now)) reminder];
}
