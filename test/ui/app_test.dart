import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:marea/data/journal_store.dart';
import 'package:marea/domain/day.dart';
import 'package:marea/domain/journal.dart' hide Flow;
import 'package:marea/domain/reminders.dart';
import 'package:marea/services/notifications.dart';
import 'package:marea/services/privacy.dart';
import 'package:marea/services/updater.dart';
import 'package:marea/state/app_model.dart';
import 'package:marea/state/update_controller.dart';
import 'package:marea/ui/app.dart';
import 'package:marea/ui/palette.dart';
import 'package:material_ui/material_ui.dart';

class FakeStore extends JournalStore {
  FakeStore() : super(Directory('/unused'));
  Journal? saved;
  bool fail = false;

  @override
  Future<void> save(Journal journal) async {
    if (fail) throw const FileSystemException('full');
    saved = journal;
  }

  @override
  Future<void> erase() async => saved = null;
}

class FakeScheduler implements ReminderScheduler {
  bool allowed = true;
  List<Reminder> planned = [];

  @override
  Future<bool> requestPermission() async => allowed;

  @override
  Future<void> replaceAll(List<Reminder> reminders) async =>
      planned = reminders;
}

class FakePrivacy implements Privacy {
  bool available = true, opens = true;
  bool? secure;

  @override
  Future<bool> canLock() async => available;
  @override
  Future<bool> unlock() async => opens;
  @override
  Future<void> setSecure(bool on) async => secure = on;
}

class FakeUpdater implements Updater {
  @override
  Future<AppVersion> currentVersion() async =>
      const AppVersion(name: '1.0.0', code: 1);
  @override
  Future<UpdateInfo> fetchLatest() async =>
      throw const UpdateException('Sin conexión.');
  @override
  Future<bool> downloadAndInstall(
    UpdateInfo info, {
    void Function(double)? onProgress,
  }) async => true;
}

final now = DateTime(2026, 12, 29, 12);
final today = dayOf(now);
const ready = Settings(onboarded: true);
final regular =
    [
      '2026-08-15', '2026-09-12', '2026-10-10', '2026-11-07', '2026-12-05', //
    ].fold(
      const Journal(settings: ready),
      (j, s) =>
          j.addPeriod(parseDay(s), end: parseDay(s).plusDays(4), today: today),
    );

