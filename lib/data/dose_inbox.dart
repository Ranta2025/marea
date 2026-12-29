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
  Future<void> take(Future<void> Function(List<Dose>) keep) async {
    final waiting = File(path);
    final taken = File('$path.reading');
    final doses = <Dose>[
      if (await taken.exists()) ..._read(await taken.readAsString()),
    ];
    if (await waiting.exists()) {
      final fresh = await waiting.readAsString();
      await taken.writeAsString(fresh, mode: FileMode.append, flush: true);
      await waiting.delete();
      doses.addAll(_read(fresh));
    }
    if (doses.isNotEmpty) await keep(doses);
    if (await taken.exists()) await taken.delete();
  }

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
