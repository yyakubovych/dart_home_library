/// Аналітика за книгами: групи, сортування, дати й замикання.
library;

import 'book.dart';
import 'extensions.dart';
import 'genre.dart';

/// Умова відбору книги.
typedef BookTest = bool Function(Book book);

/// Кількість днів, після якої прочитану книгу варто перечитати.
const int rereadAfterDays = 270;

/// Середній обсяг книги; для порожнього набору – нуль.
double averagePages(List<Book> books) =>
    books.isEmpty ? 0 : books.totals.pages / books.length;

/// Частка прочитаних сторінок за жанрами, у відсотках.
Map<Genre, int> progressByGenre(Iterable<Book> books) => books.byGenre.map((
  genre,
  group,
) {
  final (:pages, :pagesRead, finished: _) = group.totals;
  return MapEntry(genre, pages == 0 ? 0 : (pagesRead * 100 / pages).round());
});

/// Копія [books], упорядкована за роком видання.
List<Book> sortedByYear(Iterable<Book> books, {bool descending = false}) =>
    _sorted(books, (a, b) => a.year.compareTo(b.year), descending: descending);

/// Копія [books], упорядкована за кількістю сторінок.
List<Book> sortedByPages(Iterable<Book> books, {bool descending = false}) =>
    _sorted(
      books,
      (a, b) => a.pages.compareTo(b.pages),
      descending: descending,
    );

List<Book> _sorted(
  Iterable<Book> books,
  Comparator<Book> compare, {
  required bool descending,
}) => [...books]..sort(descending ? (a, b) => compare(b, a) : compare);

/// Скільки повних днів минуло від прочитання [book] до [today].
///
/// Повертає `null`, якщо книгу не дочитано.
int? daysSinceFinished(Book book, {required DateTime today}) {
  final finishedOn = book.finishedOn;
  return finishedOn == null ? null : today.difference(finishedOn).inDays;
}

/// Книги, прочитані раніше, ніж [after] тому.
List<Book> worthRereading(
  Iterable<Book> books, {
  required DateTime today,
  Duration after = const Duration(days: rereadAfterDays),
}) {
  final border = today.subtract(after);
  return books
      .where((book) => book.finishedOn?.isBefore(border) ?? false)
      .toList();
}

/// Створює умову «книгу написав [author]».
BookTest byAuthor(String author) =>
    (book) => book.author == author;

/// Створює накопичувач: кожен виклик додає число й повертає нову суму.
int Function(int value) makeRunningTotal() {
  var total = 0;
  return (value) => total += value;
}
