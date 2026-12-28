/// Узагальнене сховище сутностей.
library;

import '../model/publication.dart';

/// Сховище сутностей типу [T], упорядкованих за часом додавання.
///
/// Обмеження `T extends Identifiable` гарантує, що кожна сутність має `id`.
class Repository<T extends Identifiable> {
  /// Створює сховище з початковими сутностями [items].
  Repository([Iterable<T> items = const []]) {
    items.forEach(add);
  }

  final Map<String, T> _items = {};

  /// Кількість сутностей.
  int get length => _items.length;

  /// Незмінний знімок усіх сутностей.
  List<T> get all => List.unmodifiable(_items.values);

  /// Додає [item] або замінює сутність із тим самим `id`.
  void add(T item) => _items[item.id] = item;

  /// Повертає сутність за [id] або `null`.
  T? findById(String id) => _items[id];

  /// Видаляє сутність за [id]; повертає, чи вона існувала.
  bool remove(String id) => _items.remove(id) != null;

  /// Ліниво відбирає сутності за умовою [test].
  Iterable<T> where(bool Function(T item) test) => _items.values.where(test);
}
