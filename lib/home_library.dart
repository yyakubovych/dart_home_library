/// Домашня бібліотека: модель книг, збереження, мережа, CLI та HTTP-сервіс.
///
/// Це єдина точка імпорту пакета; файли в `lib/src/` є деталями реалізації.
library;

export 'src/async/isbn_scan.dart';
export 'src/async/reading_tracker.dart';
export 'src/cli/library_cli.dart';
export 'src/data/async_repository.dart';
export 'src/data/book_store.dart';
export 'src/data/csv_reader.dart';
export 'src/data/repository.dart';
export 'src/data/sample_data.dart';
export 'src/model/analytics.dart';
export 'src/model/book.dart';
export 'src/model/book_query.dart';
export 'src/model/extensions.dart';
export 'src/model/genre.dart';
export 'src/model/other_publications.dart';
export 'src/model/publication.dart';
export 'src/model/reading_status.dart';
export 'src/model/report.dart';
export 'src/model/validation.dart';
export 'src/net/open_library_client.dart';
export 'src/server/library_service.dart';
