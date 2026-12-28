/// Умови відбору книг, спільні для CLI та HTTP-сервісу.
library;

import 'book.dart';
import 'genre.dart';
import 'reading_status.dart';

/// Фільтр за станом читання.
enum StatusFilter {
  /// Не розпочаті книги.
  unread,

  /// Книги, які читають.
  reading,

  /// Дочитані книги.
  finished;

  /// Чи відповідає фільтру стан [status].
  bool matches(ReadingStatus status) => switch (status) {
    Unread() => this == unread,
    InProgress() => this == reading,
    Finished() => this == finished,
  };
}

/// Набір умов; відсутня умова (`null`) не обмежує вибірку.
class BookQuery {
  /// Створює запит із довільною комбінацією умов.
  const BookQuery({this.genre, this.status, this.author});

  /// Жанр.
  final Genre? genre;

  /// Стан читання.
  final StatusFilter? status;

  /// Частина імені автора без урахування регістру.
  final String? author;

  /// Відбирає з [books] ті, що задовольняють усі умови.
  List<Book> apply(Iterable<Book> books) => books.where(_matches).toList();

  bool _matches(Book book) {
    final needle = author?.toLowerCase();
    return (genre == null || book.genre == genre) &&
        (status?.matches(book.status) ?? true) &&
        (needle == null || book.author.toLowerCase().contains(needle));
  }
}
