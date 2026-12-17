# Campus Mobile API

Локальный сервер ASP.NET Core для разработки мобильного клиента. Контракт — openapi.yaml. Данные демонстрационные. Изменения профиля, бронирования и уведомлений сохраняются в JSON. Сессии хранятся в памяти процесса.

## Запуск с .NET 10 SDK

Из папки API выполните:

```powershell
dotnet run --no-launch-profile -- --urls http://0.0.0.0:5080 --environment Development
```

Для запуска опубликованной автономной Windows-сборки из папки с EXE выполните:

```powershell
.\Campus.Api.exe --urls http://0.0.0.0:5080 --environment Development
```

| Где запущен клиент | Базовый URL |
|---|---|
| На том же компьютере | `http://127.0.0.1:5080/api/v1/` |
| Стандартный Android Emulator на том же компьютере | `http://10.0.2.2:5080/api/v1/` |
| Телефон в той же локальной сети | `http://<LAN-IP компьютера>:5080/api/v1/` |

Адрес сервера можно узнать через `ipconfig`. На физическом устройстве проверьте доступность порта с телефона. Для HTTP в отладочной мобильной сборке может понадобиться разрешение cleartext для адреса стенда.

Проверка состояния — `GET /health` от корня хоста. OpenAPI выдаётся по `GET /api/v1/openapi.yaml`.

## Демо-вход

`POST /api/v1/auth/login` принимает JSON `{"email":"student@example.test","password":"campus-demo"}`. Передавайте полученный токен в заголовке `Authorization: Bearer <accessToken>`.

Другие демороли доступны через `teacher@example.test`, `parent@example.test`, `curator@example.test`, `dispatcher@example.test` и `director@example.test`. У второго студента адрес `other@example.test`. Все демороли используют тот же пароль.

После входа проверьте `GET /me` и `GET /schedule?from=YYYY-MM-DD&to=YYYY-MM-DD` с датами текущей недели. Затем проверьте каталог `GET /events`, запись `POST /events/{eventId}/bookings` с телом `{"remindBeforeStart":true}`, `GET /me/bookings` и отмену `DELETE /me/bookings/{bookingId}`. Маршруты в этом абзаце указаны относительно `/api/v1`.
