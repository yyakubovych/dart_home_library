import 'dart:async';
import 'dart:isolate';

import 'package:home_library/home_library.dart';

const _slow = Duration(milliseconds: 500);
const _scanSize = 10000000;

/// Глобальна змінна для досліду з пам’яттю ізолятів.
int scannedTotal = 0;

Future<void> main() async {
  final books = parseAll(sampleLines).books.take(3).toList();
  await _forgottenAwait(books.first);
  await _sequentialAndConcurrent(books);
  await _failureInGroup(books);
  await _uncaughtError();
  await _lazyGenerator(books);
  await _bufferedEvents();
  await _explicitCancel();
  await _errorInsideStream();
  await _singleAndBroadcast();
  await _pipeline();
  await _heavyWork();
  await _isolateMemory();
}

void _title(String text) => print('\n=== $text');

Future<void> _forgottenAwait(Book book) async {
  _title('Пункт 3. Забутий await');
  final repository = AsyncRepository<Book>(latency: _slow);
  // Пропуск await навмисний: дослід показує його наслідок.
  // ignore: unawaited_futures
  repository.save(book);
  print('без await: книг у сховищі ${repository.length}');
  await repository.save(book);
  print('з await: книг у сховищі ${repository.length}');
}

Future<void> _sequentialAndConcurrent(List<Book> books) async {
  _title('Пункт 4. Три операції по 500 мс');
  final repository = AsyncRepository<Book>(items: books, latency: _slow);

  final sequential = Stopwatch()..start();
  for (final book in books) {
    await repository.load(book.id);
  }
  print('послідовно: ${sequential.elapsedMilliseconds} мс');

  final concurrent = Stopwatch()..start();
  await Future.wait(books.map((book) => repository.load(book.id)));
  print('Future.wait: ${concurrent.elapsedMilliseconds} мс');
}

Future<void> _failureInGroup(List<Book> books) async {
  _title('Пункт 5. Одна з трьох операцій невдала');
  final repository = AsyncRepository<Book>(items: books, latency: _slow);
  final ids = [books[0].id, 'немає-такої', books[2].id];

  try {
    await Future.wait(ids.map(repository.require));
  } on EntityNotFoundException catch (error) {
    print('Future.wait: $error');
  }

  try {
    await ids.map(repository.require).wait;
  } on ParallelWaitError<List<Book?>, List<AsyncError?>> catch (error) {
    print('.wait, значення: ${error.values.map((b) => b?.title).toList()}');
    print('.wait, помилки: ${error.errors.map((e) => e?.error).toList()}');
  }
}

Future<void> _uncaughtError() async {
  _title('Пункт 6. try/catch без await');
  final repository = AsyncRepository<Book>(latency: Duration.zero);
  final reachedZone = Completer<void>();
  runZonedGuarded(
    () {
      try {
        // Пропуск await навмисний: помилка має оминути catch.
        // ignore: discarded_futures
        repository.require('немає-такої');
        print('блок try завершився без помилки');
      } on EntityNotFoundException catch (error) {
        print('catch: $error');
      }
    },
    (error, _) {
      print('помилку отримала зона: $error');
      reachedZone.complete();
    },
  );
  await reachedZone.future;
}

Future<void> _lazyGenerator(List<Book> books) async {
  _title('Пункти 7–8. Генератор async* і лінивість');
  final repository = AsyncRepository<Book>(items: books);
  Stream<Book> traced() async* {
    print('  [тіло генератора запущено]');
    yield* repository.watchAll();
  }

  final stream = traced();
  await Future<void>.delayed(_slow);
  print('минуло 500 мс без підписки');
  await for (final book in stream) {
    print('  ${book.title}');
  }
}

Future<void> _bufferedEvents() async {
  _title('Пункт 9. Три події до підписки');
  final tracker = ReadingTracker()
    ..advance('Дюна', page: 600, pages: 656)
    ..advance('Космос', page: 20, pages: 432)
    ..advance('Чистий код', page: 400, pages: 448);
  print('події додано, слухача немає');
  unawaited(tracker.close());
  await for (final event in tracker.events) {
    print('  ${event.title}: стор. ${event.page}');
  }
}

