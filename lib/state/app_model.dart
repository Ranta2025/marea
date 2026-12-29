import 'package:flutter/widgets.dart';

import '../data/dose_inbox.dart';
import '../data/journal_store.dart';
import '../domain/cycle_status.dart';
import '../domain/day.dart';
import '../domain/journal.dart';
import '../domain/reminders.dart';
import '../services/home_widget.dart';
import '../services/notifications.dart';
import '../ui/palette.dart';

/// The journal on screen. Every change is saved and plans the reminders again.
class AppModel extends ChangeNotifier {
  AppModel({
    required this.store,
    required this.scheduler,
    this.inbox,
    this.homeWidget,
    this._journal = const Journal(),
    this.damaged = false,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final JournalStore store;
  final ReminderScheduler scheduler;

  /// Doses ticked from notifications. Null where there are none.
  final DoseInbox? inbox;
  final HomeWidget? homeWidget;

  /// The saved file could not be read when the app opened.
  final bool damaged;
  final DateTime Function() _clock;
  Journal _journal;
  bool _saveFailed = false;

  Journal get journal => _journal;
  Settings get settings => _journal.settings;

  /// The colors of right now: hers, or the dark ones at night.
  Palette get palette =>
      Palette.byId(settings.isNight(now) ? 'noche' : settings.palette);

  DateTime get now => _clock();
  DateTime get today => dayOf(_clock());
  CycleStatus get status => CycleStatus.of(_journal, today);

  /// The last change is on screen but not on the phone's storage.
  bool get saveFailed => _saveFailed;

  Future<void> update(Journal next) async {
    _journal = next;
    notifyListeners();
    var failed = false;
    try {
      await store.save(next);
    } catch (_) {
      failed = true;
    }
    if (failed != _saveFailed) {
      _saveFailed = failed;
      notifyListeners();
    }
    await planAgain();
  }

  Future<void> updateSettings(Settings settings) =>
      update(_journal.copyWith(settings: settings));

  /// Brings up to date what lives outside the app: reminders and widget.
  Future<void> planAgain() async {
    await _showOnHome();
    try {
      await scheduler.replaceAll(
        planReminders(_journal, _clock()),
        accent: Palette.byId(settings.palette).deep.toARGB32(),
      );
    } catch (error) {
      // The dates on screen are still right without reminders.
      debugPrint('Reminders were not scheduled: $error');
    }
  }

  /// Forgets everything, also the previous copies kept on the phone.
  Future<void> erase() async {
    await store.erase();
    await update(const Journal());
  }

  Future<void> _showOnHome() async {
    try {
      await homeWidget?.update(_journal, today);
    } catch (error) {
      debugPrint('The widget was not updated: $error');
    }
  }

  /// Ticks or unticks a dose, and takes its reminder off the screen.
  Future<void> setDose(int medicine, DateTime at, {required bool taken}) async {
    await update(_journal.withDose(medicine, at, taken: taken));
    if (!taken) return;
    try {
      await scheduler.dismiss(doseReminderId(medicine, at));
    } catch (error) {
      debugPrint('The reminder is still showing: $error');
    }
  }

  /// Ticks the doses she marked from their notifications.
  Future<void> readInbox() async {
    // Without her medicines nothing would match, and the ticks would be lost.
    if (damaged) return;
    try {
      await inbox?.take((doses) async {
        final ids = {for (final m in _journal.medicines) m.id};
        final known = doses.where((d) => ids.contains(d.medicine));
        if (known.isEmpty) return;
        await update(
          known.fold(
            _journal,
            (j, d) => j.withDose(d.medicine, d.at, taken: true),
          ),
        );
        if (_saveFailed) throw StateError('The doses were not saved');
      });
    } catch (error) {
      debugPrint('Ticked doses will be read again later: $error');
    }
  }

  /// The app came back: the day may have changed, and doses may be waiting.
  Future<void> refresh() async {
    notifyListeners();
    await readInbox();
    await planAgain();
    // A button pressed over the open app is written just after it comes back.
    await Future<void>.delayed(const Duration(seconds: 2));
    await readInbox();
  }
}

class AppScope extends InheritedNotifier<AppModel> {
  const AppScope({super.key, required AppModel model, required super.child})
    : super(notifier: model);

  static AppModel of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
