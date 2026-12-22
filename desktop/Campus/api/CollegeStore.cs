using Npgsql;
using System.Text.Json;
using System.Security.Cryptography;
using System.Text;
using Campus;

internal sealed partial class CollegeStore(NpgsqlConnection connection)
{
    internal static readonly JsonSerializerOptions Json = new(JsonSerializerDefaults.Web) { RespectNullableAnnotations = true };
    public record Identity(Guid Id, string Name, string Email, string Role, string Cohort, string Child, Guid? DepartmentId);
    public Identity User { get; private set; } = new(Guid.Empty,"Гость","","guest","","",null);
    bool Staff => User.Role is "dispatcher" or "director";
    bool Teacher => User.Role=="teacher";
    string Pupil => User.Role=="parent" ? User.Child : User.Email;
    public static ApiError Denied() => new(403,"forbidden","Недостаточно прав.");
    public static ApiError Invalid() => new(400,"invalid","Проверьте данные запроса.");
    public static ApiError Missing() => new(404,"not_found","Запись не найдена.");
    public static ApiError Unauthorized() => new(401,"unauthorized","Войдите в аккаунт.");
    public static ApiError Conflict() => new(409,"conflict","Данные изменились или операция недоступна.");
    NpgsqlCommand Command(string sql, params object?[] args)
    {
        var cmd = new NpgsqlCommand(sql,connection);
        foreach (var value in args) cmd.Parameters.Add(new NpgsqlParameter { Value = value ?? DBNull.Value });
        return cmd;
    }
    public object? Scalar(string sql, params object?[] args)
    {
        using var cmd = Command(sql,args);
        return cmd.ExecuteScalar();
    }
    public int Execute(string sql, params object?[] args)
    {
        using var cmd = Command(sql,args);
        return cmd.ExecuteNonQuery();
    }
    public List<T> Rows<T>(string sql, params object?[] args)
    {
        var result = new List<T>();
        using var cmd = Command("select row_to_json(q)::text from ("+sql+") q",args);
        using var reader = cmd.ExecuteReader();
        while (reader.Read()) result.Add(JsonSerializer.Deserialize<T>(reader.GetString(0),Json)!);
        return result;
    }
    public string Revision => $"\"{Scalar("select revision from api_workspace where id=1")}\"";
    public void Advance() => Execute("update api_workspace set revision=revision+1 where id=1");
    static string Hash(string token) => Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(token)));
    public string Login(string email,string password)
    {
        var row=Rows<JsonElement>("select id,password_hash from users where lower(email)=lower($1) and status='active'",email.Trim()).SingleOrDefault();
        if (row.ValueKind!=JsonValueKind.Object || row.GetProperty("password_hash").GetString()?.Split('$') is not ["pbkdf2",var salt,var hash])
            throw Unauthorized();
        var actual=Rfc2898DeriveBytes.Pbkdf2(password,Convert.FromHexString(salt),600000,HashAlgorithmName.SHA256,32);
        if (!CryptographicOperations.FixedTimeEquals(actual,Convert.FromHexString(hash))) throw Unauthorized();
        var token=Convert.ToHexString(RandomNumberGenerator.GetBytes(32));
        Execute("delete from sessions where expires_at<=now() or revoked_at is not null");
        Execute("insert into sessions(user_id,token_hash,expires_at,last_seen_at) values($1,$2,now()+interval '8 hours',now())",row.GetProperty("id").GetGuid(),Hash(token));
        return token;
    }
    public void Authenticate(string header)
    {
        if(header.Length==0) return;
        if(!header.StartsWith("Bearer ",StringComparison.OrdinalIgnoreCase)) throw Unauthorized();
        User=Rows<Identity>("""
            select p.id,p.name,p.email,p.role_code role,coalesce(p.cohort,'') cohort,coalesce(p.child,'') child,p.department_id departmentid
            from api_people p join sessions s on s.user_id=p.id
            where s.token_hash=$1 and s.expires_at>now() and s.revoked_at is null
            """,Hash(header[7..])).SingleOrDefault() ?? throw Unauthorized();
    }
    public void Logout(string header) => Execute("delete from sessions where token_hash=$1",Hash(header[7..]));
    public object Profile() => new {User.Id,displayName=User.Name,User.Email,User.Role,group=User.Cohort==""?null:User.Cohort,User.DepartmentId};
    public List<Person> Accounts() => Rows<Person>("""
        select name,role,email,coalesce(cohort,'') "group",coalesce(subgroup,'') subgroup,
        coalesce(photo,'') photo,coalesce(bio,'') bio,coalesce(city,'') city,coalesce(interests,'') interests
        from api_people where id=$1 or email=$2 order by (id=$1) desc
        """,User.Id,User.Child);
    public List<Assignment> Tasks() => Rows<Assignment>("""
        select g.code "group",u.display_name author,a.title,a.due_at at time zone 'Europe/Moscow' dueat,
        a.details,coalesce(a.subject_label,s.title,'') subject,a.max_points maxpoints,a.id::text,
        a.attachment_name attachmentname,a.attachment_key attachmentkey
        from assignments a join study_groups g on a.group_id=g.id join users u on u.id=a.author_id
        left join subjects s on s.id=a.subject_id
        where a.status='published' and ($1 or a.author_id=$2 or g.code=$3) order by a.due_at,a.id
        """,Staff,User.Id,User.Cohort);
    public List<HomeworkSubmission> Answers() => Rows<HomeworkSubmission>("""
        select a.id::text taskid,u.email studentemail,coalesce(b.answer,'') answer,
        b.submitted_at at time zone 'Europe/Moscow' as "at",b.points,b.feedback,
        coalesce(f.file_name,'') attachmentname,coalesce(replace(b.attachment_id::text,'-',''),'') attachmentkey
        from assignment_submissions b join assignments a on a.id=b.assignment_id join users u on u.id=b.student_id
        left join api_files f on f.id=b.attachment_id
        where a.status='published' and ($1 or a.author_id=$2 or u.email=$3)
        """,Staff,User.Id,Pupil);
    public List<Grade> Marks() => Rows<Grade>("""
        select l.lesson_id::text lessonid,u.display_name student,
        case g.value when 'зачёт' then 'Зачёт' when 'незачёт' then 'Незачёт' else coalesce(g.value,'—') end value,
        coalesce(g.comment,a.note,'') comment,
        case a.status when 'present' then 'Пришёл' when 'absent' then 'Не пришёл' when 'late' then 'Опоздал' when 'excused' then 'Уважительная' else '—' end presence
        from attendance a full join grades g using(lesson_record_id,student_id)
        join lesson_records l on l.id=coalesce(a.lesson_record_id,g.lesson_record_id)
        join users u on u.id=coalesce(a.student_id,g.student_id)
        where $1 or l.actual_teacher_id=$2 or u.email=$3
        order by l.conducted_at,u.display_name
        """,Staff,User.Id,Pupil);
    public List<Lesson> Lessons(bool draft=false) => Rows<Lesson>("""
        select day,slot_no slot,group_code "group",subject,coalesce(teacher,'') teacher,coalesce(room,'') room,
        format,coalesce(meeting_url,'') link,coalesce(subgroup_name,'') subgroup,'' replacementfor,locked,lesson_id::text id
        from timetable where version_status=$1 order by day,slot_no,group_code
        """,draft?"draft":"published");
    public College Planning(bool all)
    {
        var stored=Scalar("select planning::text from api_workspace where id=1") as string;
        if(stored!=null) return JsonSerializer.Deserialize<College>(stored,Json)!;
        var db=new College();
        db.Live=Lessons();
        if(all) db.Draft=Lessons(true);
        db.Groups=Rows<StudyGroup>("""
            select g.code name,g.course_year as "year",g.planned_size size,'А, Б' subgroups,d.name department
            from study_groups g join departments d on d.id=g.department_id order by g.code
            """);
        db.Bells=Rows<Bell>("""
            select case when b.name='Обычная' then '1234' else '5' end days,slot_no slot,starts_at as "start",ends_at "end"
            from bell_slots join bell_schedules b on b.id=bell_schedule_id order by slot_no,b.name
            """);
        if(!all) return db;
        db.Rooms=Rows<Room>("select number,capacity seats,t.name kind,max_parallel_groups>1 shared from rooms r join room_types t on t.id=r.room_type_id where r.active order by number");
        db.Teachers=Rows<Lecturer>("""
            select u.display_name name,string_agg(s.title,', ') subjects,t.qualification,t.max_hours_week maxhours,'' exclusions,true present
            from teachers t join users u on t.user_id=u.id join teacher_subjects ts on ts.teacher_id=u.id join subjects s on s.id=ts.subject_id group by u.id,t.user_id order by u.display_name
            """);
        db.Plan=Rows<Course>("""
            select distinct g.code "group",s.title subject,u.display_name teacher,t.name kind,c.weekly_hours weekly,c.total_hours semester,
            c.total_hours*2 annual,'Семестр 1' module,'Зачёт' assessment,'' subgroup,s.is_difficult hard,s.prefer_double "double"
            from curriculum_items c join study_groups g on g.id=c.group_id join subjects s on s.id=c.subject_id
            join teaching_assignments ta on ta.curriculum_item_id=c.id join users u on u.id=ta.teacher_id
            join lateral (select room_type_id from live where curriculum_item_id=c.id and room_type_id is not null order by day limit 1) l on true
              join room_types t on t.id=l.room_type_id order by 1,2
            """);
        db.Calendar=Rows<CalendarRule>("select starts_on as \"start\",ends_on \"end\",'Все' \"group\",'Семестр' mode from academic_periods where kind='semester' order by starts_on");
        return db;
    }
    public College Read()
    {
        var db=Planning(User.Role!="guest");
        if(Staff)
        {
            var term=Rows<CalendarRule>("""
                select starts_on "start",ends_on "end",'Все' "group",'Семестр' mode
                from academic_periods p join schedule_versions v on v.period_id=p.id where v.status='published'
                order by starts_on desc limit 1
                """).Single();
            db.TermStart=term.Start;
            db.TermEnd=term.End;
            db.Permits=Rows<TeachingPermit>("""
                select u.display_name teacher,s.title subject,t.valid_from "start",t.valid_to "end"
                from teacher_subjects t join users u on t.teacher_id=u.id join subjects s on s.id=t.subject_id
                """);
            db.Restrictions=Rows<Unavailable>("""
                select u.display_name teacher,t.valid_from "start",t.valid_to "end",weekday,slot_no slot
                from teacher_constraints t join users u on t.teacher_id=u.id where hard and kind='unavailable'
                """);
            db.Busy=Rows<BusyTime>("""
                select u.display_name teacher,t.starts_at at time zone 'Europe/Moscow' "start",t.ends_at at time zone 'Europe/Moscow' "end"
                from teacher_absences t join users u on t.teacher_id=u.id
                """);
            var rules=Rows<CalendarRule>("""
                select day "start",day "end",coalesce(g.code,'Все') "group",case when mode='online' then 'Онлайн' else 'Выходной' end mode
                from calendar_days c left join study_groups g on c.group_id=g.id where mode<>'study' and day between $1 and $2 order by day
                """,term.Start,term.End);
            db.Calendar=db.Calendar.Union(rules).ToList();
        }
        if(!Staff)
        {
            db.Draft=[]; db.History=[]; db.Log=[]; db.Absences=[];
            if(User.Role!="guest")
            {
                var sub=Accounts()[0].Subgroup;
                db.Live=db.Live.Where(l=>Teacher?l.Teacher==User.Name:l.Group==User.Cohort && Schedule.Matches(l.Subgroup,sub)).ToList();
            }
        }
        db.Accounts=Accounts();
        if(User.Role=="guest") return WithEvents(db);
        if(User.Child!="") db.Children[User.Email]=User.Child;
        if(Teacher || Staff)
            db.Students=Rows<Pupil>("""
                select cohort "group",name,subgroup from api_people where role_code='student' and
                ($1 or cohort in (select group_code from live where teacher_id=$2)) order by cohort,name
                """,Staff,User.Id);
        db.Assignments=Tasks();
        db.Submissions=Answers();
        db.Marks=Marks();
        db.Completed=Rows<JsonElement>("select lesson_id id from lesson_records where $1 or actual_teacher_id=$2",Staff,User.Id)
            .Select(x=>x.GetProperty("id").GetString()!).ToList();
        db.Notices=Rows<Notice>("""
            select $1::text recipient,case category when 'schedule' then 'Расписание' when 'event' then 'События' when 'message' then 'Сообщения' else 'Дедлайны' end category,
            title,body,created_at at time zone 'Europe/Moscow' as "at",read_at is not null as "read" from notifications where recipient_id=$2 order by created_at desc,id
            """,User.Email,User.Id);
        db.Preferences[User.Email]=Options();
        return WithEvents(db);
    }
    College WithEvents(College db)
    {
        db.SubjectDepartments=Rows<JsonElement>("select s.title,d.name from subjects s join departments d on d.id=s.department_id")
            .ToDictionary(x=>x.GetProperty("title").GetString()!,x=>x.GetProperty("name").GetString()!);
        db.Events=Rows<Activity>("""
            select e.title,e.outcomes,e.audience,case e.type when 'masterclass' then 'Мастер-класс' when 'talk' then 'Лекция-встреча' when 'consultation' then 'Консультация' else 'Воркшоп' end kind,
            d.name department,e.starts_at at time zone 'Europe/Moscow' as "start",extract(epoch from e.ends_at-e.starts_at)::int/60 minutes,
            coalesce(r.number,e.location_text,'') room,coalesce(u.display_name,e.external_speaker,'') host,e.capacity seats,
            (select count(*) from event_bookings b where b.event_id=e.id and b.status='active' and b.student_id<>$1) taken,e.description
            from events e join departments d on d.id=e.department_id left join rooms r on r.id=e.room_id left join users u on u.id=e.speaker_id
            where e.status='scheduled' order by e.starts_at
            """,User.Id);
        db.Tickets=Rows<Ticket>("""
            select $1::text "user",to_char(e.starts_at,'YYYYMMDDHH24MI')||'-'||e.title eventid,b.confirmation_code number,
            b.remind_before_minutes is not null remind from event_bookings b join events e on e.id=b.event_id
            where b.student_id=$2 and b.status='active' and e.status='scheduled'
            """,User.Email,User.Id);
        return db;
    }
    public bool[] Options() => Scalar("select options::text from api_settings where user_id=$1",User.Id) is string s
        ? JsonSerializer.Deserialize<bool[]>(s)! : [true,true,true,false,false,false,true];
}
