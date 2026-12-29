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
import 'onboarding.dart';
import 'palette.dart';
import 'palette_picker.dart';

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

    return ListView(
      padding: const EdgeInsets.only(bottom: 28),
      children: [
        const PageTitle('Ajustes'),
        _section('Colores', const [PaletteChoices()]),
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
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Hora del aviso'),
              trailing: Text(
                _hour(settings.noticeHour),
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
              onTap: () => _pickHour(context),
            ),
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
        _section('Privacidad', [
          toggle(
            'Bloquear Marea',
            'Pide tu huella o el PIN del teléfono al abrirla',
            settings.lock,
            (v) => _setLock(context, v),
          ),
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

  static Future<void> _setLock(BuildContext context, bool on) async {
    final model = AppScope.of(context);
    if (on && !await model.privacy.canLock()) {
      if (!context.mounted) return;
      return _say(
        context,
        'Primero pon un PIN o una huella en los ajustes del teléfono.',
      );
    }
    // Turning it off also needs the owner of the phone.
    if (!await model.privacy.unlock()) return;
    await model.updateSettings(model.settings.copyWith(lock: on));
    await model.privacy.setSecure(on);
  }

  static Future<void> _pickHour(BuildContext context) async {
    final model = AppScope.of(context);
    final hour = await showModalBottomSheet<int>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (var h = 6; h <= 23; h++)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                title: Text(_hour(h), style: const TextStyle(fontSize: 17)),
                selected: h == model.settings.noticeHour,
                trailing: h == model.settings.noticeHour
                    ? const Icon(Icons.check)
                    : null,
                onTap: () => Navigator.pop(context, h),
              ),
          ],
        ),
      ),
    );
    if (hour == null) return;
    await model.updateSettings(model.settings.copyWith(noticeHour: hour));
  }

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
        // The lock belongs to this phone, not to the copy.
        (now) => restored.copyWith(
          settings: restored.settings.copyWith(
            onboarded: true,
            lock: now.settings.lock,
          ),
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
    if (model.settings.lock) {
      if (!await model.privacy.unlock()) return;
      await model.privacy.setSecure(false);
    }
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
