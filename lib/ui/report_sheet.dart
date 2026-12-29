import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../data/report_pdf.dart';
import '../domain/day.dart';
import '../domain/report.dart';
import '../state/app_model.dart';
import 'common.dart';

Future<void> showReportSheet(BuildContext context) => showModalBottomSheet(
  context: context,
  isScrollControlled: true,
  builder: (_) => const _ReportSheet(),
);

class _ReportSheet extends StatefulWidget {
  const _ReportSheet();

  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  bool _medicines = true;
  bool _intimacy = false;
  bool _busy = false;

  Future<void> _save() async {
    final model = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _busy = true);
    String? message;
    try {
      final bytes = await reportPdf(
        Report.of(
          model.journal,
          model.now,
          medicines: _medicines,
          intimacy: _intimacy,
        ),
      );
      final saved = await FilePicker.saveFile(
        fileName: 'resumen-${dayText(model.today)}.pdf',
        bytes: bytes,
        mimeType: 'application/pdf',
      );
      if (saved != null) message = 'PDF guardado.';
    } catch (error) {
      debugPrint('The report was not saved: $error');
      message = 'No se pudo guardar el PDF.';
    }
    if (!mounted) return;
    if (message == null) return setState(() => _busy = false);
    navigator.pop();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle('Resumen para tu médico'),
          const SizedBox(height: 4),
          const Muted(
            'Un PDF con tus fechas y síntomas del último año. Tu ánimo y tus '
            'notas no se incluyen.',
          ),
          if (AppScope.of(context).journal.medicines.isNotEmpty)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Incluir lo que tomas'),
              value: _medicines,
              onChanged: (v) => setState(() => _medicines = v),
            ),
          if (AppScope.of(context).settings.intimacy)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Incluir relaciones'),
              value: _intimacy,
              onChanged: (v) => setState(() => _intimacy = v),
            ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: Text(_busy ? 'Preparando…' : 'Guardar PDF'),
          ),
        ],
      ),
    ),
  );
}
