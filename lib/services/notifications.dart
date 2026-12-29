import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../data/dose_inbox.dart';
import '../domain/medicine.dart';
import '../domain/reminders.dart';

/// Something on the phone that keeps reminders from arriving, or on time.
enum Obstacle {
  /// She said no to notifications, or turned them off later.
  notifications,

  /// The phone may put the app to sleep to save battery.
  battery,
}

abstract class ReminderScheduler {
  /// Asks for permission. False when she says no.
  Future<bool> requestPermission();

  /// Leaves exactly [reminders] waiting, and nothing else. [accent] is the
  /// color of her palette.
  Future<void> replaceAll(List<Reminder> reminders, {required int accent});

  /// Takes a reminder off the screen, when it was already showing.
  Future<void> dismiss(int id);

  Future<Set<Obstacle>> obstacles();

  /// Opens the question or the screen where she can remove [obstacle].
  Future<void> remove(Obstacle obstacle);
}

/// The button of a dose. It runs apart from the app, maybe with it closed.
@pragma('vm:entry-point')
void onNotificationButton(NotificationResponse response) {
  final data = jsonDecode(response.payload ?? '{}') as Map<String, Object?>;
  if (response.actionId != 'taken' || data['inbox'] == null) return;
  DoseInbox(data['inbox']! as String)
      .add((medicine: data['medicine']! as int, at: parseMoment(data['at'])));
}

class LocalReminderScheduler implements ReminderScheduler {
  LocalReminderScheduler(this.inbox);

  final DoseInbox inbox;
  final _plugin = FlutterLocalNotificationsPlugin();
  static const _phone = MethodChannel('marea/phone');
  Future<void>? _ready;
  Future<void> _pending = Future.value();

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation();

  Future<void> _init() async {
    tz_data.initializeTimeZones();
    final zone = (await FlutterTimezone.getLocalTimezone()).identifier;
    tz.setLocalLocation(tz.getLocation(zone));
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
      ),
      onDidReceiveBackgroundNotificationResponse: onNotificationButton,
    );
  }

  Future<void> _ensureReady() => _ready ??= _init().catchError((Object error) {
    _ready = null; // The next attempt starts over.
    throw error;
  });

  @override
  Future<bool> requestPermission() async {
    await _ensureReady();
    return await _android?.requestNotificationsPermission() ?? true;
  }

  @override
  Future<void> replaceAll(List<Reminder> reminders, {required int accent}) {
    // One at a time: two quick changes must not mix their reminders.
    final done = _pending.then((_) => _replaceAll(reminders, Color(accent)));
    _pending = done.catchError((_) {});
    return done;
  }

  /// Arms every reminder again, even those that seem to be waiting: when the
  /// phone puts the app into deep sleep or she stops it, Android drops its
  /// alarms and the plugin still lists them. The same id replaces the old one,
  /// so a cut halfway loses nothing that was right.
  Future<void> _replaceAll(List<Reminder> reminders, Color accent) async {
    await _ensureReady();
    final wanted = {for (final r in reminders) r.id};
    for (final old in await _plugin.pendingNotificationRequests()) {
      if (!wanted.contains(old.id)) await _plugin.cancel(id: old.id);
    }
    final exact = await _android?.canScheduleExactNotifications() ?? false;
    for (final reminder in reminders) {
      try {
        await _schedule(reminder, accent, exact: exact && reminder.exact);
      } catch (error) {
        // One that fails must not take the others with it.
        debugPrint('Reminder ${reminder.id} was not scheduled: $error');
      }
    }
  }

  /// What the button needs to tick the dose.
  String? _payload(Reminder reminder) => switch (reminder.dose) {
    null => null,
    final dose => jsonEncode({
      'medicine': dose.medicine,
      'at': momentText(dose.at),
      'inbox': inbox.path,
    }),
  };

  Future<void> _schedule(
    Reminder reminder,
    Color accent, {
    required bool exact,
  }) {
    final at = reminder.at;
    final isDose = reminder.exact;
    return _plugin.zonedSchedule(
      id: reminder.id,
      title: reminder.title,
      body: reminder.body,
      payload: _payload(reminder),
      scheduledDate: tz.TZDateTime(
        tz.local,
        at.year,
        at.month,
        at.day,
        at.hour,
        at.minute,
      ),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          isDose ? 'doses' : 'reminders',
          isDose ? 'Pastillas y tratamientos' : 'Recordatorios',
          channelDescription: isDose
              ? 'A la hora de cada dosis'
              : 'Avisos antes de la próxima fecha',
          importance: Importance.high,
          priority: Priority.high,
          category: AndroidNotificationCategory.reminder,
          color: accent,
          largeIcon: DrawableResourceAndroidBitmap(
            'notice_${reminder.art.name}',
          ),
          // Shows the whole text when she opens it, instead of cutting it.
          styleInformation: BigTextStyleInformation(reminder.body),
          visibility: NotificationVisibility.private,
          actions: [
            if (reminder.dose != null)
              AndroidNotificationAction('taken', reminder.button!),
          ],
        ),
      ),
      androidScheduleMode: exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  @override
  Future<void> dismiss(int id) async {
    await _ensureReady();
    await _plugin.cancel(id: id);
  }

  @override
  Future<Set<Obstacle>> obstacles() async {
    await _ensureReady();
    return {
      if (!(await _android?.areNotificationsEnabled() ?? true))
        Obstacle.notifications,
      if (!(await _phone.invokeMethod<bool>('neverSleeps') ?? true))
        Obstacle.battery,
    };
  }

  @override
  Future<void> remove(Obstacle obstacle) =>
      _phone.invokeMethod(switch (obstacle) {
        Obstacle.notifications => 'openNotificationSettings',
        Obstacle.battery => 'askNeverSleep',
      });
}
