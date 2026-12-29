import 'day.dart';
import 'medicine.dart';
import 'supplies.dart';

enum Flow {
  light('Leve'),
  medium('Medio'),
  heavy('Abundante');

  const Flow(this.label);
  final String label;
}

enum Symptom {
  cramps('Cólicos'),
  headache('Dolor de cabeza'),
  bloating('Hinchazón'),
  tiredness('Cansancio'),
  acne('Acné'),
  tenderBreasts('Pecho sensible'),
  cravings('Antojos'),
  backPain('Dolor de espalda'),
  insomnia('Poco sueño');

  const Symptom(this.label);
  final String label;
}

enum Mood {
  calm('Tranquila'),
  happy('Alegre'),
  sensitive('Sensible'),
  irritable('Irritable'),
  sad('Triste'),
  anxious('Ansiosa');

  const Mood(this.label);
  final String label;
}

enum Intimacy {
  protected('Con protección'),
  unprotected('Sin protección');

  const Intimacy(this.label);
  final String label;
}

/// Something she tried to record that does not fit. The message is for her.
class JournalException implements Exception {
  const JournalException(this.message);
  final String message;

  @override
  String toString() => message;
}

class Period {
  const Period(this.start, [this.end]);

  final DateTime start;

  /// Last day, included. Null until she records it.
  final DateTime? end;
}

/// What she noted on one day.
class DayEntry {
  const DayEntry({
    this.flow,
    this.symptoms = const {},
    this.moods = const {},
    this.note = '',
    this.intimacy,
  });

  final Flow? flow;
  final Set<Symptom> symptoms;
  final Set<Mood> moods;
  final String note;
  final Intimacy? intimacy;

  bool get isEmpty =>
      flow == null &&
      symptoms.isEmpty &&
      moods.isEmpty &&
      note.trim().isEmpty &&
      intimacy == null;

  Map<String, Object?> toJson() => {
    if (flow != null) 'flow': flow!.name,
    if (symptoms.isNotEmpty) 'symptoms': [for (final s in symptoms) s.name],
    if (moods.isNotEmpty) 'moods': [for (final m in moods) m.name],
    if (note.trim().isNotEmpty) 'note': note.trim(),
    if (intimacy != null) 'intimacy': intimacy!.name,
  };

  static DayEntry fromJson(Object? json) {
    final map = _map(json);
    return DayEntry(
      flow: Flow.values.asNameMap()[map['flow']],
      symptoms: _names(map['symptoms'], Symptom.values.asNameMap()),
      moods: _names(map['moods'], Mood.values.asNameMap()),
      note: map['note'] is String ? map['note']! as String : '',
      intimacy: Intimacy.values.asNameMap()[map['intimacy']],
    );
  }
}

class Settings {
  const Settings({
    this.onboarded = false,
    this.cycleLength = 28,
    this.periodLength = 5,
    this.hormonal = false,
    this.showFertile = false,
    this.notify = true,
    this.discreet = true,
    this.noticeHour = 9,
    this.palette = 'cielo',
    this.night = false,
    this.nightFrom = 20,
    this.nightTo = 7,
    this.symptomNotice = false,
    this.tips = false,
    this.intimacy = false,
  });

  final bool onboarded;

  /// What she says is usual, used while there is little history.
  final int cycleLength;
  final int periodLength;
  final bool hormonal;
  final bool showFertile;
  final bool notify;

  /// Notifications say nothing about the period.
  final bool discreet;
  final int noticeHour;
  final String palette;

  /// Dark from [nightFrom] to [nightTo], hours of the day.
  final bool night;
  final int nightFrom;
  final int nightTo;

  /// Says the day before that a symptom usually starts.
  final bool symptomNotice;
  final bool tips;

  /// Whether the day log asks about sex.
  final bool intimacy;

  bool isNight(DateTime now) {
    if (!night) return false;
    final hour = now.hour;
    return nightFrom <= nightTo
        ? hour >= nightFrom && hour < nightTo
        : hour >= nightFrom || hour < nightTo;
  }

