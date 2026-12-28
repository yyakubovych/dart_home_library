import 'dart:convert';
import 'dart:io';

import 'package:home_library/home_library.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  final books = parseAll(sampleLines).books.take(4).toList();
  late Directory directory;
  late JsonBookStore store;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('home_library_test');
    store = JsonBookStore(directory.path);
  });

  tearDown(() => directory.delete(recursive: true));

  group('JSON книги', () {
    test('toJson і fromJson взаємно обернені', () {
      for (final book in books) {
        final Object? json = jsonDecode(jsonEncode(book.toJson()));
        expect(Book.fromJson(json as Map<String, Object?>), book);
      }
    });

    test('неправильний тип поля дає FormatException', () {
      final json = {...books.first.toJson(), 'pages': '112'};
      expect(
        () => Book.fromJson(json),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('pages'),
          ),
        ),
      );
    });

    test('невідомий жанр і неіснуюча дата відхиляються', () {
      final json = books.first.toJson();
      expect(
        () => Book.fromJson({...json, 'genre': 'opera'}),
        throwsFormatException,
      );
      expect(
        () => Book.fromJson({...json, 'finishedOn': '2026-02-30'}),
        throwsFormatException,
      );
    });
  });

  group('JsonBookStore', () {
    test('без файлу повертає порожній список', () async {
      expect(await store.loadAll(), isEmpty);
    });

    test('зберігає книги та не дублює наявні', () async {
      expect(await store.addNew(books), 4);
      expect(await store.addNew(books), 0);
      expect(await JsonBookStore(directory.path).loadAll(), books);
      expect(await store.findById(books[1].id), books[1]);
    });

    test('одночасні записи не гублять книг', () async {
      await Future.wait(books.map((book) => store.addNew([book])));
      expect(await store.loadAll(), hasLength(4));
    });

    test('пошкоджений файл дає FormatException', () async {
      await File(store.path).writeAsString('{"books": 1}');
      await expectLater(store.loadAll(), throwsFormatException);
    });
  });

  test('readBooks читає великий файл потоком і нумерує рядки', () async {
    const copies = 20000;
    final path = p.join(directory.path, 'big.csv');
    final sink = File(path).openWrite()..writeln('# коментар');
    for (var i = 0; i < copies; i++) {
      sink.writeln(sampleLines.first);
    }
    sink.writeln('пошкоджений рядок');
    await sink.close();

    final first = await readBooks(path).first;
    expect(first.line, 2);
    final failures = readBooks(path).where((row) => row.book == null);
    expect((await failures.single).line, copies + 2);
  });
}
