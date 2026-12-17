namespace Campus;

public sealed class Schedule(College data)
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
        if (data.Time(l) == null) issues.Add("Время вне сетки звонков");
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
                var excludes = t.Exclusions.Split(',', StringSplitOptions.TrimEntries);
                if (excludes.Contains(l.Slot.ToString()) || excludes.Contains(l.Day.ToString("ddd").ToLowerInvariant()))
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
                    return g == null ? 0 : x.Subgroup == "" ? g.Size : (int)Math.Ceiling((double)g.Size / g.Subgroups.Split(',').Length);
                }
                if (others.Sum(Size) + Size(l) > room.Seats) issues.Add("Недостаточно мест");
            }
        }
        else if (!Uri.TryCreate(l.Link, UriKind.Absolute, out var link) || link.Scheme is not ("http" or "https"))
            issues.Add("Укажите ссылку на занятие");
        return issues.Distinct().ToList();
    }

    public int Hours(Course p, IEnumerable<Lesson> list) => 2 * list.Count(x => x.Active && x.Group == p.Group &&
        x.Subject == p.Subject && x.Subgroup == p.Subgroup);
    public List<string> Issues(List<Lesson> list)
    {
        var problems = new List<string>();
        foreach (var recorded in data.Live.Where(l => data.Completed.Contains(l.Id)))
            if (!list.Contains(recorded)) problems.Add($"Уже проведено · {recorded.Day:dd.MM} · {recorded.Subject}. Сначала исправьте журнал.");
        foreach (var week in list.Concat(data.Live).Select(l => Monday(l.Day)).Distinct())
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
        return result;
    }

    public int Score(IEnumerable<Lesson> list) => Quality(list).Sum(x => x.Count * x.Weight);

    // Offline greedy planner. Only the requested scope is replaced, and only on explicit acceptance.
    public (List<Lesson> Lessons, List<string> Missing) Build(string group, DateOnly first, int weeks, int dayIndex)
    {
        var result = new List<Lesson>(data.Draft);
        var missing = new List<string>();
        for (int w = 0; w < weeks; w++)
        {
            var week = first.AddDays(w * 7);
            result.RemoveAll(l => Week(l.Day, week) && Applies(group, l.Group) && !l.Locked && !data.Completed.Contains(l.Id) &&
                (dayIndex < 0 || l.Day == week.AddDays(dayIndex)));
            var block = result.Where(l => Week(l.Day, week)).ToList();
            var options = Enumerable.Range(0, 7).Where(d => dayIndex < 0 || d == dayIndex).SelectMany(d =>
                data.Bells.Where(b => b.Days.Contains(((int)week.AddDays(d).DayOfWeek).ToString()))
                    .Select(b => (Day: week.AddDays(d), b.Slot))).ToList();
            foreach (var p in data.Plan.Where(p => Applies(group, p.Group)).OrderBy(p => data.Rooms.Count(r => r.Kind == p.Kind)))
            {
                var rooms = data.Rooms.Where(r => r.Kind == p.Kind).ToList();
                while (Hours(p, block) + 2 <= p.Weekly)
                {
                    Lesson? best = null;
                    int lowest = int.MaxValue;
                    var reasons = new HashSet<string>();
                    foreach (var (date, slot) in options)
                        foreach (var room in rooms)
                        {
                            var test = new Lesson(date, slot, p.Group, p.Subject, p.Teacher, room.Number, Subgroup: p.Subgroup, Id: data.NewId());
                            var errors = Check(test, block);
                            if (errors.Count != 0) { reasons.UnionWith(errors); continue; }
                            var cost = Score(block.Append(test)) * 100 + block.Count(x => x.Group == p.Group && x.Day == date) * 10 + slot;
                            if (cost >= lowest) continue;
                            lowest = cost;
                            best = test;
                        }
                    if (best == null)
                    {
                        var reason = rooms.Count == 0 ? "Нет нужной аудитории" : string.Join(", ", reasons);
                        missing.Add($"{week:dd.MM} · {p.Group} · {p.Subject} — {p.Weekly - Hours(p, block)} ч. {reason}");
                        break;
                    }
                    result.Add(best);
                    block.Add(best);
                }
            }
        }
        return (result, missing);
    }
}


