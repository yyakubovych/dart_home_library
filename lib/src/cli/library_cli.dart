/// Консольний інтерфейс бібліотеки на пакеті `args`.
library;

import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:http/http.dart' as http;

import '../data/book_store.dart';
import '../data/csv_reader.dart';
import '../model/analytics.dart';
import '../model/book.dart';
import '../model/book_query.dart';
import '../model/extensions.dart';
import '../model/genre.dart';
import '../model/validation.dart';
import '../net/open_library_client.dart';

/// Успішне завершення.
const int exitOk = 0;

/// Неправильні аргументи.
const int exitUsage = 64;

/// Пошкоджені дані у файлі або відповіді сервера.
const int exitData = 65;

/// Зовнішній сервіс недоступний.
const int exitUnavailable = 69;

/// Помилка читання чи запису файлу.
const int exitIo = 74;

/// Зовнішній сервіс відповів кодом помилки.
const int exitProtocol = 76;

/// Каталог даних за замовчуванням.
const String defaultDataDirectory = 'data';

/// Найбільша кількість результатів пошуку за один запит.
const int maxSearchLimit = 100;

/// Виконує команду [arguments] і повертає код завершення.
///
/// Результати йдуть в [out], помилки – в [err]. Функція [newClient] створює
/// HTTP-клієнта; у тестах її замінюють.
Future<int> runLibraryCli(
  List<String> arguments, {
  required StringSink out,
  required StringSink err,
  http.Client Function() newClient = http.Client.new,
}) async {
  final runner = _LibraryRunner(out)
    ..addCommand(_ImportCommand(out, err))
    ..addCommand(_ListCommand(out))
    ..addCommand(_StatsCommand(out))
    ..addCommand(_FetchCommand(out, err, newClient));
  try {
    return await runner.run(arguments) ?? exitOk;
  } on UsageException catch (error) {
    err.writeln('Помилка: ${error.message}\n\n${error.usage}');
    return exitUsage;
  } on LibraryApiException catch (error) {
    err.writeln('Open Library: $error');
    return switch (error) {
      NoConnection() => exitUnavailable,
      BadStatus() => exitProtocol,
      BadBody() => exitData,
    };
  } on FileSystemException catch (error) {
    err.writeln('Файл «${error.path}»: ${error.message}');
    return exitIo;
  } on FormatException catch (error) {
    err.writeln('Пошкоджені дані: ${error.message}');
    return exitData;
  }
}

class _LibraryRunner extends CommandRunner<int> {
  _LibraryRunner(this._out)
    : super('home_library', 'Облік книг домашньої бібліотеки.') {
    argParser.addOption(
      'data',
      abbr: 'd',
      defaultsTo: defaultDataDirectory,
      help: 'Каталог із файлом $libraryFileName.',
    );
  }

  final StringSink _out;

  @override
  void printUsage() => _out.writeln(usage);
}

abstract class _LibraryCommand extends Command<int> {
  _LibraryCommand(this.out);

  final StringSink out;

  BookStore get store =>
      JsonBookStore(globalResults?.option('data') ?? defaultDataDirectory);

  /// Єдиний позиційний аргумент команди.
  String get singleArgument => switch (argResults?.rest) {
    [final value] => value,
    _ => usageException('потрібен рівно один аргумент'),
  };

  void addGenreOption() => argParser.addOption(
    'genre',
    abbr: 'g',
    allowed: Genre.values.map((genre) => genre.name),
    help: 'Лише книги цього жанру.',
  );

  Genre? get genre => switch (argResults?.option('genre')) {
    final name? => Genre.fromName(name),
    null => null,
  };

  @override
  void printUsage() => out.writeln(usage);
}

class _ImportCommand extends _LibraryCommand {
  _ImportCommand(super.out, this._err);

  final StringSink _err;

  @override
  String get name => 'import';

  @override
  String get description => 'Додати книги з файлу CSV.';

  @override
  String get invocation => 'home_library import <файл.csv>';

