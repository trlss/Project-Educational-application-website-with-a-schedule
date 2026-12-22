namespace Campus;

public partial class MainWindow
{
    int homeworkPage;
    string homeworkQuery = "";
    string homeworkFilter = "Все задания";
    IEnumerable<Assignment> Assignments() => db.Assignments
        .Where(a => Staff || (Teacher ? a.Author == me.Name : a.Group == (LearningStudent?.Group ?? me.Group)))
        .OrderBy(a => a.DueAt);
    Assignment? NextDeadline() => Assignments().FirstOrDefault(a => a.DueAt >= DateTime.Now && (!Learner || Submission(a) == null));
    bool CanEditHomework(Assignment task) => Planner || Teacher && task.Author == me.Name;
    string TaskKey(Assignment task) => task.Id.Length > 0 ? task.Id : $"legacy:{task.Group}:{task.Title}:{task.DueAt:O}";
    HomeworkSubmission? Submission(Assignment task) => db.Submissions.Find(s => s.TaskId == TaskKey(task) && s.StudentEmail == LearningStudent?.Email);
    string HomeworkStatus(Assignment task) => Submission(task) switch
    {
        { Points: not null } => "Проверено",
        not null => "Сдано",
        _ => task.DueAt < DateTime.Now ? "Просрочено" : "К сдаче"
    };
    void Deadlines() { if (!Guest) Go("Домашние задания"); }

    FrameworkElement HomeworkPage()
    {
        var tasks = Assignments().ToArray();
        var page = V(Header(V(Heading("Домашние задания"), T("Задания, сроки и результаты проверки", 14, Muted)),
            Teacher || Planner ? Btn("Создать задание", () => EditAssignment(null), icon: AddIcon) : null));
        page.Children.Add(Learner
            ? Row(Metric("Всего заданий", tasks.Length.ToString()), Metric("К сдаче", tasks.Count(t => HomeworkStatus(t) == "К сдаче").ToString()),
                Metric("Проверено", tasks.Count(t => HomeworkStatus(t) == "Проверено").ToString()))
            : Row(Metric("Опубликовано", tasks.Length.ToString()),
                Metric("На проверке", db.Submissions.Count(s => s.Points == null && tasks.Any(t => TaskKey(t) == s.TaskId)).ToString()),
                Metric("Группы", tasks.Select(t => t.Group).Distinct().Count().ToString())));
        var filters = Learner ? new[] { "Все задания", "К сдаче", "Сдано", "Проверено", "Просрочено" }
            : new[] { "Все задания" }.Concat(tasks.Select(t => t.Group).Distinct()).ToArray();
        page.Children.Add(Wrap(filters.Select(f => Pill(f, f == homeworkFilter, () => { homeworkFilter = f; homeworkPage = 0; Render(); })).ToArray()).MarginOf(0, 20, 0, 12));
        if (tasks.Length > 12 || homeworkQuery != "")
            page.Children.Add(SearchBox("Поиск по названию, предмету или группе", homeworkQuery,
                text => { homeworkQuery = text; homeworkPage = 0; Render(); }, 445).Left().MarginOf(0, 0, 0, 12));
        var selection = filters.Contains(homeworkFilter) && homeworkFilter != "Все задания"
            ? tasks.Where(t => (Learner ? HomeworkStatus(t) : t.Group) == homeworkFilter).ToArray() : tasks;
        if (homeworkQuery != "") selection = selection.Where(t =>
            $"{t.Title} {t.Subject} {t.Group} {t.Author}".Contains(homeworkQuery, StringComparison.OrdinalIgnoreCase)).ToArray();
        const int perPage = 20;
        int pages = Math.Max(1, (selection.Length + perPage - 1) / perPage);
        homeworkPage = Math.Clamp(homeworkPage, 0, pages - 1);
        if (pages > 1)
        {
            var back = Circle(Prev, () => { homeworkPage--; Render(); }, "Предыдущая страница");
            var forward = Circle(Next, () => { homeworkPage++; Render(); }, "Следующая страница");
            back.IsEnabled = homeworkPage > 0;
            forward.IsEnabled = homeworkPage < pages - 1;
            page.Children.Add(Between(T($"Заданий · {selection.Length}", 14, Muted),
                H(back, T($"{homeworkPage+1} / {pages}", 14, Blue, 700).MarginOf(15, 0, 15), forward)).MarginOf(0, 0, 0, 12));
        }
        foreach (var task in selection.Skip(homeworkPage * perPage).Take(perPage)) page.Children.Add(HomeworkRow(task));
        if (selection.Length == 0) page.Children.Add(Card(T("Заданий в этом разделе пока нет", 15, Muted)));
        return page;
    }

