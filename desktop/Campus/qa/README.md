# Воспроизведение проверок

## Локальный WPF

На Windows в папке Campus откройте два терминала PowerShell. Нужны .NET 10 SDK, свободный порт 15080 и новый каталог тестовых данных. Убедитесь, что ConnectionStrings__Campus не задана. Перед каждым прогоном выбирайте новый путь, одинаковый в обоих окнах.

    $env:Campus__TestDirectory=Join-Path $PWD 'work/qa-01'
    dotnet run --project api -c Release --no-launch-profile -- --urls http://127.0.0.1:15080 --environment Development

После запуска API во втором окне

    $env:Campus__TestDirectory=Join-Path $PWD 'work/qa-01'
    dotnet build Campus.sln -c Release
    dotnet desktop/bin/Release/net10.0-windows/jornal_sw.dll --check
    Get-Content work/check/check.txt -Tail 8

Ожидается PASS. Завершите API сочетанием Ctrl+C. В [screens](screens/) включены выбранные снимки. [check.txt](check.txt) фиксирует локальный прогон.

## Общий API

Параметр --server-check читает стенд с тестовыми аккаунтами. Нужны переменные процесса CAMPUS_QA_s1, CAMPUS_QA_t1, CAMPUS_QA_d1, CAMPUS_QA_p1 и CAMPUS_QA_v1. Не публикуйте переменные и снимки реальных пользователей. [online-check.txt](online-check.txt) содержит результаты контрольного прогона от 17 декабря 2026 года.

## Интеграционный сценарий

**integration.py изменяет данные, удаляет пары из черновика и публикует тестовые версии.** Запускайте только на изолированной копии PostgreSQL с тестовыми пользователями. Нужен Linux с sudo к тестовому psql, сервер на 127.0.0.1:15081, база campus_qa_final17 и явная переменная CAMPUS_ALLOW_FIXTURE_TEST=campus_qa_final17. Сценарий использует временные сеансы и фиксированные даты. Для точного повтора нужен снимок с 1 201 проведённой парой и исходным черновиком. Стартовый seed и текущая дата могут отличаться.

[Протокол](integration.txt) содержит роль, путь, HTTP-код, ETag, время в секундах, количество изменений и замечаний, примеры замечаний и штрафы. Две отдельные строки 0 относятся к SQL-проверке conflicts после публикации. [Отчёт](../docs/04-Tests.pdf) описывает методику и ограничения.
