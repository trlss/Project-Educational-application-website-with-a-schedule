using Campus;
using System.Text.Json;
using System.Net.Mail;

internal sealed partial class CollegeStore
{
    static DateTime Moscow(DateTime value) => DateTime.SpecifyKind(value,DateTimeKind.Unspecified);
    static string Serialize<T>(T value) => JsonSerializer.Serialize(value,Json);
    public void UpdateProfile(Person profile)
    {
        if(profile.Name.Trim().Length is <1 or >120 || !MailAddress.TryCreate(profile.Email,out var mail) || mail.Address!=profile.Email) throw Invalid();
        if(Scalar("select 1 from users where display_name=$1 and id<>$2",profile.Name,User.Id)!=null) throw Conflict();
        if(Teacher && profile.Name!=User.Name && Scalar("select planning::text from api_workspace where id=1") is string state)
        {
            var plan=JsonSerializer.Deserialize<College>(state,Json)!;
            string Rename(string name)=>name==User.Name ? profile.Name : name;
            List<Lesson> UpdateRows(List<Lesson> rows)=>rows.Select(x=>x with {Teacher=Rename(x.Teacher),ReplacementFor=Rename(x.ReplacementFor)}).ToList();
            plan.Teachers=plan.Teachers.Select(x=>x with {Name=Rename(x.Name)}).ToList();
            plan.Plan=plan.Plan.Select(x=>x with {Teacher=Rename(x.Teacher)}).ToList();
            plan.Absences=plan.Absences.Select(x=>x with {Teacher=Rename(x.Teacher)}).ToList();
            plan.Live=UpdateRows(plan.Live);
            plan.Draft=UpdateRows(plan.Draft);
            plan.History=plan.History.Select(x=>x with {Lessons=UpdateRows(x.Lessons)}).ToList();
            Execute("update api_workspace set planning=$1::jsonb where id=1",Serialize(plan));
        }
        Execute("""
            update users set display_name=$1,email=$2,photo_key=$3,city=$4,bio=$5,interests=string_to_array($6,', ')
            where id=$7
            """,profile.Name,profile.Email,profile.Photo,profile.City,profile.Bio,profile.Interests,User.Id);
    }
    public void Preferences(bool[] values)
    {
        if(values.Length!=7) throw Invalid();
        Execute("insert into api_settings values($1,$2::jsonb) on conflict(user_id) do update set options=excluded.options",User.Id,Serialize(values));
    }
    public void Submit(Guid id, string? answer, string? attachmentKey = null)
    {
        if(User.Role!="student") throw Denied();
        answer = answer?.Trim() ?? "";
        var attachment = Guid.Empty;
        if (!string.IsNullOrEmpty(attachmentKey))
        {
            if (!Guid.TryParse(attachmentKey, out attachment) || attachment == Guid.Empty) throw Invalid();
            if (Scalar("select 1 from api_files where id=$1 and owner_id=$2 and file_name<>''", attachment, User.Id) is null)
                throw Denied();
        }
        if ((answer.Length == 0 && attachment == Guid.Empty) || answer.Length > 50000) throw Invalid();
        if(Execute("""
            insert into assignment_submissions(assignment_id,student_id,submitted_at,attempt,answer,status,attachment_id)
            select a.id,$1,now(),1,$2,'submitted',nullif($5,'00000000-0000-0000-0000-000000000000'::uuid)
            from assignments a join study_groups g on a.group_id=g.id
            where a.id=$3 and a.status='published' and g.code=$4
            on conflict(assignment_id,student_id,attempt) do update set answer=excluded.answer,submitted_at=now(),
                attachment_id=coalesce(excluded.attachment_id,assignment_submissions.attachment_id)
            where assignment_submissions.points is null
            """,User.Id,answer,id,User.Cohort,attachment)!=1) throw Conflict();
    }
    void Homework(College old,College next)
    {
        var originals=old.Assignments.ToDictionary(t=>t.Id);
        foreach(var a in next.Assignments.Except(old.Assignments))
        {
            if(!(Teacher || User.Role=="dispatcher") || !Guid.TryParse(a.Id,out var id)) throw Denied();
            if(Teacher && !old.Live.Any(l=>l.Group==a.Group && l.Teacher==User.Name)) throw Denied();
            var previous=originals.GetValueOrDefault(a.Id);
            SaveAssignment(a,id,previous,old.Submissions.Any(s=>s.TaskId==a.Id));
        }
        foreach(var removed in old.Assignments.Where(a=>!next.Assignments.Any(t=>t.Id==a.Id)))
        {
            if(User.Role!="dispatcher" && !(Teacher && removed.Author==User.Name)) throw Denied();
            Execute("update assignments set status='deleted' where id=$1",Guid.Parse(removed.Id));
        }
        foreach(var s in next.Submissions.Except(old.Submissions))
        {
            if(!originals.TryGetValue(s.TaskId,out var task)) throw Denied();
            if(User.Role=="student")
            {
                if(s.StudentEmail!=User.Email || s.Points!=null) throw Denied();
                Submit(Guid.Parse(task.Id),s.Answer,s.AttachmentKey);
            }
            else
            {
                if(!Teacher && User.Role!="dispatcher") throw Denied();
                if(s.Points==null || s.Points<0 || s.Points>task.MaxPoints) throw Invalid();
                if(Execute("""
                    update assignment_submissions set points=$1,feedback=$2,status='graded'
                    where assignment_id=$3 and student_id=(select id from users where email=$4)
                    """,s.Points,s.Feedback,Guid.Parse(s.TaskId),s.StudentEmail)!=1) throw Missing();
                Execute("insert into notifications(recipient_id,category,title,body,created_at) select id,'deadline','Задание проверено',$1,now() from users where email=$2",task.Title,s.StudentEmail);
            }
        }
    }