  static const minCycle = 18, maxCycle = 60;
  static const minPeriod = 2, maxPeriod = 10;

  Settings copyWith({
    bool? onboarded,
    int? cycleLength,
    int? periodLength,
    bool? hormonal,
    bool? showFertile,
    bool? notify,
    bool? discreet,
    int? noticeHour,
    String? palette,
    bool? night,
    int? nightFrom,
    int? nightTo,
    bool? symptomNotice,
    bool? tips,
    bool? intimacy,
  }) => Settings(
    onboarded: onboarded ?? this.onboarded,
    cycleLength: cycleLength ?? this.cycleLength,
    periodLength: periodLength ?? this.periodLength,
    hormonal: hormonal ?? this.hormonal,
    showFertile: showFertile ?? this.showFertile,
    notify: notify ?? this.notify,
    discreet: discreet ?? this.discreet,
    noticeHour: noticeHour ?? this.noticeHour,
    palette: palette ?? this.palette,
    night: night ?? this.night,
    nightFrom: nightFrom ?? this.nightFrom,
    nightTo: nightTo ?? this.nightTo,
    symptomNotice: symptomNotice ?? this.symptomNotice,
    tips: tips ?? this.tips,
    intimacy: intimacy ?? this.intimacy,
  );

  Map<String, Object?> toJson() => {
    'onboarded': onboarded,
    'cycleLength': cycleLength,
    'periodLength': periodLength,
    'hormonal': hormonal,
    'showFertile': showFertile,
    'notify': notify,
    'discreet': discreet,
    'noticeHour': noticeHour,
    'palette': palette,
    'night': night,
    'nightFrom': nightFrom,
    'nightTo': nightTo,
    'symptomNotice': symptomNotice,
    'tips': tips,
    'intimacy': intimacy,
  };

  static Settings fromJson(Object? json) {
    final map = _map(json);
    const base = Settings();
    bool flag(String name, bool fallback) =>
        map[name] is bool ? map[name]! as bool : fallback;
    int number(String name, int fallback, int min, int max) =>
        map[name] is int ? (map[name]! as int).clamp(min, max) : fallback;
    return Settings(
      onboarded: flag('onboarded', base.onboarded),
      cycleLength: number('cycleLength', base.cycleLength, minCycle, maxCycle),
      periodLength: number(
        'periodLength',
        base.periodLength,
        minPeriod,
        maxPeriod,
      ),
      hormonal: flag('hormonal', base.hormonal),
      showFertile: flag('showFertile', base.showFertile),
      notify: flag('notify', base.notify),
      discreet: flag('discreet', base.discreet),
      noticeHour: number('noticeHour', base.noticeHour, 0, 23),
      palette: map['palette'] is String
          ? map['palette']! as String
          : base.palette,
      night: flag('night', base.night),
      nightFrom: number('nightFrom', base.nightFrom, 0, 23),
      nightTo: number('nightTo', base.nightTo, 0, 23),
      symptomNotice: flag('symptomNotice', base.symptomNotice),
      tips: flag('tips', base.tips),
      intimacy: flag('intimacy', base.intimacy),
    );
  }
}

/// Everything she has recorded. Immutable: each change returns a new journal,
/// which is also what makes undoing trivial.
class Journal {
  const Journal({
    this.periods = const [],
    this.entries = const {},
    this.confirmedLong = const {},
    this.medicines = const [],
    this.doses = const {},
    this.supplies,
    this.settings = const Settings(),
  });

  static const version = 1;

  /// Two periods cannot start closer than this.
  static const minGap = 10;
  static const maxLength = 15;
  static const _daysOfDoses = 90;

  /// Oldest first.
  final List<Period> periods;
  final Map<DateTime, DayEntry> entries;

  /// Starts after a long gap that she said was real.
  final Set<DateTime> confirmedLong;

  final List<Medicine> medicines;

  /// Doses she ticked, by medicine. Scheduled times, not when she took them.
  final Map<int, Set<DateTime>> doses;

  /// Null while she does not want to count them.
  final Supplies? supplies;
  final Settings settings;