Future<void> _explicitCancel() async {
  _title('Пункт 10. listen() і скасування');
  final tracker = ReadingTracker();
  final seen = <int>[];
  final StreamSubscription<ReadingEvent> subscription = tracker.events.listen(
    (event) => seen.add(event.page),
  );
  tracker
    ..advance('Космос', page: 40, pages: 432)
    ..advance('Космос', page: 60, pages: 432);
  await Future<void>.delayed(Duration.zero);
  await subscription.cancel();
  tracker.advance('Космос', page: 80, pages: 432);
  await Future<void>.delayed(Duration.zero);
  print('отримано сторінки $seen; подія 80 після cancel() не надійшла');
}

Future<void> _errorInsideStream() async {
  _title('Пункт 11. Помилка всередині потоку');
  ReadingTracker faulty() {
    final tracker = ReadingTracker()
      ..advance('Дюна', page: 610, pages: 656)
      ..fail(StateError('закладку загублено'))
      ..advance('Дюна', page: 620, pages: 656);
    unawaited(tracker.close());
    return tracker;
  }

  try {
    await for (final event in faulty().events) {
      print('await for: стор. ${event.page}');
    }
  } on StateError catch (error) {
    print('await for зупинено: ${error.message}');
  }

  final done = Completer<void>();
  final subscription = faulty().events.listen(
    (event) => print('listen: стор. ${event.page}'),
    onError: (Object error) => print('listen, onError: $error'),
    onDone: done.complete,
    cancelOnError: false,
  );
  await done.future;
  await subscription.cancel();
}

Future<void> _singleAndBroadcast() async {
  _title('Пункт 12. Два слухачі');
  final single = ReadingTracker();
  final first = single.events.listen((_) {});
  try {
    final second = single.events.listen((_) {});
    await second.cancel();
  } on StateError catch (error) {
    print('одноразовий потік: $error');
  }
  await first.cancel();

  final shared = ReadingTracker.broadcast()
    ..advance('Космос', page: 1, pages: 432);
  final left = shared.events.listen((e) => print('слухач А: ${e.page}'));
  final right = shared.events.listen((e) => print('слухач Б: ${e.page}'));
  shared.advance('Космос', page: 2, pages: 432);
  await Future<void>.delayed(Duration.zero);
  await left.cancel();
  await right.cancel();
  print('подію 1, надіслану до підписки, втрачено');
}

Future<void> _pipeline() async {
  _title('Пункт 13. Конвеєр where → map → take');
  final tracker = ReadingTracker()
    ..advance('Космос', page: 100, pages: 432)
    ..advance('Дюна', page: 640, pages: 656)
    ..advance('Чистий код', page: 224, pages: 448)
    ..advance('Рефакторинг', page: 10, pages: 464)
    ..advance('Соляріс', page: 272, pages: 272)
    ..advance('Місто', page: 300, pages: 320);
  print(await milestones(tracker.events).toList());
}

Future<void> _heavyWork() async {
  _title('Пункт 14. Перевірка $_scanSize номерів ISBN');
  final main = await measure(() => countValidIsbns(_scanSize));
  final isolate = await measure(() => countValidIsbnsInIsolate(_scanSize));
  print(
    'головний ізолят: ${main.elapsed.inMilliseconds} мс, '
    'спрацювань таймера ${main.ticks}',
  );
  print(
    'Isolate.run: ${isolate.elapsed.inMilliseconds} мс, '
    'спрацювань таймера ${isolate.ticks}',
  );
  print('правильних номерів: ${main.result} і ${isolate.result}');
}

Future<void> _isolateMemory() async {
  _title('Пункт 15. Глобальна змінна в ізоляті');
  final inside = await Isolate.run(() => scannedTotal += 1000);
  print('усередині ізоляту: $inside, у головному: $scannedTotal');
}
