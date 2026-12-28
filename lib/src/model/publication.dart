/// Базові типи видань і домішка для видань зі сторінками.
library;

/// Середня швидкість читання, сторінок за годину.
const int defaultPagesPerHour = 40;

/// Сутність, що має власний ідентифікатор.
abstract interface class Identifiable {
  /// Ідентифікатор, унікальний у межах сховища.
  String get id;
}

/// Будь-яке видання бібліотеки.
abstract class Publication {
  /// Конструктор для підкласів.
  const Publication();

  /// Назва видання.
  String get title;

  /// Рік виходу.
  int get year;

  /// Короткий підпис для списків.
  String get caption => '$title ($year)';
}

/// Додає виданню обсяг у сторінках і оцінку часу читання.
mixin Paged on Publication {
  /// Кількість сторінок.
  int get pages;

  /// Час на читання всього видання зі швидкістю [pagesPerHour].
  Duration readingTime({int pagesPerHour = defaultPagesPerHour}) => Duration(
    minutes: (pages * Duration.minutesPerHour / pagesPerHour).ceil(),
  );

  /// Підпис, доповнений обсягом; `caption` надає надклас `Publication`.
  String get longCaption => '$caption, $pages стор.';
}
