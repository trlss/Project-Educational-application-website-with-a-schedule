# Серверный API «Кампус»

Адрес стенда — https://projdnev-api.duckdns.org/api/v1/. Проверка — GET /health.
В Production задайте ConnectionStrings__Campus через защищённый файл окружения systemd. Без строки подключения сборка поддерживает прежний отдельный деморежим. Проверяйте, что /health содержит database=postgresql. Файл openapi.yaml должен находиться рядом с исполняемым файлом. Настройте обратный прокси на 100 MiB для `POST /api/v1/desktop/files` (в nginx — `client_max_body_size 100m` в соответствующем location). Для остальных маршрутов сохраняйте действующие лимиты. Перед обновлением API примените `database/07_homework_files.sql` от имени владельца схемы.

Для отдельного тестового экземпляра PostgreSQL 17 создайте базу campus и роли campus_owner и campus_web. В пустой базе под владельцем выполните 01_schema.sql, 02_operations.sql, 03_verify.sql, initial.sql, 04_api.sql, 05_fixture_enrichment.sql, 06_workflow.sql, 07_homework_files.sql и 08_mobile.sql. Установите собственный пароль роли campus_web отдельно. В строке подключения укажите Search Path=campus,pg_catalog и Timezone=Europe/Moscow. Начальный набор в архиве исходников очищен от хешей. Вызовите python database/account.py s1@example.test и выполните полученный SQL в своей тестовой базе под владельцем. На рабочем сервере учётные записи уже подготовлены.

Сервер принимает токены Bearer на восемь часов. Идентификаторы студентов, права и фильтрация определяются сервером. В журнале используются таблицы PostgreSQL, а состояние редактора расписания и справочников хранится в api_workspace.planning. Согласование и публикация проходят через api_advance. Версия ETag общая для журнала. После HTTP 412 обновите данные и повторите изменение.

Публикация из родительского каталога на .NET 10 SDK

    dotnet publish api -c Release -r linux-x64 --self-contained true -p:PublishSingleFile=true -p:IncludeNativeLibrariesForSelfExtract=true

## Разработка

Локальный запуск из каталога Campus

    dotnet run --project api --no-launch-profile -- --urls http://127.0.0.1:5080 --environment Development

`GET /` возвращает имя и версию API, путь к проверке состояния и путь к OpenAPI.

В режиме PostgreSQL диспетчер и завуч могут вызвать два маршрута с токеном Bearer.

- `GET /api/v1/planning/week-check?date=2026-12-21&source=draft` возвращает замечания по занятиям недели. Для опубликованной версии укажите `source=live`. Параметр `group` ограничивает выдачу по группе. Занятия остальных групп учитываются при поиске пересечений.
- `GET /api/v1/planning/compare?date=2026-12-21` возвращает шесть независимых вариантов для исходного черновика. `dayIndex=-1` обозначает целую неделю, `0–4` обозначают понедельник–пятницу. Вариант считается пригодным при отсутствии замечаний и роста штрафа. При необходимости передайте ETag загруженного черновика в `If-Match`. Если ревизия устарела, сервер вернёт HTTP 412.

Расчёты выполняются без записи. Оба маршрута возвращают ETag прочитанной ревизии.

[Как поднять PostgreSQL и WPF](../database/README.md) · [OpenAPI](openapi.yaml) · [Коллекция Postman](../mobile/Campus.postman_collection.json)

Параметры --local и --postgres-local относятся к WPF. API выбирает режим по ConnectionStrings__Campus. Проверяйте /health перед демонстрацией. Для совместной работы клиентов используется PostgreSQL.

## Мобильный API 6.5

После миграции 07 примените `08_mobile.sql`. Для `GET /api/v1/mobile/push` задайте в nginx `proxy_read_timeout 60s` и отключите кеширование. API держит один сеансовый PostgreSQL LISTEN; для него нужен прямой доступ или session pooling. История начинается с момента установки триггера. Сигнал обновляет уведомления при запущенном клиенте.
