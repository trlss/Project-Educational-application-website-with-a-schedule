namespace Campus;

public record PlanRequest(string Action, DateOnly? Start = null, int Weeks = 1, string Group = "Все",
    int DayIndex = -1, string? LessonId = null, DateOnly? Day = null, int? Slot = null, string? Room = null);
public record PlanDelta(Lesson? Before, Lesson? After);
public record PlanPreview(List<PlanDelta> Changes, List<string> Issues, int Before, int After, int Total)
{
    public List<Lesson> Merge(List<Lesson> source)
    {
        var changed = Changes.Where(x => x.Before != null).Select(x => x.Before!.Id).ToHashSet();
        return source.Where(x => !changed.Contains(x.Id)).Concat(Changes.Where(x => x.After != null).Select(x => x.After!)).ToList();
    }
}

public sealed partial class Schedule
{
    IEnumerable<(DateOnly Day, int Slot)> Slots(DateOnly week, int dayIndex)
    {
        for (int i = 0; i < 7; i++)
        {
            if (dayIndex >= 0 && dayIndex != i) continue;
            var day = week.AddDays(i);
            foreach (var b in data.Bells.Where(b => b.Days.Contains(((int)day.DayOfWeek).ToString())).OrderBy(b => b.Slot))
                yield return (day, b.Slot);
        }
    }

    IEnumerable<string> RoomsFor(Lesson l)
    {
        yield return l.Room;
        if (!l.InRoom) yield break;
        var kind = data.CourseFor(l)?.Kind;
        foreach (var r in data.Rooms.Where(r => r.Kind == kind && r.Number != l.Room).OrderBy(r => r.Number, StringComparer.Ordinal))
            yield return r.Number;
    }

    // The requested time stays fixed. Displaced lessons can only move inside their own week.
    public (List<Lesson> Lessons, List<string> Missing) Repair(Lesson target)
    {
        var original = data.Draft.Find(x => x.Id == target.Id);
        if (original == null || original.Locked || data.Completed.Contains(target.Id))
            return (data.Draft, ["Занятие не найдено, закреплено или проведено"]);
        if (!Week(original.Day, target.Day)) return (data.Draft, ["Перенос между неделями требует пересчёта часов"]);
        var block = data.Draft.Where(x => x.Id != target.Id && Week(target.Day, x.Day)).ToList();
        var slots = Slots(Monday(target.Day), -1).ToList();
        var errors = Check(target, block);
        foreach (var room in RoomsFor(target))
        {
            var anchor = target with { Room = room };
            var conflicts = Check(anchor, block);
            var displaced = block.Where(x => Overlaps(x, anchor) &&
                (x.Group == anchor.Group && Matches(x.Subgroup, anchor.Subgroup) ||
                 x.HasTeacher && anchor.HasTeacher && x.Teacher == anchor.Teacher ||
                 x.InRoom && anchor.InRoom && x.Room == room && conflicts.Any(e => e is "Недостаточно мест" or "Аудитория занята"))).ToList();
            if (displaced.Any(x => x.Locked || data.Completed.Contains(x.Id)))
            {
                errors.Add("Мешает закреплённое или проведённое занятие");
                continue;
            }
            var fixedRows = block.Except(displaced).ToList();
            if (Check(anchor, fixedRows).Count != 0) continue;
            fixedRows.Add(anchor);
            int budget = 1000;
            bool Fit(int index)
            {
                if (index == displaced.Count) return true;
                var row = displaced[index];
                foreach (var (day, slot) in slots.OrderBy(s => s.Day == original.Day && s.Slot == original.Slot ? 0 :
                    s.Day == row.Day && s.Slot == row.Slot ? 1 : s.Day == row.Day ? 2 : 3))
                foreach (var number in RoomsFor(row))
                {
                    if (--budget < 0) return false;
                    var candidate = row with { Day = day, Slot = slot, Room = number };
                    if (Check(candidate, fixedRows).Count != 0) continue;
                    fixedRows.Add(candidate);
                    if (Fit(index + 1)) return true;
                    fixedRows.RemoveAt(fixedRows.Count - 1);
                }
                return false;
            }
            if (!Fit(0)) continue;
            var map = fixedRows.ToDictionary(x => x.Id);
            return (data.Draft.Select(x => map.GetValueOrDefault(x.Id, x)).ToList(), []);
        }
        errors.Add("Не удалось освободить время. Выберите другую пару или пересчитайте неделю.");
        return (data.Draft, errors.Distinct().ToList());
    }

