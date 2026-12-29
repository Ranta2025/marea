import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../domain/supplies.dart';
import '../state/app_model.dart';
import 'common.dart';

/// Where she says how many pads or tampons she has.
Future<void> showSuppliesSheet(BuildContext context) => showModalBottomSheet(
  context: context,
  isScrollControlled: true,
  builder: (_) => const _SuppliesSheet(),
);

class _SuppliesSheet extends StatefulWidget {
  const _SuppliesSheet();

  @override
  State<_SuppliesSheet> createState() => _SuppliesSheetState();
}

class _SuppliesSheetState extends State<_SuppliesSheet> {
  int? _count;
  int _perDay = 4;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_count != null) return;
    final model = AppScope.of(context);
    final supplies = model.journal.supplies;
    _count = supplies?.left(model.journal, model.today) ?? 0;
    _perDay = supplies?.perDay ?? _perDay;
  }

  void _save() {
    final model = AppScope.of(context);
    final supplies = Supplies(
      count: _count!,
      since: model.today,
      perDay: _perDay,
    );
    model.update(model.journal.withSupplies(supplies));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle('Toallas y tampones'),
          const SizedBox(height: 4),
          const Muted(
            'Los días de tu período voy descontando lo que usas. Si la cuenta '
            'se desvía, corrígela aquí.',
          ),
          const SizedBox(height: 18),
          NumberStepper(
            label: 'Tengo',
            value: _count!,
            min: 0,
            max: Supplies.maxCount,
            onChanged: (v) => setState(() => _count = v),
          ),
          const SizedBox(height: 12),
          const Muted('Compré un paquete de'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final n in const [8, 10, 16, 30])
                ChoicePill(
                  '+$n',
                  selected: false,
                  onTap: () => setState(
                    () => _count = min(_count! + n, Supplies.maxCount),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),
          NumberStepper(
            label: 'Uso al día',
            value: _perDay,
            min: 1,
            max: Supplies.maxPerDay,
            onChanged: (v) => setState(() => _perDay = v),
          ),
          const SizedBox(height: 20),
          FilledButton(onPressed: _save, child: const Text('Guardar')),
        ],
      ),
    ),
  );
}
