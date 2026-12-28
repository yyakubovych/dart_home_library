/// Формування текстового звіту.
library;

import 'analytics.dart';
import 'book.dart';
import 'extensions.dart';

/// Кількість книг у звіті за замовчуванням.
const int defaultTopCount = 5;

/// Формує звіт про найбільші (або найменші) за обсягом книги з [books].
///
/// Останнє поле рядка – наростаюча сума сторінок. Якщо [hideIsbn] дорівнює
/// `true`, середина ISBN замінюється зірочками.
String buildReport(
  Iterable<Book> books, {
  required DateTime today,
  int topCount = defaultTopCount,
  bool ascending = false,
  String separator = ' | ',
  bool hideIsbn = true,
}) {
  final addPages = makeRunningTotal();
  final order = ascending ? 'найкоротші' : 'найдовші';
  final buffer = StringBuffer('Книги за обсягом, $order ($topCount):\n');
  final top = sortedByPages(books, descending: !ascending).take(topCount);
  for (final book in top) {
    final days = daysSinceFinished(book, today: today);
    buffer.writeln(
      [
        hideIsbn ? book.isbn.withMaskedIsbns : book.isbn,
        book.title,
        '${book.pages} стор.',
        days == null ? 'не дочитано' : 'прочитано $days дн. тому',
        'разом ${addPages(book.pages)}',
      ].join(separator),
    );
  }
  return buffer.toString().trimRight();
}
