import 'package:material_ui/material_ui.dart' hide Flow;

import '../domain/day.dart';
import '../domain/journal.dart';
import '../state/app_model.dart';
import 'common.dart';
import 'palette.dart';

/// What she noted, in a line. Sex only appears where she looks for that day,
/// never on the first screen.
String entrySummary(DayEntry entry, {bool intimacy = false}) => [
  if (entry.flow != null) 'Flujo ${entry.flow!.label.toLowerCase()}',
  for (final s in entry.symptoms) s.label,
  for (final m in entry.moods) m.label,
  if (entry.note.isNotEmpty) entry.note,
  if (intimacy && entry.intimacy != null)
    'Relaciones ${entry.intimacy!.label.toLowerCase()}',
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
  Intimacy? _intimacy;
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
    _intimacy = entry.intimacy;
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
      intimacy: _intimacy,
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
                  if (AppScope.of(context).settings.intimacy)
                    _group('Relaciones', [
                      _chip('No', _intimacy == null, () => _intimacy = null),
                      for (final i in Intimacy.values)
                        _chip(i.label, _intimacy == i, () => _intimacy = i),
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

  Widget _chip(String label, bool selected, VoidCallback change) =>
      ChoicePill(label, selected: selected, onTap: () => setState(change));
}
