import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:marea/data/dose_inbox.dart';

void main() {
  final a = (medicine: 1, at: DateTime(2026, 12, 29, 8));
  final b = (medicine: 2, at: DateTime(2026, 12, 29, 16, 30));
  late Directory dir;
  late DoseInbox inbox;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('marea');
    inbox = DoseInbox('${dir.path}/doses.log');
  });
  tearDown(() => dir.delete(recursive: true));

  Future<List<Dose>> take() async {
    final got = <Dose>[];
    await inbox.take((doses) async => got.addAll(doses));
    return got;
  }

  test('gives each dose once', () async {
    inbox
      ..add(a)
      ..add(b);
    expect(await take(), [a, b]);
    expect(await take(), isEmpty);
    expect(dir.listSync(), isEmpty);
  });

  test('a failed save gives them again, with the new ones', () async {
    inbox.add(a);
    await expectLater(
      inbox.take((_) async => throw const FileSystemException('full')),
      throwsA(isA<FileSystemException>()),
    );
    inbox.add(b);
    expect(await take(), [a, b]);
  });

  test('one ticked while the others are being saved is not lost', () async {
    inbox.add(a);
    final got = <Dose>[];
    await inbox.take((doses) async {
      got.addAll(doses);
      inbox.add(b);
    });
    expect(got, [a]);
    expect(await take(), [b]);
  });

  test('two readings at once give each dose once', () async {
    inbox.add(a);
    final both = await Future.wait([take(), take()]);
    expect(both.expand((d) => d), [a]);
  });

  test('a line cut in the middle is skipped', () async {
    inbox.add(a);
    File(inbox.path).writeAsStringSync('2 2026-12-', mode: FileMode.append);
    expect(await take(), [a]);
  });
}
