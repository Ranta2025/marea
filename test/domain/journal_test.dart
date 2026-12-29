import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:marea/domain/cycle_status.dart';
import 'package:marea/domain/day.dart';
import 'package:marea/domain/journal.dart';
import 'package:marea/domain/patterns.dart';
import 'package:marea/domain/reminders.dart';

final today = DateTime.utc(2026, 12, 29);
DateTime d(String text) => parseDay(text);

final regular =
    [
      '2026-08-15', '2026-09-12', '2026-10-10', '2026-11-07', '2026-12-05', //
    ].fold(
      const Journal(),
      (j, s) => j.addPeriod(d(s), end: d(s).plusDays(4), today: today),
    );

Matcher rejects(String text) =>
    throwsA(isA<JournalException>().having((e) => e.message, 'message', text));

void main() {
  group('periods', () {
    test('future days are rejected', () {
      expect(
        () => const Journal().addPeriod(d('2026-12-30'), today: today),
        rejects('Esa fecha todavía no ha llegado.'),
      );
    });

    test('a start next to another is rejected and changes nothing', () {
      expect(
        () => regular.addPeriod(d('2026-12-14'), today: today),
        rejects('Ya hay un período que empezó el 5 de diciembre.'),
      );
      expect(regular.periods, hasLength(5));
      expect(
        regular.addPeriod(d('2026-12-15'), today: today).periods,
        hasLength(6),
      );
    });

    test('the end must follow the start and be believable', () {
      final journal = const Journal().addPeriod(d('2026-12-10'), today: today);
      Journal end(String day) =>
          journal.endPeriod(journal.periods.single, d(day), today: today);
      expect(
        () => end('2026-12-09'),
        rejects('El final no puede ser antes del comienzo.'),
      );
      expect(
        () => end('2026-12-25'),
        rejects('Serían más de 15 días seguidos. Revisa las fechas.'),
      );
      expect(end('2026-12-14').periods.single.end, d('2026-12-14'));
    });

    test('periods cannot cross', () {
      final journal = const Journal().addPeriod(
        d('2026-12-01'),
        end: d('2026-12-13'),
        today: today,
      );
      expect(
        () => journal.addPeriod(d('2026-12-12'), today: today),
        rejects('Se cruza con otro período.'),
      );
      expect(
        () => journal.addPeriod(
          d('2026-11-20'),
          end: d('2026-12-02'),
          today: today,
        ),
        rejects('Se cruza con otro período.'),
      );
    });

    test('one added late lands in order', () {
      final journal = const Journal()
          .addPeriod(d('2026-12-05'), today: today)
          .addPeriod(d('2026-11-07'), today: today);
      expect(journal.starts, [d('2026-11-07'), d('2026-12-05')]);
    });

    test('without an end it stops being ongoing after ten days', () {
      final journal = const Journal().addPeriod(d('2026-12-05'), today: today);
      expect(journal.ongoing(d('2026-12-14')), isNotNull);
      expect(journal.ongoing(d('2026-12-15')), isNull);
      expect(journal.lastDayOf(journal.periods.single, today), d('2026-12-09'));
    });
  });

  group('json', () {
    final full = regular
        .withEntry(
          d('2026-12-05'),
          const DayEntry(
            flow: Flow.heavy,
            symptoms: {Symptom.cramps},
            moods: {Mood.sad},
            note: 'Té',
          ),
        )
        .copyWith(
          confirmedLong: {d('2026-09-12')},
          settings: const Settings(
            palette: 'menta',
            noticeHour: 20,
            onboarded: true,
          ),
        );

    test('survives a round trip', () {
      final json = jsonEncode(full.toJson());
      expect(jsonEncode(Journal.fromJson(jsonDecode(json)).toJson()), json);
    });

    test('invalid content is rejected', () {
      for (final bad in [
        '[]',
        '{}',
        '{"version":2}',
        '{"version":1,"periods":[{"start":"2026-02-31"}]}',
        '{"version":1,"periods":[{"start":"2026-02-10","end":"2026-02-01"}]}',
        '{"version":1,"periods":[{"start":"2026-02-10"},{"start":"2026-02-11"}]}',
      ]) {
        expect(
          () => Journal.fromJson(jsonDecode(bad)),
          throwsFormatException,
          reason: bad,
        );
      }
    });

    test('values from a newer version are skipped', () {
      final journal = Journal.fromJson({
        'version': 1,
        'entries': {
          '2026-12-05': {
            'symptoms': ['cramps', 'unknown'],
          },
        },
      });
      expect(journal.entries.values.single.symptoms, {Symptom.cramps});
    });

    test('an emptied day is removed', () {
      expect(
        full.withEntry(d('2026-12-05'), const DayEntry(note: ' ')).entries,
        isEmpty,
      );
    });
  });

  group('status', () {
    Stage stage(String day) => CycleStatus.of(regular, d(day)).stage;

    test('without records it is empty', () {
      final status = CycleStatus.of(const Journal(), today);
      expect(status.stage, Stage.empty);
      expect(status.canStart, isTrue);
      expect(status.forecast(), isEmpty);
    });

    test('counts the days left', () {
      final status = CycleStatus.of(regular, today);
      expect(status.stage, Stage.waiting);
      expect(status.day, 25);
      expect(status.daysLeft, 4);
      expect(status.prediction!.expected, d('2027-01-02'));
    });

    test('due on the day and late after it', () {
      expect(stage('2027-01-01'), Stage.waiting);
      expect(stage('2027-01-02'), Stage.due);
      expect(stage('2027-01-03'), Stage.late);
      expect(CycleStatus.of(regular, d('2027-01-05')).daysLeft, -3);
    });

    test('a new start is offered only when it can be recorded', () {
      expect(CycleStatus.of(regular, d('2026-12-14')).canStart, isFalse);
      expect(CycleStatus.of(regular, d('2026-12-15')).canStart, isTrue);
    });

    test('ongoing until the end is recorded', () {
      final open = regular.addPeriod(today, today: today);
      expect(CycleStatus.of(open, today).stage, Stage.period);
      final closed = open.endPeriod(open.periods.last, today, today: today);
      expect(CycleStatus.of(closed, today).stage, Stage.waiting);
    });

    test('later forecasts are wider', () {
      final ranges = CycleStatus.of(regular, today).forecast();
      int width(int i) => daysBetween(ranges[i].from, ranges[i].to);
      expect(ranges, hasLength(3));
      expect(width(2), greaterThan(width(0)));
    });
  });

  group('patterns', () {
    test('finds what usually comes before the period', () {
      var journal = regular;
      const cramps = DayEntry(symptoms: {Symptom.cramps});
      for (final start in regular.starts.skip(1)) {
        journal = journal
            .withEntry(start.plusDays(-1), cramps)
            .withEntry(start, cramps);
      }
      final patterns = Patterns.of(journal);
      final found = patterns.symptoms.single;
      expect(found.symptom, Symptom.cramps);
      expect(found.offset, -1);
      expect((found.times, found.outOf), (4, 5));
      expect(patterns.averagePeriod, 5);
      expect([for (final c in patterns.cycles) c.length], [28, 28, 28, 28]);
    });

    test('two times is not a pattern', () {
      var journal = regular;
      for (final start in regular.starts.take(2)) {
        journal = journal.withEntry(
          start,
          const DayEntry(symptoms: {Symptom.acne}),
        );
      }
      expect(Patterns.of(journal).symptoms, isEmpty);
    });
  });

  group('reminders', () {
    final now = DateTime(2026, 12, 29, 12);

    test('two days before, on the day and twice after', () {
      final plan = planReminders(regular, now);
      expect(
        [for (final r in plan) r.at],
        [
          DateTime(2026, 12, 31, 9),
          DateTime(2027, 1, 2, 9),
          DateTime(2027, 1, 4, 9),
          DateTime(2027, 1, 7, 9),
        ],
      );
      expect({for (final r in plan) r.id}, hasLength(4));
    });

    test('discreet by default: useful, without saying what it is about', () {
      final words = RegExp(
        'período|llegó|llegar|fue|atras',
        caseSensitive: false,
      );
      final plan = planReminders(regular, now);
      for (final r in plan) {
        expect('${r.title} ${r.body}', isNot(matches(words)));
      }
      expect(plan.first.title, 'Se acerca una fecha');
      expect(
        plan.first.body,
        'Es alrededor del sábado 2 de enero. Toca para ver los detalles.',
      );
    });

    test('explicit when she wants', () {
      final open = regular.copyWith(settings: const Settings(discreet: false));
      expect(
        [for (final r in planReminders(open, now)) (r.title, r.body)],
        [
          (
            'Tu período se acerca',
            'Puede llegarte el sábado 2 de enero, en unos 2 días. Buen momento '
                'para tener todo a mano.',
          ),
          ('¿Ya te llegó?', 'Hoy es el día más probable. Anótalo en un toque.'),
          (
            '¿Te llegó estos días?',
            'Un par de días de diferencia es habitual. Si ya te llegó, anótalo.',
          ),
          (
            '¿Cómo va todo?',
            'Van 5 días más de lo esperado. Si ya te llegó, anota la fecha.',
          ),
        ],
      );
    });

    test('never in the past', () {
      expect(
        [
          for (final r in planReminders(regular, DateTime(2027, 1, 2, 10)))
            r.at,
        ],
        [DateTime(2027, 1, 4, 9), DateTime(2027, 1, 7, 9)],
      );
    });

    test('asks for the end while it is ongoing', () {
      final open = regular.addPeriod(today, today: today);
      final ask = planReminders(open, now).singleWhere((r) => r.id == 5);
      expect(ask.at, DateTime(2027, 1, 3, 9));
    });

    test('none when turned off or without records', () {
      final off = regular.copyWith(settings: const Settings(notify: false));
      expect(planReminders(off, now), isEmpty);
      expect(planReminders(const Journal(), now), isEmpty);
    });
  });
}
