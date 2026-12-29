import 'dart:math';

import 'cycle_predictor.dart';
import 'day.dart';
import 'journal.dart';

enum Stage {
  /// Nothing recorded yet.
  empty,

  /// Bleeding now.
  period,

  /// Between periods.
  waiting,

  /// Expected today.
  due,

  /// The expected day passed.
  late,
}

/// Where she is today, derived from the journal.
class CycleStatus {
  const CycleStatus._({
    required this.stage,
    required this.today,
    this.day = 0,
    this.daysLeft = 0,
    this.prediction,
    this.current,
  });

  factory CycleStatus.of(Journal journal, DateTime now) {
    final today = dayOf(now);
    final prediction = const CyclePredictor().predict(
      journal.starts,
      usualLength: journal.settings.cycleLength,
      confirmedLong: journal.confirmedLong,
    );
    if (prediction == null) {
      return CycleStatus._(stage: Stage.empty, today: today);
    }
    final current = journal.ongoing(today);
    final daysLeft = daysBetween(today, prediction.expected);
    return CycleStatus._(
      stage: current != null
          ? Stage.period
          : daysLeft > 0
          ? Stage.waiting
          : daysLeft == 0
          ? Stage.due
          : Stage.late,
      today: today,
      day: daysBetween(journal.periods.last.start, today) + 1,
      daysLeft: daysLeft,
      prediction: prediction,
      current: current,
    );
  }

  final Stage stage;
  final DateTime today;

  /// Day of the cycle, starting at 1.
  final int day;

  /// Days until the expected date; negative when late.
  final int daysLeft;
  final CyclePrediction? prediction;
  final Period? current;

  /// Enough days since the last start for a new one to be possible.
  bool get canStart => stage == Stage.empty || day > Journal.minGap;

  /// Ranges where the next [count] periods may start. Each one is wider than
  /// the one before, because the doubts add up.
  List<({DateTime from, DateTime to})> forecast([int count = 3]) {
    final p = prediction;
    if (p == null) return const [];
    final before = daysBetween(p.earliest, p.expected);
    final after = daysBetween(p.expected, p.latest);
    return [
      for (var i = 0; i < count; i++)
        (
          from: p.expected.plusDays(
            (p.cycleLength * i).round() - (before * sqrt(i + 1)).round(),
          ),
          to: p.expected.plusDays(
            (p.cycleLength * i).round() + (after * sqrt(i + 1)).round(),
          ),
        ),
    ];
  }

  /// Estimated fertile days. Never a contraceptive method.
  ({DateTime from, DateTime to})? get fertile {
    final p = prediction;
    if (p == null) return null;
    final ovulation = p.expected.plusDays(-14);
    return (from: ovulation.plusDays(-5), to: ovulation.plusDays(1));
  }
}
