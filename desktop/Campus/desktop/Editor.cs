namespace Campus;

public partial class MainWindow
{
    static ComboBox Choice(IEnumerable<string> items, string? initial = null)
    {
        var values = items.Distinct().ToArray();
        return new() { ItemsSource = values, SelectedIndex = values.Contains(initial) ? Array.IndexOf(values, initial) : values.Length > 0 ? 0 : -1 };
    }
    void EditLesson(Lesson? original, DateOnly date, int slot)
    {
        if (!CanEdit) return;
        if (db.Plan.Count == 0) { Say("Сначала заполните учебный план"); return; }
        if (original != null && db.Completed.Contains(original.Id)) { Say("Занятие уже проведено. Проверьте журнал."); return; }
        var dateText = Entry(date.ToShortDateString());
        var number = Choice(db.Bells.Select(b => b.Slot.ToString()), slot.ToString());
        var groups = Choice(db.Groups.Select(x => x.Name), original?.Group ?? group);
        string CourseTitle(Course p) => p.Subject + (p.Subgroup == "" ? "" : " · " + p.Subgroup);
        var courses = Choice(db.Plan.Where(p => p.Group == groups.Text).Select(CourseTitle), original == null ? null : CourseTitle(db.CourseFor(original) ?? db.Plan[0]));
        Course? Current() => db.Plan.Find(p => p.Group == groups.SelectedItem as string && CourseTitle(p) == courses.SelectedItem as string);
        var teacher = Choice(db.Teachers.Select(t => t.Name), original?.Teacher ?? Current()?.Teacher);
        var room = Choice(db.Rooms.Select(t => t.Number), original?.Room ?? db.Rooms.Find(r => r.Kind == Current()?.Kind)?.Number);
        var kind = Choice(["Лекция", "Практика", "Семинар", "Онлайн", "Самоподготовка", "Отмена"], original?.Format);
        var link = Entry(original?.Link ?? "");
        var locked = new CheckBox { Content = "Закрепить при перестроении", IsChecked = original?.Locked == true };
        var issue = T("", 13, Red, 700);
        Lesson? Value()
        {
            if (!DateOnly.TryParse(dateText.Text, out var day) || !int.TryParse(number.SelectedItem as string, out int n) || Current() is not Course p) return null;
            var format = kind.SelectedItem as string ?? "Лекция";
            var name = teacher.SelectedItem as string ?? "";
            string previous = original == null ? "" : original.ReplacementFor == "" ? original.Teacher : original.ReplacementFor;
            return new(day, n, p.Group, p.Subject, name, format == "Онлайн" ? "" : room.SelectedItem as string ?? "", format, link.Text.Trim(), p.Subgroup,
                previous == name ? "" : previous, locked.IsChecked == true, original?.Id ?? db.NewId());
        }
        void Validate()
        {
            var l = Value(); var errors = l == null ? ["Проверьте дату и учебный план"] : engine.Check(l, db.Draft);
            issue.Text = errors.Any() ? string.Join(" · ", errors) : "Конфликтов нет";
            issue.Foreground = Paint(errors.Any() ? Red : Green);
        }
        groups.SelectionChanged += (_, _) =>
        {
            courses.ItemsSource = db.Plan.Where(p => p.Group == groups.SelectedItem as string).Select(CourseTitle).ToList(); courses.SelectedIndex = 0;
        };
        courses.SelectionChanged += (_, _) =>
        {
            if (Current() is Course p) { teacher.SelectedItem = p.Teacher; room.SelectedItem = db.Rooms.Find(r => r.Kind == p.Kind)?.Number; }
        };
        foreach (var c in new[] { groups, courses, number, room, teacher, kind }) c.SelectionChanged += (_, _) => Validate();
        dateText.TextChanged += (_, _) => Validate(); link.TextChanged += (_, _) => Validate(); Validate();
        var body = V(Row(Field("Дата", dateText), Field("Пара", number), Field("Группа", groups)), Field("Предмет · подгруппа", courses),
            Row(Field("Преподаватель", teacher), Field("Аудитория", room)), Row(Field("Формат", kind), Field("Ссылка для онлайн-занятия", link)),
            locked, Gap(13), issue, Gap(18));
        void Commit() { if (Value() is Lesson l) SaveLesson(l); else Validate(); }
        if (original == null) body.Children.Add(Btn("Добавить пару", Commit));
        else body.Children.Add(Row(Btn("Сохранить", Commit), Soft("Подобрать замену", () => Candidates(original)),
            Btn("Удалить", () => Confirm("Удалить занятие?", original.Subject, () =>
            {
                db.Draft.Remove(original); Save("Удалена пара · " + original.Subject); Render();
            }, "Удалить"), "#FFF0F1", Red)));
        Modal(original == null ? "Новое занятие" : "Редактор занятия", body, 720);
    }

