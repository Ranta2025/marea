import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../domain/reminders.dart';

abstract class ReminderScheduler {
  /// Asks for permission. False when she says no.
  Future<bool> requestPermission();

  /// Replaces every reminder with [reminders].
  Future<void> replaceAll(List<Reminder> reminders);
}

class LocalReminderScheduler implements ReminderScheduler {
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _ready;
  Future<void> _pending = Future.value();

  Future<void> _init() async {
    tz_data.initializeTimeZones();
    final zone = (await FlutterTimezone.getLocalTimezone()).identifier;
    tz.setLocalLocation(tz.getLocation(zone));
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
      ),
    );
  }

  Future<void> _ensureReady() => _ready ??= _init().catchError((Object error) {
    _ready = null; // The next attempt starts over.
    throw error;
  });

  @override
  Future<bool> requestPermission() async {
    await _ensureReady();
    return await _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.requestNotificationsPermission() ??
        true;
  }

  @override
  Future<void> replaceAll(List<Reminder> reminders) {
    // One at a time: two quick changes must not mix their reminders.
    final done = _pending.then((_) => _replaceAll(reminders));
    _pending = done.catchError((_) {});
    return done;
  }

  Future<void> _replaceAll(List<Reminder> reminders) async {
    await _ensureReady();
    await _plugin.cancelAll();
    for (final reminder in reminders) {
      try {
        await _schedule(reminder);
      } catch (error) {
        // One that fails must not take the others with it.
        debugPrint('Reminder ${reminder.id} was not scheduled: $error');
      }
    }
  }

  Future<void> _schedule(Reminder reminder) {
    final at = reminder.at;
    return _plugin.zonedSchedule(
      id: reminder.id,
      title: 'Marea',
      body: reminder.body,
      scheduledDate: tz.TZDateTime(
        tz.local,
        at.year,
        at.month,
        at.day,
        at.hour,
      ),
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'reminders',
          'Recordatorios',
          channelDescription: 'Avisos antes de la próxima fecha',
          importance: Importance.high,
          priority: Priority.high,
          visibility: NotificationVisibility.private,
        ),
      ),
      // Minutes don't matter here, and exact alarms need a permission.
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }
}
