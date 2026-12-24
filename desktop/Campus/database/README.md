# PostgreSQL 17

Скрипты предназначены для новой пустой учебной базы. Не запускайте начальную загрузку на общей базе или поверх существующих таблиц.

1. Создайте роли campus_owner и campus_web, задайте независимые локальные пароли. Создайте базу campus под владельцем campus_owner.
2. От имени владельца примените 01_schema.sql, 02_operations.sql, 03_verify.sql, initial.sql, 04_api.sql, 05_fixture_enrichment.sql, 06_workflow.sql, 07_homework_files.sql, 08_mobile.sql именно в таком порядке. Используйте psql с -v ON_ERROR_STOP=1. initial.sql содержит синтетические данные без паролей стенда.
3. Для Docker Compose задайте POSTGRES_PASSWORD в окружении. При первом запуске compose.yaml создаёт владельца и выполняет только 01–03. Создайте роль campus_web и выполните остальные скрипты начиная с initial.sql.
4. Выполните python account.py s1@example.test. Скрипт запросит локальный пароль и выведет SQL для задания его хеша. Выполните SQL в тестовой базе. Повторите для t1, d1 и v1 с доменом example.test.
5. Задайте ConnectionStrings__Campus в окружении процесса API. Используйте Host=127.0.0.1, Database=campus, Username=campus_web, локальный пароль, Search Path=campus,pg_catalog и Timezone=Europe/Moscow. Не сохраняйте строку подключения в Git.
6. Из каталога Campus запустите API и проверьте http://127.0.0.1:5080/health. Ожидается database со значением postgresql.

    dotnet run --project api --no-launch-profile -- --urls http://127.0.0.1:5080

Для подключения WPF с того же компьютера выполните во втором терминале

    dotnet run --project desktop -- --postgres-local

generate.mjs и вспомогательные SQL-примеры предназначены для отдельных экспериментов с данными. Полная начальная загрузка уже включена в initial.sql.