    void Bulk()
    {
        var source = Entry(selected.ToShortDateString()); var dest = Entry(selected.AddDays(1).ToShortDateString());
        var groups = Choice(db.Groups.Select(g => g.Name).Prepend("Все"), group); var mode = Choice(["Перенести", "Онлайн", "Отмена", "Самоподготовка"]);
        var link = Entry();
        void Apply()
        {
            if (!DateOnly.TryParse(source.Text, out var day) || !DateOnly.TryParse(dest.Text, out var target))
            { Say("Укажите даты в формате ДД.ММ.ГГГГ"); return; }
            var changed = db.Draft.Where(l => l.Day == day && Schedule.Applies(groups.Text, l.Group) && !l.Locked && !db.Completed.Contains(l.Id)).ToList();
            if (changed.Count == 0) { Say("Нет доступных для изменения занятий"); return; }
            var next = db.Draft.Except(changed).ToList();
            foreach (var l in changed)
                next.Add(mode.Text == "Перенести" ? l with { Day = target } : l with { Format = mode.Text, Link = mode.Text == "Онлайн" ? link.Text.Trim() : "", Room = mode.Text == "Онлайн" ? "" : l.Room });
            var count = engine.Issues(next).Count;
            Confirm("Массовая правка", $"Будет изменено занятий: {changed.Count}. Замечаний по черновику после изменения: {count}.", () =>
            {
                db.Draft = next; Save("Массовая правка · " + mode.Text + " · " + day); Render();
            });
        }
        Modal("Изменить учебный день", V(Row(Field("Дата", source), Field("Группа", groups)), Field("Действие", mode),
            Field("Новая дата для переноса", dest), Field("Ссылка для онлайн-занятий", link), Btn("Проверить изменения", Apply)));
    }
    void Generate()
    {
        var groups = Choice(db.Groups.Select(g => g.Name).Prepend("Все"), group);
        var start = Entry(Monday.ToShortDateString());
        var duration = Entry("1"); var days = Choice(["Вся неделя", "Пн", "Вт", "Ср", "Чт", "Пт", "Сб"]);
        var status = T("Закреплённые и проведённые пары останутся на месте.", 13, Muted);
        var startButton = Btn("Рассчитать вариант", () => { });
        startButton.Click += async (_, _) =>
        {
            if (!DateOnly.TryParse(start.Text, out var date) || !int.TryParse(duration.Text, out int count) || count < 1 || count > 52)
            { Say("Проверьте дату и длительность от 1 до 52 недель."); return; }
            startButton.IsEnabled = false; status.Text = "Подбираем свободные окна…";
            var scope = groups.Text; int day = days.SelectedIndex - 1;
            var initial = db.Draft;
            if (date.Year < 1900 || date.Year > 2200) { startButton.IsEnabled = true; status.Text = "Проверьте год начала периода."; return; }
            var request = new PlanRequest("build", date, count, scope, day);
            var snapshot = db;
            var result = await Task.Run(() => gateway.Remote ? gateway.Preview(request) : new Schedule(snapshot).Preview(request));
            if (!startButton.IsVisible || initial != db.Draft || !CanEdit) return;
            ShowPlan(result, request, date, $"Построение · {scope} · {date} · недель {count}");
        };
        var form = V(Field("Группа", groups), Row(Field("Начало недели", start), Field("Недель", duration)), Field("Область пересчёта", days));
        if (db.TermStart is DateOnly begin && db.TermEnd is DateOnly end)
        {
            form.Children.Add(Soft($"Весь семестр   ·   {begin:dd.MM.yyyy} — {end:dd.MM.yyyy}", () =>
            {
                start.Text = begin.ToShortDateString();
                duration.Text = ((Schedule.Monday(end).DayNumber - Schedule.Monday(begin).DayNumber) / 7 + 1).ToString();
                days.SelectedIndex = 0;
                groups.SelectedItem = "Все";
            }).MarginOf(0, 0, 0, 14));
        }
        form.Children.Add(status); form.Children.Add(Gap(17)); form.Children.Add(startButton);
        Modal("Построение расписания", form);
    }

