# Сценарій відео до ЛР 4 (3–5 хвилин)

Перед записом: `dart pub get`, збільшити шрифт термінала, видалити
`data/library.json`, якщо він є.

| Час | Показати | Пояснити |
|---|---|---|
| 0:00 | дерево проєкту | у `bin/` лише запуск, логіка в `lib/src/`, фасад із `export` |
| 0:30 | `dart run bin/home_library.dart --help` | команди на `CommandRunner` |
| 0:50 | `import data/sample.csv` | потокове читання, причини пропуску рядків |
| 1:20 | `list --genre fantasy --sort pages --desc`, `stats` | спільний `BookQuery`, `sealed`-стани |
| 1:50 | `fetch "ray bradbury" --limit 15` | запит до Open Library, клієнт закривається у `finally` |
| 2:20 | `fetch dune --base-url http://localhost:1/`, далі `$LASTEXITCODE` | три рівні відмов, код 69 |
| 2:50 | `dart run bin/server.dart`; у браузері `/items?status=reading`, `/items/978-6176189077`, `/items/1` | маршрути, 200 і 404, журнал |
| 3:40 | файл `library_service.dart`, функція `_create` | як `POST` розрізняє 400, 409 і 201 |
| 4:10 | `dart analyze`, `dart test` | 57 тестів, мережу замінено `MockClient` |
