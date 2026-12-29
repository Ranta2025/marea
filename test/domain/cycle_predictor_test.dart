import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:marea/domain/cycle_predictor.dart';

final first = DateTime.utc(2026, 1, 10);

/// Start dates of consecutive cycles with the given lengths.
List<DateTime> starts(List<int> lengths) {
  final dates = [first];
  for (final days in lengths) {
    dates.add(dates.last.add(Duration(days: days)));
  }
  return dates;
}

void main() {
  const predictor = CyclePredictor();

  test('there is no prediction without a recorded period', () {
    expect(predictor.predict([]), isNull);
  });

  test('one period uses the usual length she gave', () {
    final p = predictor.predict(starts([]), usualLength: 31)!;
    expect(p.expected, first.add(const Duration(days: 31)));
    expect(p.cyclesUsed, 0);
  });

  test('regular cycles: exact date and a notice two days before', () {
    final dates = starts([28, 28, 29, 28, 27, 28, 28, 28]);
    final p = predictor.predict(dates)!;
    expect(p.expected, dates.last.add(const Duration(days: 28)));
    expect(p.noticeDays, 2);
    expect(p.noticeOn, p.expected.subtract(const Duration(days: 2)));
  });

  test('irregular cycles: wider range and an earlier notice, up to 5 days', () {
    final regular = predictor.predict(starts([28, 28, 29, 28, 27, 28]))!;
    final irregular = predictor.predict(starts([24, 33, 27, 35, 25, 31]))!;
    int width(CyclePrediction p) => p.latest.difference(p.earliest).inDays;
    expect(width(irregular), greaterThan(width(regular)));
    expect(irregular.noticeDays, inInclusiveRange(3, 5));
  });

  test('the expected date is always inside the range', () {
    final p = predictor.predict(starts([24, 33, 27, 35, 25, 31]))!;
    expect(p.expected.isBefore(p.earliest), isFalse);
    expect(p.expected.isAfter(p.latest), isFalse);
  });

  test('one odd cycle barely moves the estimate', () {
    final p = predictor.predict(starts([28, 28, 28, 40, 28, 28, 28]))!;
    expect(p.cycleLength, closeTo(28, 1));
  });

  test('recent cycles weigh more than old ones', () {
    final p = predictor.predict(
      starts([26, 26, 26, 26, 26, 26, 30, 30, 30, 30, 30, 30]),
    )!;
    expect(p.cycleLength, greaterThan(28.3));
  });

  test('a double-length gap is reported and left out', () {
    final dates = starts([28, 29, 57, 28, 28]);
    final p = predictor.predict(dates)!;
    expect(p.possibleMissed, [dates[3]]);
    expect(p.cycleLength, closeTo(28.2, 0.5));
    expect(p.cyclesUsed, 4);
  });

  test('a long gap she confirmed as real is no longer reported', () {
    final dates = starts([28, 29, 57, 28, 28]);
    final p = predictor.predict(dates, confirmedLong: {dates[3]})!;
    expect(p.possibleMissed, isEmpty);
    expect(p.cyclesUsed, 5);
  });

  test('order, duplicates and time of day do not matter', () {
    final dates = starts([28, 30, 29]);
    final messy = [
      for (final d in dates.reversed) DateTime(d.year, d.month, d.day, 23, 30),
      dates.first,
    ];
    expect(
      predictor.predict(messy)!.expected,
      predictor.predict(dates)!.expected,
    );
  });

  test('accuracy is unknown until there is enough history', () {
    expect(predictor.predict(starts([28, 28]))!.averageError, isNull);
  });

  test('accuracy is the average miss of past predictions', () {
    expect(
      predictor.predict(starts([28, 28, 28, 28, 28]))!.averageError,
      closeTo(0, 0.01),
    );
    expect(
      predictor.predict(starts([24, 33, 27, 35, 25, 31]))!.averageError,
      greaterThan(2),
    );
  });

  test('simulated histories: beats the plain average and warns in time', () {
    final random = Random(7);
    double normal() =>
        sqrt(-2 * log(1 - random.nextDouble())) *
        cos(2 * pi * random.nextDouble());
    var ours = 0.0, plain = 0.0, warned = 0;
    const people = 2000;
    for (var i = 0; i < people; i++) {
      final center = 28 + 2.5 * normal();
      final spread = 1 + 2 * random.nextDouble();
      int cycle() => (center + spread * normal()).round().clamp(18, 45);
      final lengths = [
        for (var c = 0; c < 8; c++)
          // One in twelve periods was never recorded.
          random.nextInt(12) == 0 ? cycle() + cycle() : cycle(),
      ];
      final dates = starts(lengths);
      final actual = dates.last.add(Duration(days: cycle()));
      final p = predictor.predict(dates)!;
      ours += p.expected.difference(actual).inDays.abs();
      final mean = lengths.reduce((a, b) => a + b) / lengths.length;
      plain += dates.last
          .add(Duration(days: mean.round()))
          .difference(actual)
          .inDays
          .abs();
      if (p.noticeOn.isBefore(actual)) warned++;
    }
    // ignore: avoid_print
    print(
      'error ${ours / people} vs plain ${plain / people} days; '
      'warned in time ${100 * warned / people}%',
    );
    expect(ours, lessThan(plain * 0.75));
    expect(warned / people, greaterThan(0.88));
  });
}
