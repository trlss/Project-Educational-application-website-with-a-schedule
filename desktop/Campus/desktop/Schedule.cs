namespace Campus;

public sealed partial class Schedule(College data)
{
    public static DateOnly Monday(DateOnly d) => d.AddDays(-(((int)d.DayOfWeek + 6) % 7));
    public static bool Week(DateOnly day, DateOnly anchor) => Monday(day) == Monday(anchor);
    public static bool Applies(string group, string target) => group == "Все" || group == target;
    public static bool Matches(string a, string b) => a == "" || b == "" || a == b;
    public bool Overlaps(Lesson a, Lesson b)
    {
        if (a.Day != b.Day || !a.Active || !b.Active) return false;
        var left = data.Time(a);
        var right = data.Time(b);
        return left == null || right == null ? a.Slot == b.Slot : left.Start < right.End && right.Start < left.End;
    }

    public List<string> Check(Lesson l, IEnumerable<Lesson> list)
    {
        List<string> issues = [];
        if (!l.Active) return issues;
        var group = data.Groups.Find(g => g.Name == l.Group);
        var plan = data.CourseFor(l);
        if (group == null || plan == null) issues.Add("Нет группы или предмета в учебном плане");
        var bell = data.Time(l);
        if (bell == null || bell.End <= bell.Start) issues.Add("Время вне сетки звонков");
        if (l.Day < data.TermStart || l.Day > data.TermEnd) issues.Add("За пределами рабочего семестра");
        if (bell != null)
        {
            var start = l.Day.ToDateTime(bell.Start);
            var end = l.Day.ToDateTime(bell.End);
            if (l.HasTeacher && data.Busy.Any(b => b.Teacher == l.Teacher && b.Start < end && start < b.End))
                issues.Add("Преподаватель отсутствует в это время");
            foreach (var e in data.Events.Where(e => e.Start < end && start < e.End))
            {
                if (l.InRoom && e.Room == l.Room) issues.Add("Аудитория занята мероприятием");
                if (l.HasTeacher && e.Host == l.Teacher) issues.Add("Преподаватель ведёт мероприятие");
            }
        }
        var terms = data.Calendar.Where(r => r.Mode == "Семестр" && Applies(r.Group, l.Group)).ToList();
        if (terms.Count > 0 && !terms.Any(r => r.Start <= l.Day && l.Day <= r.End)) issues.Add("Дата вне учебного периода");
        foreach (var rule in data.Calendar.Where(r => Applies(r.Group, l.Group) && r.Start <= l.Day && l.Day <= r.End))
        {
            if (rule.Mode == "Онлайн" && l.Format != "Онлайн") issues.Add("Только дистанционные занятия");
            if (rule.Mode is "Праздник" or "Каникулы" or "Выходной") issues.Add(rule.Mode);
        }
        var parallel = list.Where(x => x.Id != l.Id && Overlaps(x, l)).ToList();
        if (parallel.Any(x => x.Group == l.Group && Matches(x.Subgroup, l.Subgroup))) issues.Add("Группа уже занята");
        if (l.HasTeacher)
        {
            var t = data.Teachers.Find(t => t.Name == l.Teacher);
            if (t == null) issues.Add("Преподаватель не найден");
            if (parallel.Any(x => x.HasTeacher && x.Teacher == l.Teacher)) issues.Add("Преподаватель занят");
            if (data.Absences.Any(x => x.Teacher == l.Teacher && x.Start <= l.Day && x.End >= l.Day)) issues.Add("Преподаватель отсутствует");
            if (t != null)
            {
                bool qualified = data.TermStart != null
                    ? data.Permits.Any(p => p.Teacher == t.Name && p.Subject == l.Subject && p.Start <= l.Day && (p.End == null || l.Day < p.End))
                    : t.Subjects.Split(',', StringSplitOptions.TrimEntries).Contains(l.Subject);
                if (!qualified) issues.Add("Нет допуска к предмету");
                int weekday = ((int)l.Day.DayOfWeek + 6) % 7 + 1;
                if (data.Restrictions.Any(r => r.Teacher == t.Name && r.Start <= l.Day && (r.End == null || l.Day < r.End) &&
                    (r.Weekday == null || r.Weekday == weekday) && (r.Slot == null || r.Slot == l.Slot)))
                    issues.Add("Недоступное время преподавателя");
                var excludes = t.Exclusions.Split(',', StringSplitOptions.TrimEntries);
                if (excludes.Contains(l.Slot.ToString()) || excludes.Contains(l.Day.ToString("ddd", System.Globalization.CultureInfo.GetCultureInfo("ru-RU")).ToLowerInvariant()))
                    issues.Add("Нарушена доступность преподавателя");
                if ((1 + list.Count(x => x.Id != l.Id && x.HasTeacher && x.Teacher == l.Teacher && Week(l.Day, x.Day))) * 2 > t.MaxHours)
                    issues.Add("Превышена недельная нагрузка");
            }
        }
        if (l.InRoom)
        {
            var room = data.Rooms.Find(x => x.Number == l.Room);
            var others = parallel.Where(x => x.InRoom && x.Room == l.Room).ToList();
            if (room == null) issues.Add("Укажите кабинет");
            else
            {
                if (plan != null && room.Kind != plan.Kind && l.Format != "Самоподготовка") issues.Add("Нужен кабинет типа «" + plan.Kind + "»");
                if (others.Count >= (room.Shared ? 2 : 1)) issues.Add("Аудитория занята");
                int Size(Lesson x)
                {
                    var g = data.Groups.Find(y => y.Name == x.Group);
                    if (g == null) return 0;
                    var actual = data.Students.Count(y => y.Group == g.Name && Matches(x.Subgroup, y.Subgroup));
                    return x.Subgroup == "" ? Math.Max(g.Size, actual) :
                        data.Students.Count(y => y.Group == g.Name) >= g.Size ? actual :
                        Math.Max(actual, (int)Math.Ceiling((double)g.Size / g.Subgroups.Split(',').Length));
                }
                if (others.Sum(Size) + Size(l) > room.Seats) issues.Add("Недостаточно мест");
            }
        }
        else if (!Uri.TryCreate(l.Link, UriKind.Absolute, out var link) || link.Scheme != "https" || string.IsNullOrEmpty(link.Host))
            issues.Add("Укажите HTTPS-ссылку на занятие");
        return issues.Distinct().ToList();
    }

