namespace Campus;

public partial class MainWindow
{
    void RenamePupil(string previous, string name, string studyGroup)
    {
        db.Students = db.Students.Select(p => p.Name == previous && p.Group == studyGroup ? p with { Name = name } : p).ToList();
        db.Marks = db.Marks.Select(g => g.Student == previous ? g with { Student = name } : g).ToList();
    }
    void RenameTeacher(string previous, string name)
    {
        db.Assignments = db.Assignments.Select(a => a.Author == previous ? a with { Author = name } : a).ToList();
        db.Teachers = db.Teachers.Select(p => p.Name == previous ? p with { Name = name } : p).ToList();
        db.Plan = db.Plan.Select(p => p.Teacher == previous ? p with { Teacher = name } : p).ToList();
        db.Absences = db.Absences.Select(p => p.Teacher == previous ? p with { Teacher = name } : p).ToList();
        Lesson Rename(Lesson l) => l with { Teacher = l.Teacher == previous ? name : l.Teacher, ReplacementFor = l.ReplacementFor == previous ? name : l.ReplacementFor };
        db.Live = db.Live.Select(Rename).ToList(); db.Draft = db.Draft.Select(Rename).ToList();
        db.History = db.History.Select(h => h with { Lessons = h.Lessons.Select(Rename).ToList() }).ToList();
    }
    FrameworkElement WeekBar() => H(Circle(Prev, () => { selected = selected.AddDays(-7); Render(); }, "Предыдущая неделя"),
        Link($"{Monday:dd.MM} — {Monday.AddDays(6):dd.MM}", () => { selected = today; Render(); }, Ink).MarginOf(15, 0, 15),
        Circle(Next, () => { selected = selected.AddDays(7); Render(); }, "Следующая неделя"));
    FrameworkElement Journal()
    {
        var list = V(Header(Heading("Журнал занятий"), WeekBar()));
        list.Children.Add(H(Staff ? Soft("Группа  ·  " + group, ChooseGroup).MarginOf(0, 0, 12) : Gap(0), Soft("Задания", Deadlines, Flag)).MarginOf(0, 0, 0, 16));
        var lessons = Visible(db.Live).Where(l => Schedule.Week(l.Day, selected) && l.Active).OrderBy(l => l.Day).ThenBy(l => l.Slot).ToList();
        var completed = lessons.Count(l => db.Completed.Contains(l.Id));
        list.Children.Add(Banner(Between(V(T(Teacher ? "Мои занятия" : group, 24, White, 800), T($"За неделю проведено {completed} из {lessons.Count} занятий", 14, White)),
            T($"{completed * 2} ч", 31, White, 800))).MarginOf(0, 0, 0, 17));
        foreach (var lesson in lessons)
        {
            bool done = db.Completed.Contains(lesson.Id);
            var info = V(T(lesson.Subject, 16, Ink, 800), T($"{lesson.Group} · {lesson.Teacher} · {Place(lesson)}", 13, Muted));
            var student = me.Role == "Родитель" ? db.Accounts.Find(a => a.Email == db.Children.GetValueOrDefault(me.Email))?.Name : me.Name;
            var mark = db.Marks.Find(m => m.LessonId == lesson.Id && m.Student == student);
            if (me.Role is "Родитель" or "Студент" && mark != null) info.Children.Add(T(mark.Value + "  " + mark.Comment, 15, Blue, 800));
            var viewers = Teacher || Staff || me.Role == "Куратор";
            list.Children.Add(Card(Col((156, V(T(lesson.Day.ToString("ddd, d MMMM"), 14, Blue, 800), T(TimeLabel(lesson), 13, Muted))),
                (-1, info), (0, Badge(done ? "Проведено" : "По плану", done ? "#DFF9F2" : Pale, done ? Green : Blue)),
                (0, viewers ? Soft("Журнал", () => Attendance(lesson)).MarginOf(13) : Gap(0))), 16, 17).MarginOf(0, 0, 0, 9));
        }
        return list;
    }

