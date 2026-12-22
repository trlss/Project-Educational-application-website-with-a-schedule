using System.Diagnostics;
using System.Net;
using System.Net.Http;
using System.Net.Http.Json;
using System.Text.Json;

namespace Campus;

sealed class GatewayException(string message) : Exception(message);

sealed class ApiGateway : IDisposable
{
    readonly HttpClient client;
    string? revision;
    public bool Remote { get; }
    public bool SignedIn => client.DefaultRequestHeaders.Authorization != null;
    public static College Empty() => new() { Accounts=[new("Гость","Гость","")] };
    public void Logout()
    {
        if (!SignedIn) return;
        try { using var response = Send(HttpMethod.Post,"../auth/logout"); }
        catch (GatewayException) { }
        finally { client.DefaultRequestHeaders.Authorization = null; }
    }

    public ApiGateway(bool testing)
    {
        Remote = !testing && !Environment.GetCommandLineArgs().Contains("--local");
        if (Remote)
        {
            client = new HttpClient(new HttpClientHandler
            {
                AllowAutoRedirect = false,
                AutomaticDecompression = DecompressionMethods.All
            })
            {
                BaseAddress = Environment.GetCommandLineArgs().Contains("--postgres-local")
                    ? new Uri("http://127.0.0.1:5080/api/v1/desktop/")
                    : new Uri("https://projdnev-api.duckdns.org/api/v1/desktop/"),
                Timeout = Timeout.InfiniteTimeSpan
            };
            return;
        }
        var port = testing ? 15080 : 5080;
        var folder = testing ? Environment.GetEnvironmentVariable("Campus__TestDirectory")
            : Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "JornalSW", "Api");
        if (string.IsNullOrEmpty(folder)) throw new GatewayException("Укажите отдельную папку тестового API.");
        client = new HttpClient(new HttpClientHandler { UseProxy = false, AllowAutoRedirect = false })
        {
            BaseAddress = new Uri($"http://127.0.0.1:{port}/api/v1/desktop/"),
            Timeout = Timeout.InfiniteTimeSpan
        };
        var executable = Path.Combine(AppContext.BaseDirectory, "server", "Campus.Api.exe");
        if (!Ready(testing) && !testing && File.Exists(executable))
        {
            using var server = Process.Start(new ProcessStartInfo(executable, "--urls http://127.0.0.1:5080 --environment Development")
            {
                WorkingDirectory = Path.GetDirectoryName(executable)!, UseShellExecute = false, CreateNoWindow = true
            });
            for (int i = 0; i < 60 && !Ready(false); i++)
            {
                if (server?.HasExited == true) break;
                Thread.Sleep(100);
            }
        }
        var keyFile = Path.Combine(folder, "desktop.key");
        if (!Ready(testing) || !File.Exists(keyFile))
            throw new GatewayException($"Запустите обновлённый Campus.Api в Development на порту {port}.");
        client.DefaultRequestHeaders.Add("X-Campus-Key", File.ReadAllText(keyFile));
    }

    bool Ready(bool testing)
    {
        try
        {
            using var timeout = new CancellationTokenSource(TimeSpan.FromSeconds(6));
            using var response = client.GetAsync("status", timeout.Token).GetAwaiter().GetResult();
            if (!response.IsSuccessStatusCode) return false;
            using var json = JsonDocument.Parse(response.Content.ReadAsStream());
            return json.RootElement.TryGetProperty("testing", out var flag) && flag.GetBoolean() == testing;
        }
        catch (Exception ex) when (ex is HttpRequestException or TaskCanceledException or JsonException) { return false; }
    }

    HttpResponseMessage Send(HttpMethod method, string route, HttpContent? body = null)
    {
        using var request = new HttpRequestMessage(method, route) { Content = body };
        if (method == HttpMethod.Put || route.StartsWith("../planning/")) request.Headers.Add("If-Match", revision);
        try
        {
            var duration = route.StartsWith("files", StringComparison.Ordinal)
                ? TimeSpan.FromMinutes(5) : TimeSpan.FromSeconds(Remote ? 40 : 6);
            using var timeout = new CancellationTokenSource(duration);
            var response = client.SendAsync(request, timeout.Token).GetAwaiter().GetResult();
            if (response.IsSuccessStatusCode || route.EndsWith("login") && response.StatusCode == HttpStatusCode.Unauthorized)
                return response;
            if (response.StatusCode == HttpStatusCode.Conflict)
            {
                using (response)
                {
                    try
                    {
                        using var data = JsonDocument.Parse(response.Content.ReadAsStream());
                        if (data.RootElement.TryGetProperty("code", out var code) && code.GetString() is "schedule" or "overlap")
                            throw new GatewayException(data.RootElement.GetProperty("message").GetString() ?? "Конфликт расписания");
                    }
                    catch (JsonException) { }
                }
            }
            response.Dispose();
            throw new GatewayException(response.StatusCode switch
            {
                HttpStatusCode.Conflict => "Данные изменились или операция недоступна. Обновите журнал.",
                HttpStatusCode.NotFound when route.EndsWith("curator-messages") => "У группы нет назначенного куратора.",
                HttpStatusCode.Forbidden => "Недостаточно прав для этой операции.",
                HttpStatusCode.PreconditionFailed => "Журнал уже изменён. Обновите данные клавишей F5.",
                HttpStatusCode.RequestEntityTooLarge => HomeworkFile.SizeMessage,
                HttpStatusCode.UnsupportedMediaType => "Формат файла не поддерживается или не соответствует расширению. " + HomeworkFile.FormatMessage,
                _ => $"Ошибка API · HTTP {(int)response.StatusCode}. Проверьте сервер и нажмите F5."
            });
        }
        catch (Exception ex) when (ex is HttpRequestException or TaskCanceledException)
        { throw new GatewayException("Нет ответа от API. Проверьте сервер и нажмите F5 для повторной загрузки."); }
    }

    public PlanPreview Preview(PlanRequest request, bool apply = false)
    {
        using var response = Send(HttpMethod.Post, apply ? "../planning/apply" : "../planning/preview", JsonContent.Create(request));
        return response.Content.ReadFromJsonAsync<PlanPreview>().GetAwaiter().GetResult() ?? throw new GatewayException("Пустой расчёт");
    }
    public void ContactCurator(string text)
    {
        using var response = Send(HttpMethod.Post, "../me/curator-messages", JsonContent.Create(new { text }));
    }

    public College Load()
    {
        using var response = Send(HttpMethod.Get, Remote && !SignedIn ? "guest" : "college");
        var value = response.Content.ReadFromJsonAsync<College>().GetAwaiter().GetResult() ?? throw new InvalidDataException();
        revision = response.Headers.ETag?.Tag;
        return value;
    }
    public void Save(College college)
    {
        using var response = Send(HttpMethod.Put, "college", JsonContent.Create(college));
        revision = response.Headers.ETag?.Tag;
    }
    public Person? Login(string email, string password)
    {
        if(Remote)
        {
            using var login=Send(HttpMethod.Post,"../auth/login",JsonContent.Create(new {email=email.Trim(),password}));
            if(!login.IsSuccessStatusCode) return null;
            using var document=JsonDocument.Parse(login.Content.ReadAsStream());
            var token=document.RootElement.GetProperty("accessToken").GetString();
            client.DefaultRequestHeaders.Authorization=new("Bearer",token);
            return new Person("", "", email.Trim());
        }
        using var response = Send(HttpMethod.Post, "login", JsonContent.Create(new { email, password }));
        return response.IsSuccessStatusCode ? response.Content.ReadFromJsonAsync<Person>().GetAwaiter().GetResult() : null;
    }
    public string Upload(string path)
    {
        var name = Path.GetFileName(path);
        if (!HomeworkFile.Allowed(name)) throw new GatewayException(HomeworkFile.FormatMessage);
        using var file = File.OpenRead(path);
        if (file.Length is < 1 or > HomeworkFile.MaxBytes) throw new GatewayException(HomeworkFile.SizeMessage);
        using var content = new StreamContent(file);
        content.Headers.ContentType = new("application/octet-stream");
        using var response = Send(HttpMethod.Post, "files?fileName=" + Uri.EscapeDataString(name), content);
        return response.Content.ReadAsStringAsync().GetAwaiter().GetResult();
    }
    public byte[] Download(string id)
    {
        using var response = Send(HttpMethod.Get, "files/" + Guid.Parse(id).ToString("N"));
        return response.Content.ReadAsByteArrayAsync().GetAwaiter().GetResult();
    }
    public void Dispose() => client.Dispose();
}