  Iterable<DateTime> get starts => periods.map((p) => p.start);

  Journal copyWith({
    List<Period>? periods,
    Map<DateTime, DayEntry>? entries,
    Set<DateTime>? confirmedLong,
    List<Medicine>? medicines,
    Map<int, Set<DateTime>>? doses,
    Settings? settings,
  }) => Journal(
    periods: periods ?? this.periods,
    entries: entries ?? this.entries,
    confirmedLong: confirmedLong ?? this.confirmedLong,
    medicines: medicines ?? this.medicines,
    doses: doses ?? this.doses,
    supplies: supplies,
    settings: settings ?? this.settings,
  );

  /// Last bleeding day. Without a recorded end, [today] while it can still be
  /// going on, and her usual length after that.
  DateTime lastDayOf(Period period, DateTime today) {
    if (period.end != null) return period.end!;
    if (isOngoing(period, today)) return dayOf(today);
    return period.start.plusDays(settings.periodLength - 1);
  }

  bool isOngoing(Period period, DateTime today) {
    final days = daysBetween(period.start, today);
    return period.end == null &&
        identical(period, periods.last) &&
        days >= 0 &&
        days < minGap;
  }

  Period? ongoing(DateTime today) =>
      periods.isNotEmpty && isOngoing(periods.last, today)
      ? periods.last
      : null;

  Period? periodOn(DateTime day, DateTime today) {
    for (final period in periods) {
      if (!day.isBefore(period.start) &&
          !day.isAfter(lastDayOf(period, today))) {
        return period;
      }
    }
    return null;
  }

  Journal addPeriod(DateTime start, {DateTime? end, required DateTime today}) {
    final period = Period(dayOf(start), end == null ? null : dayOf(end));
    _check(period, periods, dayOf(today));
    return copyWith(
      periods: [...periods, period]..sort((a, b) => a.start.compareTo(b.start)),
    );
  }

  /// Records [last] as the last day of [period].
  Journal endPeriod(Period period, DateTime last, {required DateTime today}) {
    final ended = Period(period.start, dayOf(last));
    _check(ended, [...periods]..remove(period), dayOf(today));
    return copyWith(
      periods: [for (final p in periods) identical(p, period) ? ended : p],
    );
  }

  Journal removePeriod(Period period) => copyWith(
    periods: [...periods]..remove(period),
    confirmedLong: {...confirmedLong}..remove(period.start),
  );

  Journal withEntry(DateTime day, DayEntry entry) {
    final next = {...entries};
    if (entry.isEmpty) {
      next.remove(dayOf(day));
    } else {
      next[dayOf(day)] = entry;
    }
    return copyWith(entries: next);
  }

  /// [copyWith] cannot say "none", so this one is apart.
  Journal withSupplies(Supplies? supplies) => Journal(
    periods: periods,
    entries: entries,
    confirmedLong: confirmedLong,
    medicines: medicines,
    doses: doses,
    supplies: supplies,
    settings: settings,
  );

  int get nextMedicineId =>
      medicines.fold(0, (last, m) => m.id > last ? m.id : last) + 1;

  /// Adds [medicine], or replaces the one with the same id.
  Journal withMedicine(Medicine medicine) => copyWith(
    medicines: [
      for (final m in medicines)
        if (m.id == medicine.id) medicine else m,
      if (!medicines.any((m) => m.id == medicine.id)) medicine,
    ],
  );

  Journal withoutMedicine(int id) => copyWith(
    medicines: [
      for (final m in medicines)
        if (m.id != id) m,
    ],
    doses: {...doses}..remove(id),
  );

  bool isTaken(int medicine, DateTime at) =>
      doses[medicine]?.contains(at) ?? false;

  /// Ticks or unticks a dose, and forgets those too old to matter.
  Journal withDose(int medicine, DateTime at, {required bool taken}) {
    final oldest = DateTime(at.year, at.month, at.day - _daysOfDoses);
    final kept = {
      for (final d in doses[medicine] ?? const <DateTime>{})
        if (!d.isBefore(oldest) && d != at) d,
      if (taken) at,
    };
    final next = {...doses};
    if (kept.isEmpty) {
      next.remove(medicine);
    } else {
      next[medicine] = kept;
    }
    return copyWith(doses: next);
  }