    void Attendance(Lesson lesson)
    {
        bool canMark = Teacher && lesson.Teacher == me.Name || Planner;
        var rows = V(T($"{lesson.Day:dd MMMM} · {lesson.Group} · {lesson.Subject}", 16, Muted), Gap(16));
        var fields = new List<(string Name, ComboBox Mark, ComboBox Presence, TextBox Comment)>();
        foreach (var p in db.Students.Where(p => p.Group == lesson.Group && Schedule.Matches(lesson.Subgroup, p.Subgroup)))
        {
            var grade = db.Marks.Find(x => x.LessonId == lesson.Id && x.Student == p.Name);
            var mark = Choice(["—", "2", "3", "4", "5", "Зачёт", "Незачёт"], IsScore(grade?.Value) ? grade!.Value : "—");
            var presence = Choice(["—", "Пришёл", "Опоздал", "Не пришёл", "Уважительная"], AttendanceValue(grade));
            var comment = Entry(grade?.Comment ?? "");
            mark.IsEnabled = presence.IsEnabled = comment.IsEnabled = canMark;
            fields.Add((p.Name, mark, presence, comment));
            rows.Children.Add(Col((205, T(p.Name, 14, Ink, 700)), (100, mark.MarginOf(0, 0, 10)), (146, presence.MarginOf(0, 0, 10)), (-1, comment)).MarginOf(0, 0, 0, 9));
        }
        if (!fields.Any()) rows.Children.Add(T("В этой группе нет студентов в справочнике.", 14, Muted));
        var counts = T("", 14, Blue, 700);
        void Count() => counts.Text = $"Пришли  {fields.Count(f => (string?)f.Presence.SelectedItem == "Пришёл")}     Опоздали  {fields.Count(f => (string?)f.Presence.SelectedItem == "Опоздал")}     Отсутствуют  {fields.Count(f => (string?)f.Presence.SelectedItem == "Не пришёл")}";
        Count();
        foreach (var f in fields) f.Presence.SelectionChanged += (_, _) => Count();
        rows.Children.Insert(2, Between(counts, canMark ? Soft("Отметить всех", () => { foreach (var f in fields) f.Presence.SelectedItem = "Пришёл"; }) : Gap(0)));
        rows.Children.Insert(3, Card(Col((205, T("Студент", 13, Muted)), (100, T("Оценка", 13, Muted)), (146, T("Присутствие", 13, Muted)), (-1, T("Комментарий", 13, Muted))), 10, 4));
        var done = new CheckBox { Content = "Занятие проведено · 2 академических часа", IsChecked = db.Completed.Contains(lesson.Id), IsEnabled = canMark };
        rows.Children.Add(done.MarginOf(0, 17, 0, 17));
        if (canMark) rows.Children.Add(Btn("Сохранить журнал", () =>
        {
            if (done.IsChecked == true && lesson.Day > today) { Say("Будущее занятие нельзя отметить проведённым"); return; }
            if (done.IsChecked != true && fields.Any(f => f.Mark.Text != "—" || f.Presence.Text != "—" || f.Comment.Text != "")) { Say("Для внесения оценок отметьте занятие проведённым"); return; }
            db.Marks.RemoveAll(g => g.LessonId == lesson.Id);
            db.Completed.Remove(lesson.Id);
            if (done.IsChecked == true)
            {
                db.Completed.Add(lesson.Id);
                foreach (var f in fields) db.Marks.Add(new(lesson.Id, f.Name, f.Mark.Text, f.Comment.Text, f.Presence.Text));
            }
            Save("Журнал · " + lesson.Subject + " · " + lesson.Group); Dismiss(); Render(); Say("Журнал сохранён");
        }));
        Modal("Оценки, посещаемость и комментарии", rows, 790);
    }

