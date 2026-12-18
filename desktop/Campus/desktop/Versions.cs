namespace Campus;

public partial class MainWindow
{
    const string Review = "На согласовании", Approved = "Согласовано", Draft = "Черновик";
    void SetStatus(string status)
    {
        if (status != Draft && engine.Issues(db.Draft).Any()) { Say("Исправьте конфликты и расхождения с планом"); return; }
        if (status == Review && (!Planner || db.Status != Draft) || status == Approved && (me.Role != "Завуч" || db.Status != Review)) return;
        db.Status = status; Save("Статус версии · " + status); Render();
    }
    void Publish()
    {
        if (!Planner || db.Status != Approved || engine.Issues(db.Draft).Count != 0) { Say("Нужна согласованная версия без конфликтов"); return; }
        var changes = db.Live.Except(db.Draft).Concat(db.Draft.Except(db.Live)).ToList();
        foreach (var user in db.Accounts)
        {
            var affected = changes.Where(l => user.Role == "Преподаватель" ? l.Teacher == user.Name || l.ReplacementFor == user.Name :
                l.Group == user.Group && Schedule.Matches(l.Subgroup, user.Subgroup)).ToList();
            if (affected.Count == 0) continue;
            var dates = string.Join(", ", affected.Select(x => x.Day).Distinct().Order().Select(d => d.ToString("dd.MM")));
            db.Notify(user, "Расписание", "Изменение расписания", "Проверьте занятия за " + dates + ".");
        }
        db.Live = [.. db.Draft];
        db.History.Insert(0, new(DateTime.Now, me.Name, "Публикация № " + (db.History.Count + 1), [.. db.Live]));
        db.Status = Draft; draftView = false; Save("Публикация расписания"); Render(); Say("Опубликовано. Уведомления созданы в личных кабинетах.");
    }
    FrameworkElement Versions()
    {
        var issues = engine.Issues(db.Draft);
        var actions = Wrap();
        if (db.Status == Draft && Planner) actions.Children.Add(Btn("На согласование", () => SetStatus(Review), White, Blue));
        if (db.Status == Review && !Planner) actions.Children.Add(Btn("Согласовать", () => SetStatus(Approved), White, Blue));
        if (db.Status != Draft) actions.Children.Add(Btn("Вернуть в работу", () => SetStatus(Draft), "#23FFFFFF", White).MarginOf(10));
        if (db.Status == Approved && Planner) actions.Children.Add(Btn("Опубликовать", () => Confirm("Публикация", "Обновить расписание участников и создать уведомления?", Publish), White, Blue).MarginOf(10));
        var list = V(Header(Heading("Версии расписания"), Soft("Открыть черновик", () => { draftView = true; Go("Расписание"); }, Edit)),
            Banner(Between(V(T(db.Status, 26, White, 800), Gap(), T($"Изменено или добавлено пар: {db.Draft.Except(db.Live).Count()}   ·   Замечаний: {issues.Count}", 15, White)), actions.Middle())),
            Gap(21));
        if (issues.Any()) list.Children.Add(Card(T(string.Join("\n", issues), 14, Red, 600)).MarginOf(0, 0, 0, 18));
        if (Planner && db.Status == Draft) list.Children.Add(H(Soft("Скопировать период", CopyPeriod), Soft("Правила и веса", Constraints).MarginOf(10)));
        list.Children.Add(T("История публикаций", 20, Ink, 800).MarginOf(0, 21, 0, 13));
        foreach (var snapshot in db.History)
        {
            list.Children.Add(Card(Between(V(T(snapshot.Title, 16, Ink, 800), T($"{snapshot.At:g} · {snapshot.Author} · {snapshot.Lessons.Count} занятий", 14, Muted)),
                Planner && db.Status == Draft ? Soft("Восстановить в черновик", () => Confirm("Загрузить версию?", "Текущий черновик будет заменён выбранной версией.", () =>
                {
                    db.Draft = [.. snapshot.Lessons]; draftView = true; Save("Восстановление · " + snapshot.Title); Render();
                })) : Gap(0))).MarginOf(0, 0, 0, 9));
        }
        list.Children.Add(T("Журнал изменений", 20, Ink, 800).MarginOf(0, 22, 0, 10));
        foreach (var record in db.Log.Take(200))
            list.Children.Add(Card(T($"{record.At:g}   ·   {record.Author}   ·   {record.Text}", 14, Muted), 14, 14).MarginOf(0, 0, 0, 6));
        return list;
    }
    void CopyPeriod()
    {
        var start = Entry(Monday.ToShortDateString()); var target = Entry(Monday.AddDays(14).ToShortDateString());
        var count = Entry("1"); var scope = Choice(db.Groups.Select(x => x.Name).Prepend("Все"));
        Modal("Копирование опубликованных недель", V(Row(Field("С даты", start), Field("На дату", target)), Row(Field("Группа", scope), Field("Число недель", count)), Btn("Скопировать", () =>
        {
            if (!DateOnly.TryParse(start.Text, out var a) || !DateOnly.TryParse(target.Text, out var b) || !int.TryParse(count.Text, out var n) || n is < 1 or > 52)
            { Say("Укажите две даты и от 1 до 52 недель"); return; }
            var rows = db.Live.Where(x => x.Day >= a && x.Day < a.AddDays(7 * n) && Schedule.Applies(scope.Text, x.Group)).ToList();
            if (rows.Count == 0) { Say("За этот период нет занятий."); return; }
            Confirm("Заменить незакреплённые занятия?", $"В выбранный период скопируется пар: {rows.Count}.", () =>
            {
                db.Draft.RemoveAll(l => !l.Locked && !db.Completed.Contains(l.Id) && l.Day >= b && l.Day < b.AddDays(7 * n) && Schedule.Applies(scope.Text, l.Group));
                var preserved = db.Draft.Where(l => l.Locked || db.Completed.Contains(l.Id)).ToList();
                var copies = rows.Select(l => l with { Id = db.NewId(), Day = l.Day.AddDays(b.DayNumber - a.DayNumber), Locked = false });
                db.Draft.AddRange(copies.Where(l => !preserved.Any(x => x.Group == l.Group && Schedule.Matches(l.Subgroup, x.Subgroup) && engine.Overlaps(l, x))));
                Save("Копирование расписания · " + b); Render();
            });
        })));
    }
    void Constraints()
    {
        var r = db.Rules;
        var values = new[] { r.MaxDaily, r.Gap, r.Overload, r.Late, r.Repeat, r.Pairing, r.Span, r.Tolerance }.Select(v => Entry(v.ToString())).ToArray();
        string[] labels = ["Максимум пар в день", "Вес окон", "Вес перегрузки", "Сложный предмет в конце дня", "Повтор предмета", "Отсутствие сдвоенных пар", "Слишком длинный день", "Допуск · академических часов в неделю"];
        var panel = V();
        for (int i = 0; i < 8; i += 2) panel.Children.Add(Row(Field(labels[i], values[i]), Field(labels[i + 1], values[i + 1])));
        panel.Children.Add(Btn("Сохранить правила", () =>
        {
            if (values.Any(t => !int.TryParse(t.Text, out int n) || n < 0 || n > 100) || int.Parse(values[0].Text) == 0) { Say("Введите допустимые значения от 0 до 100."); return; }
            var v = values.Select(x => int.Parse(x.Text)).ToArray();
            db.Rules = new(v[0], v[1], v[2], v[3], v[4], v[5], v[6], v[7]); Save("Правила построения"); Dismiss(); Render();
        }));
        Modal("Ограничения и штрафы", panel, 730);
    }
}