  @override
  Future<int> run() async {
    final today = DateTime.now().toUtc();
    final books = <Book>[];
    var rejected = 0;
    await for (final (:line, :book, :error) in readBooks(singleArgument)) {
      final problems = book == null
          ? ['$error']
          : validateBook(book, today: today);
      if (book != null && problems.isEmpty) {
        books.add(book);
      } else {
        rejected++;
        _err.writeln('Рядок $line пропущено: ${problems.join('; ')}');
      }
    }
    final added = await store.addNew(books);
    out.writeln(
      'Додано: $added, уже були: ${books.length - added}, '
      'пропущено: $rejected',
    );
    return exitOk;
  }
}

class _ListCommand extends _LibraryCommand {
  _ListCommand(super.out) {
    addGenreOption();
    argParser
      ..addOption(
        'status',
        abbr: 's',
        allowed: StatusFilter.values.map((status) => status.name),
        help: 'Лише книги в цьому стані.',
      )
      ..addOption('author', abbr: 'a', help: 'Частина імені автора.')
      ..addOption(
        'sort',
        allowed: ['year', 'pages'],
        defaultsTo: 'year',
        help: 'Поле сортування.',
      )
      ..addFlag('desc', negatable: false, help: 'Від більшого до меншого.');
  }

  @override
  String get name => 'list';

  @override
  String get description => 'Показати книги з фільтрами й сортуванням.';

  @override
  Future<int> run() async {
    final status = argResults?.option('status');
    final query = BookQuery(
      genre: genre,
      status: status == null ? null : StatusFilter.values.byName(status),
      author: argResults?.option('author'),
    );
    final descending = argResults?.flag('desc') ?? false;
    final found = query.apply(await store.loadAll());
    final sorted = argResults?.option('sort') == 'pages'
        ? sortedByPages(found, descending: descending)
        : sortedByYear(found, descending: descending);
    for (final book in sorted) {
      out.writeln(
        '${book.isbn} | ${book.author} | ${book.longCaption} | '
        '${book.status.label}',
      );
    }
    out.writeln('Знайдено книг: ${sorted.length}');
    return exitOk;
  }
}

class _StatsCommand extends _LibraryCommand {
  _StatsCommand(super.out);

  @override
  String get name => 'stats';

  @override
  String get description => 'Показати підсумки та прогрес за жанрами.';

  @override
  Future<int> run() async {
    final books = await store.loadAll();
    final (:pages, :pagesRead, :finished) = books.totals;
    out
      ..writeln('Книг: ${books.length}, дочитано: $finished')
      ..writeln('Прочитано сторінок: $pagesRead із $pages');
    progressByGenre(
      books,
    ).forEach((genre, percent) => out.writeln('  ${genre.title}: $percent%'));
    return exitOk;
  }
}

class _FetchCommand extends _LibraryCommand {
  _FetchCommand(super.out, this._err, this._newClient) {
    addGenreOption();
    argParser
      ..addOption(
        'limit',
        abbr: 'l',
        defaultsTo: '10',
        help: 'Скільки результатів запитати (1–$maxSearchLimit).',
      )
      ..addOption('base-url', defaultsTo: openLibraryUrl, help: 'Адреса API.');
  }

  final StringSink _err;
  final http.Client Function() _newClient;

  @override
  String get name => 'fetch';

  @override
  String get description => 'Знайти книги в Open Library і додати їх.';

  @override
  String get invocation => 'home_library fetch <запит>';

  @override
  Future<int> run() async {
    final limit = int.tryParse(argResults?.option('limit') ?? '');
    if (limit == null || limit < 1 || limit > maxSearchLimit) {
      usageException('--limit має бути числом від 1 до $maxSearchLimit');
    }
    final query = singleArgument;
    final client = _newClient();
    final List<Book> found;
    try {
      found = await OpenLibraryClient(
        client,
        baseUrl: argResults?.option('base-url') ?? openLibraryUrl,
      ).search(query, limit: limit);
    } finally {
      client.close();
    }
    final (:valid, :problems) = validateAll(
      BookQuery(genre: genre).apply(found),
      today: DateTime.now().toUtc(),
    );
    problems.map((problem) => 'Пропущено: $problem').forEach(_err.writeln);
    final added = await store.addNew(valid);
    out.writeln('Придатних книг: ${valid.length}, додано нових: $added');
    return exitOk;
  }
}
