import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:marea/data/dose_inbox.dart';
import 'package:marea/data/journal_store.dart';
import 'package:marea/domain/day.dart';
import 'package:marea/domain/journal.dart' hide Flow;
import 'package:marea/domain/medicine.dart';
import 'package:marea/domain/reminders.dart';
import 'package:marea/domain/supplies.dart';
import 'package:marea/services/home_widget.dart';
import 'package:marea/services/notifications.dart';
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
  Future<void> replaceAll(
    List<Reminder> reminders, {
    required int accent,
  }) async {
    planned = reminders;
    this.accent = accent;
  }

  int? accent;

  final dismissed = <int>[];
  Set<Obstacle> found = {};
  final removed = <Obstacle>[];

  @override
  Future<void> dismiss(int id) async => dismissed.add(id);
  @override
  Future<Set<Obstacle>> obstacles() async => found;
  @override
  Future<void> remove(Obstacle obstacle) async => removed.add(obstacle);
}

class FakeWidget implements HomeWidget {
  Journal? shown;
  bool added = true;

  @override
  Future<void> update(Journal journal, DateTime today) async => shown = journal;
  @override
  Future<bool> add() async => added;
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

final start = DateTime(2026, 12, 29, 12);
var now = start;
final today = dayOf(start);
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
  late AppModel model;
  late FakeWidget homeWidget;

