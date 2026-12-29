import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:marea/domain/cycle_status.dart';
import 'package:marea/domain/day.dart';
import 'package:marea/domain/journal.dart';
import 'package:marea/domain/reminders.dart';
import 'package:marea/domain/report.dart';
import 'package:marea/domain/supplies.dart';
import 'package:marea/domain/tips.dart';

final now = DateTime(2026, 12, 20, 12);
final today = dayOf(now);
DateTime d(String text) => parseDay(text);

/// Expected on January 2nd; notices on December 31st.
final regular =
    [
      '2026-08-15', '2026-09-12', '2026-10-10', '2026-11-07', '2026-12-05', //
    ].fold(
      const Journal(settings: Settings(discreet: false)),
      (j, s) => j.addPeriod(d(s), end: d(s).plusDays(4), today: today),
    );

Supplies pack(int count, String since) =>
    Supplies(count: count, since: d(since), perDay: 4);

void main() {
  test('night goes past midnight, or not', () {
    bool dark(int hour, {int from = 20, int to = 7, bool on = true}) =>
        Settings(
          night: on,
          nightFrom: from,
          nightTo: to,
        ).isNight(DateTime(2026, 1, 1, hour));
    expect(
      [dark(19), dark(20), dark(23), dark(6), dark(7)],
      [
        false, true, true, true, false, //
      ],
    );
    expect([dark(0, from: 1, to: 5), dark(4, from: 1, to: 5)], [false, true]);
    expect(dark(22, on: false), isFalse);
  });

  test('all of it survives a round trip, and 1.2 files still open', () {
    final journal = regular
        .withSupplies(pack(20, '2026-12-10'))
        .withEntry(today, const DayEntry(intimacy: Intimacy.protected))
        .copyWith(
          settings: const Settings(
            night: true,
            nightFrom: 22,
            nightTo: 6,
            symptomNotice: true,
            tips: true,
            intimacy: true,
          ),
        );
    final json = jsonEncode(journal.toJson());
    expect(jsonEncode(Journal.fromJson(jsonDecode(json)).toJson()), json);
    final old = Journal.fromJson({'version': 1});
    expect(old.supplies, isNull);
    expect(
      [old.settings.night, old.settings.tips, old.settings.intimacy],
      [false, false, false],
    );
    expect(journal.withSupplies(null).supplies, isNull);
  });

  group('supplies', () {
    int left(Supplies s, [Journal? j]) => s.left(j ?? regular, today);

    test('only bleeding days after the count are taken off', () {
      expect(left(pack(30, '2026-12-01')), 10);
      expect(left(pack(30, '2026-12-07')), 22);
      expect(left(pack(30, '2026-12-15')), 30);
      expect(left(pack(6, '2026-12-01')), 0);
    });

    test('an ongoing period counts up to today', () {
      final open = regular
          .removePeriod(regular.periods.last)
          .addPeriod(d('2026-12-18'), today: today);
      expect(left(pack(30, '2026-12-17'), open), 18);
    });

    test('low means not enough for a whole period', () {
      final status = CycleStatus.of(regular, today);
      expect(pack(19, '2026-12-15').isLow(regular, status), isTrue);
      expect(pack(20, '2026-12-15').isLow(regular, status), isFalse);
      expect(pack(3, '2026-12-15').isUrgent(regular, status), isFalse);
      expect(
        pack(
          3,
          '2026-12-15',
        ).isUrgent(regular, CycleStatus.of(regular, d('2026-12-27'))),
        isTrue,
      );
    });

    Reminder? notice(Journal j, [DateTime? at]) =>
        planReminders(j, at ?? now).where((r) => r.id == 40).firstOrNull;

    test('says it two days before the usual notice, once', () {
      final low = regular.withSupplies(pack(8, '2026-12-15'));
      final r = notice(low)!;
      expect(r.at, DateTime(2026, 12, 29, 9));
      expect(r.title, 'Quedan pocas toallas o tampones');
      expect(r.body, contains('unas 8'));
      expect(notice(low, DateTime(2026, 12, 29, 10)), isNull);
      expect(notice(regular.withSupplies(pack(40, '2026-12-15'))), isNull);
    });

    test('in the middle of a period, the day before running out', () {
      final open = regular
          .removePeriod(regular.periods.last)
          .addPeriod(today, today: today);
      // Today, and then 4 a day: 5 more only cover tomorrow.
      expect(
        notice(open.withSupplies(pack(5, '2026-12-20')))!.at,
        DateTime(2026, 12, 21, 9),
      );
    });
  });

  group('symptoms', () {
    final withCramps = regular.starts.fold(
      regular,
      (j, s) => j.withEntry(
        s.plusDays(-1),
        const DayEntry(symptoms: {Symptom.cramps, Symptom.bloating}),
      ),
    );
    List<Reminder> notices(bool on, {bool discreet = false}) => planReminders(
      withCramps.copyWith(
        settings: Settings(symptomNotice: on, discreet: discreet),
      ),
      now,
    ).where((r) => r.id >= 20 && r.id < 40).toList();

    test('are announced together the day before, only if she wants', () {
      expect(notices(false), isEmpty);
      final r = notices(true).single;
      expect(r.at, DateTime(2026, 12, 31, 9));
      expect(r.body, 'Suele empezarte por estos días: cólicos, hinchazón.');
      expect(notices(true, discreet: true).single.body, isNot(contains('cól')));
    });
  });

  group('tips', () {
    Tip on(String day, [Journal? j]) =>
        tipOf(j ?? regular, CycleStatus.of(j ?? regular, d(day)));

    test('follow the moment, and what she noted first', () {
      expect(on('2026-12-30').source, isNot(TipSource.pain));
      final sore = regular.withEntry(
        d('2026-12-30'),
        const DayEntry(symptoms: {Symptom.bloating}),
      );
      expect(on('2026-12-30', sore).text, contains('hinchazón'));
    });

    test('there is one every day of a long delay and without records', () {
      for (var i = 0; i < 120; i++) {
        final day = dayText(today.plusDays(i));
        expect(on(day).text, isNotEmpty);
        expect(on(day, const Journal()).text, isNotEmpty);
      }
    });

    test('a test is only mentioned with a delay and noted sex', () {
      final had = regular
          .withEntry(today, const DayEntry(intimacy: Intimacy.unprotected))
          .copyWith(settings: const Settings(intimacy: true));
      expect(on('2027-01-04', had).text, contains('prueba de embarazo'));
      expect(on('2027-01-04').text, isNot(contains('embarazo')));
      expect(on('2026-12-30', had).text, isNot(contains('embarazo')));
    });
  });

  test('the report leaves sex out unless she asks', () {
    final had = regular.withEntry(
      today,
      const DayEntry(intimacy: Intimacy.protected),
    );
    expect(Report.of(had, now).intimacy, isEmpty);
    expect(Report.of(had, now, intimacy: true).intimacy, [
      ('domingo 20 de diciembre', 'Con protección'),
    ]);
  });
}
