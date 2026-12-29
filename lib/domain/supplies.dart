import 'dart:math';

import 'cycle_status.dart';
import 'day.dart';
import 'journal.dart';

/// Pads or tampons: what she counted one day, and how many she uses.
class Supplies {
  const Supplies({
    required this.count,
    required this.since,
    required this.perDay,
  });

  final int count;

  /// The day she counted them.
  final DateTime since;
  final int perDay;

  static const maxCount = 300, maxPerDay = 20;

  /// An estimate: what she had, less [perDay] for each bleeding day after it.
  int left(Journal journal, DateTime today) {
    var used = 0;
    for (final period in journal.periods) {
      final last = journal.lastDayOf(period, today);
      final from = period.start.isAfter(since)
          ? period.start
          : since.plusDays(1);
      final to = last.isAfter(today) ? today : last;
      used += max(0, daysBetween(from, to) + 1) * perDay;
    }
    return max(0, count - used);
  }

  /// Not enough for the days of bleeding that are still to come.
  bool isLow(Journal journal, CycleStatus status) =>
      left(journal, status.today) < perDay * _daysToCover(journal, status);

  /// Low, and close enough to matter.
  bool isUrgent(Journal journal, CycleStatus status) =>
      isLow(journal, status) &&
      (status.stage == Stage.period || status.daysLeft <= 7);

  static int _daysToCover(Journal journal, CycleStatus status) {
    final length = journal.settings.periodLength;
    // Today is already counted as used.
    return status.current == null ? length : max(0, length - status.day);
  }

  /// When to say it: some days before the period, or the day before running
  /// out in the middle of it. Null when there are enough.
  DateTime? noticeDay(Journal journal, CycleStatus status) {
    final prediction = status.prediction;
    if (prediction == null || !isLow(journal, status)) return null;
    return status.current == null
        ? prediction.noticeOn.plusDays(-2)
        : status.today.plusDays(left(journal, status.today) ~/ perDay);
  }

  Map<String, Object?> toJson() => {
    'count': count,
    'since': dayText(since),
    'perDay': perDay,
  };

  static Supplies? fromJson(Object? json) {
    if (json == null) return null;
    if (json is! Map || json['count'] is! int || json['perDay'] is! int) {
      throw const FormatException('Invalid supplies');
    }
    return Supplies(
      count: (json['count'] as int).clamp(0, maxCount),
      since: parseDay(json['since']),
      perDay: (json['perDay'] as int).clamp(1, maxPerDay),
    );
  }
}
