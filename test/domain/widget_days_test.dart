import 'package:flutter_test/flutter_test.dart';
import 'package:marea/domain/day.dart';
import 'package:marea/domain/journal.dart';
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
    expect(widgetDays(open, today, count: 6), [
      (big: '4 días', small: 'para tu período'),
      (big: '3 días', small: 'para tu período'),
      (big: '2 días', small: 'para tu período'),
      (big: '1 día', small: 'para tu período'),
      (big: 'Hoy', small: 'puede llegarte'),
      (big: '+1 día', small: 'de retraso'),
    ]);
  });

  test('discreet by default: only the number', () {
    expect(widgetDays(regular, today).map((d) => d.small).toSet(), {''});
  });

  test('an ongoing period counts its days', () {
    final open = regular.addPeriod(today.plusDays(-1), today: today);
    expect(widgetDays(open, today).first.big, 'Día 2');
  });

  test('without records it only has a name', () {
    expect(widgetDays(const Journal(), today).last.big, 'Marea');
  });
}
