# Кампус · WPF и API

Клиент для Windows x64, сервер ASP.NET Core 10 и PostgreSQL 17. Студент и родитель видят опубликованные занятия. Диспетчер готовит черновик, завуч его согласует, затем диспетчер публикует версию.

## Запуск

- [Сетевой EXE](https://github.com/trlss/Project-Educational-application-website-with-a-schedule/releases/download/desktop-v1.1.0/Campus-Planner.exe) подключается к общему API. Актуальная сборка WPF называется `jornal_sw.exe`. Нужна учётная запись колледжа или гостевой вход.
- [Локальная демонстрация](https://github.com/trlss/Project-Educational-application-website-with-a-schedule/releases/download/desktop-v1.1.0/Campus-Demo-win-x64.zip) запускается через Start-Demo.cmd после полной распаковки. Учебные данные хранятся отдельно. Нужен свободный порт 5080.
- [Исходники для Windows](https://github.com/trlss/Project-Educational-application-website-with-a-schedule/releases/download/desktop-v1.1.0/Campus-Source.zip) содержат только проект из этой папки. В полном дереве команды встречаются имена каталогов с точкой на конце, которые Windows не поддерживает.

## Сборка

Из каталога с Campus.sln на Windows с .NET 10 SDK выполните

    dotnet build Campus.sln -c Release

Для локального показа без PostgreSQL откройте два терминала в том же каталоге. В первом запустите API без переменной ConnectionStrings__Campus.

    dotnet run --project api --no-launch-profile -- --urls http://127.0.0.1:5080 --environment Development

Во втором запустите клиент

    dotnet run --project desktop -- --local

В локальном демо доступны выбор роли и тестовый вход. Мобильные маршруты демо и WPF используют разные хранилища. Для проверки общей базы настройте [PostgreSQL](database/README.md) и запускайте клиент с --postgres-local. Без параметров WPF обращается к сетевому серверу. Серверный проект подключает три общих файла из соседнего каталога desktop.

## Что где находится

| Компонент | Назначение |
| --- | --- |
| [desktop](desktop/) | XAML, интерфейс на C#, журнал, задания, события, экспорт и клиент API |
| [Schedule.cs](desktop/Schedule.cs) | Пересечения по времени, ресурсы, подгруппы, календарь, нагрузка и часы |
| [Planner.cs](desktop/Planner.cs) | Построение на период, подбор перестановок, сравнение вариантов |
| [api](api/README.md) | Маршруты, авторизация, транзакции, проверка ролей и версий |
| [database](database/README.md) | SQL, синтетические данные и функции согласования |
| [mobile](mobile/README.md) | Контракт и коллекция Postman для мобильной команды |
| [qa](qa/README.md) | Запуск проверок и границы тестового стенда |

В редакторе откройте «Расписание → Черновик → Построить». Сначала выполняется POST /planning/preview. При непустом issues применение блокируется. POST /planning/apply повторяет расчёт с проверкой If-Match. При HTTP 412 обновите данные и заново подтвердите вариант. Автоподбор эвристический, глобальный минимум штрафа не гарантирован.

## Документация

[Руководство](docs/01-Guide.pdf) · [Инструменты](docs/02-Tools.pdf) · [Архитектура](docs/03-Desktop.pdf) · [Отчёт](docs/04-Tests.pdf) · [Роли](docs/05-Access.pdf) · [Проверка API](docs/06-Developer.pdf)

В PDF из комплекта для передачи кода каталог клиента назван src. В этом репозитории он называется desktop. Архивы релиза не содержат пароли сетевых аккаунтов. Получайте их у владельца стенда отдельно.

## Обновление от 22 декабря

[Интеграция для мобильного клиента](mobile/README.md) · [Файлы ДЗ до 100 МБ](mobile/Homework-Files.md) · [Отчёт о проверке](qa/2026-12-22/README.md)


## Итоговая поставка 6.5

[Скачать jornal_sw.exe для Windows x64](https://github.com/trlss/Project-Educational-application-website-with-a-schedule/releases/download/jornal_sw-6.5-final/jornal_sw.exe) · [Полный архив исходников, клиента и отчётов](https://github.com/trlss/Project-Educational-application-website-with-a-schedule/releases/download/jornal_sw-6.5-final/jornal_sw-6.5-Final.zip)

- [Запуск сервера](api/README.md) и [настройка PostgreSQL](database/README.md)
- [OpenAPI](api/openapi.yaml), [мобильная интеграция](mobile/README.md) и [совместная проверка](mobile/VERIFY-6.5.md)
- [Отчёт 6.5](qa/2026-12-24/RELEASE-REPORT.md) и [полный прогон](qa/2026-12-24/api-tests.json)
- [Android 6.5 команды](../../mobile/day6/README.md)
