namespace Campus;

public partial class MainWindow
{
    void ChooseGroup()
    {
        Pick("Выберите группу", db.Groups.Select(g => g.Name), s => { group = s; filterTeacher = ""; Render(); });
    }
    void ChooseTeacher() => Pick("Преподаватель", db.Teachers.Select(t => t.Name), s => { filterTeacher = s; Render(); });
    void Shift(int direction) { selected = selected.AddDays(direction * (dayMode ? 1 : 7)); Render(); }
    FrameworkElement Timetable()
    {
        var heading = Header(Heading("Расписание"), Box(H(Circle(Prev, () => Shift(-1), "Назад"),
            Link(dayMode ? selected.ToString("d MMMM yyyy") : $"{Monday:dd} – {Monday.AddDays(5):d MMMM yyyy}", () => { selected = today; Render(); }, Ink)
                .MarginOf(26, 0, 26), Circle(Next, () => Shift(1), "Вперёд")), White, 28, 0, Line));
        var segment = Box(H(Btn("Неделя", () => { dayMode = false; Render(); }, dayMode ? Clear : White, dayMode ? Muted : Ink, 36).WidthOf(108),
            Btn("День", () => { dayMode = true; Render(); }, dayMode ? White : Clear, dayMode ? Ink : Muted, 36).WidthOf(108)), Pale, 22, 4);
        var toolbar = Wrap(segment.MarginOf(0, 0, 22), Pill("Сегодня", false, () => { selected = today; dayMode = true; Render(); }).MarginOf(0, 4, 14),
            Pill("С преподавателем", showTeachers, () => { showTeachers = !showTeachers; Render(); }).MarginOf(0, 4, 14));
        if (Teacher) toolbar.Children.Add(Pill(group == "" ? "Все группы" : group, group != "", () =>
            Pick("Мои группы", db.Live.Select(l => l.Group).Distinct().Order().Prepend("Все группы"),
                name => { group = name == "Все группы" ? "" : name; Render(); })));
        if (Staff || Guest) toolbar.Children.Add(Pill("Группа  ·  " + group, filterTeacher == "", ChooseGroup));
        if (Staff) toolbar.Children.Add(Pill(filterTeacher == "" ? "Преподаватели" : filterTeacher, filterTeacher != "", ChooseTeacher));
        var result = V(heading, Between(toolbar, Soft("Экспорт", ExportSchedule, Download)), Gap(21));
        if (Staff)
        {
            var tools = Wrap(Pill("Публикация", !draftView, () => { draftView = false; Render(); }),
                Pill(db.Status, draftView, () => { draftView = true; Render(); }), Pill("Версии", false, () => Go("Версии")));
            if (CanEdit)
            {
                tools.Children.Add(Pill("+ Добавить", false, () => EditLesson(null, selected, 1)));
                tools.Children.Add(Pill("Построить", false, Generate));
                tools.Children.Add(Pill("Массовая правка", false, Bulk));
            }
            result.Children.Add(tools);
        }
        var dates = dayMode ? [selected] : Enumerable.Range(0, (selected.DayOfWeek == DayOfWeek.Sunday || db.Bells.Any(b => b.Days.Contains('0')) || Booked().Any(a => DateOnly.FromDateTime(a.Start) == Monday.AddDays(6))) ? 7 : 6).Select(d => Monday.AddDays(d)).ToArray();
        var lessons = Visible(Source).Where(l => dates.Contains(l.Day)).ToList();
        var times = new List<FrameworkElement>();
        var slots = db.Bells.Select(b => b.Slot).Concat(lessons.Select(l => l.Slot)).Distinct().Order().ToList();
        foreach (var slot in slots)
        {
            var bell = db.Bells.FirstOrDefault(b => b.Slot == slot && dates.Any(d => b.Days.Contains(((int)d.DayOfWeek).ToString())));
            times.Add(V(T(bell?.Start.ToString("HH:mm") ?? "—", 14, Ink, 800), T(bell?.End.ToString("HH:mm") ?? "—", 12, Muted)).HeightOf(90).MarginOf(0, 12));
        }
        var table = new Grid();
        var now = DateTime.Now;
        table.ColumnDefinitions.Add(new() { Width = new(77) });
        table.RowDefinitions.Add(new() { Height = new(60) });
        foreach (var slot in slots) table.RowDefinitions.Add(new() { MinHeight = 114, Height = GridLength.Auto });
        void AddCell(FrameworkElement cell, int col, int row)
        {
            Grid.SetColumn(cell, col); Grid.SetRow(cell, row); table.Children.Add(cell);
        }
        for (int i = 0; i < slots.Count; i++)
        {
            var divider = Box(Gap(1), "#E9F1F7");
            divider.VerticalAlignment = VerticalAlignment.Bottom;
            Grid.SetColumnSpan(divider, dates.Length + 1);
            AddCell(divider, 0, i + 1);
            AddCell(times[i], 0, i + 1);
        }
        foreach (var date in dates)
        {
            var number = table.ColumnDefinitions.Count; table.ColumnDefinitions.Add(new());
            bool active = date == selected;
            var caption = V(T(date.ToString("ddd").ToUpper(), 11, active ? White : Muted, 700).Center(),
                T(date.ToString("dd"), 17, active ? White : Ink, 800).Center());
            AddCell(Tap(active ? Banner(caption, 4, 16, 1) : caption, () => { selected = date; dayMode = true; Render(); }).MarginOf(4, 0, 4, 5), number, 0);
            for (int i = 0; i < slots.Count; i++)
            {
                int slot = slots[i];
                var inSlot = lessons.Where(l => l.Day == date && l.Slot == slot).ToList();
                var cells = new UniformGrid { Columns = 1 };
                foreach (var lesson in inSlot) cells.Children.Add(LessonTile(lesson, now));
                if (!Guest && !Staff)
                    foreach (var a in Booked().Where(a => DateOnly.FromDateTime(a.Start) == date))
                    {
                        var nearest = slots.MinBy(n => Math.Abs((db.Bells.FirstOrDefault(b => b.Slot == n)?.Start.ToTimeSpan() ?? TimeSpan.Zero).TotalMinutes - a.Start.TimeOfDay.TotalMinutes));
                        if (slot != nearest) continue;
                        var colors = SubjectColors(a.Department);
                        var information = VerticalTile(
                            Between(T(a.Kind, 10.5, colors.Text, 600), T("событие", 10, "#935400", 600)),
                            T(a.Title, 13, Ink, 600).Top().MarginOf(0, 2, 0, 3),
                            T($"{a.Start:HH:mm} · ауд. {a.Room}", 11, Muted));
                        cells.Children.Add(StretchCard(information, () => OpenEvent(a), 14, colors.Fill, Clear, 10));
                    }
                var area = Box(cells, Clear, 14).MarginOf(4, 6, 4, 14);
                if (CanEdit)
                {
                    if (cells.Children.Count == 0 && db.Bells.Any(b => b.Slot == slot && b.Days.Contains(((int)date.DayOfWeek).ToString())))
                        cells.Children.Add(Tap(Icon(AddIcon, 17, "#8CB8D6"), () => EditLesson(null, date, slot), "#EEF6FB", 12).HeightOf(94));
                    DropTarget(area, date, slot);
                }
                AddCell(area, number, i + 1);
            }
        }
        result.Children.Add(table);
        FrameworkElement Key(string label, string color) =>
            H(Box(Gap(12), color, 4).WidthOf(12), T(label, 13, "#33475B", 500).MarginOf(8)).MarginOf(0, 0, 42);
        var legend = H(Key("IT и разработка", "#0B4A80"), Key("Дизайн", "#22A8E8"), Key("Маркетинг", "#0180B7"));
        result.Children.Add(Card(Between(legend, T(CanEdit ? "Перетащите пару или нажмите на неё" : "Замены и отмены подсвечиваются красным", 12, Muted)), 13, 14).MarginOf(0, 12));
        return result;
    }

