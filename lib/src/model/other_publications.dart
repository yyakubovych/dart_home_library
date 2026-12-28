/// Видання, які не є книгами: журнали й аудіокниги.
library;

import 'publication.dart';

/// Номер журналу. Має сторінки, тому отримує домішку [Paged].
class Magazine extends Publication with Paged implements Identifiable {
  /// Створює номер [issue] журналу [title] за [year] рік.
  const Magazine({
    required this.issn,
    required this.title,
    required this.year,
    required this.issue,
    required this.pages,
  });

  /// ISSN серійного видання.
  final String issn;

  @override
  final String title;

  @override
  final int year;

  /// Номер у межах року.
  final int issue;

  @override
  final int pages;

  @override
  String get id => '$issn/$year-$issue';
}

/// Аудіокнига. Сторінок не має, тому домішки [Paged] тут немає.
class AudioBook extends Publication implements Identifiable {
  /// Створює аудіокнигу тривалістю [length].
  const AudioBook({
    required this.id,
    required this.title,
    required this.year,
    required this.length,
  });

  @override
  final String id;

  @override
  final String title;

  @override
  final int year;

  /// Тривалість запису.
  final Duration length;
}
