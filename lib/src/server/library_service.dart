/// HTTP-сервіс бібліотеки на пакетах `shelf` і `shelf_router`.
library;

import 'dart:convert';
import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import '../data/book_store.dart';
import '../model/book.dart';
import '../model/book_query.dart';
import '../model/genre.dart';
import '../model/validation.dart';

/// Заголовки всіх відповідей сервісу.
const Map<String, String> jsonHeaders = {
  HttpHeaders.contentTypeHeader: 'application/json; charset=utf-8',
};

/// Збирає обробник сервісу: журнал, перехоплення збоїв і маршрути.
///
/// Рядки журналу отримує [log]. Функція [now] визначає поточну дату.
Handler buildLibraryHandler(
  BookStore store, {
  required void Function(String line) log,
  DateTime Function() now = DateTime.now,
}) => const Pipeline()
    .addMiddleware(logTo(log))
    .addMiddleware(storageFailures(log))
    .addHandler(buildRouter(store, now: now).call);

/// Оголошує маршрути `/items` і `/items/<id>`.
Router buildRouter(BookStore store, {DateTime Function() now = DateTime.now}) =>
    Router(
        notFoundHandler: (_) =>
            _error(HttpStatus.notFound, 'маршрут не знайдено'),
      )
      ..get('/items', (Request request) => _list(store, request))
      ..get('/items/<id>', (Request _, String id) => _single(store, id))
      ..post('/items', (Request request) => _create(store, request, now()));

/// Журналює метод, шлях, код відповіді й тривалість кожного запиту.
Middleware logTo(void Function(String line) log) =>
    (inner) => (request) async {
      final stopwatch = Stopwatch()..start();
      final response = await inner(request);
      log(
        '${request.method} ${request.requestedUri.path} → '
        '${response.statusCode}, ${stopwatch.elapsedMilliseconds} мс',
      );
      return response;
    };

/// Перетворює збої сховища на відповідь 500 без подробиць для клієнта.
Middleware storageFailures(void Function(String line) log) =>
    (inner) => (request) async {
      try {
        return await inner(request);
      } on FileSystemException catch (error) {
        log('збій сховища: $error');
      } on FormatException catch (error) {
        log('пошкоджене сховище: ${error.message}');
      }
      return _error(HttpStatus.internalServerError, 'сховище недоступне');
    };

Future<Response> _list(BookStore store, Request request) async {
  final parameters = request.url.queryParameters;
  final genreName = parameters['genre'];
  final statusName = parameters['status'];
  final genre = genreName == null ? null : Genre.fromName(genreName);
  final status = StatusFilter.values.asNameMap()[statusName];
  if (genreName != null && genre == null) {
    return _error(HttpStatus.badRequest, 'невідомий жанр «$genreName»');
  }
  if (statusName != null && status == null) {
    return _error(HttpStatus.badRequest, 'невідомий стан «$statusName»');
  }
  final query = BookQuery(
    genre: genre,
    status: status,
    author: parameters['author'],
  );
  final books = query.apply(await store.loadAll());
  return _json(HttpStatus.ok, books.map((book) => book.toJson()).toList());
}

Future<Response> _single(BookStore store, String id) async {
  final book = await store.findById(id);
  return book == null
      ? _error(HttpStatus.notFound, 'книги $id немає')
      : _json(HttpStatus.ok, book.toJson());
}

Future<Response> _create(BookStore store, Request request, DateTime now) async {
  final Book book;
  try {
    final Object? json = jsonDecode(await request.readAsString());
    if (json is! Map<String, Object?>) {
      return _error(HttpStatus.badRequest, 'тіло має бути об’єктом JSON');
    }
    book = Book.fromJson(json);
  } on FormatException catch (error) {
    return _error(HttpStatus.badRequest, 'некоректне тіло запиту', [
      error.message,
    ]);
  }
  final problems = validateBook(book, today: now.toUtc());
  if (problems.isNotEmpty) {
    return _error(HttpStatus.badRequest, 'недопустимі значення', problems);
  }
  if (await store.addNew([book]) == 0) {
    return _error(HttpStatus.conflict, 'книга ${book.isbn} уже є');
  }
  return _json(
    HttpStatus.created,
    book.toJson(),
    headers: {HttpHeaders.locationHeader: '/items/${book.isbn}'},
  );
}

Response _json(
  int status,
  Object? body, {
  Map<String, String> headers = const {},
}) => Response(
  status,
  body: jsonEncode(body),
  headers: {...jsonHeaders, ...headers},
);

Response _error(int status, String message, [List<String>? details]) =>
    _json(status, {'error': message, 'details': ?details});
