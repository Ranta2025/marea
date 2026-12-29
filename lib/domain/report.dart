import 'dart:math';

import 'cycle_status.dart';
import 'day.dart';
import 'journal.dart';
import 'patterns.dart';

/// What a doctor asks about, from the last twelve months. Mood and notes stay
/// out: they are hers.
class Report {
  const Report({
    required this.from,
    required this.to,
    required this.facts,
    required this.periods,
    required this.symptoms,
    required this.medicines,
    this.intimacy = const [],
  });

  final DateTime from;
  final DateTime to;
  final List<(String, String)> facts;

  /// Newest first. [cycle] is the days until the next one started.
  final List<({DateTime start, String length, String cycle})> periods;

  /// Days with each symptom, most frequent first.
  final List<(String, String)> symptoms;
  final List<(String, String)> medicines;

  /// Only when she asks for it.
  final List<(String, String)> intimacy;

  factory Report.of(
    Journal journal,
    DateTime now, {
    bool medicines = true,
    bool intimacy = false,
  }) {
    final to = dayOf(now);
    final from = DateTime.utc(to.year - 1, to.month, to.day);
    final status = CycleStatus.of(journal, now);
    final missed = status.prediction?.possibleMissed.toSet() ?? const {};
    final all = journal.periods;

    final rows = [
      for (var i = all.length - 1; i >= 0; i--)
        if (!all[i].start.isBefore(from))
          (
            start: all[i].start,
            length: all[i].end == null
                ? 'Sin anotar'
                : countDays(daysBetween(all[i].start, all[i].end!) + 1),
            cycle: i + 1 == all.length
                ? 'En curso'
                : missed.contains(all[i + 1].start)
                ? '${daysBetween(all[i].start, all[i + 1].start)} días, '
                      'quizá falta uno'
                : countDays(daysBetween(all[i].start, all[i + 1].start)),
          ),
    ];

    final recent = Patterns.of(
      journal.copyWith(
        periods: [
          for (final p in all)
            if (!p.start.isBefore(from)) p,
        ],
      ),
      missed: missed,
    );
    final lengths = [for (final c in recent.cycles) c.length];

    final days = <Symptom, int>{};
    for (final MapEntry(key: day, value: entry) in journal.entries.entries) {
      if (day.isBefore(from) || day.isAfter(to)) continue;
      for (final s in entry.symptoms) {
        days[s] = (days[s] ?? 0) + 1;
      }
    }
    final sorted = days.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Report(
      from: from,
      to: to,
      facts: [
        if (all.isNotEmpty)
          (
            'Último período',
            '${shortDate(all.last.start)} de '
                '${all.last.start.year}',
          ),
        if (lengths.isNotEmpty) ...[
          (
            'Duración media del ciclo',
            countDays(
              (lengths.reduce((a, b) => a + b) / lengths.length).round(),
            ),
          ),
          (
            'Ciclo más corto y más largo',
            '${lengths.reduce(min)} y ${countDays(lengths.reduce(max))}',
          ),
        ],
        if (recent.averagePeriod case final length?)
          ('Duración media del período', countDays(length.round())),
        (
          'Anticonceptivos hormonales',
          journal.settings.hormonal ? 'Sí' : 'No indicado',
        ),
      ],
      periods: rows,
      symptoms: [
        for (final MapEntry(key: symptom, value: count) in sorted)
          (symptom.label, countDays(count)),
      ],
      intimacy: [
        if (intimacy)
          for (final day in journal.entries.keys.toList()..sort())
            if (!day.isBefore(from))
              if (journal.entries[day]!.intimacy case final kind?)
                (longDate(day), kind.label),
      ],
      medicines: [
        if (medicines)
          for (final m in journal.medicines)
            if (!m.endsBefore(now))
              (
                m.amount.isEmpty ? m.name : '${m.name}, ${m.amount}',
                m.schedule,
              ),
      ],
    );
  }
}
