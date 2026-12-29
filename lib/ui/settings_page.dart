import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../data/backup.dart';
import '../domain/day.dart';
import '../domain/journal.dart';
import '../state/app_model.dart';
import '../state/update_controller.dart';
import 'common.dart';
import 'obstacle_panel.dart';
import 'onboarding.dart';
import 'palette.dart';
import 'palette_picker.dart';
import 'supplies_sheet.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.updates});

  final UpdateController updates;

  @override
  Widget build(BuildContext context) {
    final model = AppScope.of(context);
    final settings = model.settings;
    void set(Settings next) => model.updateSettings(next);
    Widget toggle(
      String title,
      String subtitle,
      bool value,
      ValueChanged<bool> onChanged,
    ) => SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(title),
      subtitle: Muted(subtitle),
      value: value,
      onChanged: onChanged,
    );

    return Scaffold(
      appBar: AppBar(
        backgroundColor: context.colors.background,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Ajustes',
          style: TextStyle(fontSize: 21, fontWeight: FontWeight.w600),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          _section('Apariencia', [
            const PaletteChoices(),
            const SizedBox(height: 8),
            toggle(
              'Oscurecer de noche',
              'Cambia sola a colores oscuros, con tu horario',
              settings.night,
              (v) => set(settings.copyWith(night: v)),
            ),
            if (settings.night) ...[
              ValueRow('Desde', _hour(settings.nightFrom), () async {
                final hour = await _pickHour(context, settings.nightFrom);
                if (hour != null) set(settings.copyWith(nightFrom: hour));
              }),
              ValueRow('Hasta', _hour(settings.nightTo), () async {
                final hour = await _pickHour(context, settings.nightTo);
                if (hour != null) set(settings.copyWith(nightTo: hour));
              }),
            ],
            _link(
              'Agregar a la pantalla de inicio',
              'Los días que faltan, la fecha y tu próxima pastilla',
              () => _addWidget(context),
            ),
          ]),
          if (settings.notify)
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 20, 20, 0),
              child: ObstaclePanel(battery: false),
            ),
          _section('Avisos', [
            toggle(
              'Avisarme',
              'Antes de la fecha y si pasa sin que anotes nada',
              settings.notify,
              (v) => _setNotify(context, v),
            ),
            if (settings.notify) ...[
              toggle(
                'Mensajes discretos',
                'El aviso no menciona el período',
                settings.discreet,
                (v) => set(settings.copyWith(discreet: v)),
              ),
              toggle(
                'Avisar de los síntomas',
                'El día antes de lo que suele repetirse',
                settings.symptomNotice,
                (v) => set(settings.copyWith(symptomNotice: v)),
              ),
              ValueRow('Hora del aviso', _hour(settings.noticeHour), () async {
                final hour = await _pickHour(
                  context,
                  settings.noticeHour,
                  first: 6,
                );
                if (hour != null) set(settings.copyWith(noticeHour: hour));
              }),
            ],
          ]),
          _section('Tu ciclo', [
            const CycleSettings(),
            if (!settings.hormonal)
              toggle(
                'Mostrar días fértiles',
                'Es una estimación. No sirve para evitar un embarazo',
                settings.showFertile,
                (v) => set(settings.copyWith(showFertile: v)),
              ),
          ]),
          _section('Si te sirve', [
            toggle(
              'Consejos del día',
              'Una frase en Hoy, con su fuente médica',
              settings.tips,
              (v) => set(settings.copyWith(tips: v)),
            ),
            toggle(
              'Contar toallas y tampones',
              'Calculo cuántas quedan y te aviso si son pocas',
              model.journal.supplies != null,
              (v) => v
                  ? showSuppliesSheet(context)
                  : model.update(model.journal.withSupplies(null)),
            ),
            if (model.journal.supplies case final supplies?)
              ValueRow(
                'Te quedan',
                'unas ${supplies.left(model.journal, model.today)}',
                () => showSuppliesSheet(context),
              ),
            toggle(
              'Registrar relaciones',
              'Una pregunta más al anotar tu día',
              settings.intimacy,
              (v) => set(settings.copyWith(intimacy: v)),
            ),
          ]),
          _section('Tus datos', [
            _link(
              'Guardar una copia',
              'Un archivo cifrado con tu contraseña',
              () => _export(context),
            ),
            _link(
              'Restaurar una copia',
              'Cambia lo que hay ahora por lo de la copia',
              () => _restore(context),
            ),
            _link(
              'Borrar todos mis datos',
              'Deja la app como recién instalada',
              () => _erase(context),
            ),
          ]),
          _section('Actualizaciones', [_Updates(updates)]),
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 28, 20, 0),
            child: Muted(
              'Las fechas son estimaciones a partir de lo que anotas. No '
              'sustituyen a tu médico.',
            ),
          ),
        ],
      ),
    );
  }

  static String _hour(int hour) =>
      '${hour % 12 == 0 ? 12 : hour % 12}:00 ${hour < 12 ? 'a. m.' : 'p. m.'}';

  static Widget _section(String title, List<Widget> children) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(title),
        const SizedBox(height: 10),
        Panel(child: Column(children: children)),
      ],
    ),
  );

  static Widget _link(String title, String subtitle, VoidCallback onTap) =>
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(title),
        subtitle: Muted(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      );

  static void _say(BuildContext context, String text) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  static Future<void> _addWidget(BuildContext context) async {
    var asked = false;
    try {
      asked = await AppScope.of(context).homeWidget?.add() ?? false;
    } catch (error) {
      debugPrint('The widget could not be offered: $error');
    }
    if (asked || !context.mounted) return;
    _say(
      context,
      'Mantén el dedo en la pantalla de inicio, toca Widgets y busca Marea.',
    );
  }

  static Future<void> _setNotify(BuildContext context, bool on) async {
    final model = AppScope.of(context);
    if (on && !await model.scheduler.requestPermission()) {
      if (!context.mounted) return;
      return _say(
        context,
        'Permite las notificaciones de Marea en los ajustes del teléfono.',
      );
    }
    await model.updateSettings(model.settings.copyWith(notify: on));
  }

  static Future<int?> _pickHour(
    BuildContext context,
    int current, {
    int first = 0,
  }) => showModalBottomSheet<int>(
    context: context,
    builder: (context) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          for (var h = first; h <= 23; h++)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              title: Text(_hour(h), style: const TextStyle(fontSize: 17)),
              selected: h == current,
              trailing: h == current ? const Icon(Icons.check) : null,
              onTap: () => Navigator.pop(context, h),
            ),
        ],
      ),
    ),
  );

  static Future<void> _export(BuildContext context) async {
    final model = AppScope.of(context);
    final passphrase = await _askPassphrase(context, creating: true);
    if (passphrase == null || !context.mounted) return;
    try {
      final backup = await _busy(
        context,
        encryptBackup(model.journal, passphrase),
      );
      final saved = await FilePicker.saveFile(
        fileName: 'marea-${dayText(model.today)}.marea',
        bytes: Uint8List.fromList(utf8.encode(backup)),
      );
      if (saved == null || !context.mounted) return;
      _say(context, 'Copia guardada. Sin la contraseña no se puede abrir.');
    } catch (_) {
      if (context.mounted) _say(context, 'No se pudo guardar la copia.');
    }
  }

  static Future<void> _restore(BuildContext context) async {
    final model = AppScope.of(context);
    try {
      final picked = await FilePicker.pickFile();
      final path = picked?.path;
      if (path == null || !context.mounted) return;
      final file = File(path);
      if (await file.length() > 20 * 1024 * 1024) {
        throw const BackupException('Ese archivo no es una copia de Marea.');
      }
      final source = utf8.decode(
        await file.readAsBytes(),
        allowMalformed: true,
      );
      if (!context.mounted) return;
      final passphrase = await _askPassphrase(context, creating: false);
      if (passphrase == null || !context.mounted) return;
      final restored = await _busy(context, decryptBackup(source, passphrase));
      if (!context.mounted) return;
      applyChange(
        context,
        (_) => restored.copyWith(
          settings: restored.settings.copyWith(onboarded: true),
        ),
        'Copia restaurada.',
      );
    } on BackupException catch (e) {
      if (context.mounted) _say(context, e.message);
    } catch (_) {
      if (context.mounted) _say(context, 'No se pudo leer ese archivo.');
    } finally {
      await model.planAgain();
    }
  }

  static Future<T> _busy<T>(BuildContext context, Future<T> work) async {
    final navigator = Navigator.of(context, rootNavigator: true);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const PopScope(
        canPop: false,
        child: Center(
          child: CircularProgressIndicator(semanticsLabel: 'Un momento'),
        ),
      ),
    );
    try {
      return await work;
    } finally {
      navigator.pop();
    }
  }

  static Future<String?> _askPassphrase(
    BuildContext context, {
    required bool creating,
  }) => showDialog<String>(
    context: context,
    builder: (_) => _PassphraseDialog(creating: creating),
  );

  static Future<void> _erase(BuildContext context) async {
    final model = AppScope.of(context);
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: context.colors.surface,
        title: const Text('¿Borrar todos tus datos?'),
        content: const Text(
          'Se borran las fechas, las notas y los ajustes de este teléfono. '
          'No se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Borrar todo'),
          ),
        ],
      ),
    );
    if (sure != true) return;
    if (context.mounted) Navigator.of(context).pop();
    await model.erase();
  }
}

