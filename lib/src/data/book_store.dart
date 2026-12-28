/// Сховища книг: у пам’яті та у файлі JSON.
library;

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../model/book.dart';
import 'repository.dart';

/// Ім’я файлу з книгами.
const String libraryFileName = 'library.json';

/// Доступ до книг, потрібний CLI та HTTP-сервісу.
abstract interface class BookStore {
  /// Завантажує всі книги.
  Future<List<Book>> loadAll();

  /// Повертає книгу за [isbn] або `null`.
  Future<Book?> findById(String isbn);

  /// Додає лише нові за ISBN книги з [books]; повертає їхню кількість.
  Future<int> addNew(Iterable<Book> books);
}

/// Сховище в пам’яті; у тестах замінює файл.
class MemoryBookStore implements BookStore {
  /// Створює сховище з книгами [books].
  MemoryBookStore([Iterable<Book> books = const []])
    : _books = Repository<Book>(books);

  final Repository<Book> _books;

  @override
  Future<List<Book>> loadAll() async => _books.all;

  @override
  Future<Book?> findById(String isbn) async => _books.findById(isbn);

  @override
  Future<int> addNew(Iterable<Book> books) async {
    final before = _books.length;
    books.where((book) => _books.findById(book.id) == null).forEach(_books.add);
    return _books.length - before;
  }
}

/// Сховище у файлі `library.json`.
class JsonBookStore implements BookStore {
  /// Створює сховище в каталозі [directory]; файл з’явиться після запису.
  JsonBookStore(String directory) : path = p.join(directory, libraryFileName);

  /// Повний шлях до файлу.
  final String path;

  Future<void> _lastWrite = Future.value();

  @override
  Future<List<Book>> loadAll() async {
    final file = File(path);
    if (!await file.exists()) return [];
    final Object? json = jsonDecode(await file.readAsString());
    if (json is! List<Object?>) {
      throw const FormatException('у файлі бібліотеки має бути масив книг');
    }
    return json.map((item) {
      if (item is Map<String, Object?>) return Book.fromJson(item);
      throw FormatException('книга має бути об’єктом JSON, отримано $item');
    }).toList();
  }

  @override
  Future<Book?> findById(String isbn) async =>
      Repository<Book>(await loadAll()).findById(isbn);

  /// Додає нові книги.
  ///
  /// Записи йдуть по черзі: два одночасні запити до сервісу інакше прочитали б
  /// той самий файл, і один із них загубив би книгу іншого.
  @override
  Future<int> addNew(Iterable<Book> books) {
    final result = _lastWrite.then((_) => _merge(books));
    _lastWrite = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<int> _merge(Iterable<Book> books) async {
    final store = MemoryBookStore(await loadAll());
    final added = await store.addNew(books);
    if (added > 0) await _write(await store.loadAll());
    return added;
  }

  Future<void> _write(List<Book> books) async {
    final text = const JsonEncoder.withIndent('  ')
        .convert(books.map((book) => book.toJson()).toList());
    await Directory(p.dirname(path)).create(recursive: true);
    // Перейменування не лишає напівзаписаного файлу в разі збою.
    final draft = File('$path.tmp');
    await draft.writeAsString(text, flush: true);
    await draft.rename(path);
  }
}