    int Cost(Course p, Lesson row, List<Lesson> block, DateOnly day, int slot, int last)
    {
        var r = data.Rules;
        var today = block.Where(x => x.Day == day && x.Active).ToList();
        var group = today.Where(x => x.Group == p.Group && Matches(x.Subgroup, p.Subgroup)).ToList();
        var teacher = today.Where(x => x.HasTeacher && x.Teacher == row.Teacher).ToList();
        int Load(List<Lesson> rows)
        {
            if (rows.Count == 0) return 0;
            int lo = rows.Min(x => x.Slot), hi = rows.Max(x => x.Slot);
            int extra = Math.Max(0, lo - slot) + Math.Max(0, slot - hi);
            return (extra - 1) * r.Gap + (rows.Count >= r.MaxDaily ? r.Overload : 0)
                + Math.Max(0, hi - lo + extra - r.MaxDaily) * r.Span;
        }
        var repeats = group.Where(x => x.Subject == p.Subject).ToList();
        int score = Load(group) + (row.HasTeacher ? Load(teacher) : 0);
        if (p.Hard && slot == last) score += r.Late;
        if (p.Double && repeats.Any(x => Math.Abs(x.Slot - slot) == 1)) score -= 2 * r.Pairing;
        if (!p.Double && repeats.Count != 0) score += r.Repeat;
        return score * 100 + group.Count * 32 + slot;
    }

    // A second calculation against the same snapshot must issue the same lesson IDs.
    static string StableId(Course course, DateOnly week, int index, List<Lesson> previous)
    {
        var ids = previous.Where(x => x.Group == course.Group && x.Subject == course.Subject && x.Subgroup == course.Subgroup)
            .Select(x => x.Id).Order(StringComparer.Ordinal);
        var key = System.Text.Json.JsonSerializer.Serialize(new { course.Group, course.Subject, course.Subgroup, week, index, ids });
        return new Guid(System.Security.Cryptography.SHA256.HashData(System.Text.Encoding.UTF8.GetBytes(key)).AsSpan(0, 16)).ToString();
    }

