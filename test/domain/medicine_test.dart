import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:marea/data/dose_inbox.dart';
import 'package:marea/domain/journal.dart';
import 'package:marea/domain/medicine.dart';
import 'package:marea/domain/reminders.dart';
import 'package:marea/services/notifications.dart';

final start = DateTime(2026, 12, 29, 8);
final now = DateTime(2026, 12, 29, 12);

const daily = Medicine(id: 1, name: 'Anticonceptiva', times: [21 * 60]);
Medicine every(int hours, {int? days}) => Medicine(
  id: 2,
  name: 'Amoxicilina',
  amount: '1 cápsula',
  everyHours: hours,
  start: start,
  days: days,
);

List<DateTime> between(Medicine m, DateTime from, DateTime to) =>
    m.dosesBetween(from, to).toList();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('doses', () {
    test('every 8 hours counts from the first dose', () {
      expect(
        between(every(8), DateTime(2026, 12, 29), DateTime(2026, 12, 31)),
        [
          DateTime(2026, 12, 29, 8),
          DateTime(2026, 12, 29, 16),
          DateTime(2026, 12, 30),
          DateTime(2026, 12, 30, 8),
          DateTime(2026, 12, 30, 16),
        ],
      );
    });

    test('a length that does not divide the day keeps counting', () {
      expect(
        between(every(5), DateTime(2026, 12, 30), DateTime(2026, 12, 31)),
        [
          DateTime(2026, 12, 30, 4),
          DateTime(2026, 12, 30, 9),
          DateTime(2026, 12, 30, 14),
          DateTime(2026, 12, 30, 19),
        ],
      );
    });

    test('a treatment of 7 days every 8 hours has 21 doses', () {
      expect(
        between(every(8, days: 7), DateTime(2026), DateTime(2028)),
        hasLength(21),
      );
      expect(every(8, days: 7).endsBefore(DateTime(2027, 1, 5, 7)), isFalse);
      expect(every(8, days: 7).endsBefore(DateTime(2027, 1, 5, 9)), isTrue);
    });

    test('fixed times repeat each day, in order', () {
      final m = Medicine(
        id: 1,
        name: 'X',
        times: const [20 * 60 + 30, 8 * 60],
        start: DateTime(2026, 12, 29),
        days: 2,
      );
      expect(between(m, DateTime(2026), DateTime(2028)), [
        DateTime(2026, 12, 29, 8),
        DateTime(2026, 12, 29, 20, 30),
        DateTime(2026, 12, 30, 8),
        DateTime(2026, 12, 30, 20, 30),
      ]);
    });

    test('a pack of 21 rests 7 days', () {
      final pack = Medicine(
        id: 1,
        name: 'X',
        times: const [21 * 60],
        rest: true,
        start: DateTime(2026, 12, 1),
      );
      final days = between(pack, DateTime(2026, 12, 1), DateTime(2027, 1, 1));
      expect(days, hasLength(24));
      expect(days[20], DateTime(2026, 12, 21, 21));
      expect(days[21], DateTime(2026, 12, 29, 21));
    });

    test('the next dose of one that starts in a month is on its first day', () {
      final m = Medicine(
        id: 1,
        name: 'X',
        times: const [9 * 60],
        start: DateTime(2027, 1, 28, 13),
      );
      expect(m.nextAfter(now), DateTime(2027, 1, 28, 9));
    });

    test('nothing before the start and the end is left out', () {
      expect(between(every(8), DateTime(2026, 12, 1), start), isEmpty);
    });
  });

  test('the schedule in words', () {
    expect(daily.schedule, 'Todos los días a las 9:00 p. m.');
    expect(
      const Medicine(id: 1, name: 'X', times: [60, 13 * 60]).schedule,
      'Todos los días a la 1:00 a. m. y a la 1:00 p. m.',
    );
    expect(every(8, days: 7).schedule, 'Cada 8 horas, durante 7 días');
    expect(every(1).schedule, 'Cada hora');
    expect(
      const Medicine(id: 1, name: 'X', times: [540], rest: true).schedule,
      'A las 9:00 a. m., 21 días y 7 de descanso',
    );
  });

  group('journal', () {
    test('medicines and ticked doses survive a round trip', () {
      final journal = const Journal()
          .withMedicine(daily)
          .withMedicine(every(8, days: 7))
          .withDose(2, start, taken: true);
      final json = jsonEncode(journal.toJson());
      final back = Journal.fromJson(jsonDecode(json));
      expect(jsonEncode(back.toJson()), json);
      expect(back.isTaken(2, start), isTrue);
      expect(back.isTaken(1, start), isFalse);
    });

    test('a file from 1.0 has no medicines', () {
      expect(Journal.fromJson({'version': 1}).medicines, isEmpty);
    });

    test('editing replaces, removing forgets its doses', () {
      final journal = const Journal()
          .withMedicine(every(8))
          .withDose(2, start, taken: true)
          .withMedicine(every(12));
      expect(journal.medicines.single.everyHours, 12);
      expect(journal.isTaken(2, start), isTrue);
      final removed = journal.withoutMedicine(2);
      expect(removed.medicines, isEmpty);
      expect(removed.doses, isEmpty);
      expect(journal.nextMedicineId, 3);
    });

    test('a dose can be unticked and old ones are dropped', () {
      final old = start.subtract(const Duration(days: 91));
      final journal = const Journal()
          .withMedicine(every(8))
          .withDose(2, old, taken: true)
          .withDose(2, start, taken: true);
      expect(journal.doses[2], {start});
      expect(journal.withDose(2, start, taken: false).doses, isEmpty);
    });

    test('impossible medicines are rejected', () {
      for (final bad in [
        {
          'id': 1,
          'name': '',
          'times': [540],
        },
        {'id': 1, 'name': 'X'},
        {'id': 1, 'name': 'X', 'everyHours': 0, 'start': '2026-12-29T08:00'},
        {'id': 1, 'name': 'X', 'everyHours': 8},
        {
          'id': 1,
          'name': 'X',
          'times': [1440],
        },
      ]) {
        expect(
          () => Journal.fromJson({
            'version': 1,
            'medicines': [bad],
          }),
          throwsFormatException,
          reason: '$bad',
        );
      }
    });
  });

  group('reminders', () {
    test('one exact reminder per dose ahead, without the ticked ones', () {
      final journal = const Journal()
          .withMedicine(every(8, days: 1))
          .withDose(2, DateTime(2026, 12, 29, 16), taken: true);
      final plan = planReminders(journal, now);
      expect([for (final r in plan) r.at], [DateTime(2026, 12, 30)]);
      expect(plan.single.exact, isTrue);
      expect(plan.single.dose, (medicine: 2, at: DateTime(2026, 12, 30)));
    });

    test('they come even when the period reminders are off', () {
      final journal = const Journal(settings: Settings(notify: false))
          .withMedicine(every(8, days: 1));
      expect(planReminders(journal, now), hasLength(2));
    });

    test('the name is only shown when she wants', () {
      Reminder first(bool show, [String amount = '1 pastilla']) =>
          planReminders(
            const Journal().withMedicine(
              Medicine(
                id: 1,
                name: 'Ibuprofeno',
                amount: amount,
                times: const [900],
                showName: show,
              ),
            ),
            now,
          ).first;
      final shown = first(true);
      expect(
        (shown.title, shown.body),
        ('Ibuprofeno', '1 pastilla, a las 3:00 p. m.'),
      );
      expect((shown.button, shown.art), ('Ya la tomé', NoticeArt.dose));
      expect(first(true, '').body, 'Es la hora: 3:00 p. m.');
      final hidden = first(false);
      expect(
        (hidden.title, hidden.body),
        ('Es tu hora', 'Tu recordatorio de las 3:00 p. m.'),
      );
      expect((hidden.button, hidden.art), ('Hecho', NoticeArt.cycle));
    });

    test('at most 100, and the last one asks to open the app', () {
      final plan = planReminders(const Journal().withMedicine(every(1)), now);
      expect(plan, hasLength(101));
      expect(plan.last.dose, isNull);
      expect(plan.last.title, 'Abre Marea un momento');
      expect({for (final r in plan) r.id}, hasLength(101));
      expect(plan.every((r) => r.id > 0 && r.id < 1 << 31), isTrue);
    });
  });

  test(
    'every reminder is armed again, also those Android says are waiting',
    () async {
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      final waiting = <int, Object?>{99: null};
      final calls = <String>[];
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        const MethodChannel('flutter_timezone'),
        (_) async => {'identifier': 'America/Havana'},
      );
      messenger.setMockMethodCallHandler(
        const MethodChannel('dexterous.com/flutter/local_notifications'),
        (call) async {
          final args = call.arguments;
          switch (call.method) {
            case 'zonedSchedule':
              final id = (args as Map)['id'] as int;
              waiting[id] = args['payload'];
              calls.add('schedule $id');
            case 'cancel':
              final id = (args as Map)['id'] as int;
              waiting.remove(id);
              calls.add('cancel $id');
            case 'pendingNotificationRequests':
              return [
                for (final id in waiting.keys)
                  {'id': id, 'title': '', 'body': '', 'payload': waiting[id]},
              ];
            case 'canScheduleExactNotifications' || 'initialize':
              return true;
          }
          return null;
        },
      );

      final scheduler = LocalReminderScheduler(DoseInbox('/unused'));
      final at = DateTime(DateTime.now().year + 1);
      final plan = [
        Reminder(1, at, 'a', ''),
        Reminder(2, at, 'b', '', exact: true),
      ];
      await scheduler.replaceAll(plan, accent: 0xFF2C6596);
      expect(calls, ['cancel 99', 'schedule 1', 'schedule 2']);

      // A force stop drops the alarms, but the plugin still lists them.
      calls.clear();
      await scheduler.replaceAll(plan, accent: 0xFF2C6596);
      expect(calls, ['schedule 1', 'schedule 2']);
    },
  );
}