    static (string Fill, string Text) SubjectColors(string direction) => direction switch
    {
        "IT и разработка" => ("#DCE8F7", "#0B4A80"),
        "Маркетинг" => ("#D9F4FD", "#046A8E"),
        _ => ("#D6EEFB", "#075E9E")
    };

    // The local fixture has no subject directory.
    string Direction(Lesson lesson) => db.SubjectDepartments.TryGetValue(lesson.Subject, out var dept) ? dept : lesson.Subject switch
    {
        "Веб-программирование" or "Анимация интерфейсов" => "IT и разработка",
        "Брендинг и айдентика" or "Маркетинг в digital" => "Маркетинг",
        _ => db.Groups.Find(g => g.Name == lesson.Group)?.Department ?? ""
    };

    FrameworkElement LessonTile(Lesson l, DateTime now)
    {
        var conflicts = Staff && draftView ? engine.Check(l, Source) : [];
        var colors = SubjectColors(Direction(l));
        bool warning = conflicts.Count > 0 || !l.Active || l.ReplacementFor != "";
        var bell = db.Time(l);
        bool ongoing = l.Active && bell != null && now >= l.Day.ToDateTime(bell.Start) && now < l.Day.ToDateTime(bell.End);
        var title = (l.Locked ? "◆ " : "") + (l.ReplacementFor != "" ? "Замена" : l.Format);
        var heading = T(title, 10.5, warning ? Red : colors.Text, 600);
        var caption = Place(l) + (showTeachers && l.HasTeacher ? " · " + l.Teacher.Split(' ')[^1] : "");
        var bottom = V();
        if (!dayMode && bell != null && db.Bells.FirstOrDefault(b => b.Slot == l.Slot) is Bell normal &&
            (normal.Start != bell.Start || normal.End != bell.End))
            bottom.Children.Add(T(TimeLabel(l), 11, colors.Text, 700));
        bottom.Children.Add(T(caption, 11, Muted));
        if (conflicts.Count > 0) bottom.Children.Add(T(string.Join(" · ", conflicts), 11, Red, 700));
        var details = VerticalTile(ongoing ? Between(heading, Badge("сейчас", White, Blue, 10)) : heading,
            T(l.Subject, 13, Ink, 600).Top().MarginOf(0, 2, 0, 3), bottom);
        var tile = StretchCard(details, () => ShowLesson(l), 14, warning ? "#FFEAED" : colors.Fill, ongoing ? Blue : Clear)
            .Hint($"{TimeLabel(l)} · {l.Subject}\n{l.Group} · {Description(l)}");
        tile.Uid = "LessonCard";
        tile.BorderThickness = new Thickness(ongoing ? 2 : 0);
        tile.Padding = ongoing ? new Thickness(12, 6, 9, 6) : new Thickness(14, 8, 11, 8);
        tile.MinHeight = 94;
        if (CanEdit && !l.Locked && !db.Completed.Contains(l.Id))
        {
            Point origin = new();
            tile.PreviewMouseLeftButtonDown += (_, e) => origin = e.GetPosition(tile);
            tile.PreviewMouseMove += (_, e) =>
            {
                if (e.LeftButton == MouseButtonState.Pressed && tile.IsMouseCaptured && (e.GetPosition(tile) - origin).Length > 7)
                {
                    tile.ReleaseMouseCapture();
                    DragDrop.DoDragDrop(tile, new DataObject("CampusLesson", l.Id), DragDropEffects.Move);
                }
            };
        }
        return tile;
    }
    void DropTarget(Border cell, DateOnly date, int slot)
    {
        Lesson? Get(DragEventArgs e) => db.Draft.Find(x => x.Id == e.Data.GetData("CampusLesson") as string);
        cell.AllowDrop = true;
        cell.DragOver += (_, e) =>
        {
            var l = Get(e);
            if (l == null) return;
            var problems = engine.Check(l with { Day = date, Slot = slot }, db.Draft);
            cell.Background = Paint(problems.Count == 0 ? "#A9F2D8" : "#FFBAC4");
            if (problems.Any()) Say(string.Join(" · ", problems));
            e.Effects = DragDropEffects.Move; e.Handled = true;
        };
        cell.DragLeave += (_, _) => cell.Background = Paint(Clear);
        cell.Drop += (_, e) =>
        {
            cell.Background = Paint(Clear); Toast.Visibility = Visibility.Collapsed;
            if (Get(e) is Lesson l) SaveLesson(l with { Day = date, Slot = slot });
        };
    }
    void ShowLesson(Lesson l)
    {
        if (CanEdit) { EditLesson(l, l.Day, l.Slot); return; }
        var body = V(T($"{l.Day:dddd, d MMMM} · {TimeLabel(l)}", 16, Blue, 800), Gap(), T(l.Subject, 21, Ink, 800), Gap(),
            T(l.Group + " · " + Description(l)), Gap(), T(l.Format + (l.ReplacementFor == "" ? "" : " · вместо " + l.ReplacementFor)));
        if (l.Format == "Онлайн") body.Children.Add(Soft("Скопировать ссылку", () => { Clipboard.SetText(l.Link); Say("Ссылка скопирована"); }));
        if (!Guest && l.Active && (Teacher || Staff) && db.Live.Any(x => x == l)) body.Children.Add(Btn("Журнал занятия", () => Attendance(l)).MarginOf(0, 19));
        Modal("Занятие", body);
    }
    void SaveLesson(Lesson lesson)
    {
        if (!CanEdit) return;
        if (db.Completed.Contains(lesson.Id)) { Say("Занятие уже проведено"); return; }
        var original = db.Draft.Find(x => x.Id == lesson.Id);
        if (original != null && (original.Group != lesson.Group || original.Subject != lesson.Subject || original.Subgroup != lesson.Subgroup))
            lesson = lesson with { Id = db.NewId(), ReplacementFor = "" };
        var issues = engine.Check(lesson, db.Draft.Where(x => x != original));
        void Apply()
        {
            if (original != null) db.Draft.Remove(original); db.Draft.Add(lesson);
            Save($"Правка · {lesson.Day:dd.MM} · {lesson.Group} · {lesson.Subject} · {lesson.Slot} пара");
            Dismiss(); Render();
        }
        if (issues.Count == 0) Apply();
        else if (original != null && !original.Locked && lesson.Active &&
            original with { Day = lesson.Day, Slot = lesson.Slot, Room = lesson.Room } == lesson)
        {
            var initial = db;
            var actions = Wrap(Soft("Назад", Dismiss), Soft("Отложить конфликт", Apply).MarginOf(8));
            var repair = Btn("Подобрать перестановку", () => { });
            repair.Click += async (_, _) =>
            {
                repair.IsEnabled = false;
                var request = new PlanRequest("move", LessonId: lesson.Id, Day: lesson.Day, Slot: lesson.Slot, Room: lesson.Room);
                var result = await Task.Run(() => gateway.Remote ? gateway.Preview(request) : new Schedule(initial).Preview(request));
                if (repair.IsVisible && initial == db && CanEdit) ShowPlan(result, request, lesson.Day, "Перестановка · " + lesson.Subject);
            };
            actions.Children.Add(repair.MarginOf(8));
            Modal("Обнаружен конфликт", V(T(string.Join("\n", issues), 15, Red, 600), Gap(12),
                T("Можно подобрать переносы внутри недели. Отложенный конфликт блокирует публикацию.", 14, Muted), Gap(20), actions), 725);
        }
        else Confirm("Обнаружен конфликт", string.Join("\n", issues) + "\n\nДо исправления публикация будет заблокирована.", Apply, "Отложить конфликт");
    }
}
