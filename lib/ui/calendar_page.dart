import 'package:material_ui/material_ui.dart';

import '../domain/day.dart';
import '../domain/journal.dart';
import '../state/app_model.dart';
import 'common.dart';
import 'log_page.dart';
import 'month_grid.dart';
import 'palette.dart';

class CalendarPage extends StatelessWidget {
  const CalendarPage({super.key});

  @override
  Widget build(BuildContext context) {
    final model = AppScope.of(context);
    final journal = model.journal;
    final status = model.status;
    final forecast = status.forecast();
    final showFertile = model.settings.showFertile && !model.settings.hormonal;
    final fertile = showFertile ? status.fertile : null;
    bool inside(DateTime day, ({DateTime from, DateTime to}) range) =>
        !day.isBefore(range.from) && !day.isAfter(range.to);

    return ListView(
      padding: const EdgeInsets.only(bottom: 20),
      children: [
        const PageTitle('Calendario'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: MonthGrid(
            today: model.today,
            marksOf: (day) {
              final period = journal.periodOn(day, model.today) != null;
              return {
                if (period) DayMark.period,
                if (!period && forecast.any((r) => inside(day, r)))
                  DayMark.likely,
                if (!period && fertile != null && inside(day, fertile))
                  DayMark.fertile,
                if (journal.entries.containsKey(day)) DayMark.entry,
              };
            },
            onTap: (day) => _openDay(context, day),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 18,
                runSpacing: 8,
                children: [
                  _key(context, 'Período', fill: context.colors.period),
                  _key(context, 'Puede llegar', border: context.colors.period),
                  if (fertile != null)
                    _key(context, 'Días fértiles', fill: context.colors.soft),
                  _key(context, 'Hoy', border: context.colors.deep),
                ],
              ),
              const SizedBox(height: 14),
              Muted(
                fertile != null
                    ? 'Los días fértiles son una estimación. No sirven para '
                          'evitar un embarazo.'
                    : 'Toca un día para anotar algo o corregir una fecha.',
              ),
            ],
          ),
        ),
      ],
    );
  }

  static Widget _key(
    BuildContext context,
    String text, {
    Color? fill,
    Color? border,
  }) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 18,
        height: 18,
        decoration: BoxDecoration(
          color: fill,
          border: border == null ? null : Border.all(color: border, width: 2),
          borderRadius: BorderRadius.circular(6),
        ),
      ),
      const SizedBox(width: 6),
      Text(text, style: TextStyle(fontSize: 15, color: context.colors.muted)),
    ],
  );
}

Future<void> _openDay(BuildContext page, DateTime day) {
  final model = AppScope.of(page);
  final journal = model.journal;
  final today = model.today;
  final entry = journal.entries[day];
  final future = day.isAfter(today);
  final period = journal.periodOn(day, today);

  Period? near;
  Period? before;
  for (final p in journal.periods) {
    if (daysBetween(p.start, day).abs() < Journal.minGap) near = p;
    final days = daysBetween(p.start, day);
    if (days >= 0 && days < Journal.maxLength) before = p;
  }

  return showModalBottomSheet(
    context: page,
    isScrollControlled: true,
    builder: (sheet) {
      Widget action(IconData icon, String text, VoidCallback onTap) => ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 24),
        minTileHeight: 56,
        leading: Icon(icon, color: page.colors.deep),
        title: Text(text, style: const TextStyle(fontSize: 17)),
        onTap: () {
          Navigator.pop(sheet);
          onTap();
        },
      );
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SectionTitle(longDate(day)),
                    if (entry != null)
                      Muted(
                        entrySummary(entry, intimacy: model.settings.intimacy),
                      ),
                    if (future)
                      const Muted('Podrás anotar cuando llegue ese día.'),
                  ],
                ),
              ),
              if (!future) ...[
                action(
                  Icons.edit_outlined,
                  entry == null ? 'Anotar cómo me sentí' : 'Cambiar mis notas',
                  () => openLog(page, day),
                ),
                if (near == null)
                  action(
                    Icons.water_drop_outlined,
                    'Me llegó este día',
                    () => applyChange(
                      page,
                      (j) => j.addPeriod(day, today: today),
                      'Anotado.',
                    ),
                  )
                else if (near.start != day)
                  action(
                    Icons.start,
                    'El comienzo fue este día',
                    () => applyChange(page, (j) {
                      final end = near!.end;
                      return j
                          .removePeriod(near)
                          .addPeriod(
                            day,
                            end: end == null || end.isBefore(day) ? null : end,
                            today: today,
                          );
                    }, 'Comienzo cambiado.'),
                  ),
                if (before != null && before.end != day)
                  action(
                    Icons.check_circle_outline,
                    'Este fue el último día',
                    () => applyChange(
                      page,
                      (j) => j.endPeriod(before!, day, today: today),
                      'Final anotado.',
                    ),
                  ),
                if (period != null)
                  action(
                    Icons.delete_outline,
                    'Borrar este período',
                    () => applyChange(
                      page,
                      (j) => j.removePeriod(period),
                      'Período borrado.',
                    ),
                  ),
              ],
            ],
          ),
        ),
      );
    },
  );
}
