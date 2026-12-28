/// Жанри книг.
library;

/// Жанр книги з назвою та кодом полиці.
enum Genre {
  /// Роман.
  novel('роман', 'Р'),

  /// Фантастика.
  fantasy('фантастика', 'Ф'),

  /// Детектив.
  detective('детектив', 'Д'),

  /// Історія.
  history('історія', 'І'),

  /// Наукова та науково-популярна література.
  science('наука', 'Н'),

  /// Поезія.
  poetry('поезія', 'П'),

  /// Програмування.
  programming('програмування', 'К');

  const Genre(this.title, this.shelf);

  /// Назва українською.
  final String title;

  /// Літера полиці, на якій стоять книги жанру.
  final String shelf;

  /// Чи є жанр художнім.
  bool get isFiction => switch (this) {
    novel || fantasy || detective || poetry => true,
    history || science || programming => false,
  };

  /// Шифр місця книги, наприклад `Ф-03`.
  String shelfCode(int position) => '$shelf-${'$position'.padLeft(2, '0')}';

  /// Шукає жанр за українською назвою; повертає `null`, якщо його немає.
  static Genre? fromTitle(String title) =>
      values.where((genre) => genre.title == title).firstOrNull;

  /// Шукає жанр за ім’ям константи, наприклад `fantasy`.
  static Genre? fromName(String name) => values.asNameMap()[name];
}
