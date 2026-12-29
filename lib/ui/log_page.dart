import 'package:material_ui/material_ui.dart' hide Flow;

import '../domain/day.dart';
import '../domain/journal.dart';
import '../state/app_model.dart';
import 'common.dart';
import 'palette.dart';

String entrySummary(DayEntry entry) => [
  if (entry.flow != null) 'Flujo ${entry.flow!.label.toLowerCase()}',
  for (final s in entry.symptoms) s.label,
  for (final m in entry.moods) m.label,
  if (entry.note.isNotEmpty) entry.note,
].join(' · ');

Future<void> openLog(BuildContext context, DateTime day) => Navigator.push(
  context,
  MaterialPageRoute<void>(builder: (_) => LogPage(day)),
);

class LogPage extends StatefulWidget {
  const LogPage(this.day, {super.key});

  final DateTime day;

  @override
  State<LogPage> createState() => _LogPageState();
}

class _LogPageState extends State<LogPage> {
  Flow? _flow;
  final _symptoms = <Symptom>{};
  final _moods = <Mood>{};
  final _note = TextEditingController();
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    final entry = AppScope.of(context).journal.entries[widget.day];
    if (entry == null) return;
    _flow = entry.flow;
    _symptoms.addAll(entry.symptoms);
    _moods.addAll(entry.moods);
    _note.text = entry.note;
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _save() {
    final entry = DayEntry(
      flow: _flow,
      symptoms: {..._symptoms},
      moods: {..._moods},
      note: _note.text.trim(),
    );
    applyChange(context, (j) => j.withEntry(widget.day, entry), 'Guardado.');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final isToday = widget.day == AppScope.of(context).today;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: context.colors.background,
        surfaceTintColor: Colors.transparent,
        title: Text(
          isToday ? '¿Cómo te sientes?' : longDate(widget.day),
          style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w600),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                children: [
                  _group('Flujo', [
                    _chip('Nada', _flow == null, () => _flow = null),
                    for (final f in Flow.values)
                      _chip(f.label, _flow == f, () => _flow = f),
                  ]),
                  _group('Síntomas', [
                    for (final s in Symptom.values)
                      _chip(
                        s.label,
                        _symptoms.contains(s),
                        () => _toggle(_symptoms, s),
                      ),
                  ]),
                  _group('Ánimo', [
                    for (final m in Mood.values)
                      _chip(
                        m.label,
                        _moods.contains(m),
                        () => _toggle(_moods, m),
                      ),
                  ]),
                  const SectionTitle('Notas'),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _note,
                    minLines: 3,
                    maxLines: 8,
                    maxLength: 1000,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      hintText: 'Algo que quieras recordar',
                    ),
                  ),
                ],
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

  static void _toggle<T>(Set<T> set, T value) =>
      set.contains(value) ? set.remove(value) : set.add(value);

  Widget _group(String title, List<Widget> chips) => Padding(
    padding: const EdgeInsets.only(bottom: 22),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(title),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: chips),
      ],
    ),
  );

  Widget _chip(String label, bool selected, VoidCallback change) {
    final colors = context.colors;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? colors.main : colors.surface,
        clipBehavior: Clip.antiAlias,
        shape: StadiumBorder(
          side: BorderSide(
            color: selected ? colors.deep : colors.soft,
            width: 1.5,
          ),
        ),
        child: InkWell(
          onTap: () => setState(change),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 16,
                color: selected ? colors.onMain : colors.ink,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
