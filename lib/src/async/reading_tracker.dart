/// Потік подій читання.
library;

import 'dart:async';

/// Частка книги, з якої подія вважається помітною.
const double milestoneShare = 0.5;

/// Подія «читач дійшов до сторінки `page` книги `title`».
typedef ReadingEvent = ({String title, int page, int pages});

/// Джерело подій читання на основі [StreamController].
class ReadingTracker {
  /// Створює джерело для одного слухача; події до підписки буферизуються.
  ReadingTracker() : _controller = StreamController<ReadingEvent>();

  /// Створює джерело для кількох слухачів; буфера немає.
  ReadingTracker.broadcast()
    : _controller = StreamController<ReadingEvent>.broadcast();

  final StreamController<ReadingEvent> _controller;

  /// Потік подій читання.
  Stream<ReadingEvent> get events => _controller.stream;

  /// Повідомляє, що в книзі [title] прочитано [page] сторінок із [pages].
  void advance(String title, {required int page, required int pages}) =>
      _controller.add((title: title, page: page, pages: pages));

  /// Передає слухачам помилку [error].
  void fail(Object error) => _controller.addError(error);

  /// Завершує потік.
  Future<void> close() => _controller.close();
}

/// Перетворює [events] на повідомлення про книги, прочитані хоча б наполовину.
///
/// Потік завершується після [limit] повідомлень.
Stream<String> milestones(Stream<ReadingEvent> events, {int limit = 3}) =>
    events
        .where((event) => event.page / event.pages >= milestoneShare)
        .map(
          (event) =>
              '${event.title}: ${(event.page * 100 / event.pages).round()}%',
        )
        .take(limit);
