import 'dart:convert';

import 'package:home_library/home_library.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

/// Сховище, файл якого пошкоджено.
class _BrokenStore extends MemoryBookStore {
  @override
  Future<List<Book>> loadAll() async => throw const FormatException('збій');
}

void main() {
  final books = parseAll(sampleLines).books.take(8).toList();
  late List<String> journal;
  late Handler handler;

  setUp(() {
    journal = [];
    handler = buildLibraryHandler(
      MemoryBookStore(books),
      log: journal.add,
      now: () => referenceDate,
    );
  });

  Future<(int, Object?)> send(
    String path, {
    String method = 'GET',
    Object? body,
  }) async {
    final response = await handler(
      Request(method, Uri.parse('http://localhost$path'), body: body),
    );
    expect(response.headers['content-type'], 'application/json; charset=utf-8');
    final Object? json = jsonDecode(await response.readAsString());
    return (response.statusCode, json);
  }

  test('GET /items повертає всі книги', () async {
    final (status, json) = await send('/items');
    expect(status, 200);
    expect(json, hasLength(8));
  });

  test('GET /items поєднує фільтри', () async {
    final author = Uri.encodeQueryComponent('бредбері');
    final (_, json) = await send(
      '/items?genre=fantasy&status=unread&author=$author',
    );
    expect(json, [containsPair('title', 'Марсіанські хроніки')]);
  });

  test('GET /items з невідомим фільтром – 400', () async {
    expect((await send('/items?genre=opera')).$1, 400);
    expect((await send('/items?status=lost')).$1, 400);
  });

  test('GET /items/<id> повертає книгу або 404', () async {
    final (status, json) = await send('/items/${books.first.isbn}');
    expect(status, 200);
    expect(json, containsPair('author', 'Михайло Коцюбинський'));
    expect((await send('/items/978-0000000000')).$1, 404);
  });

  test('POST /items створює книгу, повтор – 409', () async {
    final body = jsonEncode(Book.unknown.toJson());
    final (status, json) = await send('/items', method: 'POST', body: body);
    expect(status, 201);
    expect(json, containsPair('isbn', Book.unknown.isbn));
    expect((await send('/items/${Book.unknown.isbn}')).$1, 200);
    expect((await send('/items', method: 'POST', body: body)).$1, 409);
  });

  test('POST /items з некоректним тілом – 400', () async {
    for (final body in ['не JSON', '[]', '{"isbn": 5}']) {
      expect((await send('/items', method: 'POST', body: body)).$1, 400);
    }
  });

  test('POST /items з недопустимим значенням пояснює причину', () async {
    final body = jsonEncode({...Book.unknown.toJson(), 'year': 3000});
    final (status, json) = await send('/items', method: 'POST', body: body);
    expect(status, 400);
    expect(json, containsPair('details', [contains('рік 3000')]));
  });

  test('невідомий маршрут – 404 у форматі JSON', () async {
    expect((await send('/authors')).$1, 404);
  });

  test('журнал містить метод, шлях і код', () async {
    await send('/items/978-0000000000');
    expect(journal.single, startsWith('GET /items/978-0000000000 → 404'));
  });

  test('збій сховища – 500 без подробиць', () async {
    handler = buildLibraryHandler(_BrokenStore(), log: journal.add);
    final (status, json) = await send('/items');
    expect(status, 500);
    expect(json, {'error': 'сховище недоступне'});
  });
}
