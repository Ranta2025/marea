import 'dart:math';

import 'day.dart';
import 'journal.dart';

/// "Cramps usually start one day before."
class SymptomPattern {
  const SymptomPattern(this.symptom, this.offset, this.times, this.outOf);

  final Symptom symptom;

  /// Days from the start of the period; negative is before.
  final int offset;
  final int times;
  final int outOf;
}

class Patterns {
  const Patterns({
    required this.cycles,
    required this.averagePeriod,
    required this.symptoms,
  });

  /// Recorded cycles, oldest first, without the gaps where a period is missing.
  final List<({DateTime start, int length})> cycles;

  /// Null when no period has a recorded end.
  final double? averagePeriod;
  final List<SymptomPattern> symptoms;

  static const _daysBefore = 7;
  static const _daysAfter = 6;
  static const _minTimes = 3;
  static const _periodsSeen = 6;

  factory Patterns.of(Journal journal, {Iterable<DateTime> missed = const []}) {
    final periods = journal.periods;
    final skipped = missed.toSet();
    final ended = [
      for (final p in periods)
        if (p.end != null) daysBetween(p.start, p.end!) + 1,
    ];
    final recent = periods.sublist(max(0, periods.length - _periodsSeen));
    final found = <SymptomPattern>[];
    for (final symptom in Symptom.values) {
      final offsets = <int>[];
      for (final period in recent) {
        for (var d = -_daysBefore; d <= _daysAfter; d++) {
          final entry = journal.entries[period.start.plusDays(d)];
          if (entry?.symptoms.contains(symptom) ?? false) {
            offsets.add(d);
            break;
          }
        }
      }
      if (offsets.length < _minTimes || offsets.length * 2 < recent.length) {
        continue;
      }
      offsets.sort();
      found.add(
        SymptomPattern(
          symptom,
          offsets[offsets.length ~/ 2],
          offsets.length,
          recent.length,
        ),
      );
    }
    found.sort((a, b) => b.times.compareTo(a.times));
    return Patterns(
      cycles: [
        for (var i = 1; i < periods.length; i++)
          if (!skipped.contains(periods[i].start))
            (
              start: periods[i - 1].start,
              length: daysBetween(periods[i - 1].start, periods[i].start),
            ),
      ],
      averagePeriod: ended.isEmpty
          ? null
          : ended.reduce((a, b) => a + b) / ended.length,
      symptoms: found,
    );
  }
}
