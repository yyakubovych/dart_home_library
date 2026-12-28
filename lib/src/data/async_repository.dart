/// Асинхронне сховище, яке імітує повільне джерело даних.
library;

import '../model/publication.dart';
import 'repository.dart';

/// Типова затримка однієї операції.
const Duration defaultLatency = Duration(milliseconds: 300);

/// Типовий інтервал між сутностями в потоці.
const Duration defaultInterval = Duration(milliseconds: 100);

/// Сутність із таким ідентифікатором відсутня у сховищі.
class EntityNotFoundException implements Exception {
  /// Створює виняток для ідентифікатора [id].
  const EntityNotFoundException(this.id);

  /// Ідентифікатор, який шукали.
  final String id;

  @override
  String toString() => 'EntityNotFoundException: немає сутності «$id»';
}

/// Асинхронне сховище сутностей [T] поверх синхронного [Repository].
class AsyncRepository<T extends Identifiable> {
  /// Створює сховище із сутностями [items].
  ///
  /// Затримки [latency] та [interval] у тестах замінюють нульовими.
  AsyncRepository({
    Iterable<T> items = const [],
    this.latency = defaultLatency,
    this.interval = defaultInterval,
  }) : _storage = Repository<T>(items);

  final Repository<T> _storage;

  /// Затримка кожної операції.
  final Duration latency;

  /// Інтервал між сутностями в [watchAll].
  final Duration interval;

  /// Поточна кількість сутностей.
  int get length => _storage.length;

  /// Завантажує сутність [id] або `null`, якщо її немає.
  Future<T?> load(String id) async {
    await Future<void>.delayed(latency);
    return _storage.findById(id);
  }

  /// Завантажує сутність [id] або кидає [EntityNotFoundException].
  Future<T> require(String id) async =>
      await load(id) ?? (throw EntityNotFoundException(id));

  /// Зберігає [item], замінюючи сутність із тим самим `id`.
  Future<void> save(T item) async {
    await Future<void>.delayed(latency);
    _storage.add(item);
  }

  /// Видаляє сутність [id]; повертає, чи вона існувала.
  Future<bool> remove(String id) async {
    await Future<void>.delayed(latency);
    return _storage.remove(id);
  }

  /// Видає сутності по одній з інтервалом [interval].
  Stream<T> watchAll() async* {
    for (final item in _storage.all) {
      await Future<void>.delayed(interval);
      yield item;
    }
  }
}
