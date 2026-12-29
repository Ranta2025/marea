import 'package:flutter_test/flutter_test.dart';
import 'package:marea/domain/day.dart';
import 'package:marea/domain/journal.dart';
import 'package:marea/domain/medicine.dart';
import 'package:marea/domain/widget_days.dart';

void main() {
  final today = DateTime.utc(2026, 12, 29);
  final regular = ['2026-10-10', '2026-11-07', '2026-12-05'].fold(
    const Journal(),
    (j, s) =>
        j.addPeriod(parseDay(s), end: parseDay(s).plusDays(4), today: today),
  );

  test('counts down, says the day and then the delay', () {
    final open = regular.copyWith(settings: const Settings(discreet: false));
    expect(
      [for (final d in widgetDays(open, today, count: 6)) (d.big, d.caption)],
      [
        ('4 días', 'para tu período'),
        ('3 días', 'para tu período'),
        ('2 días', 'para tu período'),
        ('1 día', 'para tu período'),
        ('Hoy', 'puede llegarte'),
        ('+1 día', 'de retraso'),
      ],
    );
  });

  test('the likely date and the range, or what replaces them', () {
    final days = widgetDays(regular, today);
    expect(days.first.date, 'sáb 2 de enero');
    expect(days.first.range, 'Del 31 dic al 4 ene');
    expect((days[7].date, days[7].range), ('Se esperaba el 2 ene', ''));
    final open = widgetDays(
      regular.addPeriod(today.plusDays(-1), today: today),
      today,
    ).first;
    expect((open.big, open.range), ('Día 2', ''));
    expect(open.date, startsWith('Siguiente: '));
  });

  test('discreet by default: it never says what it counts', () {
    for (final d in widgetDays(regular, today)) {
      expect(
        '${d.caption} ${d.date} ${d.range}',
        isNot(matches(RegExp('período|retraso|llegar'))),
      );
    }
  });

  test('the doses left of each day, with the name only if she wants', () {
    final journal = regular
        .withMedicine(const Medicine(id: 1, name: 'Hierro', times: [1260, 480]))
        .withMedicine(
          const Medicine(id: 2, name: 'Omega', times: [720], showName: true),
        )
        .withDose(1, DateTime(2026, 12, 29, 8), taken: true);
    final days = widgetDays(journal, today);
    expect(days.first.doses, [
      (minutes: 720, text: '12:00 p. m. · Omega'),
      (minutes: 1260, text: '9:00 p. m. · Recordatorio'),
    ]);
    expect(days[1].doses, hasLength(3));
  });

  test('without records it asks for the first date', () {
    final day = widgetDays(const Journal(), today).last;
    expect((day.big, day.date), ('Marea', 'Anota tu última fecha'));
  });
}
