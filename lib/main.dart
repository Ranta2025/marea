import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'data/journal_store.dart';
import 'services/notifications.dart';
import 'services/privacy.dart';
import 'services/updater.dart';
import 'state/app_model.dart';
import 'state/update_controller.dart';
import 'ui/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final support = await getApplicationSupportDirectory();
  final store = JournalStore(Directory('${support.path}/journal'));
  final loaded = await store.load();
  final privacy = DevicePrivacy();
  if (loaded.journal.settings.lock) await privacy.setSecure(true);
  final model = AppModel(
    store: store,
    scheduler: LocalReminderScheduler(),
    privacy: privacy,
    journal: loaded.journal,
    damaged: loaded.damaged,
  );
  runApp(MareaApp(model: model, updates: UpdateController(PlatformUpdater())));
  // Reminders depend on the date, so opening the app also renews them.
  unawaited(model.planAgain());
}
