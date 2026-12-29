import 'package:flutter/widgets.dart';

import '../data/journal_store.dart';
import '../domain/cycle_status.dart';
import '../domain/day.dart';
import '../domain/journal.dart';
import '../domain/reminders.dart';
import '../services/notifications.dart';
import '../services/privacy.dart';

/// The journal on screen. Every change is saved and plans the reminders again.
class AppModel extends ChangeNotifier {
  AppModel({
    required this.store,
    required this.scheduler,
    required this.privacy,
    this._journal = const Journal(),
    this.damaged = false,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final JournalStore store;
  final ReminderScheduler scheduler;
  final Privacy privacy;

  /// The saved file could not be read when the app opened.
  final bool damaged;
  final DateTime Function() _clock;
  Journal _journal;
  bool _saveFailed = false;

  Journal get journal => _journal;
  Settings get settings => _journal.settings;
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

  Future<void> planAgain() async {
    try {
      await scheduler.replaceAll(planReminders(_journal, _clock()));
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

  /// The app came back: the day may have changed.
  void refresh() => notifyListeners();
}

class AppScope extends InheritedNotifier<AppModel> {
  const AppScope({super.key, required AppModel model, required super.child})
    : super(notifier: model);

  static AppModel of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