    public int Hours(Course p, IEnumerable<Lesson> list) => 2 * list.Count(x => x.Active && x.Group == p.Group &&
        x.Subject == p.Subject && x.Subgroup == p.Subgroup);
    public List<string> Issues(List<Lesson> list)
    {
        var problems = new List<string>();
        if (list.Select(x => x.Id).Distinct().Count() != list.Count) problems.Add("Повтор идентификатора занятия");
        var done = data.Completed.ToHashSet();
        var rows = list.ToHashSet();
        foreach (var recorded in data.Live.Where(l => done.Contains(l.Id)))
            if (!rows.Contains(recorded)) problems.Add($"Уже проведено · {recorded.Day:dd.MM} · {recorded.Subject}. Сначала исправьте журнал.");
        var weeks = list.Concat(data.Live).Select(l => Monday(l.Day)).ToHashSet();
        if (data.TermStart is DateOnly start && data.TermEnd is DateOnly end)
        {
            for (var d = Monday(start); d <= end; d = d.AddDays(7)) weeks.Add(d);
            foreach (var p in data.Plan)
            {
                var total = Hours(p, list);
                if (total != p.Semester) problems.Add($"Семестр · {p.Group} · {p.Subject} — {total} из {p.Semester} ч");
            }
        }
        foreach (var week in weeks.Order())
        {
            var lessons = list.Where(l => Week(week, l.Day)).ToList();
            foreach (var l in lessons)
                problems.AddRange(Check(l, lessons).Select(s => $"{l.Day:dd.MM} · {l.Group} · {l.Subject} — {s}"));
            foreach (var p in data.Plan)
            {
                int hours = Hours(p, lessons);
                if (Math.Abs(hours - p.Weekly) > data.Rules.Tolerance)
                    problems.Add($"{week:dd.MM} · {p.Group} · {p.Subject} — {hours} из {p.Weekly} ч");
            }
        }
        return problems;
    }

    public record Penalty(string Reason, int Count, int Weight);
    public List<Penalty> Quality(IEnumerable<Lesson> source)
    {
        var rules = data.Rules;
        var result = new List<Penalty>();
        var lessons = source.Where(l => l.HasTeacher).ToList();
        foreach (var day in lessons.GroupBy(x => (x.Teacher, x.Day)))
        {
            var slots = day.Select(l => l.Slot).Distinct().Order().ToList();
            int span = slots.Last() - slots.First() + 1;
            var key = $"{day.Key.Day:dd.MM} · {day.Key.Teacher}";
            void Add(string rule, int count, int weight)
            {
                if (count > 0) result.Add(new(key + " · " + rule, count, weight));
            }
            Add("Окна", span - slots.Count, rules.Gap);
            Add("Дневная нагрузка", day.Count() - rules.MaxDaily, rules.Overload);
            Add("Длинный день", span - rules.MaxDaily - 1, rules.Span);
            foreach (var course in day.GroupBy(x => (x.Group, x.Subject, x.Subgroup)))
            {
                var p = data.CourseFor(course.First());
                if (p == null) continue;
                if (p.Hard) Add(p.Subject + " в конце дня", course.Count(l => l.Slot == data.Bells.Where(b =>
                    b.Days.Contains(((int)l.Day.DayOfWeek).ToString())).Max(b => (int?)b.Slot)), rules.Late);
                if (p.Double) Add(p.Subject + " без сдвоенной пары", course.Count(x => !course.Any(y => Math.Abs(x.Slot - y.Slot) == 1)), rules.Pairing);
                else Add(p.Subject + " повторяется", course.Count() - 1, rules.Repeat);
            }
        }
        foreach (var day in source.Where(x => x.Active).GroupBy(x => (x.Group, x.Day)))
        {
            var slots = day.Select(x => x.Slot).Distinct().Order().ToArray();
            int gaps = slots[^1] - slots[0] + 1 - slots.Length;
            string label = $"{day.Key.Day:dd.MM} · {day.Key.Group}";
            if (gaps > 0) result.Add(new(label + " · Окна группы", gaps, rules.Gap));
            if (slots.Length > rules.MaxDaily) result.Add(new(label + " · Дневная нагрузка группы", slots.Length - rules.MaxDaily, rules.Overload));
        }
        return result;
    }

    public int Score(IEnumerable<Lesson> list) => Quality(list).Sum(x => x.Count * x.Weight);

}
