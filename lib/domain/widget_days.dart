import 'cycle_status.dart';
import 'day.dart';
import 'journal.dart';

/// What the home screen widget says each day, from [today] on.
///
/// It is worked out here for many days at once, so the widget keeps counting
/// without opening the app and without repeating these rules in Kotlin.
List<({String big, String small})> widgetDays(
  Journal journal,
  DateTime today, {
  int count = 60,
}) {
  final discreet = journal.settings.discreet;
  return [
    for (var i = 0; i < count; i++)
      switch (CycleStatus.of(journal, today.plusDays(i))) {
        CycleStatus(stage: Stage.empty) => (big: 'Marea', small: ''),
        CycleStatus(stage: Stage.period, :final day) => (
          big: 'Día $day',
          small: discreet ? '' : 'de tu período',
        ),
        CycleStatus(stage: Stage.waiting, :final daysLeft) => (
          big: countDays(daysLeft),
          small: discreet ? '' : 'para tu período',
        ),
        CycleStatus(stage: Stage.due) => (
          big: 'Hoy',
          small: discreet ? '' : 'puede llegarte',
        ),
        CycleStatus(stage: Stage.late, :final daysLeft) => (
          big: '+${countDays(-daysLeft)}',
          small: discreet ? '' : 'de retraso',
        ),
      },
  ];
}
