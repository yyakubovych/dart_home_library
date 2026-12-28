/// Клієнт відкритого REST API Open Library.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../model/book.dart';
import '../model/extensions.dart';
import '../model/genre.dart';

/// Адреса сервісу; ключ доступу не потрібен.
const String openLibraryUrl = 'https://openlibrary.org/';

/// Найдовше очікування відповіді.
const Duration requestTimeout = Duration(seconds: 20);

const String _requestedFields =
    'title,author_name,first_publish_year,number_of_pages_median,isbn,subject';

/// Ознаки жанрів у темах Open Library, від вужчих до ширших.
const List<(String, Genre)> _subjectGenres = [
  ('science fiction', Genre.fantasy),
  ('fantasy', Genre.fantasy),
  ('detective', Genre.detective),
  ('mystery', Genre.detective),
  ('poetry', Genre.poetry),
  ('programming', Genre.programming),
  ('fiction', Genre.novel),
  ('history', Genre.history),
  ('science', Genre.science),
];

/// Відмова під час роботи із зовнішнім API.
sealed class LibraryApiException implements Exception {
  const LibraryApiException(this.message);

  /// Пояснення для користувача.
  final String message;

  @override
  String toString() => message;
}

/// Рівень 1: відповіді немає (мережа, TLS, тайм-аут).
final class NoConnection extends LibraryApiException {
  /// Створює відмову з поясненням причини.
  const NoConnection(super.message);
}

/// Рівень 2: сервер відповів кодом, відмінним від 2xx.
final class BadStatus extends LibraryApiException {
  /// Створює відмову для коду [code].
  const BadStatus(this.code) : super('сервер відповів кодом $code');

  /// Код відповіді.
  final int code;
}

/// Рівень 3: тіло відповіді не є очікуваним JSON.
final class BadBody extends LibraryApiException {
  /// Створює відмову з поясненням причини.
  const BadBody(super.message);
}

/// Шукає книги в Open Library.
///
/// Переданий `http.Client` закриває той, хто його створив.
class OpenLibraryClient {
  /// Створює клієнта для сервісу за адресою [baseUrl].
  OpenLibraryClient(this._client, {String baseUrl = openLibraryUrl})
    : _base = Uri.parse(baseUrl);

  final http.Client _client;
  final Uri _base;

  /// Повертає до [limit] книг за запитом [query].
  ///
  /// Видання без ISBN-13, автора, року, обсягу чи відомого жанру пропускаються.
  /// Відмови подаються підтипами [LibraryApiException].
  Future<List<Book>> search(String query, {required int limit}) async {
    final uri = _base
        .resolve('search.json')
        .replace(
          queryParameters: {
            'q': query,
            'limit': '$limit',
            'fields': _requestedFields,
          },
        );
    final response = await _get(uri);
    if (response.statusCode < HttpStatus.ok ||
        response.statusCode >= HttpStatus.multipleChoices) {
      throw BadStatus(response.statusCode);
    }
    final Object? json;
    try {
      json = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException catch (error) {
      throw BadBody('відповідь не є JSON: ${error.message}');
    }
    if (json case {'docs': final List<Object?> docs}) {
      return docs.map(_toBook).nonNulls.toList();
    }
    throw const BadBody('у відповіді немає списку docs');
  }

  Future<http.Response> _get(Uri uri) async {
    try {
      return await _client.get(uri).timeout(requestTimeout);
    } on http.ClientException catch (error) {
      throw NoConnection('немає з’єднання: ${error.message}');
    } on IOException catch (error) {
      throw NoConnection('немає з’єднання: $error');
    } on TimeoutException {
      throw NoConnection('немає відповіді за ${requestTimeout.inSeconds} с');
    }
  }
}

Book? _toBook(Object? doc) {
  if (doc case {
    'title': final String title,
    'author_name': [final String author, ...],
    'first_publish_year': final int year,
    'number_of_pages_median': final int pages,
    'isbn': final List<Object?> isbns,
    'subject': final List<Object?> subjects,
  }) {
    final isbn = isbns
        .whereType<String>()
        .where((text) => text.length == isbnLength)
        .map((text) => '${text.substring(0, 3)}-${text.substring(3)}')
        .where((text) => text.isbnProblem == null)
        .firstOrNull;
    final genre = _genreOf(subjects);
    if (isbn == null || genre == null) return null;
    return Book(
      isbn: isbn,
      author: author,
      title: title,
      year: year,
      pages: pages,
      genre: genre,
    );
  }
  return null;
}

Genre? _genreOf(List<Object?> subjects) {
  final text = subjects.whereType<String>().join('|').toLowerCase();
  return _subjectGenres
      .where((entry) => text.contains(entry.$1))
      .firstOrNull
      ?.$2;
}
