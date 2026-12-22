namespace Campus;

public record Person(string Name, string Role, string Email, string Group = "", string Subgroup = "", string Photo = "", string Bio = "", string City = "", string Interests = "");
public record Lecturer(string Name, string Subjects, string Qualification, int MaxHours, string Exclusions, bool Present);
public record Room(string Number, int Seats, string Kind, bool Shared);
public record StudyGroup(string Name, int Year, int Size, string Subgroups, string Department);
public record Course(string Group, string Subject, string Teacher, string Kind, int Weekly,
    int Semester, int Annual, string Module, string Assessment, string Subgroup = "", bool Hard = false, bool Double = false);
public record Bell(string Days, int Slot, TimeOnly Start, TimeOnly End);
public record CalendarRule(DateOnly Start, DateOnly End, string Group, string Mode);
public record Absence(string Teacher, DateOnly Start, DateOnly End, string Reason);
public record Lesson(DateOnly Day, int Slot, string Group, string Subject, string Teacher,
    string Room, string Format = "Лекция", string Link = "", string Subgroup = "",
    string ReplacementFor = "", bool Locked = false, string Id = "")
{
    public bool Active => Format != "Отмена";
    public bool InRoom => Active && Format != "Онлайн";
    public bool HasTeacher => Active && Format != "Самоподготовка";
}
public record Snapshot(DateTime At, string Author, string Title, List<Lesson> Lessons);
public record Activity(string Title, string Kind, string Department, DateTime Start, int Minutes,
    string Room, string Host, int Seats, int Taken, string Description)
{
    public string Id => $"{Start:yyyyMMddHHmm}-{Title}";
    public DateTime End => Start.AddMinutes(Minutes);
    public string[] Outcomes { get; init; } = [];
    public string[] Audience { get; init; } = [];
}
public record Ticket(string User, string EventId, string Number, bool Remind);
public record Notice(string Recipient, string Category, string Title, string Body, DateTime At, bool Read = false);
public record Audit(DateTime At, string Author, string Text);
public record Settings(int MaxDaily = 4, int Gap = 4, int Overload = 5, int Late = 3,
    int Repeat = 2, int Pairing = 3, int Span = 2, int Tolerance = 0);
public record Delivery(string To, string Channel, string Text);
public record Grade(string LessonId, string Student, string Value, string Comment, string? Presence = null);
public record Assignment(string Group, string Author, string Title, DateTime DueAt, string Details, string Subject = "", int MaxPoints = 5, string Id = "", string AttachmentName = "", string AttachmentKey = "", bool NotifyGroup = false);
public record HomeworkSubmission(string TaskId, string StudentEmail, string Answer, DateTime At, int? Points = null, string Feedback = "", string AttachmentName = "", string AttachmentKey = "");
public record Pupil(string Group, string Name, string Subgroup);

public record TeachingPermit(string Teacher, string Subject, DateOnly Start, DateOnly? End);
public record Unavailable(string Teacher, DateOnly Start, DateOnly? End, int? Weekday, int? Slot);
public record BusyTime(string Teacher, DateTime Start, DateTime End);
public class College
{
    public Dictionary<string,string> SubjectDepartments { get; set; } = [];
    public DateOnly? TermStart { get; set; }
    public DateOnly? TermEnd { get; set; }
    public List<TeachingPermit> Permits { get; set; } = [];
    public List<Unavailable> Restrictions { get; set; } = [];
    public List<BusyTime> Busy { get; set; } = [];
    public List<Person> Accounts { get; set; } = [];
    public List<Lecturer> Teachers { get; set; } = [];
    public List<StudyGroup> Groups { get; set; } = [];
    public List<Pupil> Students { get; set; } = [];
    public List<Room> Rooms { get; set; } = [];
    public List<Course> Plan { get; set; } = [];
    public List<Bell> Bells { get; set; } = [];
    public List<CalendarRule> Calendar { get; set; } = [];
    public List<Absence> Absences { get; set; } = [];
    public List<Lesson> Live { get; set; } = [];
    public List<Lesson> Draft { get; set; } = [];
    public string Status { get; set; } = "Черновик";
    public List<Snapshot> History { get; set; } = [];
    public List<Audit> Log { get; set; } = [];
    public List<Activity> Events { get; set; } = [];
    public List<Ticket> Tickets { get; set; } = [];
    public List<Notice> Notices { get; set; } = [];
    public Dictionary<string, bool[]> Preferences { get; set; } = [];
    public List<Delivery> Outbox { get; set; } = [];
    public List<string> Completed { get; set; } = [];
    public List<Assignment> Assignments { get; set; } = [];
    public List<HomeworkSubmission> Submissions { get; set; } = [];
    public List<Grade> Marks { get; set; } = [];
    public Settings Rules { get; set; } = new();
    public int Sequence { get; set; } = 417;
    public Dictionary<string, string> Children { get; set; } = [];
    public string Remembered { get; set; } = "";
    public string NewId() => Guid.NewGuid().ToString();
    public Bell? Time(Lesson lesson) => Bells.FirstOrDefault(b => b.Slot == lesson.Slot &&
        b.Days.Contains(((int)lesson.Day.DayOfWeek).ToString()));
    public Course? CourseFor(Lesson l) => Plan.FirstOrDefault(p =>
        p.Group == l.Group && p.Subject == l.Subject && p.Subgroup == l.Subgroup);
    public bool[] Options(string user) => Preferences.GetValueOrDefault(user) ?? [true, true, true, false, false, false, true];
    public int Free(Activity a) => a.Seats - a.Taken - Tickets.Count(t => t.EventId == a.Id);
    public void Notify(Person user, string category, string title, string body)
    {
        var settings = Options(user.Email);
        var index = category switch { "Расписание" => 0, "Дедлайны" => 1, "События" => 2, _ => 3 };
        Notices.Insert(0, new(user.Email, category, title, body, DateTime.Now));
        if (!settings[index]) return;
        string[] channels = ["Почта", "Мессенджер", "Push"];
        for (int i = 0; i < channels.Length; i++)
            if (settings[4 + i]) Outbox.Add(new(user.Email, channels[i], title + " · " + body));
    }
}
