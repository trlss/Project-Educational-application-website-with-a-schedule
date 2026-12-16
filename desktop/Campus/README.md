# Кампус · JornalSW

Два проекта на .NET 10. Мобильный API находится в `api/`, клиент Windows на WPF — в `desktop/`. ТЗ и SQL команды находятся в соседних разделах репозитория.

## Сборка

Для сборки обоих проектов используйте Windows и .NET 10 SDK.

```powershell
dotnet build Campus.sln -c Release
```

## API для мобильной разработки

```powershell
dotnet run --project api/Campus.Api.csproj --no-launch-profile -- --urls http://0.0.0.0:5080 --environment Development
```

Проверка — `http://localhost:5080/health`. Базовый URL для Android Emulator на том же компьютере — `http://10.0.2.2:5080/api/v1/`. Демо-вход — `student@example.test` с паролем `campus-demo`. Контракт — [OpenAPI](api/openapi.yaml), подробности — [README API](api/README.md).

## Десктоп

```powershell
dotnet run --project desktop/Campus.csproj -c Release
dotnet run --project desktop/Campus.csproj -c Release -- --check
```

В режиме проверки клиент создаёт отчёт в `work/check/check.txt`. Демопрофили и сценарии перечислены в [README десктопа](desktop/README.md).

На текущем этапе WPF использует локальный DemoGateway, а мобильный API — отдельное JSON-хранилище. Подключение WPF к API и общей PostgreSQL остаётся отдельной задачей.
