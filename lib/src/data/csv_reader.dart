/// Потокове читання книг із файлу CSV.
library;

import 'dart:convert';
import 'dart:io';

import '../model/book.dart';

/// Початок рядка-коментаря у файлі CSV.
const String commentPrefix = '#';

/// Результат розбору одного рядка файлу з його номером.
typedef CsvRow = ({int line, Book? book, String? error});

/// Читає файл [path] рядок за рядком, не завантажуючи його цілком.
///
/// Порожні рядки й коментарі пропускаються.
Stream<CsvRow> readBooks(String path) async* {
  final lines = File(path)
      .openRead()
      .transform(utf8.decoder)
      .transform(const LineSplitter());
  var number = 0;
  await for (final line in lines) {
    number++;
    if (line.trim().isEmpty || line.startsWith(commentPrefix)) continue;
    final (:book, :error) = Book.tryParse(line);
    yield (line: number, book: book, error: error);
  }
}