    FrameworkElement HomeworkRow(Assignment task)
    {
        var status = Learner ? HomeworkStatus(task) : task.Group;
        var submission = Learner ? Submission(task) : null;
        return Tap(Between(V(T(task.Title, 15, Ink, 800), Gap(4),
            T($"{(task.Subject.Length == 0 ? task.Author : task.Subject)}  ·  до {task.DueAt:dd MMM, HH:mm}", 12, Muted)),
            Badge(submission?.Points is int score ? $"{score} / {task.MaxPoints}" : status,
                status == "Просрочено" ? "#FFEAED" : status is "Проверено" or "Сдано" ? "#DDF5EC" : Pale,
                status == "Просрочено" ? Red : status is "Проверено" or "Сдано" ? Green : Blue)), () => OpenHomework(task),
            White, 14, Line, 15).MarginOf(0, 0, 0, 8);
    }

    void SaveHomeworkAttachment(string name, string key)
    {
        if (!Guid.TryParseExact(key, "N", out _)) return;
        var picker = new Microsoft.Win32.SaveFileDialog { FileName = Path.GetFileName(name), AddExtension = false };
        if (picker.ShowDialog(this) != true) return;
        try { File.WriteAllBytes(picker.FileName, gateway.Download(key)); Say("Файл сохранён"); }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException) { Say("Не удалось сохранить файл"); }
    }

    void OpenHomework(Assignment task)
    {
        var body = V(Banner(V(T(task.Subject.Length == 0 ? task.Author : task.Subject, 13, White),
            Gap(6), T(task.Title, 25, White, 800))), Gap(15),
            Row(Metric("Группа", task.Group), Metric("Сдать до", task.DueAt.ToString("dd.MM HH:mm")), Metric("Макс. балл", task.MaxPoints.ToString())),
            Gap(14), Card(V(T("Описание задания", 16, Ink, 800), Gap(7), T(task.Details))), Gap(14));
        if (task.AttachmentName.Length > 0)
            body.Children.Add(Soft("Скачать · " + task.AttachmentName,
                () => SaveHomeworkAttachment(task.AttachmentName, task.AttachmentKey), Download).MarginOf(0, 0, 0, 12));
        if (Learner)
        {
            var existing = Submission(task);
            if (existing?.Points is int points)
                body.Children.Add(Card(V(T($"Результат · {points} из {task.MaxPoints}", 16, Blue, 800), T(existing.Feedback))));
            var answer = Entry(existing?.Answer ?? "");
            answer.AcceptsReturn = true; answer.TextWrapping = TextWrapping.Wrap; answer.MinHeight = 105;
            answer.IsReadOnly = me.Role != "Студент" || existing?.Points != null;
            if (existing != null || me.Role == "Студент") body.Children.Add(Field("Ответ", answer));
            if (existing is { AttachmentName.Length: > 0 })
                body.Children.Add(Soft("Скачать · " + existing.AttachmentName,
                    () => SaveHomeworkAttachment(existing.AttachmentName, existing.AttachmentKey), Download));
            string? selectedAnswerFile = null;
            var answerFileLabel = T("", 13, Muted);
            if (!answer.IsReadOnly)
                body.Children.Add(Between(answerFileLabel, Soft("Выбрать файл", () =>
                {
                    var picker = new Microsoft.Win32.OpenFileDialog { CheckFileExists = true };
                    if (picker.ShowDialog(this) != true) return;
                    selectedAnswerFile = picker.FileName;
                    answerFileLabel.Text = picker.SafeFileName;
                })).MarginOf(0, 0, 0, 10));
            if (!answer.IsReadOnly)
                body.Children.Add(Btn(existing == null ? "Сдать задание" : "Обновить ответ", () =>
                {
                    var key = existing?.AttachmentKey ?? "";
                    var name = existing?.AttachmentName ?? "";
                    if (selectedAnswerFile != null)
                    {
                        try { key = gateway.Upload(selectedAnswerFile); }
                        catch (GatewayException ex) { Say(ex.Message); return; }
                        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
                        { Say("Не удалось прочитать файл"); return; }
                        name = Path.GetFileName(selectedAnswerFile);
                    }
                    if (answer.Text.Trim().Length == 0 && key.Length == 0) { Say("Введите ответ или выберите файл"); return; }
                    if (existing != null) db.Submissions.Remove(existing);
                    db.Submissions.Add(new(TaskKey(task), me.Email, answer.Text.Trim(), DateTime.Now,
                        AttachmentName: name, AttachmentKey: key));
                    Save("Сдано задание · " + task.Title); Dismiss(); Render(); Say("Ответ сохранён");
                }));
        }
        if (CanEditHomework(task))
        {
            body.Children.Add(H(Soft("Редактировать", () => EditAssignment(task), Edit), Gap(10), Soft("Удалить", () =>
                Confirm("Удалить задание?", task.Title, () =>
                {
                    db.Assignments.Remove(task); db.Submissions.RemoveAll(s => s.TaskId == TaskKey(task));
                    Save("Удалено задание · " + task.Title); Dismiss(); Render();
                }, "Удалить"), Bin)));
            body.Children.Add(T("Ответы студентов", 17, Ink, 800).MarginOf(0, 18, 0, 8));
            var answers = db.Submissions.Where(s => s.TaskId == TaskKey(task)).ToArray();
            foreach (var answer in answers)
            {
                var name = db.Accounts.Find(a => a.Email == answer.StudentEmail)?.Name ?? answer.StudentEmail;
                body.Children.Add(Card(Between(V(T(name, 14, Ink, 800), T(answer.At.ToString("dd.MM HH:mm"), 12, Muted)),
                    Soft(answer.Points is int score ? $"{score} / {task.MaxPoints}" : "Проверить", () => ReviewHomework(task, answer, name)))).MarginOf(0, 0, 0, 8));
            }
            if (answers.Length == 0) body.Children.Add(T("Ответов пока нет", 14, Muted));
        }
        Modal("Домашнее задание", body, 760);
    }

    void ReviewHomework(Assignment task, HomeworkSubmission answer, string name)
    {
        var points = Entry(answer.Points?.ToString() ?? "");
        var feedback = Entry(answer.Feedback);
        feedback.AcceptsReturn = true; feedback.TextWrapping = TextWrapping.Wrap; feedback.MinHeight = 85;
        var error = T("", 13, Red);
        var response = V(T("Ответ студента", 15, Ink, 800), T(answer.Answer));
        if (answer.AttachmentName.Length > 0)
            response.Children.Add(Soft("Скачать · " + answer.AttachmentName,
                () => SaveHomeworkAttachment(answer.AttachmentName, answer.AttachmentKey), Download));
        Modal("Проверка задания", V(T(task.Title, 20, Ink, 800), T(name, 14, Muted), Gap(12),
            Card(response), Gap(15),
            Field($"Оценка · от 0 до {task.MaxPoints}", points), Field("Комментарий для студента", feedback), error, Gap(8),
            Btn("Сохранить оценку", () =>
            {
                if (!int.TryParse(points.Text, out int score) || score < 0 || score > task.MaxPoints)
                { error.Text = $"Введите целое число от 0 до {task.MaxPoints}."; return; }
                db.Submissions[db.Submissions.IndexOf(answer)] = answer with { Points = score, Feedback = feedback.Text.Trim() };
                var student = db.Accounts.Find(a => a.Email == answer.StudentEmail);
                if (student != null) db.Notify(student, "Дедлайны", "Задание проверено", $"{task.Title} · {score} из {task.MaxPoints}");
                Save("Проверено задание · " + task.Title); Render(); OpenHomework(task);
            })), 680);
    }

    void EditAssignment(Assignment? original)
    {
        if (original == null ? !(Teacher || Planner) : !CanEditHomework(original)) return;
        var title = Entry(original?.Title ?? "");
        var description = Entry(original?.Details ?? "");
        description.AcceptsReturn = true; description.TextWrapping = TextWrapping.Wrap; description.MinHeight = 115;
        var groups = Choice(db.Groups.Where(g => Planner || db.Live.Any(l => l.Group == g.Name && l.Teacher == me.Name)).Select(g => g.Name), original?.Group);
        var subject = Entry(original?.Subject ?? "");
        var due = Entry((original?.DueAt ?? DateTime.Today.AddDays(2).AddHours(18)).ToString("g"));
        var maxPoints = Entry((original?.MaxPoints ?? 5).ToString());
        string? selectedFile = null;
        var fileLabel = T(original?.AttachmentName.Length > 0 ? original.AttachmentName : "Файл не выбран", 13, Muted);
        var attach = Soft("Выбрать файл", () =>
        {
            var picker = new Microsoft.Win32.OpenFileDialog { CheckFileExists = true };
            if (picker.ShowDialog(this) != true) return;
            selectedFile = picker.FileName;
            fileLabel.Text = picker.SafeFileName;
        });
        var notify = new CheckBox { Content = "Уведомить студентов группы", IsChecked = original == null };
        var error = T("", 13, Red);
        bool hasAnswers = original != null && db.Submissions.Any(s => s.TaskId == TaskKey(original));
        if (hasAnswers) { groups.IsEnabled = false; maxPoints.IsReadOnly = true; }
        Modal(original == null ? "Создание домашнего задания" : "Редактирование задания",
            V(Field("Название задания", title), Row(Field("Группа", groups), Field("Предмет", subject)),
                Field("Описание и требования", description), Row(Field("Сдать до", due), Field("Максимальный балл", maxPoints)),
                Between(fileLabel, attach).MarginOf(0, 0, 0, 13), notify, Gap(10), error, Gap(8), Btn(original == null ? "Опубликовать" : "Сохранить", () =>
            {
                if (title.Text.Trim().Length == 0 || description.Text.Trim().Length == 0 || groups.Text.Length == 0 || subject.Text.Trim().Length == 0)
                { error.Text = "Заполните название, группу, предмет и описание."; return; }
                if (!DateTime.TryParse(due.Text, out var date) || (date < DateTime.Now && date != original?.DueAt))
                { error.Text = "Укажите будущие дату и время сдачи."; return; }
                if (!int.TryParse(maxPoints.Text, out int max) || max < 1 || max > 100)
                { error.Text = "Максимальный балл должен быть от 1 до 100."; return; }
                var attachmentName = original?.AttachmentName ?? "";
                var attachmentKey = original?.AttachmentKey ?? "";
                if (selectedFile != null)
                {
                    attachmentName = Path.GetFileName(selectedFile);
                    try { attachmentKey = gateway.Upload(selectedFile); }
                    catch (GatewayException ex) { error.Text = ex.Message; return; }
                    catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
                    { error.Text = "Не удалось прикрепить файл. Выберите доступный файл."; return; }
                }
                var task = new Assignment(groups.Text, original?.Author ?? me.Name, title.Text.Trim(), date, description.Text.Trim(),
                    subject.Text.Trim(), max, original == null ? db.NewId() : TaskKey(original), attachmentName, attachmentKey, notify.IsChecked == true);
                if (original == null) db.Assignments.Add(task);
                else db.Assignments[db.Assignments.IndexOf(original)] = task;
                if (notify.IsChecked == true)
                    foreach (var user in db.Accounts.Where(u => u.Group == task.Group && u.Role == "Студент"))
                        db.Notify(user, "Дедлайны", task.Title, $"{task.Details} · Сдать до {task.DueAt:g}");
                Save("Задание · " + task.Title); Deadlines();
                if (original == null)
                    Modal("Задание опубликовано", V(Banner(V(T("✓   Задание опубликовано!", 25, White, 800),
                        Gap(6), T($"{task.Title} · {task.Group}", 15, White))), Gap(14), Btn("К списку заданий", Dismiss)), 580);
            })), 700);
    }
}
