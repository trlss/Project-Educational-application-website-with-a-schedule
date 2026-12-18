namespace Campus;

public partial class MainWindow
{
    FrameworkElement SearchBox(string label, string value, Action<string> action, double width = 395)
    {
        var input = Entry(value);
        input.Height = 37;
        input.BorderThickness = new(0);
        input.Background = Paint(Clear);
        input.Padding = new(0);
        input.Template = (ControlTemplate)FindResource("SearchInput");
        input.KeyDown += (_, e) => { if (e.Key == Key.Enter) { e.Handled = true; action(input.Text.Trim()); } };
        var placeholder = T(label, 14, Muted);
        placeholder.IsHitTestVisible = false;
        void Sync() => placeholder.Visibility = input.Text.Length > 0 ? Visibility.Collapsed : Visibility.Visible;
        input.TextChanged += (_, _) => Sync(); Sync();
        var find = Tap(Icon(SearchIcon, 16, Muted), () => action(input.Text.Trim())).Hint("Искать");
        var clear = Tap(Icon(CloseIcon, 13, Muted), () => { input.Clear(); action(""); }).Hint("Очистить");
        return Box(Col((43, find), (-1, Layer(placeholder, input)), (36, value == "" ? Gap(0) : clear)), White, 24, 0, Line)
            .HeightOf(44).WidthOf(width).Middle();
    }
    void SearchAll(string text)
    {
        ResetFilters();
        var matches = Visible(Source).Where(l => l.Subject.Contains(text, StringComparison.OrdinalIgnoreCase)).OrderBy(l => l.Day).ToList();
        if (text == "" || matches.Count == 0) { query = text; Go("События"); return; }
        var rows = V(Soft("Искать в событиях", () => { query = text; Go("События"); }), Gap());
        foreach (var l in matches)
            rows.Children.Add(Tap(V(T(l.Subject, 15, Ink, 800), T($"{l.Day:dd MMMM} · {TimeLabel(l)} · {Place(l)}", 13, Muted)),
                () => { selected = l.Day; dayMode = true; Go("Расписание"); }, Bg, 14, Clear, 13).MarginOf(0, 0, 0, 6));
        Modal("Занятия по запросу", rows);
    }
    string TimeLabel(Lesson lesson) => db.Time(lesson) is Bell t ? $"{t.Start:HH:mm} — {t.End:HH:mm}" : "Вне сетки";
    string Place(Lesson l) => l.Active ? l.InRoom ? "ауд. " + l.Room : "Онлайн" : "Отменено";
    string Description(Lesson l) => $"{Place(l)}   ·   {(l.HasTeacher ? l.Teacher : l.Format)}" + (l.Subgroup != "" ? "   ·   " + l.Subgroup : "");
    FrameworkElement TodayRow(Lesson l, bool first = false)
    {
        var time = db.Time(l);
        return Tap(Col((174, V(T(TimeLabel(l), 16, Ink, 800), T($"{l.Slot} пара", 12, Muted)).Middle()),
            (-1, V(T(l.Subject, 15, Ink, 800), Gap(2), T(Description(l), 13, Muted)).Middle()),
            (0, Badge(l.Format, first ? Pale : "#EAF1F6", first ? Blue : Muted))),
            () => ShowLesson(l), White, 18, first ? Sky : Line, 18).MarginOf(0, 0, 0, 10);
    }
    Button Summary(string icon, string title, string value, string explanation, string target, string bg = Pale, string color = Blue)
        => Tap(Col((55, Tile(icon, bg, color, 40).Top()), (-1, V(T(title, 12, Muted), T(value, 22, Ink, 800), Gap(5), T(explanation, 12, Muted)))),
            () => { if (target == "Мои записи" && !Guest) { profileTab = 1; Go("Профиль"); } else if (target == "Задания" && !Guest) Deadlines(); else if (target == "Задания") Go("Вход"); else Go(target); }, White, 21, Line, 17);
    IEnumerable<Activity> Booked() => db.Events.Where(a => Mine.Any(t => t.EventId == a.Id)).OrderBy(a => a.Start);
    Button CompactEvent(Activity a) => Tap(Col((67, Banner(Icon(EventIcon, 20, White), 0, 17, 3).WidthOf(55).HeightOf(55).Middle()),
        (-1, V(T($"{a.Kind} · {a.Start:d MMM} · {a.Start:HH:mm}", 11, Blue, 800), T(a.Title.Split(':')[0], 14, Ink, 600), T("ауд. " + a.Room, 12, Muted)))),
        () => OpenEvent(a), White, 18, Line, 9).MarginOf(0, 0, 0, 8);
    FrameworkElement DepartmentCards()
    {
        string[] labels = ["IT и разработка", "Дизайн", "Маркетинг"];
        string[] subtitles = ["Программирование, веб, данные", "Графический и UX/UI-дизайн", "Реклама, бренд, digital"];
        return Row(labels.Select((name, i) => Tap(Banner(Col((52, Tile(new[] { "\uE943", "\uE790", "\uE789" }[i], "#2EFFFFFF", White)),
            (-1, V(T(name, 15, White, 800), T(subtitles[i], 12, White)).Middle()), (18, Icon(Next, 14, White))), 20, 20, new[] { 3, 1, 2 }[i]),
            () => { ResetFilters(); department = name; Go("События"); })).ToArray());
    }
    FrameworkElement Departments()
    {
        var list = V(Header(Heading("Отделения колледжа")), DepartmentCards(), Gap(28));
        foreach (var g in db.Groups.Where(g => Guest || Staff || g.Name == me.Group || Teacher && db.Live.Any(l => l.Group == g.Name && l.Teacher == me.Name)))
            list.Children.Add(Card(Between(V(T(g.Department, 19, Ink, 800), T($"{g.Name} · {g.Year} курс · {g.Size} мест", 14, Muted)),
                Soft("Расписание", () => { group = g.Name; filterTeacher = ""; Go("Расписание"); }, CalendarIcon))).MarginOf(0, 0, 0, 13));
        return list;
    }
    FrameworkElement Dashboard()
    {
        var task = NextDeadline();
        var lessons = Visible(Source).Where(l => l.Day == today).OrderBy(l => l.Slot).ToList();
        var first = lessons.FirstOrDefault(l => l.Active);
        var a = db.Events.OrderBy(e => e.Start).FirstOrDefault(e => e.Start > DateTime.Now) ;
        var header = Header(Between(SearchBox("Поиск по парам и событиям", "", SearchAll, 420).Left(), Gap(0)));
        var intro = V(T(FullDate(today), 12, White, 700), Gap(5),
            T(Guest ? "Добро пожаловать!" : "Привет, " + me.Name.Split(' ')[0] + "!", 38, White, 700), Gap(5),
            T(first == null ? "Сегодня занятий нет." : $"Занятий сегодня — {lessons.Count(l => l.Active)}. Первая пара в {db.Time(first)?.Start:HH:mm}, {Place(first)}.", 15, White),
            Gap(13), T($"День завершён на {Math.Clamp((int)((DateTime.Now.Hour - 9) * 100 / 9), 0, 100)}%", 11, White),
            Gap(6), Bar((DateTime.Now.Hour - 9) / 9d, White).WidthOf(320).Left()).Middle();
        var highlight = a == null ?
            Box(V(T("Ближайшие события", 15, White, 700), Gap(8), T("Новых встреч пока нет", 14, White), Gap(8),
                Btn("К событиям", () => Go("События"), White, Blue, 35).WidthOf(146).Left()), "#23FFFFFF", 21, 17) :
            Box(V(T("Ближайшее событие", 12, White), Gap(5), T(a.Title.Split(':')[0], 19, White, 600),
            T($"{a.Start:d MMMM} · {a.Start:HH:mm} · ауд. {a.Room}", 12, White), Gap(10),
            Btn("Подробнее", () => OpenEvent(a), White, Blue, 35).WidthOf(146).Left()), "#23FFFFFF", 21, 17, "#2AFFFFFF");
        var hero = Banner(Col((-1, intro.MarginOf(0, 0, 18)), (320, highlight)).MarginOf(14, 0, 14), 22, 28);
        hero.MinHeight = 184;
        var summary = Row(Summary(Clock, "Первая пара", first == null ? "—" : db.Time(first)?.Start.ToString("HH:mm") ?? "—", first == null ? "Свободный день" : Place(first), "Расписание"),
            Staff ? Summary(Edit, "Редактор", db.Status, "Версии расписания", "Версии", "#FFF3D9", "#BC7A00") :
                Summary(Flag, "Дедлайн", task == null ? "—" : task.DueAt.ToString("dd MMM"), task?.Title ?? "Нет заданий", "Задания", "#FFF3D9", "#BC7A00"),
            Summary("ticket", "Мои записи", Mine.Count().ToString(), "События и встречи", "Мои записи", "#E1F7EE", Green),
            Summary(BellIcon, "Уведомления", Unread.ToString(), "Непрочитанные", "Уведомления", "#EBF2F9", Ink));
        var timetable = V(Between(H(T("Расписание на сегодня", 22, Ink, 700), Link("Всё расписание", () => { selected = today; Go("Расписание"); }).MarginOf(18)), Gap(0)), Gap(11));
        foreach (var l in lessons.Take(3)) timetable.Children.Add(TodayRow(l, l == first));
        if (lessons.Count == 0) timetable.Children.Add(Card(T("На сегодня пар нет. Выберите другой день в расписании.", 15, Muted)));
        var bookings = V(T(Teacher ? "Мои события" : Guest ? "События недели" : "Мои записи", 22, Ink, 700), Gap(11));
        var events = Guest ? db.Events : Teacher ? db.Events.Where(x => x.Host == me.Name) : Booked();
        foreach (var item in events.Take(3)) bookings.Children.Add(CompactEvent(item));
        if (!events.Any()) bookings.Children.Add(Soft("Выбрать событие", () => Go("События")));
        return V(header, hero, Gap(16), summary, Gap(24), Col((-784, timetable.MarginOf(0, 0, 24)), (-340, bookings)),
            Gap(12), T("Отделения колледжа", 22, Ink, 700), Gap(12), DepartmentCards());
    }
}