    void SaveAssignment(Assignment a, Guid id, Assignment? previous = null, bool hasSubmissions = false)
    {
        if(a.DueAt < DateTime.UtcNow.AddHours(3) && previous==null) throw Invalid();
        if(a.MaxPoints is <1 or >100 || string.IsNullOrWhiteSpace(a.Title) || string.IsNullOrWhiteSpace(a.Details)) throw Invalid();
        if (a.AttachmentKey != "" && (a.AttachmentKey != previous?.AttachmentKey || a.AttachmentName != previous?.AttachmentName))
        {
            if (!HomeworkFile.Allowed(a.AttachmentName))
                throw new ApiError(415, "file_format", HomeworkFile.FormatMessage);
            if (!Guid.TryParse(a.AttachmentKey, out var key) ||
                Scalar("select file_name from api_files where id=$1 and owner_id=$2 and file_name in ('',$3)", key, User.Id, a.AttachmentName) is not string fileName)
                throw Denied();
            if (fileName.Length == 0)
            {
                var content = (byte[])Scalar("select content from api_files where id=$1", key)!;
                using var file = new MemoryStream(content, writable: false);
                HomeworkUpload.CheckFormat(file, a.AttachmentName);
            }
        }
        if(previous!=null && (previous.Group!=a.Group || previous.MaxPoints!=a.MaxPoints) && hasSubmissions) throw Conflict();
        if(previous==null)
            Execute("""
                insert into assignments(id,author_id,group_id,title,details,due_at,status)
                values($1,$2,(select id from study_groups where code=$3),$4,$5,$6 at time zone 'Europe/Moscow','published')
                """,id,User.Id,a.Group,a.Title,a.Details,Moscow(a.DueAt));
        Execute("""
            update assignments set title=$1,details=$2,due_at=$3 at time zone 'Europe/Moscow',max_points=$4,
            group_id=(select id from study_groups where code=$5),subject_label=$6,subject_id=(select id from subjects where title=$6 limit 1),
            attachment_name=$7,attachment_key=$8 where id=$9
            """,a.Title,a.Details,Moscow(a.DueAt),a.MaxPoints,a.Group,a.Subject,a.AttachmentName,a.AttachmentKey,id);
        if(a.NotifyGroup) Execute("""
            insert into notifications(recipient_id,category,title,body,created_at)
            select id,'deadline',$1,$2,now() from api_people where cohort=$3 and role_code='student'
            """,a.Title,a.Details,a.Group);
    }

