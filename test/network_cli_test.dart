import 'dart:convert';
import 'dart:io';

import 'package:home_library/home_library.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

const _doc = {
  'title': 'Dune',
  'author_name': ['Frank Herbert'],
  'first_publish_year': 1965,
  'number_of_pages_median': 592,
  'isbn': ['0441013597', '9780441013593'],
  'subject': ['Science Fiction', 'History'],
};

/// Клієнт, який запам’ятовує, чи його закрили.
class _TrackedClient extends MockClient {
  _TrackedClient(super.fn);

  bool closed = false;

  @override
  void close() {
    closed = true;
    super.close();
  }
}

_TrackedClient _replying(Object? body, {int status = 200}) => _TrackedClient(
  (_) async => http.Response.bytes(utf8.encode(jsonEncode(body)), status),
);

void main() {
  group('OpenLibraryClient', () {
    test('перетворює відповідь на книги й пропускає неповні', () async {
      final client = _replying({
        'docs': [
          _doc,
          {'title': 'Без ISBN'},
        ],
      });
      final books = await OpenLibraryClient(client).search('dune', limit: 2);
      expect(books.single.isbn, '978-0441013593');
      expect(books.single.genre, Genre.fantasy);
    });

    test('передає запит і обмеження в адресі', () async {
      final client = MockClient((request) async {
        expect(request.url.path, '/search.json');
        expect(request.url.queryParameters['q'], 'Рей Бредбері');
        expect(request.url.queryParameters['limit'], '7');
        return http.Response('{"docs": []}', 200);
      });
      await OpenLibraryClient(client).search('Рей Бредбері', limit: 7);
    });

    test('рівень 1: збій мережі або TLS', () async {
      for (final error in <Exception>[
        const SocketException('немає мережі'),
        const HandshakeException('сертифікат'),
        http.ClientException('обрив'),
      ]) {
        final client = MockClient((_) async => throw error);
        await expectLater(
          OpenLibraryClient(client).search('x', limit: 1),
          throwsA(isA<NoConnection>()),
        );
      }
    });

    test('рівень 2: код не 2xx', () async {
      await expectLater(
        OpenLibraryClient(_replying({}, status: 503)).search('x', limit: 1),
        throwsA(isA<BadStatus>().having((e) => e.code, 'code', 503)),
      );
    });

    test('рівень 3: некоректне тіло', () async {
      final html = MockClient((_) async => http.Response('<html>', 200));
      for (final client in [
        html,
        _replying({'items': <Object?>[]}),
      ]) {
        await expectLater(
          OpenLibraryClient(client).search('x', limit: 1),
          throwsA(isA<BadBody>()),
        );
      }
    });
  });

  group('CLI', () {
    late Directory directory;
    late StringBuffer out;
    late StringBuffer err;

    setUp(() async {
      directory = await Directory.systemTemp.createTemp('home_library_cli');
      out = StringBuffer();
      err = StringBuffer();
    });

    tearDown(() => directory.delete(recursive: true));

    Future<int> run(List<String> arguments, {http.Client? client}) =>
        runLibraryCli(
          ['--data', directory.path, ...arguments],
          out: out,
          err: err,
          newClient: () => client ?? _replying(null, status: 500),
        );

    test('--help показує всі команди', () async {
      expect(await run(['--help']), exitOk);
      expect('$out', allOf(contains('import'), contains('fetch')));
    });

    test('import, list і stats працюють з одним файлом', () async {
      expect(await run(['import', 'data/sample.csv']), exitOk);
      expect('$out', contains('Додано: 17'));
      expect('$err', contains('Рядок 21 пропущено'));

      out.clear();
      await run(['list', '-g', 'fantasy', '--sort', 'pages', '--desc']);
      final lines = '$out'.trim().split('\n');
      expect(lines.first, contains('Дюна'));
      expect(lines.last, 'Знайдено книг: 4');

      out.clear();
      await run(['stats']);
      expect('$out', contains('Прочитано сторінок: 3913'));
    });

    test('неправильні аргументи дають код 64', () async {
      expect(await run(['list', '--genre', 'opera']), exitUsage);
      expect(await run(['import']), exitUsage);
      expect(await run(['fetch', 'x', '--limit', '0']), exitUsage);
      expect(await run(['dance']), exitUsage);
      expect('$out', isEmpty);
    });

    test('відсутній файл дає код 74', () async {
      expect(await run(['import', 'missing.csv']), exitIo);
      expect('$err', contains('missing.csv'));
    });

    test('fetch зберігає знайдене й закриває клієнта', () async {
      final client = _replying({
        'docs': [_doc],
      });
      expect(await run(['fetch', 'dune'], client: client), exitOk);
      expect('$out', contains('додано нових: 1'));
      expect(client.closed, isTrue);
    });

    test('відмова API дає код 76, клієнта теж закрито', () async {
      final client = _replying(null, status: 500);
      expect(await run(['fetch', 'dune'], client: client), exitProtocol);
      expect(client.closed, isTrue);
    });
  });
}
