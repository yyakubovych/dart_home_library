import 'package:home_library/home_library.dart';
import 'package:test/test.dart';

/// Ключ, у якому навмисно перевизначено лише `==`.
class _KeyWithoutHash {
  const _KeyWithoutHash(this.value);

  final int value;

  @override
  // Помилка навмисна: тест показує її наслідок.
  // ignore: hash_and_equals
  bool operator ==(Object other) =>
      other is _KeyWithoutHash && other.value == value;
}

void main() {
  final parsed = parseAll(sampleLines);
  final books = validateAll(parsed.books, today: referenceDate).valid;

  group('розбір і перевірка', () {
    test('результат збігається з ЛР 1', () {
      expect(parsed.errors, hasLength(3));
      expect(books, hasLength(17));
      expect(books.totals.pagesRead, 3913);
    });

    test('fromCsv кидає FormatException на пошкодженому рядку', () {
      expect(() => Book.fromCsv(sampleLines[18]), throwsFormatException);
    });

    test('невідомий жанр виявляє вже розбір', () {
      final line = sampleLines.first.replaceFirst('роман', 'рoмaн');
      expect(Book.tryParse(line).error, contains('невідомий жанр'));
    });

    test('фабричний конструктор повертає наявний екземпляр', () {
      expect(Book.fromCsvOr('?'), same(Book.unknown));
      expect(Book.fromCsvOr(sampleLines.first).title, contains('Тіні'));
    });

    test('дата й кількість сторінок мають узгоджуватися', () {
      const book = Book(
        isbn: '978-0306406157',
        author: 'А',
        title: 'Т',
        year: 2000,
        pages: 10,
        genre: Genre.poetry,
        pagesRead: 10,
      );
      expect(validateBook(book, today: referenceDate), [
        contains('немає дати'),
      ]);
    });
  });

  group('рівність', () {
    test('однакові книги дають один елемент Set', () {
      final first = Book.fromCsv(sampleLines.first);
      final second = Book.fromCsv(sampleLines.first);
      expect(first, isNot(same(second)));
      expect({first, second}, hasLength(1));
    });

    test('без hashCode рівні об’єкти лишаються двома елементами', () {
      final first = _KeyWithoutHash(int.parse('1'));
      final second = _KeyWithoutHash(int.parse('1'));
      expect(first, second);
      expect({first, second}, hasLength(2));
    });
  });

  group('стани читання', () {
    test('фабрика вибирає підтип', () {
      expect(books[0].status, isA<Finished>());
      expect(books[3].status, isA<InProgress>());
      expect(books[7].status, isA<Unread>());
    });

    test('pagesLeft і nextStep розглядають усі підтипи', () {
      expect(pagesLeft(const Unread(), pages: 90), 90);
      expect(pagesLeft(const InProgress(30, 90), pages: 90), 60);
      expect(nextStep(const InProgress(80, 100)), 'дочитати першою');
      expect(nextStep(const InProgress(79, 100)), 'читати далі');
    });
  });

  test('домішка Paged працює для книги й журналу', () {
    const magazine = Magazine(
      issn: '0000-0019',
      title: 'Всесвіт',
      year: 2024,
      issue: 3,
      pages: 100,
    );
    expect(magazine.readingTime(), const Duration(hours: 2, minutes: 30));
    expect(magazine.longCaption, 'Всесвіт (2024), 100 стор.');
    expect(books.first.readingTime(pagesPerHour: 112).inHours, 1);
  });

  test('розширення рядків і дат', () {
    expect('978-0306406157'.isbnProblem, isNull);
    expect('978-0306406158'.isbnProblem, contains('має бути 7'));
    expect('978-0306406157'.withMaskedIsbns, '978-******6157');
    expect('2026-02-30'.asDate, isNull);
    expect(DateTime.utc(2026, 3, 1).isoDate, '2026-03-01');
  });

  test('Genre має поля та методи', () {
    expect(Genre.fromTitle('поезія'), Genre.poetry);
    expect(Genre.fantasy.shelfCode(3), 'Ф-03');
    expect(Genre.history.isFiction, isFalse);
  });

  test('Repository замінює сутність із тим самим id', () {
    final repository = Repository<Book>(books)..add(books.first);
    expect(repository.length, 17);
    expect(repository.findById(books.first.id), books.first);
    expect(repository.remove(books.first.id), isTrue);
    expect(repository.findById(books.first.id), isNull);
  });

  test('аналітика та звіт', () {
    expect(progressByGenre(books)[Genre.detective], 100);
    expect(averagePages([]), 0);
    expect(sortedByYear(books, descending: true).first.year, 2015);
    expect(worthRereading(books, today: referenceDate), hasLength(4));
    final report = buildReport(books, today: referenceDate, topCount: 1);
    expect(report, contains('Дюна | 656 стор. | не дочитано'));
  });
}
