import 'package:flutter_test/flutter_test.dart';
import 'package:marea/data/report_pdf.dart';
import 'package:marea/domain/day.dart';
import 'package:marea/domain/journal.dart';
import 'package:marea/domain/medicine.dart';
import 'package:marea/domain/report.dart';

void main() {
  final now = DateTime(2026, 12, 29, 12);
  final today = dayOf(now);
  Journal journal(List<String> starts) => starts.fold(
    const Journal(),
    (j, s) =>
        j.addPeriod(parseDay(s), end: parseDay(s).plusDays(4), today: today),
  );
  final full = journal(['2025-06-01', '2026-10-08', '2026-11-07', '2026-12-05'])
      .withEntry(
        parseDay('2026-12-05'),
        const DayEntry(
          symptoms: {Symptom.cramps, Symptom.acne},
          moods: {Mood.sad},
          note: 'algo íntimo',
        ),
      )
      .withEntry(
        parseDay('2026-12-06'),
        const DayEntry(symptoms: {Symptom.cramps}),
      )
      .withMedicine(const Medicine(id: 1, name: 'Hierro 💊', times: [540]))
      .withMedicine(
        Medicine(
          id: 2,
          name: 'Terminado',
          times: const [540],
          start: DateTime(2026, 1, 1),
          days: 3,
        ),
      );

  test('covers the last year, newest first', () {
    final report = Report.of(full, now);
    expect(report.periods, [
      (start: parseDay('2026-12-05'), length: '5 días', cycle: 'En curso'),
      (start: parseDay('2026-11-07'), length: '5 días', cycle: '28 días'),
      (start: parseDay('2026-10-08'), length: '5 días', cycle: '30 días'),
    ]);
    expect(report.facts, [
      ('Último período', '5 de diciembre de 2026'),
      ('Duración media del ciclo', '29 días'),
      ('Ciclo más corto y más largo', '28 y 30 días'),
      ('Duración media del período', '5 días'),
      ('Anticonceptivos hormonales', 'No indicado'),
    ]);
    expect(report.symptoms, [('Cólicos', '2 días'), ('Acné', '1 día')]);
  });

  test('a gap with a missing period says so', () {
    final report = Report.of(
      journal(['2026-07-18', '2026-08-15', '2026-09-12', '2026-11-07']),
      now,
    );
    expect(report.periods[1].cycle, '56 días, quizá falta uno');
    expect(report.facts[2], ('Ciclo más corto y más largo', '28 y 28 días'));
  });

  test('only current medicines, and none when she leaves them out', () {
    expect(Report.of(full, now).medicines, [
      ('Hierro 💊', 'Todos los días a las 9:00 a. m.'),
    ]);
    expect(Report.of(full, now, medicines: false).medicines, isEmpty);
  });

  test('the document is made, also with nothing recorded', () async {
    for (final j in [full, const Journal()]) {
      final bytes = await reportPdf(Report.of(j, now));
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    }
    expect(printable('Hierro 💊 ñ'), 'Hierro  ñ');
  });
}