    public (List<Lesson> Lessons, List<string> Missing) Build(string group, DateOnly first, int weeks, int dayIndex,
        CancellationToken cancel = default)
    {
        first = Monday(first);
        if (weeks is < 1 or > 52 || dayIndex is < -1 or > 6 || first.Year is < 1900 or > 2200 ||
            !data.Plan.Any(p => Applies(group, p.Group))) return (data.Draft, ["Проверьте группу и период"]);
        if (data.Plan.Any(p => p.Weekly is < 0 or > 100)) return (data.Draft, ["Проверьте недельные часы в плане"]);
        if (first < data.TermStart || first.AddDays(7 * weeks - 7) > data.TermEnd)
            return (data.Draft, ["Выберите недели рабочего семестра"]);
        var done = data.Completed.ToHashSet();
        var result = new List<Lesson>(data.Draft);
        for (int w = 0; w < weeks; w++)
        {
            var week = first.AddDays(w * 7);
            var previous = result.Where(l => Week(l.Day, week)).ToList();
            var movable = previous.Where(l => l.Active && !l.Locked && !done.Contains(l.Id) && Applies(group, l.Group) &&
                (dayIndex < 0 || l.Day == week.AddDays(dayIndex))).ToList();
            var keep = previous.Except(movable).ToList();
            var slots = Slots(week, dayIndex).ToList();
            var last = slots.GroupBy(x => x.Day).ToDictionary(x => x.Key, x => x.Max(y => y.Slot));
            var jobs = new List<(Course Plan, Lesson Row, int Round, int Rooms)>();
            foreach (var p in data.Plan.Where(p => Applies(group, p.Group)))
            {
                var old = movable.Where(l => data.CourseFor(l) == p).OrderBy(x => x.Id, StringComparer.Ordinal).ToList();
                int need = (p.Weekly - Hours(p, keep)) / 2;
                for (int i = 0; i < Math.Max(old.Count, need); i++)
                {
                    var row = i < old.Count ? old[i] : new Lesson(week, 1, p.Group, p.Subject, p.Teacher, "",
                        Subgroup: p.Subgroup, Id: StableId(p, week, i, previous));
                    jobs.Add((p, row, i, data.Rooms.Count(r => r.Kind == p.Kind)));
                }
            }
            List<string> failures = [];
            List<Lesson>? best = previous.All(l => Check(l, previous).Count == 0) &&
                data.Plan.All(p => Hours(p, previous) == p.Weekly) ? previous : null;
            for (int attempt = 0; attempt < 4; attempt++)
            {
                var block = keep.ToList();
                failures.Clear();
                var rng = new Random(81 + attempt);
                var ordered = jobs.OrderBy(j => j.Rooms).ThenBy(j => j.Round).ThenBy(j => rng.Next());
                foreach (var (p, row, _, _) in ordered)
                {
                    cancel.ThrowIfCancellationRequested();
                    var relevant = block.Where(x => x.Group == row.Group || x.Teacher == row.Teacher).ToList();
                    var rooms = RoomsFor(row).Where(n => n != "" || !row.InRoom).ToList();
                    var reasons = new HashSet<string>();
                    Lesson? chosen = null;
                    foreach (var (day, slot) in slots.OrderBy(s => Cost(p, row, relevant, s.Day, s.Slot, last[s.Day])))
                    {
                        foreach (var number in rooms)
                        {
                            var test = row with { Day = day, Slot = slot, Room = number };
                            var errors = Check(test, block);
                            if (errors.Count == 0) { chosen = test; break; }
                            reasons.UnionWith(errors);
                            if (errors.Contains("Группа уже занята") || errors.Contains("Преподаватель занят")) break;
                        }
                        if (chosen != null) break;
                    }
                    if (chosen == null)
                    {
                        if (rooms.Count == 0) reasons.Add("Нет кабинета типа " + p.Kind);
                        if (slots.Count == 0) reasons.Add("Нет доступных звонков");
                        failures.Add($"{week:dd.MM} · {p.Group} · {p.Subject} · не размещено 2 ч — " + string.Join(", ", reasons));
                        break;
                    }
                    block.Add(chosen);
                }
                if (failures.Count != 0) continue;
                if (best == null || Score(block) < Score(best)) best = block;
                break;
            }
            if (best == null) return (data.Draft, failures);
            result.RemoveAll(l => Week(l.Day, week));
            result.AddRange(best);
        }
        return (result, []);
    }

    public PlanPreview Preview(PlanRequest request, CancellationToken cancel = default)
    {
        var rows = data.Draft;
        List<string> errors = [];
        if (request.Action == "build" && request.Start is DateOnly start)
            (rows, errors) = Build(request.Group, start, request.Weeks, request.DayIndex, cancel);
        else if (request.Action == "move" && request.Day is DateOnly day && request.Slot is int slot &&
            data.Draft.Find(x => x.Id == request.LessonId && x.Active) is Lesson l)
            (rows, errors) = Repair(l with { Day = day, Slot = slot, Room = request.Room ?? l.Room });
        else if (request.Action != "check") throw new ArgumentException("Неверная операция");
        errors.AddRange(Issues(rows));
        var old = data.Draft.ToDictionary(x => x.Id);
        var changes = new List<PlanDelta>();
        foreach (var row in rows)
        {
            old.Remove(row.Id, out var before);
            if (before != row) changes.Add(new(before, row));
        }
        changes.AddRange(old.Values.Select(x => new PlanDelta(x, null)));
        return new(changes, errors.Distinct().ToList(), Score(data.Draft), Score(rows), rows.Count);
    }
}
