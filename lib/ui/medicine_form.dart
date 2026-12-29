import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../domain/day.dart';
import '../domain/medicine.dart';
import '../state/app_model.dart';
import 'common.dart';
import 'month_grid.dart';
import 'palette.dart';

/// Opens [medicine] to change it, or an empty form for a new one.
Future<void> openMedicine(BuildContext context, [Medicine? medicine]) =>
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => MedicineForm(medicine)),
    );

class MedicineForm extends StatefulWidget {
  const MedicineForm(this.medicine, {super.key});

  final Medicine? medicine;

  @override
  State<MedicineForm> createState() => _MedicineFormState();
}

class _MedicineFormState extends State<MedicineForm> {
  late final _name = TextEditingController(text: widget.medicine?.name);
  late final _amount = TextEditingController(text: widget.medicine?.amount);
  late bool _byHours = widget.medicine?.everyHours != null;
  late int _hours = widget.medicine?.everyHours ?? 8;
  late List<int> _times = [...?widget.medicine?.times];
  late bool _rest = widget.medicine?.rest ?? false;
  late int? _days = widget.medicine?.days;
  bool? _showName;
  DateTime? _start;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_start != null) return;
    final model = AppScope.of(context);
    final now = model.now;
    _showName = widget.medicine?.showName ?? !model.settings.discreet;
    _start =
        widget.medicine?.start ??
        DateTime(now.year, now.month, now.day, min(now.hour + 1, 23));
    if (_times.isEmpty) _times = [21 * 60];
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<int?> _pickTime(int minutes) async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
    );
    return time == null ? null : time.hour * 60 + time.minute;
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      setState(() => _error = 'Escribe cómo se llama.');
      return;
    }
    final model = AppScope.of(context);
    final medicine = Medicine(
      id: widget.medicine?.id ?? model.journal.nextMedicineId,
      name: _name.text.trim(),
      amount: _amount.text.trim(),
      times: _byHours ? const [] : ([..._times]..sort()),
      rest: !_byHours && _rest,
      everyHours: _byHours ? _hours : null,
      start: _start,
      days: _days,
      showName: _showName!,
    );
    final navigator = Navigator.of(context);
    applyChange(context, (j) => j.withMedicine(medicine), 'Guardado.');
    navigator.pop();
    try {
      await model.scheduler.requestPermission();
      await model.planAgain();
    } catch (error) {
      debugPrint('Notification permission failed: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.medicine != null;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: context.colors.background,
        surfaceTintColor: Colors.transparent,
        title: Text(
          editing ? 'Cambiar' : 'Nueva pastilla o tratamiento',
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _name,
                      maxLength: 60,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        labelText: '¿Cómo se llama?',
                        errorText: _error,
                        counterText: '',
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _amount,
                      maxLength: 40,
                      decoration: const InputDecoration(
                        labelText: 'Cantidad (opcional)',
                        hintText: '1 pastilla',
                        counterText: '',
                      ),
                    ),
                    const SizedBox(height: 22),
                    const SectionTitle('¿Cuándo la tomas?'),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ChoicePill(
                          'A una hora fija',
                          selected: !_byHours,
                          onTap: () => setState(() => _byHours = false),
                        ),
                        ChoicePill(
                          'Cada ciertas horas',
                          selected: _byHours,
                          onTap: () => setState(() => _byHours = true),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Panel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: _byHours ? _everyHours() : _fixedTimes(),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Panel(
                      child: Column(
                        children: [
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Dura unos días'),
                            subtitle: const Muted(
                              'Déjalo apagado si la tomas siempre',
                            ),
                            value: _days != null,
                            onChanged: (on) =>
                                setState(() => _days = on ? 7 : null),
                          ),
                          if (_days case final days?)
                            NumberStepper(
                              label: 'Días de tratamiento',
                              value: days,
                              min: 1,
                              max: Medicine.maxDays,
                              onChanged: (v) => setState(() => _days = v),
                            ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Mostrar el nombre en el aviso'),
                            subtitle: const Muted(
                              'Si no, solo dice que es hora de tu recordatorio',
                            ),
                            value: _showName!,
                            onChanged: (v) => setState(() => _showName = v),
                          ),
                        ],
                      ),
                    ),
                    if (editing) ...[
                      const SizedBox(height: 10),
                      TextButton(
                        onPressed: () {
                          applyChange(
                            context,
                            (j) => j.withoutMedicine(widget.medicine!.id),
                            'Borrado.',
                          );
                          Navigator.pop(context);
                        },
                        child: const Text('Borrar'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: FilledButton(
                onPressed: _save,
                child: const Text('Guardar'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// A label and its value, which goes below when both do not fit.
  Widget _tappable(String label, String value, VoidCallback onTap) => InkWell(
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Row(
        children: [
          Expanded(
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              children: [
                Text(label, style: const TextStyle(fontSize: 16)),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: context.colors.deep,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  List<Widget> _everyHours() {
    final start = _start!;
    final today = AppScope.of(context).today;
    return [
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final h in const [4, 6, 8, 12, 24])
            ChoicePill(
              '$h h',
              selected: _hours == h,
              onTap: () => setState(() => _hours = h),
            ),
        ],
      ),
      const SizedBox(height: 10),
      NumberStepper(
        label: 'Cada cuántas horas',
        value: _hours,
        min: 1,
        max: Medicine.maxHours,
        onChanged: (v) => setState(() => _hours = v),
      ),
      _tappable('Primera dosis', clockText(start), () async {
        final minutes = await _pickTime(start.hour * 60 + start.minute);
        if (minutes == null) return;
        setState(
          () =>
              _start = DateTime(start.year, start.month, start.day, 0, minutes),
        );
      }),
      _tappable('Empieza', _dayName(start, today), () => _pickStart(today)),
    ];
  }

  List<Widget> _fixedTimes() {
    final today = AppScope.of(context).today;
    return [
      for (final (i, minutes) in _times.indexed)
        Row(
          children: [
            Expanded(
              child: _tappable(
                _times.length == 1 ? 'Hora' : 'Hora ${i + 1}',
                clockText(DateTime(2000, 1, 1, 0, minutes)),
                () async {
                  final picked = await _pickTime(minutes);
                  if (picked == null) return;
                  setState(
                    () => _times = {
                      for (final (j, t) in _times.indexed) j == i ? picked : t,
                    }.toList(),
                  );
                },
              ),
            ),
            if (_times.length > 1)
              IconButton(
                tooltip: 'Quitar esta hora',
                onPressed: () =>
                    setState(() => _times = [..._times]..removeAt(i)),
                icon: const Icon(Icons.close),
              ),
          ],
        ),
      if (_times.length < Medicine.maxTimes)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () async {
              final picked = await _pickTime(8 * 60);
              if (picked == null) return;
              setState(() => _times = {..._times, picked}.toList());
            },
            child: const Text('Agregar otra hora'),
          ),
        ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Con semana de descanso'),
        subtitle: const Muted('21 días de pastillas y 7 sin ellas'),
        value: _rest,
        onChanged: (v) => setState(() => _rest = v),
      ),
      if (_rest || _days != null)
        _tappable(
          _rest ? 'Día 1 de la caja' : 'Empieza',
          _dayName(_start!, today),
          () => _pickStart(today),
        ),
    ];
  }

  static String _dayName(DateTime day, DateTime today) =>
      switch (daysBetween(today, day)) {
        0 => 'hoy',
        1 => 'mañana',
        _ => shortDate(day),
      };

  Future<void> _pickStart(DateTime today) async {
    final day = await pickDay(
      context,
      title: '¿Qué día empieza?',
      today: today,
      initial: dayOf(_start!),
      last: today.plusDays(60),
    );
    if (day == null) return;
    final start = _start!;
    setState(
      () => _start = DateTime(
        day.year,
        day.month,
        day.day,
        start.hour,
        start.minute,
      ),
    );
  }
}
