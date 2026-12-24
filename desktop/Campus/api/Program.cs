using Microsoft.AspNetCore.RateLimiting;
using Campus.Api;
using System.Security.Cryptography;
using System.Net.Mail;

var builder=WebApplication.CreateBuilder(args);
builder.Services.AddResponseCompression(o=>o.EnableForHttps=true);
builder.Services.AddRateLimiter(o=>{
    o.RejectionStatusCode=429;
    o.AddFixedWindowLimiter("login",l=>{l.PermitLimit=50;l.Window=TimeSpan.FromMinutes(1);});
    o.AddConcurrencyLimiter("mobile-push", l=>{l.PermitLimit=100;l.QueueLimit=0;});
    o.AddConcurrencyLimiter("homework-upload", l=>{l.PermitLimit=2;l.QueueLimit=0;});
});
var app=builder.Build();
app.MapGet("/", () => new
{
    name = "Campus API",
    version = "1.0",
    status = "running",
    health = "/health",
    documentation = "/api/v1/openapi.yaml"
});
if(builder.Configuration.GetConnectionString("Campus") is string pg)
{
    ServerRoutes.Map(app,pg);
    app.Run();
    return;
}
var password=builder.Configuration["Campus:DemoPassword"] ?? (app.Environment.IsDevelopment()?"campus-demo":throw new InvalidOperationException("Set Campus__DemoPassword."));
var state=new DemoState(builder.Configuration["Campus:DataFile"] ?? "data/demo.json");
var api=app.MapGroup("/api/v1");
app.MapGet("/health",()=>new {status="ok"});
api.MapGet("/openapi.yaml",()=>Results.File(Path.Combine(AppContext.BaseDirectory,"local.openapi.yaml"),"application/yaml"));

api.AddEndpointFilter((context,next)=>{
    lock(state)
    {
        try{return next(context);}
        catch(ApiError error){return ValueTask.FromResult<object?>(Results.Json(new {error.Code,error.Message},statusCode:error.Status));}
    }
});
Person? Account(HttpContext context,bool required=true)
{
    var header=context.Request.Headers.Authorization.ToString();
    if(header.StartsWith("Bearer ",StringComparison.OrdinalIgnoreCase) &&
        state.Sessions.TryGetValue(header[7..],out var session) && session.Expires>DateTimeOffset.UtcNow)
        return state.People.Single(x=>x.Id==session.UserId);
    if(required || header.Length>0)throw new ApiError(401,"unauthorized","Требуется действующая сессия.");
    return null;
}
object Profile(Person p)=>new {p.Id,p.DisplayName,p.Email,p.Group,p.Role,departmentId=p.Group=="ИТ-21"?DemoState.Id(2):p.Group==null?(Guid?)null:DemoState.Id(1)};
object EventDto(Event e)=>new {e.Id,e.DepartmentId,e.Title,e.Type,e.StartsAt,e.EndsAt,e.Venue,e.Speaker,e.Capacity,e.Status,e.Description,e.Outcomes,e.Audience,availableSeats=e.Capacity-state.Bookings.Count(x=>x.EventId==e.Id)};
object BookingDto(Booking b)=>new {b.Id,b.ConfirmationCode,b.CreatedAt,b.RemindBeforeStart,@event=EventDto(state.Events.Single(x=>x.Id==b.EventId))};
Event FindEvent(Guid id)=>state.Events.Find(x=>x.Id==id)??throw new ApiError(404,"not_found","Событие не найдено.");
DateOnly MoscowDate(DateTimeOffset t)=>DateOnly.FromDateTime(t.ToOffset(TimeSpan.FromHours(3)).Date);
void Dates(DateOnly? from,DateOnly? to)
{
    if(from.HasValue && to.HasValue && (to.Value.DayNumber-from.Value.DayNumber is <0 or >30))
        throw new ApiError(400,"invalid_dates","Укажите период до 31 дня.");
}
bool InRange(DateTimeOffset date,DateOnly? from,DateOnly? to)=>
    (!from.HasValue||MoscowDate(date)>=from.Value)&&(!to.HasValue||MoscowDate(date)<=to.Value);
(int Offset,int Size) Page(string? cursor,int? limit)
{
    int offset=0,size=limit??20;
    if((cursor!=null && (!int.TryParse(cursor,out offset)||offset<0)) || size is <1 or >100)
        throw new ApiError(400,"invalid_pagination","Проверьте cursor и limit.");
    return (offset,size);
}
string? Cursor(int count,int offset,int size)=>count-(long)offset>size?(offset+size).ToString():null;