  setUp(() {
    store = FakeStore();
    scheduler = FakeScheduler();
    homeWidget = FakeWidget();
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
      homeWidget: homeWidget,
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

  Future<void> settings(WidgetTester tester) async {
    await tester.ensureVisible(find.byTooltip('Ajustes'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Ajustes'));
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
    await settings(tester);
    await tap(tester, 'Menta');
    await tester.tap(find.byTooltip('Atrás'));
    await tester.pumpAndSettle();
    final context = tester.element(find.text('4 días'));
    expect(context.colors.id, 'menta');
    expect(Theme.of(context).scaffoldBackgroundColor, const Color(0xFFF0FAF6));
    expect(store.saved!.settings.palette, 'menta');
    expect(scheduler.accent, Palette.byId('menta').deep.toARGB32());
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

  testWidgets('coming back another day updates the count', (tester) async {
    await open(tester, regular);
    now = DateTime(2026, 12, 31, 8);
    addTearDown(() => now = start);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(find.text('2 días'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  group('medicines', () {
    final amoxicillin = Medicine(
      id: 1,
      name: 'Amoxicilina',
      amount: '1 cápsula',
      everyHours: 8,
      start: DateTime(2026, 12, 29, 8),
      days: 7,
    );

    testWidgets('a treatment every 8 hours is added and planned', (
      tester,
    ) async {
      await open(tester, regular);
      await tap(tester, 'Pastillas');
      await tap(tester, 'Agregar');
      await tap(tester, 'Guardar');
      expect(find.text('Escribe cómo se llama.'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, 'Amoxicilina');
      await tap(tester, 'Cada ciertas horas');
      await tap(tester, '8 h');
      await tap(tester, 'Dura unos días');
      await tap(tester, 'Guardar');
      final saved = store.saved!.medicines.single;
      expect(saved.schedule, 'Cada 8 horas, durante 7 días');
      expect(saved.start, DateTime(2026, 12, 29, 13));
      expect(saved.showName, isFalse);
      expect(scheduler.planned.where((r) => r.dose != null), hasLength(21));
      expect(find.text('Próxima: hoy, 1:00 p. m.'), findsOneWidget);
    });

    testWidgets('a dose is ticked from home and its reminder goes', (
      tester,
    ) async {
      await open(tester, regular.withMedicine(amoxicillin));
      expect(find.text('8:00 a. m. · Sin marcar'), findsOneWidget);
      await tester.ensureVisible(find.byType(Checkbox).first);
      await tester.tap(find.byType(Checkbox).first);
      await tester.pumpAndSettle();
      final at = DateTime(2026, 12, 29, 8);
      expect(store.saved!.isTaken(1, at), isTrue);
      expect(scheduler.dismissed, [doseReminderId(1, at)]);
      expect(find.text('8:00 a. m. · Sin marcar'), findsNothing);
    });

    testWidgets('one added late at night can still be taken tonight', (
      tester,
    ) async {
      now = DateTime(2026, 12, 29, 23, 10);
      addTearDown(() => now = start);
      await open(tester, regular);
      await tap(tester, 'Pastillas');
      await tap(tester, 'Agregar');
      await tester.enterText(find.byType(TextField).first, 'X');
      await tap(tester, 'Guardar');
      expect(dayOf(store.saved!.medicines.single.start!), today);
    });

    group('ticked from the notification', () {
      late Directory dir;
      late DoseInbox inbox;
      final at = DateTime(2026, 12, 29, 8);

      setUp(() async {
        dir = await Directory.systemTemp.createTemp('marea');
        inbox = DoseInbox('${dir.path}/doses.log')..add((medicine: 1, at: at));
      });
      tearDown(() => dir.delete(recursive: true));

      AppModel read({bool damaged = false, Journal? journal}) => AppModel(
        store: store,
        scheduler: scheduler,
        inbox: inbox,
        journal: journal ?? regular.withMedicine(amoxicillin),
        damaged: damaged,
        clock: () => now,
      );

      test('is saved', () async {
        await read().readInbox();
        expect(store.saved!.isTaken(1, at), isTrue);
      });

      test('waits when it could not be saved', () async {
        store.fail = true;
        await read().readInbox();
        store.fail = false;
        await read().readInbox();
        expect(store.saved!.isTaken(1, at), isTrue);
      });

      test('saves nothing over damaged data or for a deleted one', () async {
        await read(damaged: true).readInbox();
        expect(store.saved, isNull);
        await read(journal: regular).readInbox();
        expect(store.saved, isNull);
      });
    });

    testWidgets('home shows one line, however many are late', (tester) async {
      now = DateTime(2026, 12, 29, 20);
      addTearDown(() => now = start);
      await open(tester, regular.withMedicine(amoxicillin));
      expect(find.byType(Checkbox), findsNothing);
      await tap(tester, '2 dosis sin marcar');
      expect(find.byType(Checkbox), findsNWidgets(2));
    });

    testWidgets('it can be changed, deleted and brought back', (tester) async {
      await open(tester, regular.withMedicine(amoxicillin));
      await tap(tester, 'Pastillas');
      await tap(tester, 'Amoxicilina');
      await tap(tester, '12 h');
      await tap(tester, 'Guardar');
      expect(store.saved!.medicines.single.everyHours, 12);
      expect(store.saved!.medicines.single.start, amoxicillin.start);
      await tap(tester, 'Amoxicilina');
      await tap(tester, 'Borrar');
      expect(store.saved!.medicines, isEmpty);
      await tap(tester, 'Deshacer');
      expect(store.saved!.medicines, hasLength(1));
    });

    testWidgets('says what would delay the reminders', (tester) async {
      scheduler.found = {Obstacle.battery};
      await open(tester, regular.withMedicine(amoxicillin));
      await tap(tester, 'Pastillas');
      await tap(tester, 'Permitir');
      expect(scheduler.removed, [Obstacle.battery]);
    });

    testWidgets('the form fits a small phone with large text', (tester) async {
      await open(
        tester,
        regular.withMedicine(amoxicillin),
        textScale: 1.8,
        size: const Size(320, 600),
      );
      await tap(tester, 'Pastillas');
      await tap(tester, 'Amoxicilina');
      await tap(tester, 'A una hora fija');
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('the home screen widget follows every change', (tester) async {
    await open(tester, regular);
    await tap(tester, 'Me llegó hoy');
    expect(homeWidget.shown!.periods.last.start, today);
    await settings(tester);
    homeWidget.added = false;
    await tap(tester, 'Agregar a la pantalla de inicio');
    expect(find.textContaining('toca Widgets y busca Marea'), findsOneWidget);
  });

  group('optional things', () {
    const all = Settings(
      onboarded: true,
      night: true,
      tips: true,
      intimacy: true,
      symptomNotice: true,
    );

    testWidgets('are off, and home stays as it was', (tester) async {
      await open(tester, regular);
      expect(find.byIcon(Icons.spa_outlined), findsNothing);
      expect(find.textContaining('toallas'), findsNothing);
      await tap(tester, '¿Cómo te sientes hoy?');
      expect(find.text('Relaciones', skipOffstage: false), findsNothing);
    });

    testWidgets('the night darkens the app at its hour and gives it back', (
      tester,
    ) async {
      now = DateTime(2026, 12, 29, 21);
      addTearDown(() => now = start);
      await open(tester, regular.copyWith(settings: all));
      Palette colors() => tester.element(find.text('4 días')).colors;
      expect(colors().id, 'noche');
      expect(model.settings.palette, 'cielo');
      now = DateTime(2026, 12, 30, 7);
      await tester.pump(const Duration(hours: 1));
      await tester.pumpAndSettle();
      expect(tester.element(find.text('3 días')).colors.id, 'cielo');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('the hours are chosen in Ajustes', (tester) async {
      await open(tester, regular);
      await settings(tester);
      await tap(tester, 'Oscurecer de noche');
      await tap(tester, 'Desde');
      await tester.scrollUntilVisible(
        find.text('10:00 p. m.'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('10:00 p. m.'));
      await tester.pumpAndSettle();
      expect(store.saved!.settings.night, isTrue);
      expect(store.saved!.settings.nightFrom, 22);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('pads are counted, and home says when few are left', (
      tester,
    ) async {
      await open(tester, regular);
      await settings(tester);
      await tap(tester, 'Contar toallas y tampones');
      await tap(tester, '+8');
      await tap(tester, 'Guardar');
      final saved = store.saved!.supplies!;
      expect((saved.count, saved.since, saved.perDay), (8, today, 4));
      await tester.tap(find.byTooltip('Atrás'));
      await tester.pumpAndSettle();
      expect(find.text('Unas 8'), findsOneWidget);
      await tap(tester, 'Quedan pocas toallas o tampones');
      await tap(tester, '+16');
      await tap(tester, 'Guardar');
      expect(store.saved!.supplies!.count, 24);
      expect(find.text('Quedan pocas toallas o tampones'), findsNothing);
      await settings(tester);
      await tap(tester, 'Contar toallas y tampones');
      expect(store.saved!.supplies, isNull);
    });

    testWidgets('sex is noted, and home never shows it', (tester) async {
      await open(
        tester,
        regular.copyWith(settings: ready.copyWith(intimacy: true)),
      );
      await tap(tester, '¿Cómo te sientes hoy?');
      await tap(tester, 'Con protección');
      await tap(tester, 'Guardar');
      expect(store.saved!.entries[today]!.intimacy, Intimacy.protected);
      expect(find.textContaining('protección'), findsNothing);
      await tap(tester, 'Calendario');
      await tap(tester, '29');
      expect(find.text('Relaciones con protección'), findsOneWidget);
    });

    testWidgets('a tip names its source', (tester) async {
      await open(
        tester,
        regular.copyWith(settings: ready.copyWith(tips: true)),
      );
      expect(find.byIcon(Icons.spa_outlined), findsOneWidget);
      expect(
        find.textContaining(RegExp('MedlinePlus|NHS|FDA')),
        findsOneWidget,
      );
    });

    testWidgets('blocked notifications are said in Ajustes', (tester) async {
      scheduler.found = {Obstacle.notifications, Obstacle.battery};
      await open(tester, regular);
      await settings(tester);
      await tap(tester, 'Activar avisos');
      expect(scheduler.removed, [Obstacle.notifications]);
    });

    testWidgets('all together fit a small phone with large text', (
      tester,
    ) async {
      final full = regular
          .copyWith(settings: all.copyWith(night: false))
          .withSupplies(Supplies(count: 3, since: today, perDay: 4))
          .withMedicine(const Medicine(id: 1, name: 'Hierro', times: [1260]));
      await open(tester, full, textScale: 1.8, size: const Size(320, 600));
      expect(tester.takeException(), isNull);
      await settings(tester);
      await tester.drag(find.byType(ListView), const Offset(0, -3000));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tap(tester, 'Te quedan');
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('erasing asks first and forgets everything', (tester) async {
    await open(tester, regular);
    await settings(tester);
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
      for (final page in ['Calendario', 'Pastillas', 'Patrones', 'Hoy']) {
        await tester.tap(find.text(page).last);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: page);
      }
      await settings(tester);
      expect(tester.takeException(), isNull, reason: 'Ajustes');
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
