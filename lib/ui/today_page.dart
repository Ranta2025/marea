import 'package:material_ui/material_ui.dart';

import '../domain/cycle_status.dart';
import '../domain/day.dart';
import '../domain/journal.dart';
import '../domain/tips.dart';
import '../state/app_model.dart';
import 'common.dart';
import 'log_page.dart';
import 'medicines_page.dart';
import 'month_grid.dart';
import 'palette.dart';
import 'sea.dart';
import 'supplies_sheet.dart';

class TodayPage extends StatelessWidget {
  const TodayPage({
    super.key,
    required this.onSettings,
    required this.onMedicines,
  });

  final VoidCallback onSettings;
  final VoidCallback onMedicines;

  @override
  Widget build(BuildContext context) {
    final model = AppScope.of(context);
    final status = model.status;
    final missed = status.prediction?.possibleMissed ?? const [];
    final content = LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: box.maxHeight),
          child: IntrinsicHeight(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PageTitle(
                  'Hoy, ${shortDate(model.today)}',
                  trailing: IconButton(
                    tooltip: 'Ajustes',
                    style: IconButton.styleFrom(
                      backgroundColor: context.colors.surface,
                      foregroundColor: context.colors.deep,
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: onSettings,
                    icon: const Icon(Icons.settings_outlined),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                  child: _Hero(status, model.settings),
                ),
                const Waves(),
                Expanded(
                  child: ColoredBox(
                    color: context.colors.soft,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (model.saveFailed || model.damaged) ...[
                            _StorageWarning(saving: model.saveFailed),
                            const SizedBox(height: 14),
                          ],
                          if (missed.isNotEmpty) ...[
                            _MissedPeriod(missed.last),
                            const SizedBox(height: 14),
                          ],
                          _Week(status),
                          const SizedBox(height: 14),
                          _LogRow(model.today),
                          _Doses(onMore: onMedicines),
                          _LowSupplies(status),
                          if (model.settings.tips) _TipOfDay(status),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    // The main action stays within reach, whatever the size of the screen.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: content),
        ColoredBox(
          color: context.colors.soft,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: _Actions(status),
          ),
        ),
      ],
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero(this.status, this.settings);

  final CycleStatus status;
  final Settings settings;

  @override
  Widget build(BuildContext context) {
    final (above, big, below, note) = _texts();
    return Semantics(
      container: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(above, style: const TextStyle(fontSize: 20, height: 1.35)),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              big,
              style: const TextStyle(
                fontSize: 72,
                height: 1.1,
                letterSpacing: -2.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(below, style: const TextStyle(fontSize: 19, height: 1.35)),
          if (note != null) ...[const SizedBox(height: 2), Muted(note)],
        ],
      ),
    );
  }

  (String, String, String, String?) _texts() {
    final p = status.prediction;
    if (p == null) {
      return (
        'Para empezar,',
        'anota',
        'el primer día de tu último período.',
        'Con eso calculo la próxima fecha.',
      );
    }
    final note = settings.hormonal
        ? 'Con anticonceptivos hormonales la fecha es menos fiable.'
        : p.cyclesUsed == 0
        ? 'Es una primera estimación: mejora con cada ciclo.'
        : 'Entre el ${_range(p.earliest, p.latest)}';
    return switch (status.stage) {
      Stage.empty || Stage.waiting => (
        status.daysLeft == 1 ? 'Puede llegarte' : 'Te llega en unos',
        status.daysLeft == 1 ? 'mañana' : '${status.daysLeft} días',
        'Lo más probable: ${longDate(p.expected)}',
        note,
      ),
      Stage.due => ('Puede llegarte', 'hoy', 'Es el día más probable', note),
      Stage.late => (
        'Lleva un retraso de',
        countDays(-status.daysLeft),
        'Lo esperaba el ${longDate(p.expected)}',
        status.daysLeft <= -10
            ? 'Si no es habitual en ti, consúltalo con tu médico.'
            : 'Unos días de diferencia son habituales.',
      ),
      Stage.period => (
        'Tu período va por el',
        'día ${status.day}',
        'Suele durarte unos ${countDays(settings.periodLength)}',
        'El siguiente, cerca del ${shortDate(p.expected)}',
      ),
    };
  }

  static String _range(DateTime from, DateTime to) => from.month == to.month
      ? '${from.day} y el ${shortDate(to)}'
      : '${shortDate(from)} y el ${shortDate(to)}';
}

class _StorageWarning extends StatelessWidget {
  const _StorageWarning({required this.saving});

  final bool saving;

  @override
  Widget build(BuildContext context) => Panel(
    child: Text(
      saving
          ? 'No se pudo guardar el último cambio. Revisa si queda espacio en '
                'el teléfono y vuelve a intentarlo.'
          : 'Parte de los datos no se pudo leer. Comprueba tus fechas en el '
                'calendario o restaura una copia desde Ajustes.',
      style: const TextStyle(fontSize: 16, height: 1.4),
    ),
  );
}

class _MissedPeriod extends StatelessWidget {
  const _MissedPeriod(this.start);

  final DateTime start;

  @override
  Widget build(BuildContext context) {
    final model = AppScope.of(context);
    final starts = model.journal.starts.toList();
    final before = starts[starts.indexOf(start) - 1];
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle('¿Faltó anotar un período?'),
          const SizedBox(height: 4),
          Muted(
            'Pasaron ${daysBetween(before, start)} días entre el '
            '${shortDate(before)} y el ${shortDate(start)}. Por ahora no '
            'cuento ese ciclo.',
          ),
          const SizedBox(height: 4),
          Wrap(
            alignment: WrapAlignment.end,
            children: [
              TextButton(
                onPressed: () => applyChange(
                  context,
                  (j) => j.copyWith(confirmedLong: {...j.confirmedLong, start}),
                  'Listo, ese ciclo cuenta.',
                ),
                child: const Text('Fue así'),
              ),
              TextButton(
                onPressed: () => _add(context, before),
                child: const Text('Agregarlo'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _add(BuildContext context, DateTime before) =>
      _startOn(context, '¿Qué día empezó?', before.plusDays(28));
}

class _Week extends StatelessWidget {
  const _Week(this.status);

  final CycleStatus status;

  @override
  Widget build(BuildContext context) {
    final model = AppScope.of(context);
    final colors = context.colors;
    final p = status.prediction;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Panel(
        padding: const EdgeInsets.all(8),
        child: Row(
          children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: Builder(
                  builder: (context) {
                    final day = status.today.plusDays(i);
                    final isPeriod =
                        model.journal.periodOn(day, model.today) != null;
                    final expected =
                        status.current == null && day == p?.expected;
                    final likely =
                        status.current == null &&
                        p != null &&
                        !day.isBefore(p.earliest) &&
                        !day.isAfter(p.latest);
                    final strong = isPeriod || expected;
                    final ink = strong
                        ? Palette.onPeriod
                        : i == 0
                        ? colors.onMain
                        : colors.ink;
                    return Semantics(
                      label: [
                        i == 0 ? 'hoy, ${longDate(day)}' : longDate(day),
                        if (isPeriod) 'período',
                        if (expected)
                          'día más probable'
                        else if (likely)
                          'probable',
                      ].join(', '),
                      excludeSemantics: true,
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 1.5),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: strong
                              ? colors.period
                              : i == 0
                              ? colors.main
                              : null,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            width: 2,
                            color: likely ? colors.period : Colors.transparent,
                          ),
                        ),
                        child: Column(
                          children: [
                            Text(
                              i == 0 ? 'hoy' : weekdayName(day).substring(0, 3),
                              style: TextStyle(fontSize: 13, color: ink),
                            ),
                            Text(
                              '${day.day}',
                              style: TextStyle(
                                fontSize: 17,
                                color: ink,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _LogRow extends StatelessWidget {
  const _LogRow(this.day);

  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final entry = AppScope.of(context).journal.entries[day];
    return Panel(
      onTap: () => openLog(context, day),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionTitle('¿Cómo te sientes hoy?'),
                Muted(
                  entry == null || entrySummary(entry).isEmpty
                      ? 'Síntomas, ánimo y notas'
                      : entrySummary(entry),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Icon(entry == null ? Icons.add : Icons.edit_outlined),
        ],
      ),
    );
  }
}

/// The one dose that is late or comes next today. The rest have their own tab.
class _Doses extends StatelessWidget {
  const _Doses({required this.onMore});

  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final model = AppScope.of(context);
    final waiting = [
      for (final d in dosesOfDay(model))
        if (!d.taken) d,
    ];
    if (waiting.isEmpty) return const SizedBox.shrink();
    final late = waiting.where((d) => d.at.isBefore(model.now)).length;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Panel(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: late > 1
            ? ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 18),
                title: Text(
                  '$late dosis sin marcar',
                  style: const TextStyle(fontSize: 17),
                ),
                subtitle: const Muted('Toca para verlas'),
                trailing: const Icon(Icons.chevron_right),
                onTap: onMore,
              )
            : DoseTile(waiting.first),
      ),
    );
  }
}

/// Only when there will not be enough for a period that is near.
class _LowSupplies extends StatelessWidget {
  const _LowSupplies(this.status);

  final CycleStatus status;

  @override
  Widget build(BuildContext context) {
    final model = AppScope.of(context);
    final supplies = model.journal.supplies;
    if (supplies == null || !supplies.isUrgent(model.journal, status)) {
      return const SizedBox.shrink();
    }
    final left = supplies.left(model.journal, model.today);
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Panel(
        onTap: () => showSuppliesSheet(context),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionTitle('Quedan pocas toallas o tampones'),
                  Muted(left == 0 ? 'Quizá ya ninguna' : 'Unas $left'),
                ],
              ),
            ),
            const SizedBox(width: 12),
            const Icon(Icons.shopping_bag_outlined),
          ],
        ),
      ),
    );
  }
}

class _TipOfDay extends StatelessWidget {
  const _TipOfDay(this.status);

  final CycleStatus status;

  @override
  Widget build(BuildContext context) {
    final tip = tipOf(AppScope.of(context).journal, status);
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.spa_outlined, color: context.colors.deep),
          const SizedBox(width: 12),
          Expanded(
            child: Text.rich(
              TextSpan(
                text: tip.text,
                children: [
                  TextSpan(
                    text: '  ${tip.source.publisher}',
                    style: TextStyle(fontSize: 14, color: context.colors.muted),
                  ),
                ],
              ),
              style: const TextStyle(fontSize: 16, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions(this.status);

  final CycleStatus status;

  @override
  Widget build(BuildContext context) {
    final today = status.today;
    final current = status.current;
    if (current != null) {
      return _pair(
        'Hoy es el último día',
        () => applyChange(
          context,
          (j) => j.endPeriod(current, today, today: today),
          'Anotado. Ya cuento los días para el siguiente.',
        ),
        'Terminó otro día',
        () async {
          final day = await pickDay(
            context,
            title: '¿Cuál fue el último día?',
            today: today,
            marksOf: _periodMarks(context),
          );
          if (day == null || !context.mounted) return;
          applyChange(
            context,
            (j) => j.endPeriod(current, day, today: today),
            'Anotado.',
          );
        },
      );
    }
    if (!status.canStart) return const SizedBox.shrink();
    return _pair(
      'Me llegó hoy',
      () => applyChange(
        context,
        (j) => j.addPeriod(today, today: today),
        'Anotado. Cuídate mucho.',
      ),
      'Fue otro día',
      () => _startOn(context, '¿Qué día te llegó?', null),
    );
  }

  Widget _pair(
    String main,
    VoidCallback onMain,
    String other,
    VoidCallback onOther,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      FilledButton(onPressed: onMain, child: Text(main)),
      const SizedBox(height: 4),
      TextButton(onPressed: onOther, child: Text(other)),
    ],
  );
}

Set<DayMark> Function(DateTime) _periodMarks(BuildContext context) {
  final model = AppScope.of(context);
  return (day) => {
    if (model.journal.periodOn(day, model.today) != null) DayMark.period,
  };
}

Future<void> _startOn(
  BuildContext context,
  String title,
  DateTime? initial,
) async {
  final today = AppScope.of(context).today;
  final day = await pickDay(
    context,
    title: title,
    today: today,
    initial: initial,
    marksOf: _periodMarks(context),
  );
  if (day == null || !context.mounted) return;
  applyChange(context, (j) => j.addPeriod(day, today: today), 'Anotado.');
}