class _PassphraseDialog extends StatefulWidget {
  const _PassphraseDialog({required this.creating});

  final bool creating;

  @override
  State<_PassphraseDialog> createState() => _PassphraseDialogState();
}

class _PassphraseDialogState extends State<_PassphraseDialog> {
  final _first = TextEditingController();
  final _second = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _first.dispose();
    _second.dispose();
    super.dispose();
  }

  void _accept() {
    final text = _first.text;
    if (widget.creating && text.length < minPassphrase) {
      setState(() => _error = 'Usa al menos $minPassphrase caracteres.');
    } else if (widget.creating && text != _second.text) {
      setState(() => _error = 'Las dos no son iguales.');
    } else if (text.isEmpty) {
      setState(() => _error = 'Escribe la contraseña.');
    } else {
      Navigator.pop(context, text);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    backgroundColor: context.colors.surface,
    title: Text(widget.creating ? 'Protege tu copia' : 'Abre tu copia'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.creating)
          const Muted(
            'Elige una contraseña que puedas recordar. Si se te olvida, la '
            'copia no se puede abrir.',
          ),
        const SizedBox(height: 14),
        TextField(
          controller: _first,
          autofocus: true,
          obscureText: true,
          onSubmitted: widget.creating ? null : (_) => _accept(),
          decoration: InputDecoration(
            labelText: 'Contraseña',
            errorText: _error,
          ),
        ),
        if (widget.creating) ...[
          const SizedBox(height: 12),
          TextField(
            controller: _second,
            obscureText: true,
            onSubmitted: (_) => _accept(),
            decoration: const InputDecoration(labelText: 'Repítela'),
          ),
        ],
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      TextButton(onPressed: _accept, child: const Text('Continuar')),
    ],
  );
}

