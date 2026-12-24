using Npgsql;
using System.Text.Json;
using Campus;
using Campus.Api;
using Microsoft.AspNetCore.RateLimiting;
using System.Threading.RateLimiting;

internal static partial class ServerRoutes
{
    static CollegeStore Db(HttpContext c) => (CollegeStore)c.Items["db"]!;
    static IResult Error(int status,string code,string message) => Results.Json(new {code,message},statusCode:status);
    public static void Map(WebApplication app,string connectionString)
    {
        var source=NpgsqlDataSource.Create(connectionString);
        app.Lifetime.ApplicationStopped.Register(source.Dispose);
        app.UseResponseCompression();
        app.UseRateLimiter();
        app.MapGet("/health",()=> {
            using var cmd=source.CreateCommand("select revision from api_workspace where id=1");
            return Results.Ok(new {status="ok",database="postgresql",revision=cmd.ExecuteScalar()});
        });
        app.MapGet("/api/v1/openapi.yaml",()=>Results.File(Path.Combine(AppContext.BaseDirectory,"openapi.yaml"),"application/yaml"));
        var api=app.MapGroup("/api/v1");
        api.AddEndpointFilter(async (ctx,next)=>
        {
            var c=ctx.HttpContext;
            c.Response.Headers.CacheControl="no-store";
            var path=c.Request.Path.Value!.TrimEnd('/').ToLowerInvariant();
            var login=path=="/api/v1/auth/login";
            var write=path!="/api/v1/planning/preview" && c.Request.Method!="GET" && !login && path!="/api/v1/auth/logout" && path!="/api/v1/desktop/files";
            try
            {
                await using var connection=await source.OpenConnectionAsync(c.RequestAborted);
                await using var tx=await connection.BeginTransactionAsync(write ? System.Data.IsolationLevel.ReadCommitted : System.Data.IsolationLevel.RepeatableRead);
                var db=new CollegeStore(connection);
                c.Items["db"]=db;
                if(!login) db.Authenticate(c.Request.Headers.Authorization.ToString());
                if(db.User.Role=="guest" && !login && !(c.Request.Method=="GET" &&
                    (path is "/api/v1/departments" or "/api/v1/schedule" or "/api/v1/desktop/status" or "/api/v1/desktop/guest" ||
                     path.StartsWith("/api/v1/events") && !path.EndsWith("bookings"))))
                    throw CollegeStore.Unauthorized();
                if(write) db.Scalar("select revision from api_workspace where id=1 for update");
                if(write) db.Scalar("select set_config('campus.actor',$1,true)",db.User.Id.ToString());
                var result=await next(ctx);
                if(write) db.Advance();
                if(path=="/api/v1/desktop/college" || path.StartsWith("/api/v1/planning/")) c.Response.Headers.ETag=db.Revision;
                await tx.CommitAsync();
                return result;
            }
            catch(ApiError ex){return Error(ex.Status,ex.Code,ex.Message);}
            catch(PostgresException ex) when(ex.SqlState is "P0001" or "P0002" or "23502" or "23505" or "23503" or "23514" or "P0409" or "40001")
            {return Error(409,"conflict","Операция недоступна или запись уже существует.");}
            catch(Exception ex) when(ex is JsonException or FormatException or ArgumentException)
            {return Error(400,"invalid","Проверьте параметры.");}
        });
        api.MapPost("/auth/login",(HttpContext c,LoginBody body)=>new {
            accessToken=Db(c).Login(body.Email??"",body.Password??""),tokenType="Bearer",expiresIn=28800
        }).RequireRateLimiting("login");
        api.MapPost("/auth/logout",(HttpContext c)=>{Db(c).Logout(c.Request.Headers.Authorization.ToString());return Results.NoContent();});
        api.MapGet("/me",(HttpContext c)=>Db(c).Profile());
        api.MapPatch("/me",(HttpContext c,EditProfile body)=>{
            var db=Db(c);
            var me=db.Accounts()[0];
            db.UpdateProfile(me with {Name=body.DisplayName?.Trim()??me.Name,Email=body.Email?.Trim()??me.Email});
            db.Authenticate(c.Request.Headers.Authorization.ToString());
            return db.Profile();
        });
        api.MapGet("/desktop/status",(HttpContext c)=>Db(c).Rows<JsonElement>("""
            select 'ok' status,false testing,(select count(*) from live) lessons,(select count(*) from events) events,
            (select count(*) from assignments where status='published') assignments,
            (select count(*) from assignment_submissions) submissions,(select count(*) from grades) marks,revision from api_workspace
            """).Single());
        api.MapGet("/planning/draft",(HttpContext c)=>{
            var store=Db(c);
            if(store.User.Role is not ("dispatcher" or "director")) throw CollegeStore.Denied();
            var db=store.Read();
            return Results.Ok(new {db.Status,db.TermStart,db.TermEnd,db.Draft,db.Bells,db.Completed,db.Rules});
        });
        IResult Plan(HttpContext c,PlanRequest body,bool save)
        {
            var store=Db(c);
            if(store.User.Role!="dispatcher" && (save || store.User.Role!="director")) throw CollegeStore.Denied();
            if((save || c.Request.Headers.ContainsKey("If-Match")) && c.Request.Headers.IfMatch.ToString()!=store.Revision)
                throw new ApiError(412,"stale","Обновите черновик.");
            if(body.Action=="move" && (body.Day is not DateOnly day || day.Year is <1900 or >2200 || body.Slot is not (>0 and <=100))) throw CollegeStore.Invalid();
            if(body.Action=="build" && (body.Start is not DateOnly first || first.Year is <1900 or >2200 || body.Weeks is <1 or >52 || body.DayIndex is < -1 or >6)) throw CollegeStore.Invalid();
            var db=store.Read();
            if(save && (db.Status!="Черновик" || body.Action=="check")) throw CollegeStore.Conflict();
            var preview=new Schedule(db).Preview(body,c.RequestAborted);
            if(save)
            {
                if(preview.Issues.Count>0) throw new ApiError(409,"schedule",string.Join(" · ",preview.Issues.Take(5)));
                store.SavePlan(db,preview);
            }
            return Results.Ok(preview);
        }
        api.MapPost("/planning/preview",(HttpContext c,PlanRequest body)=>Plan(c,body,false));
        api.MapPost("/planning/apply",(HttpContext c,PlanRequest body)=>Plan(c,body,true));
        api.MapGet("/planning/week-check", (HttpContext c, DateOnly date, string? source, string? group) =>
        {
            var store = Db(c);
            if (store.User.Role is not ("dispatcher" or "director")) throw CollegeStore.Denied();
            source ??= "live";
            if (date.Year is < 1900 or > 2200 || source is not ("live" or "draft"))
                throw CollegeStore.Invalid();
            var db = store.Read();
            var monday = Schedule.Monday(date);
            var lessons = (source == "live" ? db.Live : db.Draft)
                .Where(l => l.Active && Schedule.Week(l.Day, monday)).ToList();
            var duplicates = lessons.GroupBy(l => l.Id).Where(g => g.Count() > 1)
                .Select(g => g.Key).ToHashSet();
            var schedule = new Schedule(db);
            group = string.IsNullOrWhiteSpace(group) ? "Все" : group.Trim();
            var conflicts = new List<object>();
            foreach (var lesson in lessons.Where(l => Schedule.Applies(group, l.Group)))
            {
                c.RequestAborted.ThrowIfCancellationRequested();
                var issues = schedule.Check(lesson, lessons);
                if (duplicates.Contains(lesson.Id)) issues.Add("Повтор идентификатора занятия");
                if (issues.Count > 0) conflicts.Add(new { lesson, issues = issues.Distinct().ToArray() });
            }
            return Results.Ok(new { monday, source, checkedLessons = lessons.Count, conflicts });
        });
        api.MapGet("/planning/compare", (HttpContext c, DateOnly date, string? group) =>
        {
            var store = Db(c);
            if (store.User.Role is not ("dispatcher" or "director")) throw CollegeStore.Denied();
            if (date.Year is < 1900 or > 2200) throw CollegeStore.Invalid();
            if (c.Request.Headers.ContainsKey("If-Match") && c.Request.Headers.IfMatch.ToString() != store.Revision)
                throw new ApiError(412, "stale", "Обновите черновик.");
            var db = store.Read();
            group = string.IsNullOrWhiteSpace(group) ? "Все" : group.Trim();
            var monday = Schedule.Monday(date);
            var schedule = new Schedule(db);
            if (db.Draft.Select(l => l.Id).Distinct().Count() != db.Draft.Count)
                throw new ApiError(409, "schedule", "В черновике повторяются идентификаторы занятий.");
            var variants = Enumerable.Range(-1, 6).Select(day =>
            {
                c.RequestAborted.ThrowIfCancellationRequested();
                var request = new PlanRequest("build", monday, 1, group, day);
                var result = schedule.Preview(request, c.RequestAborted);
                return new { request, result, acceptable = result.Issues.Count == 0 && result.After <= result.Before };
            }).OrderByDescending(v => v.acceptable).ThenBy(v => v.result.Issues.Count)
                .ThenBy(v => v.result.After).ThenBy(v => v.result.Changes.Count).ToArray();
            return Results.Ok(new { monday, group, variants });
        });
        api.MapGet("/desktop/college",(HttpContext c)=>Db(c).Read());
        api.MapGet("/desktop/guest",(HttpContext c)=>{
            var db=Db(c).Read();
            return new College { Groups=db.Groups,Bells=db.Bells,Events=db.Events,SubjectDepartments=db.SubjectDepartments,
                Live=db.Live.Where(l=>l.Subgroup=="").Select(l=>l with {Teacher="",Link="",ReplacementFor=""}).ToList(),
                Accounts=[new("Гость","Гость","")] };
        });
        api.MapPut("/desktop/college",(HttpContext c,College body)=>{
            var db=Db(c);
            if(c.Request.Headers.IfMatch.ToString()!=db.Revision) throw new ApiError(412,"stale","Обновите журнал.");
            db.Apply(body);
            return Results.NoContent();
        });
        api.MapPost("/desktop/files",async (HttpContext c, CancellationToken ct)=>{
            var db=Db(c);
            if(db.User.Role is not ("teacher" or "dispatcher" or "student")) throw CollegeStore.Denied();
            var (length,name) = HomeworkUpload.Validate(c.Request);
            if (db.User.Role == "student" && name.Length == 0)
                throw new ApiError(400,"file_name","Укажите имя файла в параметре fileName.");
            var content = new byte[length];
            await c.Request.Body.ReadExactlyAsync(content, ct);
            using (var file = new MemoryStream(content, writable: false))
                HomeworkUpload.CheckFormat(file, name);
            var id=(Guid)db.Scalar("insert into api_files(owner_id,content,file_name) values($1,$2,$3) returning id",db.User.Id,content,name)!;
            return Results.Text(id.ToString("N"));
        }).RequireRateLimiting("homework-upload");
        api.MapGet("/desktop/files/{id:guid}",(HttpContext c,Guid id)=>{
            var db=Db(c);
            var key = id.ToString("N");
            if(!db.Tasks().Any(a=>a.AttachmentKey==key) && !db.Answers().Any(a=>a.AttachmentKey==key))
                throw CollegeStore.Denied();
            return Results.File((byte[])(db.Scalar("select content from api_files where id=$1",id)??throw CollegeStore.Missing()),"application/octet-stream");
        });
        api.MapGet("/departments",(HttpContext c)=>Departments(Db(c)));
        api.MapGet("/schedule",(HttpContext c,DateOnly from,DateOnly to,Guid? departmentId,string? group,string? teacher)=>
            ScheduleRows(Db(c),from,to,departmentId,group,teacher));
        api.MapPost("/me/curator-messages",(HttpContext c,CuratorMessage body)=>{
            var db=Db(c);
            if(db.User.Role is not ("student" or "parent")) throw CollegeStore.Denied();
            if(string.IsNullOrWhiteSpace(body.Text) || body.Text.Length>2000) throw CollegeStore.Invalid();
            if(db.Execute("""
                insert into notifications(recipient_id,category,title,body,created_at)
                select distinct c.curator_id,'message',$1,$2,now()
                from group_curators c join study_groups g on g.id=c.group_id join users u on u.id=c.curator_id
                where g.code=$3 and c.valid_from<=current_date and (c.valid_to is null or c.valid_to>current_date)
                  and u.status='active'
                """,db.User.Name+" · "+db.User.Cohort,body.Text.Trim(),db.User.Cohort)==0) throw CollegeStore.Missing();
            return Results.NoContent();
        });
        api.MapGet("/me/deadlines",(HttpContext c,DateOnly from,DateOnly to)=>{
            Dates(from,to);
            var db=Db(c);
            return db.Tasks().Where(t=>DateOnly.FromDateTime(t.DueAt)>=from && DateOnly.FromDateTime(t.DueAt)<=to)
                .Select(t=>new {id=Guid.Parse(t.Id),t.Title,description=t.Details,dueAt=Offset(t.DueAt),departmentId=db.User.DepartmentId??Departments(db)[0].Id}).ToArray();
        });
        api.MapGet("/me/assignments",(HttpContext c)=>Db(c).Tasks().Select(a=>new
        {
            a.Id,a.Group,a.Author,a.Title,a.Details,a.Subject,dueAt=Offset(a.DueAt),a.MaxPoints,a.AttachmentName,a.AttachmentKey
        }).ToArray());
        api.MapGet("/me/submissions",(HttpContext c)=>Db(c).Answers().Select(s=>new
        {
            s.TaskId,s.StudentEmail,s.Answer,at=Offset(s.At),s.Points,s.Feedback,s.AttachmentName,s.AttachmentKey
        }).ToArray());
        api.MapPost("/me/assignments/{id:guid}/submit",(HttpContext c,Guid id,AnswerBody body)=>{
            Db(c).Submit(id,body.Answer,body.AttachmentKey);return Results.NoContent();
        });
        api.MapGet("/teacher/lessons/{lessonId:guid}/journal", (HttpContext c, Guid lessonId) =>
            Db(c).TeacherJournal(lessonId));
        api.MapPut("/teacher/lessons/{lessonId:guid}/students/{studentId:guid}/grade",
            (HttpContext c, Guid lessonId, Guid studentId, TeacherMarkBody body) =>
            {
                Db(c).SetTeacherMark(lessonId, studentId, body.Value, body.Comment, attendance: false);
                return Results.NoContent();
            });
        api.MapPut("/teacher/lessons/{lessonId:guid}/students/{studentId:guid}/attendance",
            (HttpContext c, Guid lessonId, Guid studentId, TeacherMarkBody body) =>
            {
                Db(c).SetTeacherMark(lessonId, studentId, body.Value, body.Comment, attendance: true);
                return Results.NoContent();
            });
        api.MapPost("/teacher/assignments", (HttpContext c, TeacherAssignmentBody body) =>
        {
            if (body.DueAt is not DateTimeOffset dueAt) throw CollegeStore.Invalid();
            Guid? attachmentKey = null;
            if (!string.IsNullOrEmpty(body.AttachmentKey))
            {
                if (!Guid.TryParse(body.AttachmentKey, out var key)) throw CollegeStore.Invalid();
                attachmentKey = key;
            }
            var a = Db(c).CreateTeacherAssignment(body.Group, body.Subject, body.Title, body.Details,
                dueAt, body.MaxPoints, body.NotifyGroup, attachmentKey, body.AttachmentName);
            return Results.Json(new
            {
                a.Id, a.Group, a.Author, a.Title, a.Details, a.Subject, dueAt = Offset(a.DueAt),
                a.MaxPoints, a.AttachmentName, a.AttachmentKey
            }, statusCode: 201);
        });
        api.MapGet("/me/grades",(HttpContext c)=>{
            var db=Db(c);
            var lessons=db.Planning(false).Live.ToDictionary(l=>l.Id);
            return db.Marks().Select(m=>new {m.LessonId,m.Student,m.Value,m.Comment,m.Presence,
                subject=lessons.GetValueOrDefault(m.LessonId)?.Subject,day=lessons.GetValueOrDefault(m.LessonId)?.Day}).ToArray();
        });
        MapEvents(api);
        MapMobile65(api,app,source);
    }
    record CuratorMessage(string Text);
    record AnswerBody(string? Answer, string? AttachmentKey);
    record TeacherMarkBody(string? Value, string? Comment);
    record TeacherAssignmentBody(string? Group, string? Subject, string? Title, string? Details,
        DateTimeOffset? DueAt, int MaxPoints = 5, bool NotifyGroup = false,
        string? AttachmentKey = null, string? AttachmentName = null);
    static List<Department> Departments(CollegeStore db)=>db.Rows<Department>("select id,name,description from departments order by code");
    static DateTimeOffset Offset(DateTime value)=>new(DateTime.SpecifyKind(value,DateTimeKind.Unspecified),TimeSpan.FromHours(3));
    static void Dates(DateOnly? from,DateOnly? to)
    {
        if(from.HasValue && to.HasValue && to.Value.DayNumber-from.Value.DayNumber is <0 or >30) throw CollegeStore.Invalid();
    }
    static object ScheduleRows(CollegeStore db,DateOnly from,DateOnly to,Guid? department,string? group,string? teacher)
    {
        Dates(from,to);
        var data=db.Planning(false);
        var deps=Departments(db);
        var actor=db.User;
        var dataSubgroup=actor.Role is "student" or "parent" ? db.Accounts()[0].Subgroup : "";
        var rows=data.Live.Where(l=>l.Day>=from && l.Day<=to && (group==null || l.Group==group) &&
            (teacher==null || l.Teacher.Contains(teacher,StringComparison.OrdinalIgnoreCase)));
        rows=actor.Role switch {
            "guest"=>rows.Where(l=>l.Subgroup==""),
            "teacher"=>rows.Where(l=>l.Teacher==actor.Name),
            "student" or "parent"=>rows.Where(l=>l.Group==actor.Cohort && Schedule.Matches(l.Subgroup,dataSubgroup)),
            _=>rows
        };
        return rows.Where(l=>data.Time(l)!=null).Select(l=>{
            var time=data.Time(l)!;
            var dep=deps.Find(d=>d.Name==data.Groups.Find(g=>g.Name==l.Group)?.Department)??deps[0];
            return new Campus.Api.Lesson(Guid.Parse(l.Id),dep.Id,l.Group,l.Subgroup==""?null:l.Subgroup,l.Subject,
                l.Format switch {"Практика"=>"practice","Семинар"=>"seminar","Проект"=>"project",_=>"lecture"},
                Offset(l.Day.ToDateTime(time.Start)),Offset(l.Day.ToDateTime(time.End)),l.Room,actor.Role=="guest"?"":l.Teacher,
                !l.Active?"cancelled":l.Format=="Онлайн"?"online":l.ReplacementFor!=""?"substituted":"scheduled",actor.Role=="guest"||l.Link==""?null:l.Link);
        }).Where(l=>department==null||l.DepartmentId==department).OrderBy(l=>l.StartsAt).ToArray();
    }
    static object Page<T>(IEnumerable<T> rows,int? limit,string? cursor)
    {
        if(!int.TryParse(cursor??"0",out var offset)||offset<0||limit is <1 or >100) throw CollegeStore.Invalid();
        int n=limit??20;
        var items=rows.Skip(offset).Take(n+1).ToList();
        return new {items=items.Take(n),nextCursor=items.Count>n?(offset+n).ToString():null};
    }
    static void MapEvents(RouteGroupBuilder api)
    {
        const string events="""
            select e.id,e.department_id "departmentId",e.title,e.type,e.starts_at "startsAt",e.ends_at "endsAt",
            coalesce(r.number,e.location_text,'') venue,coalesce(u.display_name,e.external_speaker,'') speaker,
            e.capacity,e.status,e.description,e.outcomes,e.audience,s.free "availableSeats"
            from events e join event_seats s on e.id=s.id left join rooms r on r.id=e.room_id left join users u on e.speaker_id=u.id
            """;
        api.MapGet("/events",(HttpContext c,string? q,Guid? departmentId,string? type,DateOnly? from,DateOnly? to,bool? hasSeats,int? limit,string? cursor)=>{
            Dates(from,to);
            var rows=Db(c).Rows<JsonElement>(events+" order by e.starts_at,e.id").Where(e=>{
                var date=e.GetProperty("startsAt").GetDateTimeOffset();
                var day=DateOnly.FromDateTime(date.DateTime);
                return (q==null||e.ToString().Contains(q,StringComparison.OrdinalIgnoreCase)) &&
                    (departmentId==null||e.GetProperty("departmentId").GetGuid()==departmentId) &&
                    (type==null||e.GetProperty("type").GetString()==type) && (from==null||day>=from) && (to==null||day<=to) &&
                    (hasSeats!=true||date>DateTimeOffset.UtcNow&&e.GetProperty("status").GetString()=="scheduled"&&e.GetProperty("availableSeats").GetInt32()>0);
            });
            return Page(rows,limit,cursor);
        });
        api.MapGet("/events/{eventId:guid}",(HttpContext c,Guid eventId)=>
            Db(c).Rows<JsonElement>(events+" where e.id=$1",eventId).SingleOrDefault() is {ValueKind:JsonValueKind.Object} ev ? ev : throw CollegeStore.Missing());
        List<JsonElement> Bookings(CollegeStore db)=>db.Rows<JsonElement>("""
            select b.id,b.confirmation_code "confirmationCode",row_to_json(x) event,b.booked_at "createdAt",
            b.remind_before_minutes is not null "remindBeforeStart" from event_bookings b join (
            """+events+") x on x.id=b.event_id where b.student_id=$1 and b.status='active' order by b.booked_at desc",db.User.Id);
        api.MapGet("/me/bookings",(HttpContext c,int? limit,string? cursor)=>Page(Bookings(Db(c)),limit,cursor));
        api.MapPost("/events/{eventId:guid}/bookings",(HttpContext c,Guid eventId,BookingBody body)=>{
            var db=Db(c);
            var id=db.Book(eventId,body.RemindBeforeStart);
            return Results.Json(Bookings(db).Single(b=>b.GetProperty("id").GetGuid()==id),statusCode:201);
        });
        api.MapDelete("/me/bookings/{bookingId:guid}",(HttpContext c,Guid bookingId)=>{Db(c).Cancel(bookingId);return Results.NoContent();});
        api.MapGet("/me/notification-settings",(HttpContext c)=>{
            var o=Db(c).Options();return new Campus.Api.Settings(o[0],o[1],o[2],o[3],o[4]);
        });
        api.MapPut("/me/notification-settings",(HttpContext c,Campus.Api.Settings s)=>{
            var db=Db(c);var o=db.Options();
            db.Preferences([s.Schedule,s.Deadlines,s.EventBookings,s.DepartmentNews,s.EmailDigest,o[5],o[6]]);
            return s;
        });
        api.MapGet("/me/notifications",(HttpContext c,string? type,bool? unread,int? limit,string? cursor)=>{
            var db=Db(c);
            var rows=db.Rows<JsonElement>("""
                select id,category type,title,body message,created_at "createdAt",read_at "readAt"
                from notifications where recipient_id=$1 order by created_at desc,id
                """,db.User.Id);
            var count=rows.Count(x=>x.GetProperty("readAt").ValueKind==JsonValueKind.Null);
            var page=JsonSerializer.SerializeToElement(Page(rows.Where(x=>(type==null||x.GetProperty("type").GetString()==type)
                &&(unread!=true||x.GetProperty("readAt").ValueKind==JsonValueKind.Null)),limit,cursor));
            return new {items=page.GetProperty("items"),nextCursor=page.GetProperty("nextCursor"),unreadCount=count};
        });
        api.MapPut("/me/notifications/{notificationId:guid}/read",(HttpContext c,Guid notificationId)=>{
            var db=Db(c);
            if(db.Execute("update notifications set read_at=coalesce(read_at,now()) where id=$1 and recipient_id=$2",notificationId,db.User.Id)==0) throw CollegeStore.Missing();
            return Results.NoContent();
        });
        api.MapPost("/me/notifications/read-all",(HttpContext c)=>{
            var db=Db(c);
            return new {updatedCount=db.Execute("update notifications set read_at=now() where recipient_id=$1 and read_at is null",db.User.Id)};
        });
    }
}
