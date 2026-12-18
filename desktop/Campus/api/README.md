# Серверный API «Кампус»

Адрес стенда — https://projdnev-api.duckdns.org/api/v1/. Проверка — GET /health.
В Production задайте ConnectionStrings__Campus через защищённый файл окружения systemd. Без строки подключения сборка поддерживает прежний отдельный деморежим. Проверяйте, что /health содержит database=postgresql. Файл openapi.yaml должен находиться рядом с исполняемым файлом. Обратный прокси принимает запросы до 24 МБ. Для вложений действует ограничение 20 МБ.

Для отдельного тестового экземпляра PostgreSQL 17 создайте базу campus и роли campus_owner и campus_web. В пустой базе под владельцем выполните 01_schema.sql, 02_operations.sql, 03_verify.sql, initial.sql, 04_api.sql, 05_fixture_enrichment.sql и 06_workflow.sql. Установите собственный пароль роли campus_web отдельно. В строке подключения укажите Search Path=campus,pg_catalog и Timezone=Europe/Moscow. Начальный набор в архиве исходников очищен от хешей. Вызовите python database/account.py s1@example.test и выполните полученный SQL в своей тестовой базе под владельцем. На рабочем сервере учётные записи уже подготовлены.

Сервер принимает токены Bearer на восемь часов. Идентификаторы студентов, права и фильтрация определяются сервером. В журнале используются таблицы PostgreSQL, а состояние редактора расписания и справочников хранится в api_workspace.planning. Согласование и публикация проходят через api_advance. Версия ETag общая для журнала. После HTTP 412 обновите данные и повторите изменение.

Публикация из родительского каталога на .NET 10 SDK

    dotnet publish api -c Release -r linux-x64 --self-contained true -p:PublishSingleFile=true -p:IncludeNativeLibrariesForSelfExtract=true

## Разработка

[Как поднять PostgreSQL и WPF](../database/README.md) · [OpenAPI](openapi.yaml) · [Коллекция Postman](../mobile/Campus.postman_collection.json)

Параметры --local и --postgres-local относятся к WPF. API выбирает режим по ConnectionStrings__Campus. Проверяйте /health перед демонстрацией. Для совместной работы клиентов используется PostgreSQL.