api.MapPost("/auth/login",(LoginBody body)=>{
    var account=state.People.Find(x=>x.Email.Equals(body.Email,StringComparison.OrdinalIgnoreCase));
    if(account==null||!CryptographicOperations.FixedTimeEquals(System.Text.Encoding.UTF8.GetBytes(body.Password??""),System.Text.Encoding.UTF8.GetBytes(password)))
        throw new ApiError(401,"invalid_credentials","Неверная почта или пароль.");
    foreach(var key in state.Sessions.Where(x=>x.Value.Expires<=DateTimeOffset.UtcNow).Select(x=>x.Key).ToList()) state.Sessions.Remove(key);
    var token=Convert.ToHexString(RandomNumberGenerator.GetBytes(32));
    state.Sessions[token]=new(account.Id,DateTimeOffset.UtcNow.AddHours(8));
    return Results.Ok(new {accessToken=token,tokenType="Bearer",expiresIn=28800});
});
api.MapPost("/auth/logout",(HttpContext c)=>{Account(c);state.Sessions.Remove(c.Request.Headers.Authorization.ToString()[7..]);return Results.NoContent();});
api.MapGet("/departments",()=>state.Departments);
api.MapGet("/schedule",(HttpContext c,DateOnly from,DateOnly to,Guid? departmentId,string? group,string? teacher)=>{
    Dates(from,to);
    var p=Account(c,false);
    var rows=state.Lessons.Where(x=>InRange(x.StartsAt,from,to)&&(departmentId==null||departmentId==x.DepartmentId)&&
        (group==null||group==x.Group)&&(teacher==null||x.Teacher.Contains(teacher,StringComparison.OrdinalIgnoreCase)));
    rows=p?.Role switch {
        "student"=>rows.Where(x=>x.Group==p.Group&&(x.Subgroup==null||x.Subgroup==p.Subgroup)),
        "parent"=>rows.Where(x=>x.Group==p.ChildGroup&&(x.Subgroup==null||x.Subgroup=="А")),
        "curator"=>rows.Where(x=>x.Group==p.Group),
        "teacher"=>rows.Where(x=>x.Teacher=="Елена Соколова"),
        "dispatcher" or "director"=>rows,
        _=>rows.Where(x=>x.Subgroup==null).Select(x=>x with {Teacher="",MeetingUrl=null})
    };
    return rows.OrderBy(x=>x.StartsAt).ToArray();
});
api.MapGet("/me",(HttpContext c)=>Profile(Account(c)!));
api.MapPatch("/me",(HttpContext c,EditProfile body)=>{
    var p=Account(c)!;
    var name=body.DisplayName?.Trim()??p.DisplayName;
    var email=body.Email?.Trim()??p.Email;
    if((body.Email==null&&body.DisplayName==null)||name.Length is <1 or >120||!MailAddress.TryCreate(email,out var parsed)||parsed.Address!=email)
        throw new ApiError(400,"invalid_profile","Проверьте имя и почту.");
    if(state.People.Any(x=>x.Id!=p.Id&&x.Email.Equals(email,StringComparison.OrdinalIgnoreCase)))
        throw new ApiError(409,"email_in_use","Эта почта занята.");
    var updated=p with {Email=email,DisplayName=name};
    state.People[state.People.IndexOf(p)]=updated;
    state.Save();
    return Profile(updated);
});
api.MapGet("/me/deadlines",(HttpContext c,DateOnly from,DateOnly to)=>{
    Dates(from,to);var p=Account(c)!;
    var due=state.Events[0].StartsAt.AddHours(8);
    return p.Role=="student"&&p.Group=="ДИ-31"&&InRange(due,from,to)?
        Results.Ok(new[]{new {id=DemoState.Id(300),title="Макет в Figma",description="Задание по дизайну",dueAt=due,departmentId=DemoState.Id(1)}}):Results.Ok(Array.Empty<object>());
});
api.MapGet("/events",(string? q,Guid? departmentId,string? type,DateOnly? from,DateOnly? to,bool? hasSeats,int? limit,string? cursor)=>{
    Dates(from,to);var (offset,size)=Page(cursor,limit);
    var rows=state.Events.Where(e=>(departmentId==null||departmentId==e.DepartmentId)&&(type==null||type==e.Type)&&
        InRange(e.StartsAt,from,to)&&(hasSeats!=true||e.StartsAt>DateTimeOffset.UtcNow&&e.Capacity>state.Bookings.Count(x=>x.EventId==e.Id))&&
        (q==null||$"{e.Title} {e.Description} {e.Speaker}".Contains(q,StringComparison.OrdinalIgnoreCase))).OrderBy(x=>x.StartsAt).ToArray();
    return new {items=rows.Skip(offset).Take(size).Select(EventDto).ToArray(),nextCursor=Cursor(rows.Length,offset,size)};
});
api.MapGet("/events/{eventId:guid}",(Guid eventId)=>EventDto(FindEvent(eventId)));
api.MapPost("/events/{eventId:guid}/bookings",(HttpContext c,Guid eventId,BookingBody body)=>{
    var p=Account(c)!;var e=FindEvent(eventId);
    if(p.Role!="student")throw new ApiError(403,"forbidden","Запись доступна студенту.");
    if(e.Status!="scheduled"||e.StartsAt<=DateTimeOffset.UtcNow)throw new ApiError(409,"event_closed","Запись закрыта.");
    if(state.Bookings.Exists(x=>x.UserId==p.Id&&x.EventId==eventId))throw new ApiError(409,"booking_exists","Вы уже записаны.");
    if(state.Bookings.Count(x=>x.EventId==eventId)>=e.Capacity)throw new ApiError(409,"event_full","Свободных мест нет.");
    var id=Guid.NewGuid();
    var booking=new Booking(id,p.Id,eventId,$"KMP-{DateTime.UtcNow.Year}-{id.ToString("N")[..12]}",DateTimeOffset.UtcNow,body.RemindBeforeStart);
    state.Bookings.Add(booking);
    state.Notices.Add(new(Guid.NewGuid(),p.Id,"event","Запись подтверждена",e.Title,DateTimeOffset.UtcNow));
    state.Save();
    return Results.Json(BookingDto(booking),statusCode:201);
});
api.MapGet("/me/bookings",(HttpContext c,int? limit,string? cursor)=>{
    var p=Account(c)!;var (offset,size)=Page(cursor,limit);
    var rows=state.Bookings.Where(x=>x.UserId==p.Id).OrderByDescending(x=>x.CreatedAt).ToArray();
    return new {items=rows.Skip(offset).Take(size).Select(BookingDto).ToArray(),nextCursor=Cursor(rows.Length,offset,size)};
});
api.MapDelete("/me/bookings/{bookingId:guid}",(HttpContext c,Guid bookingId)=>{
    var p=Account(c)!;
    if(state.Bookings.RemoveAll(x=>x.UserId==p.Id&&x.Id==bookingId)==0)throw new ApiError(404,"not_found","Запись не найдена.");
    state.Save();return Results.NoContent();
});
api.MapGet("/me/notification-settings",(HttpContext c)=>state.Settings.GetValueOrDefault(Account(c)!.Id,new(true,true,true,false,false)));
api.MapPut("/me/notification-settings",(HttpContext c,Settings settings)=>{
    state.Settings[Account(c)!.Id]=settings;state.Save();return settings;
});
api.MapGet("/me/notifications",(HttpContext c,string? type,bool? unread,int? limit,string? cursor)=>{
    var p=Account(c)!;var (offset,size)=Page(cursor,limit);
    var mine=state.Notices.Where(x=>x.UserId==p.Id).ToArray();
    var rows=mine.Where(x=>(type==null||x.Type==type)&&(unread!=true||x.ReadAt==null)).OrderByDescending(x=>x.CreatedAt).ToArray();
    return new {items=rows.Skip(offset).Take(size).Select(n=>new {n.Id,n.Type,n.Title,n.Message,n.CreatedAt,n.ReadAt}).ToArray(),
        nextCursor=Cursor(rows.Length,offset,size),unreadCount=mine.Count(x=>x.ReadAt==null)};
});
api.MapPut("/me/notifications/{notificationId:guid}/read",(HttpContext c,Guid notificationId)=>{
    var p=Account(c)!;var i=state.Notices.FindIndex(x=>x.UserId==p.Id&&x.Id==notificationId);
    if(i<0)throw new ApiError(404,"not_found","Уведомление не найдено.");
    if(state.Notices[i].ReadAt==null){state.Notices[i]=state.Notices[i] with {ReadAt=DateTimeOffset.UtcNow};state.Save();}
    return Results.NoContent();
});
api.MapPost("/me/notifications/read-all",(HttpContext c)=>{
    var p=Account(c)!;int updatedCount=0;
    for(int i=0;i<state.Notices.Count;i++)
        if(state.Notices[i].UserId==p.Id&&state.Notices[i].ReadAt==null)
        {state.Notices[i]=state.Notices[i] with {ReadAt=DateTimeOffset.UtcNow};updatedCount++;}
    if(updatedCount>0)state.Save();
    return new {updatedCount};
});
if (app.Environment.IsDevelopment()) DesktopApi.Map(app, password);
app.Run();

sealed class ApiError(int status,string code,string message):Exception(message)
{
    public int Status {get;}=status;
    public string Code {get;}=code;
}