    void ShowPlan(PlanPreview result, PlanRequest request, DateOnly date, string title)
    {
        var initial = db.Draft;
        var panel = V(T($"Изменений · {result.Changes.Count}     Пар · {result.Total}     Замечаний · {result.Issues.Count}", 17, Ink, 700),
            Gap(8), T($"Штраф за окна и нагрузку   {result.Before} → {result.After}", 14, Muted), Gap(16));
        string Where(Lesson? l) => l == null ? "—" : $"{l.Day:dd.MM} · {l.Slot} пара · {l.Room}";
        if (result.Issues.Count > 0)
            panel.Children.Add(T(string.Join("\n", result.Issues.Take(25)), 14, Red));
        else
        {
            foreach (var item in result.Changes.Take(10))
            {
                var l = (item.After ?? item.Before)!;
                panel.Children.Add(Card(V(T($"{l.Group}   ·   {l.Subject}", 15, Ink, 700), Gap(5),
                    T($"{Where(item.Before)}    →    {Where(item.After)}", 14, Blue)), 12).MarginOf(0, 0, 0, 8));
            }
            if (result.Changes.Count > 10) panel.Children.Add(T("Показаны первые 10 изменений.", 13, Muted));
            if (result.Changes.Count == 0) panel.Children.Add(T("Расписание уже соответствует выбранным условиям.", 14, Green));
        }
        var actions = H(Soft("Закрыть", Dismiss));
        if (result.Issues.Count == 0 && result.Changes.Count > 0)
            actions.Children.Add(Btn("Применить к черновику", async () =>
            {
                if (!CanEdit || initial != db.Draft) { Say("Обновите расчёт"); return; }
                if (gateway.Remote)
                {
                    IsEnabled = false;
                    Say("Сохраняем черновик…");
                    try
                    {
                        db = await Task.Run(() =>
                        {
                            gateway.Preview(request, apply: true);
                            return gateway.Load();
                        });
                        engine = new(db);
                        me = db.Accounts[0];
                    }
                    finally { IsEnabled = true; }
                }
                else { db.Draft = result.Merge(initial); Save(title); }
                selected = date; Go("Расписание"); Say("Черновик сохранён");
            }).MarginOf(12));
        panel.Children.Add(actions.MarginOf(0, 16));
        Modal("Предпросмотр расписания", panel, 720);
    }

