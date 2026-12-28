/// Стани читання книги.
library;

import 'extensions.dart';

/// Частка прочитаного, після якої книгу варто дочитати першою.
const double almostDoneShare = 0.8;

/// Стан читання; перелік підтипів закритий.
sealed class ReadingStatus {
  const ReadingStatus();

  /// Визначає стан за прочитаними сторінками та датою завершення.
  factory ReadingStatus.of({
    required int pagesRead,
    required int pages,
    required DateTime? finishedOn,
  }) {
    if (finishedOn != null) return Finished(finishedOn);
    return pagesRead == 0 ? const Unread() : InProgress(pagesRead, pages);
  }

  /// Опис стану для користувача.
  String get label;
}

/// Книгу ще не починали.
final class Unread extends ReadingStatus {
  /// Створює стан «не розпочато».
  const Unread();

  @override
  String get label => 'не розпочато';
}

/// Книгу читають.
final class InProgress extends ReadingStatus {
  /// Прочитано [pagesRead] сторінок із [pages].
  const InProgress(this.pagesRead, this.pages);

  /// Прочитані сторінки.
  final int pagesRead;

  /// Усього сторінок.
  final int pages;

  /// Частка прочитаного від 0 до 1.
  double get share => pagesRead / pages;

  @override
  String get label => 'читається, ${(share * 100).round()}%';
}

/// Книгу дочитано.
final class Finished extends ReadingStatus {
  /// Книгу дочитано [on].
  const Finished(this.on);

  /// Дата завершення.
  final DateTime on;

  @override
  String get label => 'прочитано ${on.isoDate}';
}

/// Скільки сторінок лишилося прочитати в книзі обсягом [pages].
int pagesLeft(ReadingStatus status, {required int pages}) => switch (status) {
  Unread() => pages,
  InProgress(:final pagesRead) => pages - pagesRead,
  Finished() => 0,
};

/// Порада, що робити з книгою далі.
String nextStep(ReadingStatus status) => switch (status) {
  Unread() => 'запланувати',
  InProgress(:final share) when share >= almostDoneShare => 'дочитати першою',
  InProgress() => 'читати далі',
  Finished() => 'поставити на полицю',
};
