import 'dart:io';

import 'package:args/args.dart';
import 'package:home_library/home_library.dart';
import 'package:shelf/shelf_io.dart' as io;

Future<void> main(List<String> arguments) async {
  final parser = ArgParser()
    ..addOption('port', abbr: 'p', defaultsTo: '8080', help: 'Порт сервера.')
    ..addOption(
      'data',
      abbr: 'd',
      defaultsTo: defaultDataDirectory,
      help: 'Каталог даних.',
    );
  try {
    final options = parser.parse(arguments);
    final handler = buildLibraryHandler(
      JsonBookStore(options.option('data') ?? defaultDataDirectory),
      log: stdout.writeln,
    );
    final server = await io.serve(
      handler,
      InternetAddress.loopbackIPv4,
      int.parse(options.option('port') ?? ''),
    );
    print('Сервіс: http://${server.address.host}:${server.port}/items');
  } on FormatException catch (error) {
    stderr.writeln('Помилка: ${error.message}\n${parser.usage}');
    exitCode = exitUsage;
  } on SocketException catch (error) {
    stderr.writeln('Не вдалося відкрити порт: ${error.message}');
    exitCode = exitUnavailable;
  }
}