    FrameworkElement Substitutions()
    {
        var list = V(Header(Heading("Замены и отсутствия"), CanEdit ? Btn("Отметить отсутствие", AbsenceForm, icon: AddIcon) : null));
        if (Planner && !draftView) list.Children.Add(Soft("Перейти к черновику", () => { draftView = true; Render(); }).Left().MarginOf(0, 0, 0, 16));
        if (!CanEdit) list.Children.Add(T("Редактирование доступно диспетчеру в режиме черновика.", 14, Muted).MarginOf(0, 0, 0, 18));
        foreach (var a in db.Absences)
        {
            var rows = V(Between(T($"{a.Teacher}  ·  {a.Start:dd.MM} — {a.End:dd.MM}  ·  {a.Reason}", 17, Ink, 800),
                CanEdit ? Link("Снять отметку", () => { db.Absences.Remove(a); Save("Снято отсутствие " + a.Teacher); Render(); }) : Gap(0)));
            foreach (var l in Source.Where(l => l.HasTeacher && l.Teacher == a.Teacher && a.Start <= l.Day && l.Day <= a.End))
                rows.Children.Add(Between(T($"{l.Day:dd.MM} · {TimeLabel(l)} · {l.Group} · {l.Subject}"), CanEdit ? Soft("Подбор", () => Candidates(l)) : Gap(0)).MarginOf(0, 14));
            list.Children.Add(Card(rows).MarginOf(0, 0, 0, 15));
        }
        if (db.Absences.Count == 0) list.Children.Add(Banner(V(T("Все преподаватели на месте", 24, White, 800), Gap(), T("По отметке отсутствия здесь появятся занятия, для которых нужно найти замену.", 15, White))));
        list.Children.Add(T("Назначенные замены", 19, Ink, 800).MarginOf(0, 25, 0, 12));
        foreach (var l in Source.Where(l => l.ReplacementFor != "")) list.Children.Add(Card(T($"{l.Day:dd.MM} · {l.Group} · {l.Subject} · {l.ReplacementFor} → {l.Teacher}")).MarginOf(0, 0, 0, 9));
        return list;
    }
    void AbsenceForm()
    {
        var person = Choice(db.Teachers.Select(t => t.Name));
        var from = Entry(today.ToShortDateString()); var to = Entry(today.AddDays(1).ToShortDateString()); var reason = Choice(["Болезнь", "Отпуск", "Командировка", "Иное"]);
        Modal("Отсутствие преподавателя", V(Field("Преподаватель", person), Row(Field("С", from), Field("По", to)),
            Field("Причина", reason), Btn("Показать занятия", () =>
            {
                if (!DateOnly.TryParse(from.Text, out var a) || !DateOnly.TryParse(to.Text, out var b) || b < a) { Say("Проверьте период"); return; }
                db.Absences.Add(new(person.Text, a, b, reason.Text)); Save("Отсутствие · " + person.Text); Go("Замены");
            })));
    }
    void Candidates(Lesson l)
    {
        var list = V(T($"{l.Subject} · {l.Day:dd MMMM} · {TimeLabel(l)}", 15, Muted), Gap());
        foreach (var t in db.Teachers.OrderByDescending(t => t.Present))
        {
            var replacement = l with { Teacher = t.Name, ReplacementFor = l.ReplacementFor == "" ? l.Teacher : l.ReplacementFor };
            if (t.Name == l.Teacher || engine.Check(replacement, db.Draft).Any()) continue;
            int load = 2 * db.Draft.Count(x => x.Teacher == t.Name && x.HasTeacher && Schedule.Week(x.Day, l.Day));
            var teaches = db.Plan.Any(x => x.Group == l.Group && x.Subject == l.Subject && x.Teacher == t.Name);
            string skill = teaches ? "Ведёт предмет у группы" : t.Subjects.Contains(l.Subject) ? "Ведёт предмет" : "Другой профиль";
            list.Children.Add(Tap(Between(V(T(t.Name, 16, Ink, 800), T($"{skill} · {load} / {t.MaxHours} ч · " + (t.Present ? "В здании" : "Вне здания"), 13, Muted)), Icon(Next)),
                () => Confirm("Назначить замену?", t.Name + " · " + skill + ". Подтвердите согласие преподавателя.", () => SaveLesson(replacement)), Bg, 14, Clear, 15).MarginOf(0, 0, 0, 9));
        }
        if (list.Children.Count == 2) list.Children.Add(T("Свободных преподавателей нет", 15, Red));
        list.Children.Add(Soft("Другой предмет, отмена или онлайн", () => EditLesson(l, l.Day, l.Slot)));
        Modal("Свободные преподаватели", list, 640);
    }
}
