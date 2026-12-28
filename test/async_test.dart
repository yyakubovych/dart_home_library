import 'dart:async';
import 'dart:isolate';

import 'package:home_library/home_library.dart';
import 'package:test/test.dart';

int _counter = 0;

void main() {
  final books = parseAll(sampleLines).books.take(3).toList();

  group('AsyncRepository', () {
    late AsyncRepository<Book> repository;

    setUp(() {
      repository = AsyncRepository<Book>(
        items: books,
        latency: Duration.zero,
        interval: Duration.zero,
      );
    });

    test('load повертає книгу або null', () async {
      expect(await repository.load(books.first.id), books.first);
      expect(await repository.load('немає'), isNull);
    });

    test('require завершується помилкою для відсутньої книги', () async {
      await expectLater(
        repository.require('немає'),
        throwsA(
          isA<EntityNotFoundException>().having((e) => e.id, 'id', 'немає'),
        ),
      );
    });

    test('save і remove змінюють кількість сутностей', () async {
      await repository.save(Book.unknown);
      expect(repository.length, 4);
      expect(await repository.remove(Book.unknown.id), isTrue);
      expect(await repository.remove(Book.unknown.id), isFalse);
      expect(repository.length, 3);
    });

    test('без await книга ще не збережена', () async {
      final pending = repository.save(Book.unknown);
      expect(repository.length, 3);
      await pending;
      expect(repository.length, 4);
    });

    test('watchAll зберігає порядок і завершується', () async {
      await expectLater(
        repository.watchAll(),
        emitsInOrder([...books, emitsDone]),
      );
    });

    test('.wait зберігає часткові результати', () async {
      final ids = [books.first.id, 'немає'];
      await expectLater(
        ids.map(repository.require).wait,
        throwsA(
          isA<ParallelWaitError<List<Book?>, List<AsyncError?>>>()
              .having((e) => e.values, 'values', [books.first, null])
              .having((e) => e.errors.first, 'перша помилка', isNull),
        ),
      );
    });
  });

  group('ReadingTracker', () {
    late ReadingTracker tracker;

    setUp(() => tracker = ReadingTracker());

    test('події до підписки буферизуються в порядку додавання', () async {
      tracker
        ..advance('А', page: 1, pages: 10)
        ..advance('А', page: 2, pages: 10)
        ..advance('А', page: 3, pages: 10);
      await expectLater(
        tracker.events.map((event) => event.page),
        emitsInOrder([1, 2, 3]),
      );
    });

    test('помилка не завершує потік', () async {
      tracker
        ..advance('А', page: 1, pages: 10)
        ..fail(StateError('збій'))
        ..advance('А', page: 2, pages: 10);
      await expectLater(
        tracker.events.map((event) => event.page),
        emitsInOrder([1, emitsError(isStateError), 2]),
      );
    });

    test('друга підписка на одноразовий потік заборонена', () async {
      final subscription = tracker.events.listen((_) {});
      expect(() => tracker.events.listen((_) {}), throwsStateError);
      await subscription.cancel();
    });

    test('широкомовний потік має кількох слухачів', () async {
      final shared = ReadingTracker.broadcast();
      final results = Future.wait([shared.events.first, shared.events.first]);
      shared.advance('А', page: 7, pages: 10);
      expect((await results).map((event) => event.page), [7, 7]);
    });

    test('milestones відбирає, перетворює й обмежує події', () async {
      tracker
        ..advance('А', page: 4, pages: 10)
        ..advance('Б', page: 5, pages: 10)
        ..advance('В', page: 10, pages: 10)
        ..advance('Г', page: 9, pages: 10);
      await expectLater(
        milestones(tracker.events, limit: 2),
        emitsInOrder(['Б: 50%', 'В: 100%', emitsDone]),
      );
    });
  });

  group('ізоляти', () {
    test('результат збігається з обчисленням у головному ізоляті', () async {
      expect(countValidIsbns(1000), 100);
      expect(await countValidIsbnsInIsolate(1000), 100);
    });

    test('measure показує вільний цикл подій під час очікування', () async {
      final measured = await measure(() async {
        await Future<void>.delayed(probePeriod * 10);
        return 1;
      });
      expect(measured.result, 1);
      expect(measured.ticks, greaterThan(0));
    });

    test('глобальна змінна ізоляту не впливає на головний', () async {
      expect(await Isolate.run(() => _counter += 1), 1);
      expect(_counter, 0);
    });
  });
}
