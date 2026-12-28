/// Книга – основна сутність бібліотеки.
library;

import 'extensions.dart';
import 'genre.dart';
import 'publication.dart';
import 'reading_status.dart';

/// Результат розбору рядка: книга або опис помилки.
typedef ParseResult = ({Book? book, String? error});

typedef _Fields = ({
  String isbn,
  String author,
  String title,
  int year,
  int pages,
  Genre genre,
  int pagesRead,
  DateTime? finishedOn,
});

/// Роздільник полів у рядку CSV.
const String fieldSeparator = ';';

/// Кількість полів у рядку CSV.
const int fieldCount = 8;

/// Незмінна книга домашньої бібліотеки.
///
/// Значення полів перевіряє окрема функція `validateBook`.
// Лінт вимагає окремого опису конструктора, а первинний конструктор описано
// коментарем класу.
// ignore: public_member_api_docs
class const Book({
  /// ISBN-13 у вигляді `978-XXXXXXXXXX`.
  required final String isbn,

  /// Автор.
  required final String author,
  @override required final String title,
  @override required final int year,
  @override required final int pages,

  /// Жанр.
  required final Genre genre,

  /// Кількість прочитаних сторінок.
  final int pagesRead = 0,

  /// Дата прочитання або `null`, якщо книгу не дочитано.
  final DateTime? finishedOn,
}) extends Publication with Paged implements Identifiable {
  /// Розбирає рядок CSV; на пошкодженому рядку кидає [FormatException].
  Book.fromCsv(String line) : this._fromFields(_requireFields(line));

  Book._fromFields(_Fields fields)
    : this(
        isbn: fields.isbn,
        author: fields.author,
        title: fields.title,
        year: fields.year,
        pages: fields.pages,
        genre: fields.genre,
        pagesRead: fields.pagesRead,
        finishedOn: fields.finishedOn,
      );

  /// Розбирає [line], а для пошкодженого рядка повертає наявний [orElse].
  factory Book.fromCsvOr(String line, {Book orElse = Book.unknown}) =>
      tryParse(line).book ?? orElse;

  /// Створює книгу з об’єкта JSON.
  ///
  /// Кидає [FormatException], якщо поля немає або воно має інший тип.
  factory Book.fromJson(Map<String, Object?> json) {
    final genreName = _field<String>(json, 'genre');
    final dateText = _field<String?>(json, 'finishedOn');
    final finishedOn = dateText?.asDate;
    if (dateText != null && finishedOn == null) {
      throw FormatException('дати «$dateText» не існує');
    }
    return Book(
      isbn: _field<String>(json, 'isbn'),
      author: _field<String>(json, 'author'),
      title: _field<String>(json, 'title'),
      year: _field<int>(json, 'year'),
      pages: _field<int>(json, 'pages'),
      genre:
          Genre.fromName(genreName) ??
          (throw FormatException('невідомий жанр «$genreName»')),
      pagesRead: _field<int?>(json, 'pagesRead') ?? 0,
      finishedOn: finishedOn,
    );
  }

  /// Спільний константний екземпляр «невідома книга».
  static const Book unknown = Book(
    isbn: '978-0000000002',
    author: 'Невідомий автор',
    title: 'Без назви',
    year: 1450,
    pages: 1,
    genre: Genre.novel,
  );

  @override
  String get id => isbn;

  /// Поточний стан читання.
  ReadingStatus get status => ReadingStatus.of(
    pagesRead: pagesRead,
    pages: pages,
    finishedOn: finishedOn,
  );

  /// Розбирає [line] без винятків: повертає книгу або опис помилки.
  static ParseResult tryParse(String line) {
    final (:fields, :error) = _readFields(line);
    return (
      book: fields == null ? null : Book._fromFields(fields),
      error: error,
    );
  }

  /// Подає книгу об’єктом JSON; жанр записується ім’ям константи.
  Map<String, Object?> toJson() => {
    'isbn': isbn,
    'author': author,
    'title': title,
    'year': year,
    'pages': pages,
    'genre': genre.name,
    'pagesRead': pagesRead,
    'finishedOn': finishedOn?.isoDate,
  };

  @override
  bool operator ==(Object other) =>
      other is Book &&
      other.isbn == isbn &&
      other.author == author &&
      other.title == title &&
      other.year == year &&
      other.pages == pages &&
      other.genre == genre &&
      other.pagesRead == pagesRead &&
      other.finishedOn == finishedOn;

  @override
  int get hashCode => Object.hash(
    isbn,
    author,
    title,
    year,
    pages,
    genre,
    pagesRead,
    finishedOn,
  );

  @override
  String toString() => 'Book($isbn, $author, «$title», ${status.label})';
}

/// Розбирає всі рядки [lines]; помилки доповнює номером рядка.
({List<Book> books, List<String> errors}) parseAll(List<String> lines) {
  final results = lines.map(Book.tryParse).toList();
  return (
    books: results.map((result) => result.book).nonNulls.toList(),
    errors: results.indexed
        .where((entry) => entry.$2.error != null)
        .map((entry) => 'рядок ${entry.$1 + 1}: ${entry.$2.error}')
        .toList(),
  );
}

T _field<T>(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is T) return value;
  throw FormatException('поле «$key»: потрібен тип $T, отримано $value');
}

_Fields _requireFields(String line) {
  final (:fields, :error) = _readFields(line);
  if (fields == null) throw FormatException('$error', line);
  return fields;
}

({_Fields? fields, String? error}) _readFields(String line) {
  final cells = line.split(fieldSeparator).map((cell) => cell.trim()).toList();
  if (cells.length != fieldCount) {
    return _failure('полів ${cells.length} замість $fieldCount');
  }
  final [isbn, author, title, yearText, pagesText, genreText, readText, date] =
      cells;
  if ([isbn, author, title].any((cell) => cell.isEmpty)) {
    return _failure('порожнє обов’язкове поле');
  }
  final year = int.tryParse(yearText);
  if (year == null) return _failure('рік «$yearText» не є числом');
  final pages = int.tryParse(pagesText);
  if (pages == null) return _failure('обсяг «$pagesText» не є числом');
  final genre = Genre.fromTitle(genreText);
  if (genre == null) return _failure('невідомий жанр «$genreText»');
  final pagesRead = int.tryParse(readText);
  if (pagesRead == null) return _failure('прочитано «$readText» – не число');
  final finishedOn = date.asDate;
  if (date.isNotEmpty && finishedOn == null) {
    return _failure('дати «$date» не існує');
  }
  return (
    fields: (
      isbn: isbn,
      author: author,
      title: title,
      year: year,
      pages: pages,
      genre: genre,
      pagesRead: pagesRead,
      finishedOn: finishedOn,
    ),
    error: null,
  );
}

({_Fields? fields, String? error}) _failure(String message) =>
    (fields: null, error: message);
