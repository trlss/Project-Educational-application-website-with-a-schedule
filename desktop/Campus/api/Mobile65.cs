using Campus;
using Npgsql;
using System.Text.Json;
using System.Collections.Concurrent;
internal static partial class ServerRoutes
{
    record Review65(Guid TaskId,string StudentEmail,DateTimeOffset? At,int? Points,string? Feedback);
    record Event65(string Title,string Kind,string Department,DateTime Start,int Minutes,string Room,int Seats,string Description);
    static void MapMobile65(RouteGroupBuilder api,WebApplication app,NpgsqlDataSource source)
    {
        api.MapGet("/mobile/features",(HttpContext c)=>{
            var db=Db(c);
            return new {curator=db.Scalar("select 1 from group_curators where curator_id=$1 and valid_from<=current_date and (valid_to is null or valid_to>current_date)",db.User.Id)!=null};
        });
        api.MapGet("/mobile/curator",(HttpContext c)=>{
            var db=Db(c);
            if(db.Scalar("select 1 from group_curators where curator_id=$1 and valid_from<=current_date and (valid_to is null or valid_to>current_date)",db.User.Id)==null)throw CollegeStore.Denied();
            return db.Rows<JsonElement>("""
              select g.code cohort,u.display_name student,u.id,gr.marks,ab.absent,gr.grades
              from study_groups g
              join enrollments e on e.group_id=g.id
              join users u on u.id=e.student_id
              cross join lateral (
                select count(*) marks,string_agg(mark.value,', ' order by mark.graded_at desc,mark.id) grades
                from live l join lesson_records r on r.lesson_id=l.lesson_id
                join grades mark on mark.lesson_record_id=r.id and mark.student_id=e.student_id
                where l.group_id=e.group_id and l.day>=e.valid_from
                  and (l.subgroup_id is null or l.subgroup_id=e.subgroup_id)
              ) gr
              cross join lateral (
                select count(*) absent
                from live l join lesson_records r on r.lesson_id=l.lesson_id
                join attendance a on a.lesson_record_id=r.id and a.student_id=e.student_id and a.status='absent'
                where l.group_id=e.group_id and l.day>=e.valid_from
                  and (l.subgroup_id is null or l.subgroup_id=e.subgroup_id)
              ) ab
              where e.valid_from<=current_date and (e.valid_to is null or e.valid_to>current_date)
                and u.status='active' and exists(
                  select 1 from group_curators c where c.group_id=g.id and c.curator_id=$1
                    and c.valid_from<=current_date and (c.valid_to is null or c.valid_to>current_date))
              order by cohort,student,u.id
              """,db.User.Id);
        });
        api.MapGet("/mobile/history",(HttpContext c)=>{
            var db=Db(c);
            return db.Rows<JsonElement>("""
              select h.changed_at at, h.before_mark old,h.after_mark new,who.display_name actor,
              u.display_name student,l.subject,l.day from mobile_grade_changes h
              join users u on u.id=h.student left join live l on l.lesson_id=h.lesson
              left join users who on who.id=h.actor
              where u.id=$1 or u.email=$2 or l.teacher_id=$1
              order by h.changed_at desc,h.id desc limit 200
              """,db.User.Id,db.User.Role=="parent"?db.User.Child:"");
        });
        api.MapPost("/mobile/review",(HttpContext c,Review65 b)=>{
            var db=Db(c);
            if(db.User.Role!="teacher"||db.Scalar("select 1 from assignments where id=$1 and author_id=$2 and status='published'",b.TaskId,db.User.Id)==null)throw CollegeStore.Denied();
            if(b.Points is not int points || points<0 || b.At is not DateTimeOffset submittedAt ||
               b.Feedback?.Length>2000 || string.IsNullOrWhiteSpace(b.StudentEmail)) throw CollegeStore.Invalid();
            if(db.Execute("""
              update assignment_submissions s set points=$1,feedback=$2,status='graded'
              from assignments a,users u where s.assignment_id=a.id and s.student_id=u.id and a.id=$3 and u.email=$4
              and s.submitted_at=$5 and s.points is null and a.max_points>=$1
              """,points,b.Feedback??"",b.TaskId,b.StudentEmail,submittedAt.UtcDateTime)!=1)throw CollegeStore.Conflict();
            db.Execute("insert into notifications(recipient_id,category,title,body,created_at) select u.id,'deadline','Задание проверено',a.title,now() from users u,assignments a where u.email=$1 and a.id=$2",b.StudentEmail,b.TaskId);
            return Results.NoContent();
        });
        api.MapPost("/mobile/event",(HttpContext c,Event65 b)=>{
            var db=Db(c);
            if(db.User.Role!="teacher")throw CollegeStore.Denied();
            if(b.Start.Kind!=DateTimeKind.Unspecified||string.IsNullOrWhiteSpace(b.Title)||b.Title.Length>160||
               string.IsNullOrWhiteSpace(b.Description)||b.Description.Length>3000||string.IsNullOrWhiteSpace(b.Room)||
               !Departments(db).Any(x=>x.Name==b.Department))throw CollegeStore.Invalid();
            db.CreateEvent(new Campus.Activity(b.Title,b.Kind,b.Department,b.Start,b.Minutes,b.Room,
                db.User.Name,b.Seats,0,b.Description));
            return Results.StatusCode(201);
        });
        var clients=new ConcurrentDictionary<Guid,(Guid User,TaskCompletionSource<bool> Signal)>();
        var stop=app.Lifetime.ApplicationStopping;
        _=Task.Run(async()=>{
            while(!stop.IsCancellationRequested)try{
                await using var cn=await source.OpenConnectionAsync(stop);
                cn.Notification+=(_,n)=>{
                    if(n.Channel=="jornal_mobile"&&Guid.TryParse(n.Payload,out var id))
                        foreach(var p in clients.Values)if(p.User==id)p.Signal.TrySetResult(true);
                };
                await using var cmd=new NpgsqlCommand("LISTEN jornal_mobile",cn);
                await cmd.ExecuteNonQueryAsync(stop);
                while(!stop.IsCancellationRequested)await cn.WaitAsync(stop);
            }catch(Exception) when(!stop.IsCancellationRequested){
                app.Logger.LogWarning("Mobile listener reconnecting");
                await Task.Delay(5000,stop);
            }
        });
        app.MapGet("/api/v1/mobile/push",async (HttpContext c)=>{
            c.Response.Headers.CacheControl="no-store";
            var id=Guid.NewGuid();
            try{
                var signal=new TaskCompletionSource<bool>(TaskCreationOptions.RunContinuationsAsynchronously);
                await using(var cn=await source.OpenConnectionAsync(c.RequestAborted)){
                    var db=new CollegeStore(cn);
                    db.Authenticate(c.Request.Headers.Authorization.ToString());
                    if(db.User.Role=="guest")return Results.StatusCode(403);
                    clients[id]=(db.User.Id,signal);
                }
                await signal.Task.WaitAsync(TimeSpan.FromSeconds(40),c.RequestAborted);
                return Results.Ok(new {changed=true});
            }catch(TimeoutException){return Results.NoContent();}
            catch(OperationCanceledException) when(c.RequestAborted.IsCancellationRequested){return Results.Empty;}
            catch(ApiError ex){return Error(ex.Status,ex.Code,ex.Message);}
            finally{clients.TryRemove(id,out _);}
        }).RequireRateLimiting("mobile-push");
    }
}
