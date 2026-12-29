import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'data/dose_inbox.dart';
import 'data/journal_store.dart';
import 'services/home_widget.dart';
import 'services/notifications.dart';
import 'services/updater.dart';
import 'state/app_model.dart';
import 'state/update_controller.dart';
import 'ui/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final support = await getApplicationSupportDirectory();
  final folder = '${support.path}/journal';
  final store = JournalStore(Directory(folder));
  final inbox = DoseInbox('$folder/doses.log');
  final loaded = await store.load();
  final model = AppModel(
    store: store,
    scheduler: LocalReminderScheduler(inbox),
    inbox: inbox,
    homeWidget: AndroidHomeWidget(),
    journal: loaded.journal,
    damaged: loaded.damaged,
  );
  runApp(MareaApp(model: model, updates: UpdateController(PlatformUpdater())));
  // Reminders depend on the date, so opening the app also renews them.
  unawaited(model.readInbox().then((_) => model.planAgain()));
}
