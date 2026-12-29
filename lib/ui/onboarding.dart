import 'package:material_ui/material_ui.dart';

import '../domain/day.dart';
import '../domain/journal.dart';
import '../state/app_model.dart';
import 'common.dart';
import 'month_grid.dart';
import 'palette_picker.dart';

class Onboarding extends StatefulWidget {
  const Onboarding({super.key});

  @override
  State<Onboarding> createState() => _OnboardingState();
}

class _OnboardingState extends State<Onboarding> {
  int _step = 0;

  void _go(int step) => setState(() => _step = step);

  Future<void> _finish() async {
    final model = AppScope.of(context);
    var allowed = false;
    try {
      allowed = await model.scheduler.requestPermission();
    } catch (error) {
      debugPrint('Notification permission failed: $error');
    }
    await model.updateSettings(
      model.settings.copyWith(onboarded: true, notify: allowed),
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _step == 0,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) _go(_step - 1);
    },
    child: Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                // A new step starts at the top.
                key: ValueKey(_step),
                padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: switch (_step) {
                    0 => _welcome(),
                    1 => _dates(),
                    _ => _usual(),
                  },
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Column(
                children: [
                  FilledButton(
                    onPressed: _step == 2 ? _finish : () => _go(_step + 1),
                    child: Text(_step == 2 ? 'Empezar' : 'Continuar'),
                  ),
                  if (_step > 0)
                    TextButton(
                      onPressed: () => _go(_step - 1),
                      child: const Text('Atrás'),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _title(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 32,
          height: 1.15,
          letterSpacing: -0.6,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  );

  List<Widget> _welcome() => [
    _title('Hola, soy Marea'),
    const Muted(
      'Te ayudo a saber cuándo se acerca tu período y a entender tu ciclo.',
    ),
    const SizedBox(height: 14),
    const Muted(
      'Lo que anotes se queda en este teléfono. Sin cuenta y sin que nadie '
      'más lo vea.',
    ),
    const SizedBox(height: 32),
    const SectionTitle('¿Qué colores te gustan?'),
    const SizedBox(height: 12),
    const PaletteChoices(),
  ];

  List<Widget> _dates() {
    final model = AppScope.of(context);
    final journal = model.journal;
    final starts = journal.starts.toList().reversed.toList();
    return [
      _title('¿Cuándo te llegó?'),
      const Muted(
        'Toca el primer día de cada período que recuerdes. Con tres o más, '
        'acierto mejor. Si no recuerdas ninguno, puedes seguir.',
      ),
      const SizedBox(height: 16),
      MonthGrid(
        today: model.today,
        last: model.today,
        marksOf: (day) => {if (starts.contains(day)) DayMark.period},
        onTap: _toggle,
      ),
      if (starts.isNotEmpty) ...[
        const SizedBox(height: 12),
        SectionTitle(
          starts.length == 1 ? '1 fecha' : '${starts.length} fechas',
        ),
        const SizedBox(height: 4),
        Muted(starts.map(shortDate).join(', ')),
      ],
    ];
  }

  void _toggle(DateTime day) {
    final model = AppScope.of(context);
    final journal = model.journal;
    final existing = journal.periods.where((p) => p.start == day);
    try {
      model.update(
        existing.isEmpty
            ? journal.addPeriod(day, today: model.today)
            : journal.removePeriod(existing.first),
      );
    } on JournalException catch (e) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  List<Widget> _usual() => [
    _title('Lo habitual en ti'),
    const Muted('Si no estás segura, déjalo así. Se ajusta con tus fechas.'),
    const SizedBox(height: 20),
    const CycleSettings(),
    const SizedBox(height: 24),
    const Muted(
      'Te avisaré al menos dos días antes, con un mensaje discreto. El '
      'teléfono te pedirá permiso ahora.',
    ),
  ];
}

/// What is usual for her. Shared by the welcome and Ajustes.
class CycleSettings extends StatelessWidget {
  const CycleSettings({super.key});

  @override
  Widget build(BuildContext context) {
    final model = AppScope.of(context);
    final settings = model.settings;
    return Column(
      children: [
        NumberStepper(
          label: 'Días de un período al siguiente',
          value: settings.cycleLength,
          min: Settings.minCycle,
          max: Settings.maxCycle,
          onChanged: (v) =>
              model.updateSettings(settings.copyWith(cycleLength: v)),
        ),
        const SizedBox(height: 10),
        NumberStepper(
          label: 'Días que dura el período',
          value: settings.periodLength,
          min: Settings.minPeriod,
          max: Settings.maxPeriod,
          onChanged: (v) =>
              model.updateSettings(settings.copyWith(periodLength: v)),
        ),
        const SizedBox(height: 6),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Uso anticonceptivos hormonales'),
          subtitle: const Muted('Pastillas, parche, implante, inyección…'),
          value: settings.hormonal,
          onChanged: (v) =>
              model.updateSettings(settings.copyWith(hormonal: v)),
        ),
      ],
    );
  }
}
