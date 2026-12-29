import 'package:flutter/services.dart';

import '../domain/day.dart';
import '../domain/journal.dart';
import '../domain/widget_days.dart';
import '../ui/palette.dart';

abstract class HomeWidget {
  Future<void> update(Journal journal, DateTime today);

  /// Offers to put it on the home screen. False when the phone cannot ask.
  Future<bool> add();
}

/// The widget itself is CycleWidget.kt.
class AndroidHomeWidget implements HomeWidget {
  static const _channel = MethodChannel('marea/widget');

  @override
  Future<void> update(Journal journal, DateTime today) {
    final palette = Palette.byId(journal.settings.palette);
    final days = widgetDays(journal, today);
    return _channel.invokeMethod('update', {
      'from': dayText(today),
      'days': [
        for (final d in days)
          {
            'big': d.big,
            'caption': d.caption,
            'date': d.date,
            'range': d.range,
            'doses': [
              for (final dose in d.doses)
                {'minutes': dose.minutes, 'text': dose.text},
            ],
          },
      ],
      'background': palette.background.toARGB32(),
      'ink': palette.ink.toARGB32(),
      'muted': palette.muted.toARGB32(),
      'sea': palette.main.toARGB32(),
    });
  }

  @override
  Future<bool> add() async => await _channel.invokeMethod<bool>('add') ?? false;
}
