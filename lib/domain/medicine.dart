import 'day.dart';

/// A pill or a treatment: at fixed times every day, or every some hours.
class Medicine {
  const Medicine({
    required this.id,
    required this.name,
    this.amount = '',
    this.times = const [],
    this.rest = false,
    this.everyHours,
    this.start,
    this.days,
    this.showName = false,
  });

  final int id;
  final String name;

  /// "1 pastilla", "5 ml". Free text, may be empty.
  final String amount;

  /// Minutes after midnight. Empty when [everyHours] is used.
  final List<int> times;

  /// 21 days with, 7 without, counted from [start].
  final bool rest;

  final int? everyHours;

  /// First dose, or first day when it has fixed times.
  final DateTime? start;

  /// How long it lasts. Null when it has no end.
  final int? days;

  /// Whether the reminder says [name].
  final bool showName;

  static const maxHours = 72;
  static const maxDays = 365;
  static const maxTimes = 6;
  static const _packDays = 21, _restDays = 7;

  DateTime? get _end {
    final from = start, length = days;
    if (from == null || length == null) return null;
    return everyHours == null
        ? DateTime(from.year, from.month, from.day + length)
        : DateTime(
            from.year,
            from.month,
            from.day + length,
            from.hour,
            from.minute,
          );
  }

  /// Whether every dose was before [moment].
  bool endsBefore(DateTime moment) => !(_end?.isAfter(moment) ?? true);

  /// Doses from [from] up to, not including, [to]. Local times.
  Iterable<DateTime> dosesBetween(DateTime from, DateTime to) sync* {
    final end = _end;
    final limit = end != null && end.isBefore(to) ? end : to;
    final hours = everyHours;
    if (hours != null) {
      final first = start!;
      final skipped = from.isAfter(first)
          ? _onClock(from).difference(_onClock(first)).inHours ~/ hours
          : 0;
      // Counted on the clock, so a time change does not move the doses.
      for (var i = skipped; ; i++) {
        final at = DateTime(
          first.year,
          first.month,
          first.day,
          first.hour + i * hours,
          first.minute,
        );
        if (!at.isBefore(limit)) return;
        if (!at.isBefore(from)) yield at;
      }
    }
    final sorted = [...times]..sort();
    final first = start;
    var day = DateTime(from.year, from.month, from.day);
    if (first != null && first.isAfter(day)) {
      day = DateTime(first.year, first.month, first.day);
    }
    while (day.isBefore(limit)) {
      final resting =
          rest &&
          first != null &&
          daysBetween(first, day) % (_packDays + _restDays) >= _packDays;
      if (!resting) {
        for (final minutes in sorted) {
          final at = DateTime(day.year, day.month, day.day, 0, minutes);
          if (!at.isBefore(from) && at.isBefore(limit)) yield at;
        }
      }
      day = DateTime(day.year, day.month, day.day + 1);
    }
  }

  /// The same clock reading, where every day has 24 hours.
  static DateTime _onClock(DateTime t) =>
      DateTime.utc(t.year, t.month, t.day, t.hour, t.minute);

  DateTime? nextAfter(DateTime moment) {
    // A pack rests 7 days, so the next dose is always closer than this.
    final horizon = DateTime(moment.year, moment.month, moment.day + 10);
    final first = start;
    final from = first == null || !first.isAfter(horizon)
        ? moment
        : everyHours != null
        ? first
        : DateTime(first.year, first.month, first.day);
    return dosesBetween(
      from,
      DateTime(from.year, from.month, from.day + 10),
    ).firstOrNull;
  }

  String get schedule {
    final String base;
    if (everyHours case final hours?) {
      base = hours == 1 ? 'Cada hora' : 'Cada $hours horas';
    } else {
      final sorted = [...times]..sort();
      final list = [for (final t in sorted) _atTime(t)];
      final joined = list.length == 1
          ? list.single
          : '${list.take(list.length - 1).join(', ')} y ${list.last}';
      base = rest
          ? '${joined[0].toUpperCase()}${joined.substring(1)}, '
                '$_packDays días y $_restDays de descanso'
          : 'Todos los días $joined';
    }
    return days == null ? base : '$base, durante ${countDays(days!)}';
  }

  static String _atTime(int minutes) {
    final text = clockText(DateTime(2000, 1, 1, 0, minutes));
    return text.startsWith('1:') ? 'a la $text' : 'a las $text';
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    if (amount.isNotEmpty) 'amount': amount,
    if (times.isNotEmpty) 'times': times,
    if (rest) 'rest': true,
    if (everyHours != null) 'everyHours': everyHours,
    if (start != null) 'start': momentText(start!),
    if (days != null) 'days': days,
    if (showName) 'showName': true,
  };

  /// Throws [FormatException] when it could not have been created here.
  static Medicine fromJson(Object? json) {
    if (json is! Map) throw const FormatException('Expected a medicine');
    final id = json['id'], name = json['name'], hours = json['everyHours'];
    final times = json['times'] ?? const <int>[];
    final days = json['days'];
    final start = json['start'] == null ? null : parseMoment(json['start']);
    final valid =
        id is int &&
        id > 0 &&
        name is String &&
        name.trim().isNotEmpty &&
        times is List &&
        times.every((t) => t is int && t >= 0 && t < 24 * 60) &&
        (hours == null
            ? times.isNotEmpty
            : hours is int && hours >= 1 && start != null) &&
        (days == null || (days is int && days >= 1 && start != null)) &&
        (json['rest'] != true || start != null);
    if (!valid) throw const FormatException('Invalid medicine');
    return Medicine(
      id: id,
      name: name,
      amount: json['amount'] is String ? json['amount'] as String : '',
      times: hours == null ? times.cast<int>() : const [],
      rest: json['rest'] == true,
      everyHours: hours as int?,
      start: start,
      days: days as int?,
      showName: json['showName'] == true,
    );
  }
}

/// "9:00 p. m."
String clockText(DateTime time) {
  final hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
  return '$hour:${'${time.minute}'.padLeft(2, '0')} '
      '${time.hour < 12 ? 'a. m.' : 'p. m.'}';
}

/// Local time to the minute, such as `2026-12-29T08:00`.
String momentText(DateTime time) => DateTime(
  time.year,
  time.month,
  time.day,
  time.hour,
  time.minute,
).toIso8601String().substring(0, 16);

DateTime parseMoment(Object? text) {
  if (text is! String ||
      !RegExp(r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}$').hasMatch(text)) {
    throw FormatException('Not a moment: $text');
  }
  return DateTime.parse(text);
}