class _Updates extends StatelessWidget {
  const _Updates(this.updates);

  final UpdateController updates;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: updates,
    builder: (context, _) {
      final available = updates.available;
      final installed = updates.installed;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (installed != null) Text('Tienes la versión ${installed.name}'),
          if (available != null) ...[
            const SizedBox(height: 8),
            Text(
              'Hay una versión nueva: ${available.versionName}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            if (available.notes.isNotEmpty) Muted(available.notes),
          ],
          if (updates.message case final message?) ...[
            const SizedBox(height: 8),
            Semantics(liveRegion: true, child: Muted(message)),
          ],
          if (updates.downloading) ...[
            const SizedBox(height: 14),
            LinearProgressIndicator(
              value: updates.progress,
              semanticsLabel: 'Descargando',
              minHeight: 8,
              borderRadius: BorderRadius.circular(4),
              backgroundColor: context.colors.soft,
            ),
          ],
          const SizedBox(height: 14),
          OutlinedButton(
            onPressed: updates.checking || updates.downloading
                ? null
                : available == null
                ? updates.check
                : updates.install,
            child: Text(
              updates.checking
                  ? 'Buscando…'
                  : updates.downloading
                  ? 'Descargando…'
                  : available == null
                  ? 'Buscar actualizaciones'
                  : 'Descargar e instalar',
            ),
          ),
        ],
      );
    },
  );
}