    void Journal(College old,College next)
    {
        var ids=old.Marks.Except(next.Marks).Concat(next.Marks.Except(old.Marks)).Select(m=>m.LessonId)
            .Concat(old.Completed.Except(next.Completed)).Concat(next.Completed.Except(old.Completed)).Distinct();
        foreach(var id in ids)
        {
            var lesson=old.Live.FirstOrDefault(l=>l.Id==id);
            if(lesson==null || !(Teacher && lesson.Teacher==User.Name || User.Role=="dispatcher") ||
                lesson.Day>DateOnly.FromDateTime(DateTime.UtcNow.AddHours(3))) throw Denied();
            var lessonId=Guid.Parse(id);
            if(!next.Completed.Contains(id) && next.Marks.Any(m=>m.LessonId==id)) throw Invalid();
            var record=Scalar("select id from lesson_records where lesson_id=$1",lessonId);
            if(record==null)
                record=Scalar("""
                    insert into lesson_records(lesson_id,version_id,actual_teacher_id,actual_subject_id,actual_hours,topic,conducted_at,recorded_by_id)
                    select lesson_id,version_id,teacher_id,subject_id,academic_hours,subject,finishes,$1 from live
                    where lesson_id=$2 and (teacher_id=$1 or $3) returning id
                    """,User.Id,lessonId,User.Role=="dispatcher") ?? throw Conflict();
            var changed=old.Marks.Except(next.Marks).Concat(next.Marks.Except(old.Marks)).Where(m=>m.LessonId==id).Select(m=>m.Student).Distinct();
            foreach(var name in changed)
            {
                var student=Scalar("select id from api_people where name=$1 and cohort=$2 and role_code='student'",name,lesson.Group) ?? throw Denied();
                var mark=next.Marks.Find(m=>m.Student==name && m.LessonId==id);
                Execute("delete from grades where lesson_record_id=$1 and student_id=$2",record,student);
                Execute("delete from attendance where lesson_record_id=$1 and student_id=$2",record,student);
                if(mark==null) continue;
                if(mark.Value is not ("—" or "2" or "3" or "4" or "5" or "Зачёт" or "Незачёт") ||
                    mark.Presence is not (null or "—" or "Пришёл" or "Опоздал" or "Не пришёл" or "Уважительная")) throw Invalid();
                var presence=mark.Presence switch { "Пришёл"=>"present","Не пришёл"=>"absent","Опоздал"=>"late","Уважительная"=>"excused",_=>null };
                if(presence!=null) Execute("insert into attendance(lesson_record_id,student_id,status,note,marked_by_id) values($1,$2,$3,$4,$5)",record,student,presence,mark.Comment,User.Id);
                if(mark.Value!="—") Execute("insert into grades(lesson_record_id,student_id,value,category,comment,graded_by_id,graded_at) values($1,$2,$3,'practice',$4,$5,now())",record,student,mark.Value.ToLowerInvariant(),mark.Comment,User.Id);
            }
            if(!next.Completed.Contains(id)) Execute("delete from lesson_records where id=$1",record);
        }
    }

