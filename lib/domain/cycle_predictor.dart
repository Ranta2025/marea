import 'dart:math';

/// When the next period is expected. Dates are UTC midnights: calendar days
/// that daylight saving cannot shift.
class CyclePrediction {
  const CyclePrediction({
    required this.expected,
    required this.earliest,
    required this.latest,
    required this.noticeDays,
    required this.cycleLength,
    required this.cyclesUsed,
    required this.possibleMissed,
    required this.averageError,
  });

  /// The most likely day.
  final DateTime expected;

  /// Range that holds about 8 out of 10 periods.
  final DateTime earliest;
  final DateTime latest;

  /// Days of warning: two, or more when her cycles vary.
  final int noticeDays;

  /// Estimated length in days, unrounded.
  final double cycleLength;

  /// Recorded cycles behind the estimate. Zero means it is only a guess.
  final int cyclesUsed;

  /// Starts that come after a gap so long that a period was probably not
  /// recorded. They are left out until she confirms them.
  final List<DateTime> possibleMissed;

  /// Average miss, in days, of the latest predictions checked against what
  /// really happened. Null while there is too little history.
  final double? averageError;

  DateTime get noticeOn => expected.subtract(Duration(days: noticeDays));
}

/// Estimates the next period from the recorded start dates.
///
/// A weighted average where recent cycles count more, odd ones count less, and
/// her usual length stands in for the history that is still missing.
class CyclePredictor {
  const CyclePredictor();

  static const defaultLength = 28;
  static const minNoticeDays = 2;
  static const maxNoticeDays = 5;

  /// Weight kept by each cycle compared with the one after it.
  static const _recency = 0.9;

  /// How many real cycles the usual length is worth.
  static const _priorWeight = 1.0;
  static const _priorSpread = 2.5;

  /// Standard deviations that leave 80% of a normal distribution inside.
  static const _rangeFactor = 1.28;

  /// A gap this many times her typical cycle suggests a missing record.
  static const _missedRatio = 1.7;

  static const _minHistoryForError = 3;
  static const _predictionsChecked = 6;

  /// Returns null when [starts] is empty. [confirmedLong] holds the starts
  /// whose long previous cycle she confirmed as real.
  CyclePrediction? predict(
    Iterable<DateTime> starts, {
    int usualLength = defaultLength,
    Set<DateTime> confirmedLong = const {},
  }) {
    if (starts.isEmpty) return null;
    final days = starts.map(_day).toSet().toList()..sort();
    final confirmed = confirmedLong.map(_day).toSet();

    final typical = _median([
      usualLength.toDouble(),
      for (var i = 1; i < days.length; i++) _gap(days, i),
    ]);
    final lengths = <double>[];
    final missed = <DateTime>[];
    for (var i = 1; i < days.length; i++) {
      final length = _gap(days, i);
      if (length >= typical * _missedRatio && !confirmed.contains(days[i])) {
        missed.add(days[i]);
      } else {
        lengths.add(length);
      }
    }

    final estimate = _estimate(lengths, usualLength.toDouble());
    final margin = _rangeFactor * estimate.spread;
    DateTime after(int length) => days.last.add(Duration(days: length));
    final expected = estimate.length.round();
    return CyclePrediction(
      expected: after(expected),
      earliest: after(min(expected, (estimate.length - margin).round())),
      latest: after(max(expected, (estimate.length + margin).round())),
      noticeDays: margin.ceil().clamp(minNoticeDays, maxNoticeDays),
      cycleLength: estimate.length,
      cyclesUsed: lengths.length,
      possibleMissed: List.unmodifiable(missed),
      averageError: _averageError(lengths, usualLength.toDouble()),
    );
  }

  ({double length, double spread}) _estimate(
    List<double> lengths,
    double usual,
  ) {
    final center = _median([usual, ...lengths]);
    final deviation =
        1.4826 *
        _median([for (final length in lengths) (length - center).abs()]);
    // Beyond this distance a cycle starts losing influence.
    final tolerance = 1.5 * max(1.0, deviation);

    var weights = _priorWeight;
    var sum = _priorWeight * usual;
    for (var i = 0; i < lengths.length; i++) {
      final distance = (lengths[i] - center).abs();
      final weight =
          _age(lengths, i) *
          (distance <= tolerance ? 1.0 : tolerance / distance);
      weights += weight;
      sum += weight * lengths[i];
    }
    final mean = sum / weights;

    // Odd cycles keep their full weight here: they do not move the date, but
    // they do show how much her cycles vary.
    var ages = _priorWeight;
    var squares = _priorWeight * _priorSpread * _priorSpread;
    for (var i = 0; i < lengths.length; i++) {
      final age = _age(lengths, i);
      ages += age;
      squares += age * (lengths[i] - mean) * (lengths[i] - mean);
    }
    // The second factor adds the doubt about the average itself.
    return (length: mean, spread: sqrt(squares / ages * (1 + 1 / ages)));
  }

  static double _age(List<double> lengths, int i) =>
      pow(_recency, lengths.length - 1 - i).toDouble();

  double? _averageError(List<double> lengths, double usual) {
    if (lengths.length <= _minHistoryForError) return null;
    final from = max(_minHistoryForError, lengths.length - _predictionsChecked);
    var total = 0.0;
    for (var i = from; i < lengths.length; i++) {
      final predicted = _estimate(lengths.sublist(0, i), usual).length.round();
      total += (predicted - lengths[i]).abs();
    }
    return total / (lengths.length - from);
  }

  static DateTime _day(DateTime date) =>
      DateTime.utc(date.year, date.month, date.day);

  static double _gap(List<DateTime> days, int i) =>
      days[i].difference(days[i - 1]).inDays.toDouble();

  static double _median(List<double> values) {
    if (values.isEmpty) return 0;
    final sorted = [...values]..sort();
    final middle = sorted.length ~/ 2;
    return sorted.length.isOdd
        ? sorted[middle]
        : (sorted[middle - 1] + sorted[middle]) / 2;
  }
}
