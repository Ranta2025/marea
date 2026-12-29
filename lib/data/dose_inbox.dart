import 'dart:io';

import '../domain/medicine.dart';

typedef Dose = ({int medicine, DateTime at});

/// Doses ticked from a notification, waiting for the app to read them.
///
/// The notification button runs apart from the app, so it never touches the
/// journal: it only adds a line here, and nothing she has open is overwritten.
class DoseInbox {
  DoseInbox(this.path);

  final String path;

  void add(Dose dose) => File(path).writeAsStringSync(
    '${dose.medicine} ${momentText(dose.at)}\n',
    mode: FileMode.append,
    flush: true,
  );

  /// Gives the waiting doses to [keep] and forgets them once it is done. After
  /// a cut they are given again, which changes nothing: a tick is a tick.
  Future<void> take(Future<void> Function(List<Dose>) keep) {
    final done = _pending.then((_) => _take(keep));
    _pending = done.catchError((_) {});
    return done;
  }

  Future<void> _pending = Future.value();

  Future<void> _take(Future<void> Function(List<Dose>) keep) async {
    final waiting = File(path);
    if (await waiting.exists()) {
      // Moved aside in one step: a button pressed right now starts a new file
      // instead of writing on one about to be deleted.
      final stamp = DateTime.now().microsecondsSinceEpoch;
      await waiting.rename('$path.$stamp$_moved');
    }
    if (!await waiting.parent.exists()) return;
    final name = waiting.uri.pathSegments.last;
    final files = [
      await for (final f in waiting.parent.list())
        if (f is File &&
            f.uri.pathSegments.last.startsWith('$name.') &&
            f.path.endsWith(_moved))
          f,
    ]..sort((a, b) => a.path.compareTo(b.path));
    final doses = [for (final f in files) ..._read(await f.readAsString())];
    if (doses.isNotEmpty) await keep(doses);
    for (final f in files) {
      await f.delete();
    }
  }

  static const _moved = '.reading';

  static List<Dose> _read(String text) {
    final doses = <Dose>[];
    for (final line in text.split('\n')) {
      final parts = line.split(' ');
      final id = int.tryParse(parts.first);
      if (parts.length != 2 || id == null) continue;
      try {
        doses.add((medicine: id, at: parseMoment(parts.last)));
      } on FormatException {
        continue; // A line cut in the middle.
      }
    }
    return doses;
  }
}
