import 'package:material_ui/material_ui.dart';

import '../domain/day.dart';
import '../domain/medicine.dart';
import '../services/notifications.dart';
import '../state/app_model.dart';
import 'common.dart';
import 'medicine_form.dart';
import 'palette.dart';

class MedicinesPage extends StatelessWidget {
  const MedicinesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final model = AppScope.of(context);
    final now = model.now;
    final all = model.journal.medicines;
    final current = [
      for (final m in all)
        if (!m.endsBefore(now)) m,
    ];
    final ended = [
      for (final m in all)
        if (m.endsBefore(now)) m,
    ];
    final today = dosesOfDay(model);

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        const PageTitle('Pastillas y tratamientos'),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (all.isEmpty)
                const Muted(
                  'Anota una pastilla o un tratamiento y te aviso en cada '
                  'dosis: a una hora fija o cada ciertas horas.',
                ),
              if (current.isNotEmpty) const _Obstacles(),
              if (today.isNotEmpty) ...[
                const SectionTitle('Hoy'),
                const SizedBox(height: 10),
                Panel(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(children: [for (final d in today) DoseTile(d)]),
                ),
                const SizedBox(height: 24),
              ],
              if (current.isNotEmpty) ...[
                const SectionTitle('Lo que tomas'),
                const SizedBox(height: 10),
                for (final m in current) _MedicineRow(m),
              ],
              if (ended.isNotEmpty) ...[
                const SizedBox(height: 14),
                const SectionTitle('Terminados'),
                const SizedBox(height: 10),
                for (final m in ended) _MedicineRow(m, ended: true),
              ],
              const SizedBox(height: 14),
              FilledButton(
                onPressed: () => openMedicine(context),
                child: const Text('Agregar'),
              ),
              if (all.isNotEmpty) ...[
                const SizedBox(height: 18),
                const Muted(
                  'Si se te pasa una dosis, mira el prospecto o pregunta a tu '
                  'médico: depende de cada medicamento.',
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

typedef DayDose = ({Medicine medicine, DateTime at, bool taken});

/// Today's doses of every medicine, in order.
List<DayDose> dosesOfDay(AppModel model) {
  final now = model.now;
  final journal = model.journal;
  return [
    for (final m in journal.medicines)
      for (final at in m.dosesBetween(
        DateTime(now.year, now.month, now.day),
        DateTime(now.year, now.month, now.day + 1),
      ))
        (medicine: m, at: at, taken: journal.isTaken(m.id, at)),
  ]..sort((a, b) => a.at.compareTo(b.at));
}

class DoseTile extends StatelessWidget {
  const DoseTile(this.dose, {super.key});

  final DayDose dose;

  @override
  Widget build(BuildContext context) {
    final model = AppScope.of(context);
    final (:medicine, :at, :taken) = dose;
    final late = !taken && at.isBefore(model.now);
    return CheckboxListTile(
      value: taken,
      activeColor: context.colors.deep,
      checkColor: context.colors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18),
      title: Text(
        medicine.amount.isEmpty
            ? medicine.name
            : '${medicine.name}, ${medicine.amount}',
        style: const TextStyle(fontSize: 17),
      ),
      subtitle: Muted('${clockText(at)}${late ? ' · Sin marcar' : ''}'),
      onChanged: (value) => model.setDose(medicine.id, at, taken: value!),
    );
  }
}

class _MedicineRow extends StatelessWidget {
  const _MedicineRow(this.medicine, {this.ended = false});

  final Medicine medicine;
  final bool ended;

  @override
  Widget build(BuildContext context) {
    final next = ended ? null : medicine.nextAfter(AppScope.of(context).now);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Panel(
        onTap: () => openMedicine(context, medicine),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SectionTitle(medicine.name),
                  Muted(medicine.schedule),
                  if (next != null) Muted('Próxima: ${_when(context, next)}'),
                ],
              ),
            ),
            const Icon(Icons.chevron_right),
          ],
        ),
      ),
    );
  }

  static String _when(BuildContext context, DateTime at) =>
      switch (daysBetween(AppScope.of(context).today, at)) {
        0 => 'hoy, ${clockText(at)}',
        1 => 'mañana, ${clockText(at)}',
        _ => '${longDate(at)}, ${clockText(at)}',
      };
}

/// What on her phone would delay or hide the reminders, and how to fix it.
class _Obstacles extends StatefulWidget {
  const _Obstacles();

  @override
  State<_Obstacles> createState() => _ObstaclesState();
}

class _ObstaclesState extends State<_Obstacles> {
  Set<Obstacle> _found = const {};
  late final _listener = AppLifecycleListener(onResume: _look);

  @override
  void initState() {
    super.initState();
    _listener;
    WidgetsBinding.instance.addPostFrameCallback((_) => _look());
  }

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }

  Future<void> _look() async {
    if (!mounted) return;
    final scheduler = AppScope.of(context).scheduler;
    try {
      final found = await scheduler.obstacles();
      if (mounted) setState(() => _found = found);
    } catch (error) {
      debugPrint('The phone settings could not be read: $error');
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      if (_found.contains(Obstacle.notifications))
        _panel(
          'Los avisos están apagados',
          'Tu teléfono no deja que Marea te avise.',
          'Activar avisos',
          Obstacle.notifications,
        )
      else if (_found.contains(Obstacle.battery))
        _panel(
          'Para que lleguen a tiempo',
          'Tu teléfono puede dormir la app para ahorrar batería y atrasar los '
              'avisos. Permite que Marea funcione siempre.',
          'Permitir',
          Obstacle.battery,
        ),
    ],
  );

  Widget _panel(String title, String text, String button, Obstacle obstacle) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionTitle(title),
              const SizedBox(height: 4),
              Muted(text),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () =>
                    AppScope.of(context).scheduler.remove(obstacle),
                child: Text(button),
              ),
            ],
          ),
        ),
      );
}
