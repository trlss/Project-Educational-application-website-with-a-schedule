using System.Net;
using System.Security.Cryptography;
using System.Text.Json;
using Campus;

internal sealed class DesktopApi
{
    readonly object gate = new();
    readonly string file;
    readonly string attachments;
    readonly string key;
    readonly bool testing;
    readonly JsonSerializerOptions json = new(JsonSerializerDefaults.Web)
    {
        RespectNullableAnnotations = true
    };
    College college;
    string version = NewVersion();

    static string NewVersion() => $"\"{Guid.NewGuid():N}\"";

    DesktopApi(IConfiguration config)
    {
        var root = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "JornalSW");
        testing = config["Campus:TestDirectory"] is { Length: > 0 };
        var directory = testing ? Path.GetFullPath(config["Campus:TestDirectory"]!) : Path.Combine(root, "Api");
        Directory.CreateDirectory(directory);
        file = Path.Combine(directory, "college.json");
        attachments = Path.Combine(directory, "homework-files");
        Directory.CreateDirectory(attachments);
        var keyFile = Path.Combine(directory, "desktop.key");
        if (!File.Exists(keyFile)) File.WriteAllText(keyFile, Convert.ToHexString(RandomNumberGenerator.GetBytes(32)));
        key = File.ReadAllText(keyFile);
        var legacy = Path.Combine(root, "Desktop", "campus-demo.json");
        var source = File.Exists(file) ? file : !testing && File.Exists(legacy) ? legacy : null;
        college = source == null ? CollegeSeed.Seed() :
            JsonSerializer.Deserialize<College>(File.ReadAllBytes(source), json) ?? throw new InvalidDataException();
        if (!File.Exists(file))
        {
            if (source != null)
                foreach (var task in college.Assignments)
                {
                    if (!Guid.TryParseExact(task.AttachmentKey, "N", out _)) continue;
                    var old = Path.Combine(root, "Desktop", "homework-files", task.AttachmentKey);
                    if (File.Exists(old)) File.Copy(old, Path.Combine(attachments, task.AttachmentKey), true);
                }
            Persist(college);
        }
    }

    void Persist(College value)
    {
        var temp = file + "." + Guid.NewGuid().ToString("N");
        try
        {
            File.WriteAllBytes(temp, JsonSerializer.SerializeToUtf8Bytes(value, json));
            File.Move(temp, file, true);
        }
        finally { File.Delete(temp); }
    }

    public static void Map(WebApplication app, string password)
    {
        var store = new DesktopApi(app.Configuration);
        var routes = app.MapGroup("/api/v1/desktop");
        routes.AddEndpointFilter((ctx, next) =>
        {
            var http = ctx.HttpContext;
            if (http.Connection.RemoteIpAddress is not { } ip || !IPAddress.IsLoopback(ip) ||
                http.Request.Headers.ContainsKey("Origin"))
                return ValueTask.FromResult<object?>(Results.StatusCode(403));
            http.Response.Headers.CacheControl = "no-store";
            if (http.Request.Path != "/api/v1/desktop/status" &&
                (http.Request.Headers["X-Campus-Key"].ToString() != store.key || store.key.Length != 64))
                return ValueTask.FromResult<object?>(Results.Unauthorized());
            return next(ctx);
        });
        routes.MapGet("/status", () =>
        {
            lock (store.gate)
            {
                var db = store.college;
                return Results.Ok(new { status = "ok", store.testing, lessons = db.Live.Count,
                    events = db.Events.Count, assignments = db.Assignments.Count, submissions = db.Submissions.Count,
                    marks = db.Marks.Count, revision = store.version.Trim('"') });
            }
        });
        routes.MapPost("/login", (Campus.Api.LoginBody login) =>
        {
            lock (store.gate)
            {
                var account = store.college.Accounts.Find(a => a.Email.Equals(login.Email?.Trim(), StringComparison.OrdinalIgnoreCase));
                return account != null && login.Password == password ? Results.Ok(account) : Results.Unauthorized();
            }
        });
        routes.MapGet("/college", (HttpContext http) =>
        {
            lock (store.gate)
            {
                http.Response.Headers.ETag = store.version;
                return Results.Json(store.college, store.json);
            }
        });
        routes.MapPut("/college", (Delegate)store.Update);
        routes.MapPost("/files", store.Upload);
        routes.MapGet("/files/{id:guid}", (Guid id) =>
        {
            var path = Path.Combine(store.attachments, id.ToString("N"));
            return File.Exists(path) ? Results.File(path, "application/octet-stream") : Results.NotFound();
        });
    }

    async Task<IResult> Update(HttpContext http)
    {
        College? next;
        try { next = await http.Request.ReadFromJsonAsync<College>(json); }
        catch (JsonException) { return Results.BadRequest(); }
        if (next == null || next.Accounts.Count == 0 || next.Groups.Count == 0) return Results.BadRequest();
        lock (gate)
        {
            if (http.Request.Headers.IfMatch.ToString() != version) return Results.StatusCode(412);
            Persist(next);
            college = next;
            http.Response.Headers.ETag = version = NewVersion();
            return Results.NoContent();
        }
    }

    async Task<IResult> Upload(HttpRequest request)
    {
        string name;
        try { (_, name) = HomeworkUpload.Validate(request); }
        catch (ApiError error) { return Results.Json(new { code = error.Code, message = error.Message }, statusCode: error.Status); }
        var id = Guid.NewGuid().ToString("N");
        var path = Path.Combine(attachments, id);
        try
        {
            await using (var stream = File.Create(path))
            {
                await request.Body.CopyToAsync(stream, request.HttpContext.RequestAborted);
                stream.Position = 0;
                HomeworkUpload.CheckFormat(stream, name);
            }
            return Results.Text(id);
        }
        catch (ApiError error)
        {
            File.Delete(path);
            return Results.Json(new { code = error.Code, message = error.Message }, statusCode: error.Status);
        }
        catch { File.Delete(path); throw; }
    }
}
