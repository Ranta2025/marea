import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:marea/data/backup.dart';
import 'package:marea/data/journal_store.dart';
import 'package:marea/domain/journal.dart';

void main() {
  final today = DateTime.utc(2026, 12, 29);
  final one = const Journal().addPeriod(
    DateTime.utc(2026, 12, 5),
    today: today,
  );
  final two = one.addPeriod(DateTime.utc(2026, 11, 7), today: today);
  String text(Journal j) => jsonEncode(j.toJson());

  group('store', () {
    late Directory dir;
    setUp(() async => dir = await Directory.systemTemp.createTemp('marea'));
    tearDown(() => dir.delete(recursive: true));

    test('starts empty and gives back what was saved', () async {
      final first = await JournalStore(dir).load();
      expect(first.journal.periods, isEmpty);
      expect(first.damaged, isFalse);
      await JournalStore(dir).save(two);
      expect(text((await JournalStore(dir).load()).journal), text(two));
    });

    test('quick saves keep the last one', () async {
      final store = JournalStore(dir);
      await Future.wait([store.save(two), store.save(one)]);
      expect(text((await store.load()).journal), text(one));
    });

    test('a file with unreadable bytes also falls back', () async {
      final store = JournalStore(dir);
      await store.save(one);
      await store.save(two);
      File('${dir.path}/journal.json').writeAsBytesSync([0x7b, 0xff, 0xfe]);
      final loaded = await store.load();
      expect(loaded.damaged, isTrue);
      expect(text(loaded.journal), text(one));
    });

    test('a damaged file falls back to the previous copy, kept', () async {
      final store = JournalStore(dir);
      await store.save(one);
      await store.save(two);
      File('${dir.path}/journal.json').writeAsStringSync('{"version":');
      final loaded = await store.load();
      expect(loaded.damaged, isTrue);
      expect(text(loaded.journal), text(one));
      expect(
        dir.listSync().where((f) => f.path.contains('damaged')),
        hasLength(1),
      );
    });
  });

  group('backup', () {
    test('needs the same passphrase and hides the content', () async {
      final backup = await encryptBackup(two, 'mar azul');
      expect(backup, isNot(contains('2026-')));
      expect(text(await decryptBackup(backup, 'mar azul')), text(two));
      await expectLater(
        decryptBackup(backup, 'mar rojo'),
        throwsA(isA<BackupException>()),
      );
    });

    test('a short passphrase is rejected', () async {
      await expectLater(
        encryptBackup(one, '12345'),
        throwsA(isA<BackupException>()),
      );
    });

    test('two backups of the same data differ', () async {
      expect(
        await encryptBackup(one, 'mar azul'),
        isNot(await encryptBackup(one, 'mar azul')),
      );
    });

    test('other files are rejected', () async {
      for (final bad in ['', 'hola', '{}', '{"app":"marea","backup":1}']) {
        await expectLater(
          decryptBackup(bad, 'mar azul'),
          throwsA(
            isA<BackupException>().having(
              (e) => e.message,
              'message',
              'Ese archivo no es una copia de Marea.',
            ),
          ),
        );
      }
    });
  });
}
