using System.Reflection;
using System.ComponentModel;

namespace Campus;

public partial class MainWindow
{
    static readonly string[] sections = ["Преподаватели", "Аудитории", "Группы", "Учебный план", "Календарь", "Звонки", "Студенты"];
    static readonly string[][] columns = [
        ["ФИО","Предметы","Квалификация","Часов в неделю","Запреты · 1, ср","В здании"],
        ["Номер","Вместимость","Тип","Две группы"],
        ["Группа","Курс","Студентов","Подгруппы","Отделение"],
        ["Группа","Предмет","Преподаватель","Тип кабинета","Часов в неделю","В семестре","В году","Модуль / семестр","Аттестация и дата","Подгруппа","Сложный","Сдвоенный"],
        ["Начало","Конец","Группа или Все","Режим"],
        ["Дни · пн=1, вс=0","Номер пары","Начало","Конец"],
        ["Группа","ФИО","Подгруппа"]];
    string directorySearch = "";
    FrameworkElement DirectoryPage()
    {
        var list = V(Header(Heading("Справочники"), SearchBox("Найти запись", directorySearch, s => { directorySearch = s; Render(); }, 320)),
            Wrap(sections.Select((s, i) => Pill(s, directoryTab == i, () => { directoryTab = i; directorySearch = ""; Render(); })).ToArray()), Gap(18));
        switch (directoryTab)
        {
            case 0: CatalogRows(list, db.Teachers); break;
            case 1: CatalogRows(list, db.Rooms); break;
            case 2: CatalogRows(list, db.Groups); break;
            case 3: CatalogRows(list, db.Plan); break;
            case 4: CatalogRows(list, db.Calendar); break;
            case 5: CatalogRows(list, db.Bells); break;
            case 6: CatalogRows(list, db.Students); break;
        }
        return list;
    }
    static string PrintValue(object? value) => value switch
    {
        bool flag => flag ? "Да" : "Нет",
        DateOnly d => d.ToShortDateString(),
        TimeOnly t => t.ToString("HH:mm"),
        _ => value?.ToString() ?? ""
    };
    static string[] Values<T>(T row) => typeof(T).GetProperties().Select(p => PrintValue(p.GetValue(row))).ToArray();
    static T ParseRow<T>(string[] values)
    {
        var properties = typeof(T).GetProperties();
        if (properties.Length != values.Length) throw new FormatException("Не совпало число колонок.");
        var args = properties.Select((p, i) =>
        {
            var s = values[i].Trim();
            if (p.PropertyType == typeof(bool)) return (object)(s.ToLower() switch
            {
                "да" or "1" or "true" => true,
                "нет" or "0" or "false" or "" => false,
                _ => throw new FormatException("Укажите Да или Нет")
            });
            if (p.PropertyType == typeof(TimeOnly)) return TimeOnly.Parse(s);
            if (p.PropertyType == typeof(DateOnly)) return DateOnly.Parse(s);
            if (p.PropertyType == typeof(int)) return int.Parse(s);
            return s;
        }).ToArray();
        return (T)Activator.CreateInstance(typeof(T), args)!;
    }
    void ValidateRows<T>(List<T> rows) where T : class
    {
        if (rows.Count == 0 && typeof(T) != typeof(Absence) && typeof(T) != typeof(CalendarRule) && typeof(T) != typeof(Pupil))
            throw new InvalidDataException("Справочник не может быть пустым.");
        var keys = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        bool Subgroup(string group, string sub) => db.Groups.Any(g => g.Name == group && (sub == "" || g.Subgroups.Split(',', StringSplitOptions.TrimEntries).Contains(sub)));
        foreach (var row in rows)
        {
            string key = row switch
            {
                Lecturer t when t.MaxHours > 0 => t.Name,
                Room r when r.Seats > 0 && r.Kind != "" => r.Number,
                StudyGroup g when g.Year is >= 1 and <= 6 && g.Size > 0 && g.Department != "" => g.Name,
                Course p when p.Weekly >= 0 && p.Semester >= p.Weekly && p.Annual >= p.Semester && p.Subject != "" &&
                    Subgroup(p.Group, p.Subgroup) && db.Teachers.Any(t => t.Name == p.Teacher) && db.Rooms.Any(r => r.Kind == p.Kind)
                    => p.Group + "|" + p.Subject + "|" + p.Subgroup,
                CalendarRule c when c.Start <= c.End && c.Mode is "Семестр" or "Праздник" or "Каникулы" or "Онлайн" or "Выходной" &&
                    (c.Group == "Все" || db.Groups.Any(g => g.Name == c.Group)) => c.ToString(),
                Bell b when b.Slot > 0 && b.Start < b.End && b.Days.Length > 0 && b.Days.All(d => d >= '0' && d <= '6') => b.Days + "|" + b.Slot,
                Pupil p when Subgroup(p.Group, p.Subgroup) && p.Name != "" => p.Name,
                _ => throw new InvalidDataException("Проверьте значения и связи. Строка " + (keys.Count + 1))
            };
            if (key.Trim() == "" || !keys.Add(key)) throw new InvalidDataException("Пустой или повторяющийся ключ: " + key);
        }
        var linked = db.Live.Concat(db.Draft);
        bool invalid = rows switch
        {
            List<Lecturer> ts => linked.Where(x => x.HasTeacher).Select(l => l.Teacher).Concat(db.Plan.Select(p => p.Teacher))
                .Concat(db.Accounts.Where(a => a.Role == "Преподаватель").Select(a => a.Name)).Any(n => !ts.Any(t => t.Name == n)),
            List<Room> rs => linked.Any(l => l.InRoom && !rs.Any(r => r.Number == l.Room)) || db.Plan.Any(p => !rs.Any(r => r.Kind == p.Kind)),
            List<StudyGroup> gs => db.Plan.Select(p => p.Group).Concat(db.Students.Select(p => p.Group)).Any(n => !gs.Any(g => g.Name == n)),
            List<Course> ps => linked.Any(l => !ps.Any(p => p.Subject == l.Subject && p.Group == l.Group && p.Subgroup == l.Subgroup)),
            List<Pupil> students => db.Marks.Any(m => !students.Any(s => s.Name == m.Student)) ||
                db.Accounts.Any(a => a.Role == "Студент" && !students.Any(s => s.Name == a.Name && s.Group == a.Group && s.Subgroup == a.Subgroup)),
            List<Bell> bells => bells.Any(b => bells.Any(other => b != other && b.Days.Intersect(other.Days).Any() &&
                (b.Slot == other.Slot || b.Start < other.End && other.Start < b.End))),
            _ => false
        };
        if (invalid) throw new InvalidDataException("Запись используется или интервалы звонков пересекаются. Проверьте связанные данные.");
    }
    void CatalogRows<T>(StackPanel list, List<T> rows) where T : class
    {
        string title = sections[directoryTab]; var labels = columns[directoryTab];
        void Replace(List<T> changed, string action)
        {
            ValidateRows(changed);
            rows.Clear(); rows.AddRange(changed);
            Save(title + " · " + action); Dismiss(); Render(); Say("Данные сохранены");
        }
        void Form(T? row)
        {
            var fields = typeof(T).GetProperties().Select((p, i) =>
            {
                string currentValue = row == null ? "" : Values(row)[i];
                if (p.PropertyType == typeof(bool)) return (Control)Choice(["Нет", "Да"], currentValue);
                if (typeof(T) == typeof(CalendarRule) && p.Name == "Mode") return Choice(["Семестр", "Праздник", "Каникулы", "Онлайн", "Выходной"], currentValue);
                if (p.Name == "Group") return Choice(typeof(T) == typeof(CalendarRule) ? db.Groups.Select(g => g.Name).Prepend("Все") : db.Groups.Select(g => g.Name), currentValue);
                if (p.Name == "Teacher") return Choice(db.Teachers.Select(g => g.Name), currentValue);
                if (typeof(T) == typeof(Course) && p.Name == "Kind") return Choice(db.Rooms.Select(g => g.Kind), currentValue);
                return Entry(currentValue);
            }).ToArray();
            var form = V();
            for (int i = 0; i < fields.Length; i += 2)
            {
                var field = Field(labels[i], fields[i]);
                form.Children.Add(i + 1 < fields.Length ? Row(field, Field(labels[i + 1], fields[i + 1])) : field);
            }
            void Commit()
            {
                try
                {
                    var value = ParseRow<T>(fields.Select(f => f is ComboBox c ? c.Text : ((TextBox)f).Text).ToArray());
                    var next = rows.ToList();
                    if (row == null) next.Add(value); else next[rows.IndexOf(row)] = value;
                    Replace(next, (row == null ? "Добавление " : "Изменение ") + Values(value)[0]);
                }
                catch (Exception e) { Say(e.Message); }
            }
            form.Children.Add(Btn("Сохранить", Commit));
            Modal(title, form, 700);
        }
        void Import()
        {
            try
            {
                var imported = ReadTable(labels);
                if (imported == null) return;
                var incoming = imported.Select(ParseRow<T>).ToList();
                ValidateRows(incoming);
                var total = incoming.OfType<Course>().Sum(p => p.Semester);
                Confirm("Проверка импорта", $"Заменить справочник «{title}»? Строк: {incoming.Count}." +
                    (directoryTab == 3 ? $" Семестровых часов: {total}." : ""),
                    () => Replace(incoming, "Импорт " + incoming.Count + " строк"), "Импортировать");
            }
            catch (Exception e) { Say("Импорт отклонён. " + e.Message); }
        }
        var actions = H(Soft("Экспорт", () => ExportTable(title, labels, rows.Select(Values).ToList()), Download));
        if (Planner && db.Status == Draft)
        {
            actions.Children.Add(Soft("Импорт", Import).MarginOf(10));
            actions.Children.Add(Btn("Добавить", () => Form(null), icon: AddIcon).MarginOf(10));
        }
        list.Children.Add(Between(UI.T($"{title}  ·  {rows.Count}", 20, Ink, 800), actions).MarginOf(0, 0, 0, 18));
        foreach (var row in rows)
        {
            string[] values = Values(row);
            if (!string.Join(" ", values).Contains(directorySearch, StringComparison.OrdinalIgnoreCase)) continue;
            var buttons = H();
            if (Planner && db.Status == Draft)
            {
                buttons.Children.Add(Circle(Edit, () => Form(row), "Изменить"));
                buttons.Children.Add(Circle(Bin, () => Confirm("Удалить запись?", string.Join(" · ", values), () =>
                {
                    try { Replace(rows.Where(x => x != row).ToList(), "Удаление " + values[0]); } catch (Exception e) { Say(e.Message); }
                }, "Удалить"), "Удалить").MarginOf(8));
            }
            int limit = directoryTab is 3 or 6 ? 2 : 1;
            var detail = string.Join("   ·   ", values.Select((s, i) => s == "" ? "" : labels[i] + ": " + s).Skip(limit).Where(x => x != ""));
            list.Children.Add(Card(Col((58, Tile(Apps)), (-1, V(UI.T(string.Join(" · ", values.Take(limit)), 16, Ink, 800), Gap(3), UI.T(detail, 13, Muted)).MarginOf(0, 0, 16)), (0, buttons)), 17, 17).MarginOf(0, 0, 0, 10));
        }
    }
}

