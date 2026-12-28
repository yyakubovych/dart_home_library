/// Важке обчислення: перевірка великого діапазону ISBN.
library;

import 'dart:async';
import 'dart:isolate';

import '../model/extensions.dart';

/// Період таймера, який показує, чи вільний цикл подій.
const Duration probePeriod = Duration(milliseconds: 10);

const int _firstBody = 9786170000000;

/// Рахує номери з правильною контрольною цифрою серед [count] послідовних ISBN.
///
/// Цикл замість конвеєра вибрано навмисно: на десятках мільйонів номерів
/// проміжні об’єкти `Iterable` спотворили б вимірювання.
int countValidIsbns(int count) {
  var valid = 0;
  for (var number = _firstBody; number < _firstBody + count; number++) {
    var rest = number ~/ isbnModulus;
    var sum = 0;
    for (var index = isbnLength - 2; index >= 0; index--) {
      sum += rest % isbnModulus * (index.isEven ? 1 : isbnEvenWeight);
      rest ~/= isbnModulus;
    }
    final check = (isbnModulus - sum % isbnModulus) % isbnModulus;
    if (check == number % isbnModulus) valid++;
  }
  return valid;
}

/// Виконує [countValidIsbns] в окремому ізоляті.
Future<int> countValidIsbnsInIsolate(int count) =>
    Isolate.run(() => countValidIsbns(count));

/// Вимірює тривалість [work] і кількість спрацювань таймера за цей час.
Future<({int result, Duration elapsed, int ticks})> measure(
  FutureOr<int> Function() work,
) async {
  var ticks = 0;
  final timer = Timer.periodic(probePeriod, (_) => ticks++);
  final stopwatch = Stopwatch()..start();
  final result = await work();
  stopwatch.stop();
  timer.cancel();
  return (result: result, elapsed: stopwatch.elapsed, ticks: ticks);
}
