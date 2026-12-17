namespace Campus.Api;

record Person(Guid Id,string Email,string DisplayName,string Role,string? Group,string? Subgroup,string? ChildGroup);
record Lesson(Guid Id,Guid DepartmentId,string Group,string? Subgroup,string Title,string Type,DateTimeOffset StartsAt,DateTimeOffset EndsAt,string? Room,string Teacher,string Status,string? MeetingUrl);
record Event(Guid Id,Guid DepartmentId,string Title,string Type,DateTimeOffset StartsAt,DateTimeOffset EndsAt,string Venue,string Speaker,int Capacity,string Status,string Description,string[] Outcomes,string[] Audience);
record Booking(Guid Id,Guid UserId,Guid EventId,string ConfirmationCode,DateTimeOffset CreatedAt,bool RemindBeforeStart);
record Notice(Guid Id,Guid UserId,string Type,string Title,string Message,DateTimeOffset CreatedAt,DateTimeOffset? ReadAt=null);
record Settings(bool Schedule,bool Deadlines,bool EventBookings,bool DepartmentNews,bool EmailDigest);
record LoginBody(string Email,string Password);
record BookingBody(bool RemindBeforeStart);
record EditProfile(string? DisplayName,string? Email);
record Session(Guid UserId,DateTimeOffset Expires);
record Department(Guid Id,string Name,string Description);

sealed class DemoState
{
    readonly string file;
    public List<Person> People {get;set;}=[];
    public List<Booking> Bookings {get;set;}=[];
    public List<Notice> Notices {get;set;}=[];
    public Dictionary<Guid,Settings> Settings {get;set;}=[];
    public Dictionary<string,Session> Sessions {get;}=[];
    public Department[] Departments {get;}=[new(Id(1),"Дизайн","UX/UI"),new(Id(2),"IT","Разработка"),new(Id(3),"Маркетинг","Коммуникации")];
    public List<Lesson> Lessons {get;}=[];
    public List<Event> Events {get;}=[];
    public static Guid Id(int n)=>new(n,0,0,new byte[8]);
    public DemoState(string path)
    {
        file=Path.GetFullPath(path);
        People=[
            new(Id(101),"student@example.test","Даша Ковалёва","student","ДИ-31","А",null),
            new(Id(102),"teacher@example.test","Елена Соколова","teacher",null,null,null),
            new(Id(103),"parent@example.test","Вера Ковалёва","parent",null,null,"ДИ-31"),
            new(Id(104),"curator@example.test","Ирина Романова","curator","ДИ-31",null,null),
            new(Id(105),"dispatcher@example.test","Антон Волков","dispatcher",null,null,null),
            new(Id(106),"director@example.test","Мария Лебедева","director",null,null,null),
            new(Id(107),"other@example.test","Олег Смирнов","student","ИТ-21","Б",null)];
        var today=DateTimeOffset.UtcNow.ToOffset(TimeSpan.FromHours(3)).Date;
        var monday=today.AddDays(-((int)today.DayOfWeek+6)%7);
        for(int day=-7;day<35;day++)
        {
            var date=monday.AddDays(day);
            if(date.DayOfWeek is DayOfWeek.Sunday) continue;
            var start=new DateTimeOffset(date.AddHours(9).AddMinutes(30),TimeSpan.FromHours(3));
            Lessons.Add(new(Id(500+day*4),Id(1),"ДИ-31",null,"Композиция","lecture",start,start.AddMinutes(80),"214","Елена Соколова","scheduled",null));
            Lessons.Add(new(Id(501+day*4),Id(1),"ДИ-31","Б","Практикум подгруппы Б","practice",start.AddMinutes(100),start.AddMinutes(180),null,"Елена Соколова","online","https://example.test/lesson"));
            Lessons.Add(new(Id(502+day*4),Id(2),"ИТ-21",null,"Программирование","practice",start,start.AddMinutes(80),"305","Денис Ким","scheduled",null));
        }
        // Keep seeded event dates stable across restarts of a stored fixture.
        var eventStart=new DateTimeOffset(today.AddDays(2).AddHours(15),TimeSpan.FromHours(3));
        if(File.Exists(file))
        {
            var saved=System.Text.Json.JsonSerializer.Deserialize<Persisted>(File.ReadAllText(file))!;
            (People,Bookings,Notices,Settings,eventStart)=(saved.People,saved.Bookings,saved.Notices,saved.Settings,saved.EventStart);
        }
        EventStart=eventStart;
        Events.Add(new(Id(201),Id(1),"Дизайн-система в Figma","masterclass",eventStart,eventStart.AddHours(2),"214","Елена Соколова",1,"scheduled","Практикум по компонентам",["Собрать компонент"],["Студенты"]));
        Events.Add(new(Id(202),Id(2),"Разработка на C++","workshop",eventStart.AddDays(1),eventStart.AddDays(1).AddHours(2),"305","Денис Ким",20,"scheduled","Работа с интерфейсом",["Собрать проект"],["Студенты"]));
    }
    DateTimeOffset EventStart {get;}
    record Persisted(List<Person> People,List<Booking> Bookings,List<Notice> Notices,Dictionary<Guid,Settings> Settings,DateTimeOffset EventStart);
    public void Save()
    {
        Directory.CreateDirectory(Path.GetDirectoryName(file)!);
        File.WriteAllText(file+".tmp",System.Text.Json.JsonSerializer.Serialize(new Persisted(People,Bookings,Notices,Settings,EventStart)));
        File.Move(file+".tmp",file,true);
    }
}
