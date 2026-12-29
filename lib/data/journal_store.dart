import 'dart:convert';
import 'dart:io';

import '../domain/journal.dart';

/// Keeps the journal in one JSON file. [directory] only holds
/// what she recorded, so erasing it erases everything.
class JournalStore {
  JournalStore(this.directory);

  final Directory directory;
  Future<void> _pending = Future.value();

  File get _file => File('${directory.path}/journal.json');
  File get _previous => File('${directory.path}/journal.previous.json');
  File get _next => File('${directory.path}/journal.next.json');

  /// The saved journal, or the previous copy when the last one is damaged.
  /// [damaged] says that something could not be read; those files are kept.
  Future<({Journal journal, bool damaged})> load() async {
    var damaged = false;
    for (final file in [_file, _previous]) {
      if (!await file.exists()) continue;
      try {
        // utf8.decode reports bad bytes as a FormatException; readAsString
        // would not.
        final text = utf8.decode(await file.readAsBytes());
        final journal = Journal.fromJson(jsonDecode(text));
        return (journal: journal, damaged: damaged);
      } on FormatException {
        damaged = true;
        final stamp = DateTime.now().millisecondsSinceEpoch;
        await file.rename('${file.path}.damaged-$stamp');
      }
    }
    return (journal: const Journal(), damaged: damaged);
  }

  /// Saves one at a time, in order. A cut halfway leaves the old file whole.
  Future<void> save(Journal journal) {
    final done = _pending.then((_) => _write(journal));
    _pending = done.catchError((_) {});
    return done;
  }

  /// Deletes the journal and every copy of it.
  Future<void> erase() {
    final done = _pending.then((_) async {
      if (await directory.exists()) await directory.delete(recursive: true);
    });
    _pending = done.catchError((_) {});
    return done;
  }

  Future<void> _write(Journal journal) async {
    await directory.create(recursive: true);
    await _next.writeAsString(jsonEncode(journal.toJson()), flush: true);
    if (await _file.exists()) await _file.rename(_previous.path);
    await _next.rename(_file.path);
  }
}