    FrameworkElement Reports()
    {
        string[] names = ["Нагрузка", "Аудитории", "Учебный план", "Качество", "Факт и замены"];
        var week = Source.Where(l => Schedule.Week(l.Day, selected) && l.Active).ToList();
        var list = V(Header(Heading("Отчёты и нагрузка"), WeekBar()), Wrap(names.Select((s, i) => Pill(s, reportTab == i, () => { reportTab = i; Render(); })).ToArray()), Gap(16));
        string[] labels;
        var rows = new List<string[]>();
        string heading = draftView ? db.Status : "Опубликованное расписание";
        switch (reportTab)
        {
            case 0:
                labels = ["Преподаватель", "По предметам", "Часы", "Лимит", "Баланс"];
                foreach (var t in db.Teachers)
                {
                    var all = week.Where(l => l.HasTeacher && l.Teacher == t.Name).ToList();
                    rows.Add([t.Name,string.Join(", ",all.GroupBy(l=>l.Subject).Select(g=>$"{g.Key} · {g.Count()*2}")),
                        (all.Count*2).ToString(),t.MaxHours.ToString(),(all.Count*2-t.MaxHours).ToString("+0;-0;0")]);
                }
                break;
            case 1:
                labels = ["Аудитория", "Тип", "Занято пар", "Ак. часы", "Загрузка"];
                foreach (var r in db.Rooms)
                {
                    int used = week.Where(l => l.InRoom && l.Room == r.Number).Select(l => (l.Day, l.Slot)).Distinct().Count();
                    rows.Add([r.Number, r.Kind, used.ToString(), (used * 2).ToString(), $"{100 * used / Math.Max(1, db.Bells.Sum(b => b.Days.Length))}%"]);
                }
                break;
            case 2:
                labels = ["Группа", "Предмет", "План", "В сетке", "Остаток"];
                foreach (var p in db.Plan)
                {
                    int hours = engine.Hours(p, week);
                    rows.Add([p.Group, p.Subject, p.Weekly.ToString(), hours.ToString(), (p.Weekly - hours).ToString()]);
                }
                break;
            case 3:
                labels = ["Нарушение", "Количество", "Вес", "Штраф"];
                foreach (var p in engine.Quality(week)) rows.Add([p.Reason, p.Count.ToString(), p.Weight.ToString(), (p.Count * p.Weight).ToString()]);
                heading += $"   ·   Штраф {engine.Score(week)}   ·   Максимум пар в день {week.GroupBy(l => (l.Day, l.Teacher)).Select(g => g.Count()).DefaultIfEmpty().Max()}";
                break;
            default:
                heading = "Проведённые занятия по журналу";
                labels = ["Преподаватель", "Предмет", "Дата", "Часы", "Замена"];
                foreach (var l in db.Live.Where(l => Schedule.Week(l.Day, selected) && db.Completed.Contains(l.Id)))
                    rows.Add([l.Teacher, l.Subject, l.Day.ToShortDateString(), "2", l.ReplacementFor]);
                break;
        }
        list.Children.Add(Banner(Between(T(heading, 20, White, 800), Btn("Экспорт", () => ExportTable(names[reportTab], labels, rows), White, Blue, 43, Download)), 20).MarginOf(0, 0, 0, 18));
        Grid LineRow(string[] values, bool header) => Col(values.Select((s, i) => (i == 0 ? -2d : i == 1 ? -3d : -1d,
            (FrameworkElement)T(s, header ? 13 : 14, header ? Muted : Ink, header || i == 0 ? 800 : 600).MarginOf(0, 0, 12))).ToArray());
        list.Children.Add(LineRow(labels, true).MarginOf(17, 0, 17, 9));
        foreach (var row in rows) list.Children.Add(Card(LineRow(row, false), 16, 16).MarginOf(0, 0, 0, 9));
        if (rows.Count == 0) list.Children.Add(Card(T("Нет записей за эту неделю", 15, Muted)));
        return list;
    }
}