  static void _check(Period period, List<Period> others, DateTime today) {
    final start = period.start, end = period.end;
    if (start.isAfter(today) || (end != null && end.isAfter(today))) {
      throw const JournalException('Esa fecha todavía no ha llegado.');
    }
    if (end != null && end.isBefore(start)) {
      throw const JournalException('El final no puede ser antes del comienzo.');
    }
    if (end != null && daysBetween(start, end) >= maxLength) {
      throw const JournalException(
        'Serían más de $maxLength días seguidos. Revisa las fechas.',
      );
    }
    for (final other in others) {
      if (daysBetween(other.start, start).abs() < minGap) {
        throw JournalException(
          'Ya hay un período que empezó el ${shortDate(other.start)}.',
        );
      }
      final (first, second) = other.start.isBefore(start)
          ? (other, period)
          : (period, other);
      if (first.end != null && !first.end!.isBefore(second.start)) {
        throw const JournalException('Se cruza con otro período.');
      }
    }
  }

  Map<String, Object?> toJson() => {
    'version': version,
    'periods': [
      for (final p in periods)
        {'start': dayText(p.start), if (p.end != null) 'end': dayText(p.end!)},
    ],
    'entries': {
      for (final MapEntry(key: day, value: entry) in entries.entries)
        dayText(day): entry.toJson(),
    },
    'confirmedLong': [for (final d in confirmedLong) dayText(d)],
    if (medicines.isNotEmpty)
      'medicines': [for (final m in medicines) m.toJson()],
    if (doses.isNotEmpty)
      'doses': {
        for (final MapEntry(key: id, value: taken) in doses.entries)
          '$id': [for (final at in taken) momentText(at)],
      },
    if (supplies != null) 'supplies': supplies!.toJson(),
    'settings': settings.toJson(),
  };

  /// Throws [FormatException] when [json] is not a journal this version reads.
  static Journal fromJson(Object? json) {
    final map = _map(json);
    if (map['version'] is! int || (map['version']! as int) > version) {
      throw const FormatException('Unsupported journal version');
    }
    final periods = <Period>[];
    for (final item in _list(map['periods'])) {
      final p = _map(item);
      final period = Period(
        parseDay(p['start']),
        p['end'] == null ? null : parseDay(p['end']),
      );
      try {
        _check(period, periods, period.end ?? period.start);
      } on JournalException catch (e) {
        throw FormatException(e.message);
      }
      periods.add(period);
    }
    periods.sort((a, b) => a.start.compareTo(b.start));
    return Journal(
      periods: periods,
      entries: {
        for (final MapEntry(key: day, value: entry) in _map(
          map['entries'] ?? const {},
        ).entries)
          parseDay(day): DayEntry.fromJson(entry),
      },
      confirmedLong: {for (final d in _list(map['confirmedLong'])) parseDay(d)},
      medicines: [
        for (final m in _list(map['medicines'])) Medicine.fromJson(m),
      ],
      doses: {
        for (final MapEntry(key: id, value: taken) in _map(
          map['doses'] ?? const {},
        ).entries)
          int.parse('$id'): {for (final at in _list(taken)) parseMoment(at)},
      },
      supplies: Supplies.fromJson(map['supplies']),
      settings: Settings.fromJson(map['settings'] ?? const {}),
    );
  }
}

Map<Object?, Object?> _map(Object? json) =>
    json is Map ? json : throw const FormatException('Expected an object');

List<Object?> _list(Object? json) => switch (json) {
  null => const [],
  final List<Object?> list => list,
  _ => throw const FormatException('Expected a list'),
};

/// Names written by a newer version are skipped instead of failing.
Set<T> _names<T extends Object>(Object? json, Map<String, T> known) => {
  for (final name in _list(json))
    if (known[name] case final T value) value,
};
