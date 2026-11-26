import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:speakright/core/storage/document_store.dart';

void main() {
  late Directory tmp;
  setUp(() async => tmp = await Directory.systemTemp.createTemp('docs'));
  tearDown(() async => tmp.delete(recursive: true));

  test('save, read and delete the CV; empty means not set', () async {
    final store = DocumentStore(() async => tmp.path);
    expect(await store.read(UserDoc.cv), isNull);
    await store.write(UserDoc.cv, '  My CV text  ');
    expect(await store.read(UserDoc.cv), 'My CV text');
    expect(await store.read(UserDoc.jd), isNull); // separate file
    await store.delete(UserDoc.cv);
    expect(await store.read(UserDoc.cv), isNull);
    await store.write(UserDoc.jd, '   ');
    expect(await store.read(UserDoc.jd), isNull);
  });
}
