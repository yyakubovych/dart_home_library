/// Перевірка допустимих значень розібраних книг.
library;

import 'book.dart';
import 'extensions.dart';

/// Найраніший допустимий рік видання: початок європейського книгодрукування.
const int minYear = 1450;

/// Найменша кількість сторінок у книзі.
const int minPages = 1;

/// Найбільша кількість сторінок у книзі.
const int maxPages = 5000;

/// Повертає перелік порушень у [book]; порожній список – книга коректна.
List<String> validateBook(Book book, {required DateTime today}) {
  final finishedOn = book.finishedOn;
  return [
    ?book.isbn.isbnProblem,
    if (book.year < minYear || book.year > today.year)
      'рік ${book.year} поза межами $minYear–${today.year}',
    if (book.pages < minPages || book.pages > maxPages)
      'обсяг ${book.pages} поза межами $minPages–$maxPages',
    if (book.pagesRead < 0 || book.pagesRead > book.pages)
      'прочитано ${book.pagesRead} стор. із ${book.pages}',
    if (finishedOn != null && finishedOn.isAfter(today))
      'дата прочитання ${finishedOn.isoDate} ще не настала',
    if (finishedOn != null && book.pagesRead < book.pages)
      'є дата прочитання, але книгу не дочитано',
    if (finishedOn == null && book.pagesRead == book.pages)
      'книгу дочитано, але немає дати прочитання',
  ];
}

/// Ділить [books] на коректні та описи порушень.
({List<Book> valid, List<String> problems}) validateAll(
  List<Book> books, {
  required DateTime today,
}) {
  final checked = books
      .map((book) => (book, validateBook(book, today: today)))
      .toList();
  return (
    valid: checked
        .where((entry) => entry.$2.isEmpty)
        .map((entry) => entry.$1)
        .toList(),
    problems: checked
        .where((entry) => entry.$2.isNotEmpty)
        .map((entry) => '«${entry.$1.title}»: ${entry.$2.join('; ')}')
        .toList(),
  );
}
