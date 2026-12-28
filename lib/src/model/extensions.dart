/// Методи розширення для рядків, дат і наборів книг.
library;

import 'book.dart';
import 'genre.dart';

/// Кількість цифр у ISBN-13.
const int isbnLength = 13;

/// Вага цифр на парних позиціях у контрольній сумі ISBN-13.
const int isbnEvenWeight = 3;

/// Основа контрольної суми ISBN-13; збігається з основою десяткового запису.
const int isbnModulus = 10;

final RegExp _isbnPattern = RegExp(
  r'^(?<prefix>97[89])-(?<body>\d{9})(?<check>\d)$',
);

final RegExp _maskPattern = RegExp(
  r'(?<prefix>97[89])-(?<hidden>\d{6})(?<visible>\d{4})',
);

/// Робота з ISBN у тексті.
extension IsbnText on String {
  /// Опис помилки в ISBN або `null`, якщо номер правильний.
  String? get isbnProblem {
    final match = _isbnPattern.firstMatch(this);
    if (match == null) return 'ISBN «$this» не має вигляду 978-XXXXXXXXXX';
    final expected = _checkDigit(replaceAll('-', ''));
    return match.namedGroup('check') == '$expected'
        ? null
        : 'ISBN «$this»: контрольна цифра має бути $expected';
  }

  /// Текст, у якому перші шість цифр кожного ISBN замінено зірочками.
  String get withMaskedIsbns => replaceAllMapped(_maskPattern, (match) {
    // RegExp завжди передає сюди RegExpMatch, тож приведення безпечне; воно
    // потрібне, бо namedGroup немає в базовому типі Match.
    final groups = match as RegExpMatch;
    final visible = groups.namedGroup('visible');
    return '${groups.namedGroup('prefix')}-******$visible';
  });
}

int _checkDigit(String digits) {
  final sum = Iterable<int>.generate(isbnLength - 1).fold(0, (sum, index) {
    final weight = index.isEven ? 1 : isbnEvenWeight;
    return sum + int.parse(digits[index]) * weight;
  });
  return (isbnModulus - sum % isbnModulus) % isbnModulus;
}

/// Подання дати без часу.
extension IsoDate on DateTime {
  /// Дата у вигляді РРРР-ММ-ДД.
  String get isoDate => toIso8601String().split('T').first;
}

/// Розбір дати з тексту.
extension DateText on String {
  /// Дата UTC з тексту РРРР-ММ-ДД або `null`, якщо такої дати немає.
  ///
  /// `DateTime.tryParse` зсуває 30 лютого на березень, тому результат
  /// порівнюється з вхідним текстом.
  DateTime? get asDate {
    final date = DateTime.tryParse('${this}T00:00:00Z');
    return date != null && date.isoDate == this ? date : null;
  }
}

/// Підсумки за набором книг.
extension BookShelf on Iterable<Book> {
  /// Усього сторінок, прочитано сторінок і дочитано книг.
  ({int pages, int pagesRead, int finished}) get totals => fold(
    (pages: 0, pagesRead: 0, finished: 0),
    (sum, book) => (
      pages: sum.pages + book.pages,
      pagesRead: sum.pagesRead + book.pagesRead,
      finished: sum.finished + (book.finishedOn == null ? 0 : 1),
    ),
  );

  /// Книги, згруповані за жанром.
  Map<Genre, List<Book>> get byGenre => fold(
    {},
    (groups, book) =>
        groups..update(book.genre, (g) => [...g, book], ifAbsent: () => [book]),
  );
}