void main() {
  late FakeStore store;
  late FakeScheduler scheduler;
  late FakePrivacy privacy;
  late AppModel model;

  setUp(() {
    store = FakeStore();
    scheduler = FakeScheduler();
    privacy = FakePrivacy();
  });

  Future<void> open(
    WidgetTester tester,
    Journal journal, {
    double textScale = 1,
    Size size = const Size(360, 740),
  }) async {
    tester.view
      ..physicalSize = size * 2
      ..devicePixelRatio = 2;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    model = AppModel(
      store: store,
      scheduler: scheduler,
      privacy: privacy,
      journal: journal,
      clock: () => now,
    );
    await tester.pumpWidget(
      MareaApp(model: model, updates: UpdateController(FakeUpdater())),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    if (find.text(text).evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        find.text(text),
        200,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await tester.ensureVisible(find.text(text).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  testWidgets('home shows the days left, the date and the range', (
    tester,
  ) async {
    await open(tester, regular);
    expect(find.text('Hoy, 29 de diciembre'), findsOneWidget);
    expect(find.text('4 días'), findsOneWidget);
    expect(find.text('Lo más probable: sábado 2 de enero'), findsOneWidget);
    expect(find.textContaining('Entre el'), findsOneWidget);
  });

  testWidgets('one tap records the start, saves, plans and can be undone', (
    tester,
  ) async {
    await open(tester, regular);
    await tap(tester, 'Me llegó hoy');
    expect(find.text('día 1'), findsOneWidget);
    expect(store.saved!.periods.last.start, today);
    expect(scheduler.planned.any((r) => r.id == 5), isTrue);
    await tap(tester, 'Deshacer');
    expect(find.text('4 días'), findsOneWidget);
    expect(store.saved!.periods, hasLength(5));
  });

  testWidgets('one tap records the end', (tester) async {
    final start = today.plusDays(-3);
    await open(tester, regular.addPeriod(start, today: today));
    expect(find.text('día 4'), findsOneWidget);
    await tap(tester, 'Hoy es el último día');
    expect(store.saved!.periods.last.end, today);
    expect(find.text('Me llegó hoy'), findsNothing);
  });

  testWidgets('another day can be picked for the start', (tester) async {
    await open(tester, regular);
    await tap(tester, 'Fue otro día');
    await tap(tester, '27');
    expect(store.saved!.periods.last.start, parseDay('2026-12-27'));
  });

  testWidgets('a failed save is said', (tester) async {
    store.fail = true;
    await open(tester, regular);
    await tap(tester, 'Me llegó hoy');
    expect(find.textContaining('No se pudo guardar'), findsOneWidget);
  });

  testWidgets('a double gap asks about a missing period', (tester) async {
    final journal = regular.removePeriod(regular.periods[2]);
    await open(tester, journal);
    expect(find.text('¿Faltó anotar un período?'), findsOneWidget);
    await tap(tester, 'Fue así');
    expect(find.text('¿Faltó anotar un período?'), findsNothing);
    expect(store.saved!.confirmedLong, {parseDay('2026-11-07')});
  });

  testWidgets('the day log is saved and shown again', (tester) async {
    await open(tester, regular);
    await tap(tester, '¿Cómo te sientes hoy?');
    await tap(tester, 'Cólicos');
    await tap(tester, 'Sensible');
    await tap(tester, 'Guardar');
    expect(find.text('Cólicos · Sensible'), findsOneWidget);
    expect(store.saved!.entries.keys, [today]);
  });

  testWidgets('the calendar moves the start of a period', (tester) async {
    await open(tester, regular);
    await tap(tester, 'Calendario');
    await tap(tester, '4');
    await tap(tester, 'El comienzo fue este día');
    final last = store.saved!.periods.last;
    expect(last.start, parseDay('2026-12-04'));
    expect(last.end, parseDay('2026-12-09'));
    expect(store.saved!.periods, hasLength(5));
  });

  testWidgets('the calendar deletes a period', (tester) async {
    await open(tester, regular);
    await tap(tester, 'Calendario');
    await tap(tester, '6');
    await tap(tester, 'Borrar este período');
    expect(store.saved!.periods, hasLength(4));
  });

  testWidgets('a palette changes the whole app and is saved', (tester) async {
    await open(tester, regular);
    await tester.tap(find.byTooltip('Cambiar colores'));
    await tester.pumpAndSettle();
    await tap(tester, 'Menta');
    await tap(tester, 'Listo');
    final context = tester.element(find.text('4 días'));
    expect(context.colors.id, 'menta');
    expect(Theme.of(context).scaffoldBackgroundColor, const Color(0xFFF0FAF6));
    expect(store.saved!.settings.palette, 'menta');
  });

  testWidgets('the welcome records dates and asks for permission', (
    tester,
  ) async {
    scheduler.allowed = false;
    await open(tester, const Journal());
    expect(find.text('Hola, soy Marea'), findsOneWidget);
    await tap(tester, 'Continuar');
    await tap(tester, '5');
    expect(find.text('1 fecha'), findsOneWidget);
    await tap(tester, 'Continuar');
    await tap(tester, 'Empezar');
    expect(find.text('4 días'), findsOneWidget);
    expect(store.saved!.settings.onboarded, isTrue);
    expect(store.saved!.settings.notify, isFalse);
  });

  testWidgets('locked until the phone says yes', (tester) async {
    privacy.opens = false;
    await open(tester, regular.copyWith(settings: ready.copyWith(lock: true)));
    expect(find.text('Marea está bloqueada'), findsOneWidget);
    expect(find.text('Me llegó hoy').hitTestable(), findsNothing);
    privacy.opens = true;
    await tap(tester, 'Desbloquear');
    expect(find.text('Marea está bloqueada'), findsNothing);
    expect(find.text('Me llegó hoy').hitTestable(), findsOneWidget);
  });

  testWidgets('the lock needs one on the phone and hides the app', (
    tester,
  ) async {
    privacy.available = false;
    await open(tester, regular);
    await tap(tester, 'Ajustes');
    await tap(tester, 'Bloquear Marea');
    expect(find.textContaining('Primero pon un PIN'), findsOneWidget);
    expect(model.settings.lock, isFalse);
    privacy.available = true;
    await tap(tester, 'Bloquear Marea');
    expect(store.saved!.settings.lock, isTrue);
    expect(privacy.secure, isTrue);
  });

  testWidgets('erasing asks first and forgets everything', (tester) async {
    await open(tester, regular);
    await tap(tester, 'Ajustes');
    await tap(tester, 'Borrar todos mis datos');
    await tap(tester, 'Cancelar');
    expect(model.journal.periods, hasLength(5));
    await tap(tester, 'Borrar todos mis datos');
    await tap(tester, 'Borrar todo');
    expect(find.text('Hola, soy Marea'), findsOneWidget);
    expect(store.saved!.periods, isEmpty);
    expect(scheduler.planned, isEmpty);
  });

  testWidgets('every page fits a small phone with large text', (tester) async {
    for (final journal in [regular, const Journal(settings: ready)]) {
      await open(tester, journal, textScale: 1.8, size: const Size(320, 600));
      for (final page in ['Calendario', 'Patrones', 'Ajustes', 'Hoy']) {
        await tester.tap(find.text(page).last);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: page);
      }
      await tester.pumpWidget(const SizedBox());
    }
  });

  test('text is readable in every palette', () {
    double contrast(Color a, Color b) {
      final x = a.computeLuminance(), y = b.computeLuminance();
      return ((x > y ? x : y) + 0.05) / ((x > y ? y : x) + 0.05);
    }

    for (final p in Palette.all) {
      for (final (text, back) in [
        (p.ink, p.background),
        (p.ink, p.soft),
        (p.muted, p.background),
        (p.muted, p.surface),
        (p.onMain, p.main),
        (p.deep, p.surface),
        (p.deep, p.soft),
        (Palette.onPeriod, p.period),
      ]) {
        expect(
          contrast(text, back),
          greaterThan(4.5),
          reason: '$p $text $back',
        );
      }
    }
  });
}