    public Guid Book(Guid eventId,bool remind)
    {
        if(User.Role!="student") throw Denied();
        if(Scalar("""
            select 1 from events e where e.id=$1 and (
                exists(select from event_bookings b join events other on b.event_id=other.id
                    where b.student_id=$2 and b.status='active' and other.status='scheduled'
                    and e.starts_at<other.ends_at and other.starts_at<e.ends_at)
                or exists(select from live l join api_people p on p.cohort=l.group_code
                    where p.id=$2 and (l.subgroup_name is null or p.subgroup=l.subgroup_name)
                    and l.status<>'cancelled' and e.starts_at<l.finishes and l.begins<e.ends_at))
            """,eventId,User.Id)!=null) throw new ApiError(409,"overlap","В это время есть пара или другая запись.");
        var id=Guid.NewGuid();
        Execute("""
            insert into event_bookings(id,event_id,student_id,confirmation_code,booked_at,status,remind_before_minutes)
            values($1,$2,$3,$4,now(),'active',case when $5 then 30 end)
            """,id,eventId,User.Id,"KMP-"+id.ToString("N")[..12],remind);
        Execute("insert into notifications(recipient_id,category,title,body,created_at) select $1,'event','Запись подтверждена',title,now() from events where id=$2",User.Id,eventId);
        return id;
    }
    public void Cancel(Guid id)
    {
        if(Execute("update event_bookings set status='cancelled',cancelled_at=now() where id=$1 and student_id=$2 and status='active'",id,User.Id)!=1) throw Missing();
    }
    static College Directory(College value) => new()
    {
        Live=value.Live, Draft=value.Draft, Groups=value.Groups, Teachers=value.Teachers, Plan=value.Plan,
        Rooms=value.Rooms,Bells=value.Bells,Calendar=value.Calendar,Absences=value.Absences,Rules=value.Rules,
        History=value.History, Status=value.Status, Log=value.Log.Take(200).ToList()
    };
    public void SavePlan(College db, PlanPreview result)
    {
        db.Draft=result.Merge(db.Draft);
        db.Log.Insert(0,new(DateTime.UtcNow.AddHours(3),User.Name,$"Автоподбор · изменений {result.Changes.Count}"));
        Execute("update api_workspace set planning=$1::jsonb where id=1",Serialize(Directory(db)));
    }
    public void Apply(College next)
    {
        var old=Read();
        if(next.Accounts.Count==0) throw Invalid();
        var me=next.Accounts[0];
        if(me!=old.Accounts[0]) UpdateProfile(me);
        if(next.Preferences.TryGetValue(me.Email,out var options) && !options.SequenceEqual(old.Options(User.Email))) Preferences(options);
        var originalStatus=old.Status;
        if(!Staff && (next.Status!=old.Status || next.Draft.Count!=0)) throw Denied();
        if(Staff && Serialize(Directory(old))!=Serialize(Directory(next)))
        {
            if(User.Role=="director")
            {
                if(next.Status is not ("Согласовано" or "Черновик") || next.Status=="Согласовано" && old.Status!="На согласовании") throw Denied();
                old.Status=next.Status;
                next=old;
            }
            var published=!old.Live.SequenceEqual(next.Live) || next.History.Count>old.History.Count && originalStatus=="Согласовано" && next.Status=="Черновик";
            if(User.Role=="dispatcher")
            {
                if(next.Draft.Any(x=>!Guid.TryParse(x.Id,out _)) ||
                    next.Draft.Select(x=>Guid.Parse(x.Id)).Distinct().Count()!=next.Draft.Count) throw Invalid();
                var recorded=old.Completed.ToHashSet();
                var proposed=next.Draft.ToHashSet();
                if(old.Live.Any(l=>recorded.Contains(l.Id) && !proposed.Contains(l))) throw Conflict();
                if(next.Status is not ("Черновик" or "На согласовании" or "Согласовано")) throw Invalid();
                if(next.Status=="На согласовании" && old.Status=="Согласовано") throw Denied();
                if(next.Rules.MaxDaily is < 1 or > 100 || new[]{next.Rules.Gap,next.Rules.Overload,next.Rules.Late,
                    next.Rules.Repeat,next.Rules.Pairing,next.Rules.Span,next.Rules.Tolerance}.Any(x=>x is < 0 or > 100)) throw Invalid();
                if(next.Plan.Any(x=>x.Weekly is <0 or >100) || next.Draft.Any(x=>x.Day.Year is <1900 or >2200 ||
                    x.Format is not ("Лекция" or "Практика" or "Семинар" or "Проект" or "Онлайн" or "Самоподготовка" or "Отмена"))) throw Invalid();
                if(published && (old.Status!="Согласовано" || next.Status!="Черновик" || !next.Live.SequenceEqual(old.Draft))) throw Denied();
                if(next.Status=="Согласовано" && old.Status!="Согласовано") throw Denied();
                if(old.Status!="Черновик" && !next.Draft.SequenceEqual(old.Draft)) throw Denied();
            }
            if(published || next.Status!=originalStatus)
            {
                var stage=next.Status switch
                {
                    "Черновик" when published => "published",
                    "Черновик" => "draft",
                    "На согласовании" => "review",
                    "Согласовано" => "approved",
                    _=>throw Invalid()
                };
                if(stage!="draft")
                {
                    if(!next.Absences.SequenceEqual(old.Absences) || !next.Calendar.SequenceEqual(old.Calendar) ||
                        !next.Plan.SequenceEqual(old.Plan) || next.Rules!=old.Rules) throw Conflict();
                    var issues=new Schedule(old).Issues(next.Draft);
                    if(issues.Count>0) throw new ApiError(409,"schedule",string.Join(" · ",issues.Take(5)));
                }
                Scalar("select api_advance($1,$2,$3::jsonb)",User.Id,stage,Serialize(next.Draft));
            }
            next.Log=old.Log;
            next.Log.Insert(0,new(DateTime.UtcNow.AddHours(3),User.Name,published ? "Публикация" :
                originalStatus!=next.Status ? next.Status : "Правка · расписание и справочники"));
            Execute("update api_workspace set planning=$1::jsonb where id=1",Serialize(Directory(next)));
        }
        if(me.Email!=User.Email)
            next.Submissions=next.Submissions.Select(s=>s.StudentEmail==me.Email?s with {StudentEmail=User.Email}:s).ToList();
        if(me.Name!=User.Name && User.Role=="student")
            next.Marks=next.Marks.Select(m=>m.Student==me.Name?m with {Student=User.Name}:m).ToList();
        if(me.Name!=User.Name && Teacher)
            next.Assignments=next.Assignments.Select(a=>a.Author==me.Name?a with {Author=User.Name}:a).ToList();
        Homework(old,next);
        Journal(old,next);
        foreach(var a in next.Events.Where(a=>!old.Events.Any(e=>e.Id==a.Id)))
        {
            if(!Teacher && User.Role!="dispatcher") throw Denied();
            if(a.Minutes is <1 or >720 || a.Seats<1 || string.IsNullOrWhiteSpace(a.Title) || a.Start<=DateTime.UtcNow.AddHours(3)) throw Invalid();
            var room=Scalar("select id from rooms where active and number=$1 and capacity>=$2",a.Room,a.Seats) ?? throw Invalid();
            if(Scalar("""
                select 1 from events where status='scheduled' and (room_id=$1 or speaker_id=$2 or (title=$5 and starts_at=$3 at time zone 'Europe/Moscow'))
                  and starts_at<$4 at time zone 'Europe/Moscow' and ends_at>$3 at time zone 'Europe/Moscow'
                union all select 1 from live where status<>'cancelled' and (room_id=$1 or teacher_id=$2)
                  and begins<$4 at time zone 'Europe/Moscow' and finishes>$3 at time zone 'Europe/Moscow'
                """,room,User.Id,Moscow(a.Start),Moscow(a.End),a.Title)!=null) throw Conflict();
            Execute("""
                insert into events(title,type,department_id,organizer_id,speaker_id,starts_at,ends_at,room_id,capacity,description,outcomes,audience,status)
                values($1,$2,(select id from departments where name=$3),$4,$4,$5 at time zone 'Europe/Moscow',$6 at time zone 'Europe/Moscow',$7,$8,$9,'{}','{}','scheduled')
                """,a.Title,a.Kind switch {"Мастер-класс"=>"masterclass","Лекция" or "Лекция-встреча"=>"talk","Консультация"=>"consultation",_=>"workshop"},a.Department,User.Id,Moscow(a.Start),Moscow(a.End),room,a.Seats,a.Description);
        }
        foreach(var ticket in next.Tickets.Where(t=>old.Tickets.All(x=>x.EventId!=t.EventId)))
            Book((Guid)(Scalar("select id from events where to_char(starts_at,'YYYYMMDDHH24MI')||'-'||title=$1",ticket.EventId)??throw Missing()),ticket.Remind);
        foreach(var ticket in old.Tickets.Where(t=>next.Tickets.All(x=>x.EventId!=t.EventId)))
            Cancel((Guid)(Scalar("select id from event_bookings where confirmation_code=$1",ticket.Number)??throw Missing()));
        foreach(var n in next.Notices.Where(n=>n.Read && !old.Notices.Contains(n)))
            Execute("update notifications set read_at=now() where recipient_id=$1 and title=$2 and created_at=$3 at time zone 'Europe/Moscow' and read_at is null",User.Id,n.Title,Moscow(n.At));
    }
}
