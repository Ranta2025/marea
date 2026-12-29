import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../domain/day.dart';
import '../domain/patterns.dart';
import '../state/app_model.dart';
import 'common.dart';
import 'palette.dart';
import 'report_sheet.dart';

class PatternsPage extends StatelessWidget {
  const PatternsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final model = AppScope.of(context);
    final prediction = model.status.prediction;
    final patterns = Patterns.of(
      model.journal,
      missed: prediction?.possibleMissed ?? const [],
    );
    final cycles = patterns.cycles;
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        const PageTitle('Patrones'),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: cycles.isEmpty || prediction == null
              ? const Muted(
                  'Cuando anotes dos períodos verás aquí cuánto duran tus '
                  'ciclos y qué se repite en ellos.',
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Panel(
                      child: Column(
                        children: [
                          _fact(
                            context,
                            'Tu ciclo suele durar',
                            countDays(prediction.cycleLength.round()),
                          ),
                          if (cycles.length > 1)
                            _fact(context, 'Del más corto al más largo', () {
                              final all = cycles.map((c) => c.length);
                              final low = all.reduce(min);
                              final high = all.reduce(max);
                              return low == high
                                  ? 'siempre ${countDays(low)}'
                                  : 'de $low a ${countDays(high)}';
                            }()),
                          if (patterns.averagePeriod case final length?)
                            _fact(
                              context,
                              'Tu período suele durar',
                              countDays(length.round()),
                            ),
                          _fact(
                            context,
                            'Fallo medio de mis últimas fechas',
                            switch (prediction.averageError) {
                              null => 'Falta historial',
                              < 0.5 => 'menos de 1 día',
                              final error => countDays(error.round()),
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    const SectionTitle('Tus últimos ciclos'),
                    const SizedBox(height: 10),
                    for (final c in cycles.reversed.take(8))
                      _CycleBar(
                        c.start,
                        c.length,
                        cycles.map((c) => c.length).reduce(max),
                      ),
                    const SizedBox(height: 20),
                    const SectionTitle('Lo que se repite'),
                    const SizedBox(height: 8),
                    if (patterns.symptoms.isEmpty)
                      const Muted(
                        'Anota cómo te sientes y, cuando algo se repita en al '
                        'menos tres períodos, te lo digo aquí.',
                      ),
                    for (final s in patterns.symptoms)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${s.symptom.label}: ${_when(s.offset)}',
                              style: const TextStyle(fontSize: 17),
                            ),
                            Muted('En ${s.times} de ${s.outOf} períodos'),
                          ],
                        ),
                      ),
                    const SizedBox(height: 16),
                    OutlinedButton(
                      onPressed: () => showReportSheet(context),
                      child: const Text('Resumen para tu médico'),
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  static String _when(int offset) => switch (offset) {
    0 => 'suele empezar el primer día',
    < 0 => 'suele empezar ${countDays(-offset)} antes',
    _ => 'suele empezar el día ${offset + 1}',
  };

  static Widget _fact(BuildContext context, String label, String value) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            Expanded(flex: 3, child: Muted(label)),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );
}

class _CycleBar extends StatelessWidget {
  const _CycleBar(this.start, this.length, this.longest);

  final DateTime start;
  final int length;
  final int longest;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: MergeSemantics(
      child: Row(
        children: [
          SizedBox(
            width: 76,
            child: Muted('${start.day} ${monthName(start).substring(0, 3)}'),
          ),
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: length / longest,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 34),
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: context.colors.main,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '$length',
                    semanticsLabel: countDays(length),
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: context.colors.onMain,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
