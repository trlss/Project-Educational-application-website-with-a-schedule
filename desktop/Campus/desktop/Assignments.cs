namespace Campus;

public partial class MainWindow
{
    IEnumerable<Assignment> Assignments() => db.Assignments
        .Where(a => Staff || (Teacher ? a.Author == me.Name : a.Group == me.Group))
        .OrderBy(a => a.DueAt);
    Assignment? NextDeadline() => Assignments().FirstOrDefault(a => a.DueAt >= DateTime.Now);

    void Deadlines()
    {
        if (Guest) return;
        var panel = V();
        if (Teacher || Planner)
            panel.Children.Add(Btn("Добавить задание", () => EditAssignment(null), icon: AddIcon).MarginOf(0, 0, 0, 14));
        foreach (var task in Assignments())
        {
            var text = V(T(task.Title, 17, Ink, 800), Gap(6), T($"{task.Group}  ·  {task.Author}  ·  до {task.DueAt:g}", 14,
                task.DueAt < DateTime.Now ? Muted : Blue, 700), Gap(), T(task.Details));
            var buttons = H();
            if (Planner || Teacher && task.Author == me.Name)
            {
                buttons.Children.Add(Circle(Edit, () => EditAssignment(task), "Редактировать задание"));
                buttons.Children.Add(Circle(Bin, () => Confirm("Удалить задание?", task.Title, () =>
                {
                    db.Assignments.Remove(task); Save("Удалено задание · " + task.Title); Render(); Deadlines();
                }, "Удалить"), "Удалить задание").MarginOf(9));
            }
            panel.Children.Add(Card(Between(text, buttons), 19, 17).MarginOf(0, 0, 0, 12));
        }
        if (!Assignments().Any()) panel.Children.Add(T("Заданий пока нет", 14, Muted));
        Modal("Задания и сроки", panel, 710);
    }
    void EditAssignment(Assignment? original)
    {
        var name = Entry(original?.Title ?? "");
        var description = Entry(original?.Details ?? "");
        var groups = Choice(db.Groups.Where(g => Planner || db.Live.Any(l => l.Group == g.Name && l.Teacher == me.Name)).Select(g => g.Name), original?.Group);
        var due = Entry((original?.DueAt ?? DateTime.Today.AddDays(2).AddHours(18)).ToString("g"));
        Modal("Задание для группы", V(Field("Заголовок", name), Field("Описание", description), Row(Field("Группа", groups),
            Field("Сдать до", due)), Btn("Сохранить и уведомить", () =>
            {
                if (!DateTime.TryParse(due.Text, out var date) || date < DateTime.Now || groups.Text == "" || name.Text.Trim() == "")
                { Say("Укажите группу, название и будущую дату сдачи"); return; }
                var task = new Assignment(groups.Text, original?.Author ?? me.Name, name.Text.Trim(), date, description.Text.Trim());
                if (original != null) db.Assignments.Remove(original);
                db.Assignments.Add(task);
                foreach (var user in db.Accounts.Where(u => u.Group == task.Group))
                    db.Notify(user, "Дедлайны", task.Title, $"{task.Details} · Сдать до {task.DueAt:g}");
                Save("Задание · " + task.Title); Render(); Deadlines();
            })));
    }
}
