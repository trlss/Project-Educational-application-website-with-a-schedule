using System.IO;
using System.Text.Json;

namespace Campus;

public interface ICollegeGateway
{
    College Load();
    void Save(College college);
    Person? Login(College college, string email, string password);
}

// Local stand-in for the team service. Never persist credentials.
public sealed class DemoGateway(string file) : ICollegeGateway
{
    public Person? Login(College college, string email, string password) =>
        password == "campus-demo" ? college.Accounts.FirstOrDefault(x =>
            x.Email.Equals(email.Trim(), StringComparison.OrdinalIgnoreCase)) : null;

    public College Load() => File.Exists(file)
        ? JsonSerializer.Deserialize<College>(File.ReadAllText(file)) ?? throw new InvalidDataException()
        : Seed();

    public void Save(College college)
    {
        Directory.CreateDirectory(Path.GetDirectoryName(file)!);
        string temporary = file + ".tmp";
        File.WriteAllText(temporary, JsonSerializer.Serialize(college));
        File.Move(temporary, file, true);
    }

    public static College Seed()
    {
        var c = new College();
        var monday = Schedule.Monday(DateOnly.FromDateTime(DateTime.Today));
        c.Accounts = [
            new("Даша Ковалёва","Студент","dasha.kovaleva@college.ru","ДИ-31","А"),
            new("Елена Соколова","Преподаватель","teacher@college.ru"),
            new("Антон Волков","Диспетчер","planner@college.ru"),
            new("Мария Лебедева","Завуч","director@college.ru"),
            new("Ирина Романова","Куратор","curator@college.ru","ДИ-31"),
            new("Вера Ковалёва","Родитель","parent@college.ru","ДИ-31","А")];
        c.Children["parent@college.ru"] = c.Accounts[0].Email;
        c.Accounts[1] = c.Accounts[1] with { Photo = "Portrait1.jpg", City = "Москва", Bio = "Преподаватель спецдисциплин. Веду проектную практику.", Interests = "Планирование, работа с группами" };
        c.Accounts.Add(new("Олег Смирнов", "Студент", "oleg@college.ru", "ДИ-31", "Б", "Portrait0.jpg", "Студент второго курса. Подрабатываю бариста по вечерам.", "Москва", "Веб-разработка, хакатоны"));
        c.Groups = [new("ДИ-31",3,24,"А, Б","Дизайн"),new("ИТ-21",2,22,"А, Б","IT и разработка"),
            new("МР-11",1,20,"А, Б","Маркетинг")];
        foreach (var name in new[] { "Даша Ковалёва", "Олег Смирнов", "Иван Петров", "Татьяна Соколова", "Лев Громов", "Вера Жукова" })
            c.Students.Add(new("ДИ-31", name, c.Students.Count % 2 == 0 ? "А" : "Б"));
        c.Rooms = [new("214",28,"3D",false),new("208",26,"Компьютерный",false),
            new("102",55,"Лекционный",true),new("310",30,"Компьютерный",false),
            new("404",30,"3D",false),new("305",30,"Виртуальные машины",false),new("101",50,"Спортзал",false)];
        string[] names = ["Елена Соколова", "Павел Морозов", "Наталья Егорова", "Илья Орлов", "Анна Смолина", "Денис Ким"];
        void Add(string group, string subject, int teacher, string room, params (int day, int slot)[] times)
        {
            c.Plan.Add(new(group, subject, names[teacher], c.Rooms.Single(x => x.Number == room).Kind,
                times.Length * 2, times.Length * 34, times.Length * 68, "Семестр 1", "Зачёт · 25.12", Hard: teacher == 0));
            foreach (var (day, slot) in times)
                for (int w = -1; w <= 1; w++)
                    c.Live.Add(new(monday.AddDays(day + w * 7), slot, group, subject, names[teacher], room,
                        slot == 2 ? "Практика" : slot == 3 ? "Семинар" : "Лекция", Id: c.NewId()));
        }
        Add("ДИ-31", "Композиция", 0, "214", (0, 1));
        Add("ДИ-31", "История типографики", 1, "208", (0, 2));
        Add("ДИ-31", "UX/UI-дизайн: проектирование интерфейсов", 0, "214", (1, 1), (2, 2));
        Add("ДИ-31", "Типографика и вёрстка", 1, "208", (1, 2));
        Add("ДИ-31", "История дизайна", 2, "102", (1, 3));
        Add("ДИ-31", "Веб-программирование", 3, "310", (2, 1));
        Add("ДИ-31", "Брендинг и айдентика", 4, "404", (3, 1));
        Add("ДИ-31", "Анимация интерфейсов", 0, "214", (4, 2));
        Add("ДИ-31", "Маркетинг в digital", 4, "102", (4, 3));
        Add("ДИ-31", "Портфолио: разбор работ", 1, "208", (5, 1));
        Add("ИТ-21", "Алгоритмы", 5, "305", (0, 1), (1, 2), (4, 1));
        Add("ИТ-21", "Проектирование", 0, "404", (0, 2), (3, 2));
        Add("ИТ-21", "Базы данных", 3, "310", (1, 1), (2, 2));
        Add("МР-11", "Реклама", 4, "208", (1, 1), (2, 1));
        Add("МР-11", "История", 5, "102", (1, 3), (3, 2));
        Add("МР-11", "Дизайн", 0, "404", (1, 2), (4, 1));
        foreach (var name in names)
            c.Teachers.Add(new(name, string.Join(", ", c.Plan.Where(p => p.Teacher == name).Select(p => p.Subject)),
                "Высшая", 24, "", name != names[3]));
        for (int i = 0; i < 5; i++)
        {
            var start = new TimeOnly(9, 30).AddMinutes(i * 100 + (i >= 2 ? 10 : 0));
            c.Bells.Add(new("12346", i + 1, start, start.AddMinutes(80)));
            c.Bells.Add(new("5", i + 1, new TimeOnly(9, 30).AddMinutes(90 * i), new TimeOnly(10, 40).AddMinutes(90 * i)));
        }
        c.Draft = [.. c.Live];
        c.History.Add(new(DateTime.Now, "Антон Волков", "Первичная публикация", [.. c.Live]));
        void Event(string name, string kind, int day, int hour, int minute, string room, int host, string text,
            string department = "Дизайн", int taken = 14)
        {
            c.Events.Add(new(name, kind, department, monday.AddDays(day).ToDateTime(new(hour, minute)), 120,
                room, names[host], 20, taken, text));
        }
        Event("Дизайн-система в Figma: от токенов до компонентов", "Мастер-класс", 3, 15, 0, "214", 0,
            "Разберём, как устроена дизайн-система колледжа: от цветовых токенов и типографической шкалы до готовых компонентов и правил их использования. В конце — практикум: соберём карточку события в Figma по нашим гайдам.");
        Event("Портфолио без ступора", "Воркшоп", 4, 16, 30, "305", 1, "Разберём структуру портфолио и подготовим первый кейс к публикации.");
        Event("Дизайн в продукте: опыт Яндекса", "Лекция-встреча", 5, 12, 0, "102", 2, "Обсудим работу продуктового дизайнера в команде разработки.");
        Event("Анимация интерфейсов", "Мастер-класс", 3, 13, 0, "404", 3, "Создадим интерактивный прототип и настроим переходы между экранами.");
        Event("Защита проекта: вопросы и ответы", "Консультация", 5, 10, 0, "214", 0, "Прорепетируем выступление и подготовимся к вопросам комиссии.");
        Event("Бренд колледжа", "Воркшоп", 6, 12, 0, "118", 4, "Спроектируем визуальный язык студенческого сообщества.", "Маркетинг");
        Event("Основы разработки на C++", "Мастер-класс", 8, 15, 0, "305", 5, "Создадим приложение для работы с расписанием.", "IT и разработка");
        Event("Продвижение в соцсетях", "Воркшоп", 9, 14, 0, "208", 4, "Соберём контент-план и разберём метрики.", "Маркетинг", 20);
        for (int i = 1; i <= 3; i++)
            c.Tickets.Add(new(c.Accounts[0].Email, c.Events[i].Id, $"KMP-{monday.Year}-{413 + i:0000}", true));
        c.Assignments.Add(new("ДИ-31", "Елена Соколова", "Макет в Figma", DateTime.Today.AddDays(2).AddHours(23).AddMinutes(59),
            "Подготовьте макет приложения. Приложите ссылку на проект и укажите свою группу."));
        string[] titles = ["Замена пары", "Запись подтверждена", "Дедлайн через 2 дня", "Новое сообщение от преподавателя", "Событие перенесено", "Расписание на следующую неделю готово"];
        string[] bodies = ["Проверьте время и аудиторию в расписании группы.","Вы записаны на воркшоп «Портфолио без ступора».",
            "Макет в Figma по дисциплине «Проектирование» нужно сдать до 23:59.","В материалы занятия добавлены новые примеры.",
            "Изменилось время начала консультации.","Изменения доступны в разделе «Расписание»."];
        for (int i = 0; i < titles.Length; i++)
            c.Notices.Add(new(c.Accounts[0].Email, new[] { "Расписание", "События", "Дедлайны" }[i % 3],
                titles[i], bodies[i], DateTime.Now.AddMinutes(-10 - i * i * 125), i >= 3));
        return c;
    }
}





