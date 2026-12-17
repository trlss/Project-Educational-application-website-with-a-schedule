using System.Windows.Threading;

namespace Campus;

public partial class MainWindow
{
    static IEnumerable<FrameworkElement> Walk(DependencyObject node)
    {
        for (int i = 0; i < VisualTreeHelper.GetChildrenCount(node); i++)
        {
            var child = VisualTreeHelper.GetChild(node, i);
            if (child is FrameworkElement e) yield return e;
            foreach (var sub in Walk(child)) yield return sub;
        }
    }
    async Task RunChecks(string folder)
    {
        Directory.CreateDirectory(folder);
        var log = Path.Combine(folder, "check.txt"); File.WriteAllText(log, "");
        void Log(string text) => File.AppendAllText(log, text + Environment.NewLine);
        void Assert(bool condition, string text)
        {
            if (!condition) throw new Exception(text);
            Log("OK   " + text);
        }
        try
        {
            async Task Capture(string title)
            {
                UpdateLayout();
                await Dispatcher.InvokeAsync(() => { }, DispatcherPriority.ApplicationIdle);
                var bitmap = new RenderTargetBitmap((int)Viewport.ActualWidth, (int)Viewport.ActualHeight, 96, 96, PixelFormats.Pbgra32);
                bitmap.Render(Viewport);
                var png = new PngBitmapEncoder(); png.Frames.Add(BitmapFrame.Create(bitmap));
                using var output = File.Create(Path.Combine(folder, title + ".png")); png.Save(output);
                var clips = Walk(Page).OfType<TextBlock>().Where(e => e.IsVisible && VisualTreeHelper.GetClip(e) is Geometry clip &&
                    (clip.Bounds.Width + 2 < e.ActualWidth || clip.Bounds.Height + 2 < e.ActualHeight)).Select(e => e.Text);
                Log($"{title} · {bitmap.PixelWidth}×{bitmap.PixelHeight} · обрезка текста: " + string.Join(" | ", clips));
            }
            Width = 1456; Height = 939;
            await Dispatcher.InvokeAsync(() => { }, DispatcherPriority.ApplicationIdle);
            Assert(engine.Issues(db.Live).Count == 0, "Исходное расписание без конфликтов: " + string.Join(", ", engine.Issues(db.Live).Take(3)));
            await Capture("login");
            var loginButton = Walk(Page).OfType<Button>().Single(b => b.IsDefault);
            loginButton.RaiseEvent(new RoutedEventArgs(Button.ClickEvent));
            Assert(page == "Главная" && me.Role == "Студент", "Вход через основную кнопку");
            Enter(db.Accounts.Single(x => x.Name == "Олег Смирнов"));
            profileTab = 3; Go("Профиль"); await Capture("student");
            Go("О сервисе"); await Capture("start");
            Enter(db.Accounts[0]);
            await Capture("home");
            Go("Расписание"); await Capture("calendar");
            void VerifyCalendar()
            {
                UpdateLayout();
                var lessons = Walk(Page).OfType<Button>().Where(b => b.Uid == "LessonCard").ToList();
                Assert(lessons.All(b => b.BorderThickness == new Thickness(b.BorderThickness.Left)) &&
                    lessons.Select(b => b.Background).Distinct().Count() >= 3,
                    $"Три цвета предметов без боковых полос при ширине {Viewport.ActualWidth:F0}");
                Assert(lessons.Count > 1 && lessons.All(b => Math.Abs(b.ActualHeight - ((FrameworkElement)b.Parent).ActualHeight) < 1.5),
                    $"Пары заполняют ячейку до нижней линии при ширине {Viewport.ActualWidth:F0}");
            }
            void VerifyEvents()
            {
                UpdateLayout();
                var cards = Walk(Page).OfType<Button>().Where(b => b.Uid == "EventCard").ToList();
                var last = cards.Last(b => Walk(b).OfType<TextBlock>().Any(x => x.Text == "Мест нет"));
                var status = Walk(last).OfType<TextBlock>().Single(x => x.Text == "Мест нет");
                var bottom = status.TranslatePoint(new Point(0, status.ActualHeight), last).Y;
                Assert(cards.Count == db.Events.Count && cards.Max(c => c.ActualHeight) - cards.Min(c => c.ActualHeight) < 1.5 &&
                    cards.Max(c => c.ActualWidth) - cards.Min(c => c.ActualWidth) < 1.5 && last.ActualHeight - bottom >= 12,
                    $"Равные карточки событий, зазор под статусом {last.ActualHeight - bottom:F0} при ширине {Viewport.ActualWidth:F0}");
            }
            VerifyCalendar();
            Go("События"); await Capture("events");
            showAll = true; Render(); VerifyEvents();
            var catalogScroll = Walk(Page).OfType<ScrollViewer>().Last(s => s.ScrollableHeight > 0);
            catalogScroll.ScrollToBottom(); await Capture("all-events");
            query = "неизвестный запрос"; Render(); await Capture("empty"); ResetFilters();
            var a = db.Events[0]; OpenEvent(a); await Capture("detail");
            if (a.Start > DateTime.Now)
            {
                int seats = db.Free(a); Book(a, true); Book(a, true);
                Assert(db.Free(a) == seats - 1, "Защита от двойной записи");
                Toast.Visibility = Visibility.Collapsed; await Capture("success");
            }
            Go("Уведомления"); await Capture("notifications");
            Go("Профиль"); await Capture("profile");
            var tabPositions = new List<double>();
            for (int i = 0; i < 4; i++)
            {
                var tab = Walk(Page).OfType<Button>().Where(b => b.Uid == "ProfileTab").ElementAt(i);
                tab.RaiseEvent(new RoutedEventArgs(Button.ClickEvent));
                UpdateLayout();
                var buttons = Walk(Page).OfType<Button>().Where(b => b.Uid == "ProfileTab").ToArray();
                tabPositions.Add(buttons[0].TranslatePoint(new Point(), Page).Y);
                if (i == 1) await Capture("bookings");
            }
            Assert(tabPositions.Max() - tabPositions.Min() < 1.5, "Положение вкладок профиля стабильно на четырёх страницах");
            Go("404"); await Capture("404");
            Assert(gateway.Login(db, me.Email, "wrong") == null, "Отклонение неверного пароля");
            Enter(db.Accounts[1]); Go("Профиль"); profileTab = 3; Render(); await Capture("person");
            Assert(Visible(db.Live).All(x => x.Teacher == me.Name), "Преподаватель видит свои пары");
            Enter(db.Accounts[5]); Assert(Visible(db.Live).All(x => x.Group == me.Group), "Родитель видит свою группу");
            Enter(db.Accounts[2]); Go("Расписание"); await Capture("planner");
            var l = db.Draft.First(x => Schedule.Week(x.Day, today));
            EditLesson(l, l.Day, l.Slot); await Capture("edit"); Dismiss();
            var conflict = l with { Id = "new" };
            Assert(engine.Check(conflict, db.Draft).Count >= 3, "Конфликты преподавателя, группы, кабинета");
            var online = conflict with { Format = "Онлайн", Link = "https://example.org" };
            Assert(!engine.Check(online, db.Draft).Contains("Аудитория занята"), "Онлайн без кабинета");
            var watch = System.Diagnostics.Stopwatch.StartNew();
            for (int i = 0; i < 100; i++) engine.Check(conflict, db.Draft);
            watch.Stop();
            Log("Проверка 100 конфликтов · " + watch.Elapsed.TotalMilliseconds.ToString("F3") + " мс на демоданных");
            var semester = engine.Build("Все", Monday, 17, -1);
            Assert(engine.Issues(semester.Lessons).Count == 0, "Построение 17 недель для трёх групп демоколледжа");
            var built = engine.Build("Все", Monday, 1, -1);
            Assert(engine.Issues(built.Lessons).Count == 0, "Построение демо-недели");
            Assert(built.Lessons.Except(db.Draft).All(x => Schedule.Week(x.Day, today)), "Сохранение соседних недель");
            foreach (string screen in new[] { "Справочники", "Замены", "Отчёты", "Версии", "Журнал" })
            { Go(screen); await Capture(screen); }
            db.Absences.Add(new(l.Teacher, l.Day, l.Day, "Болезнь"));
            SetStatus(Review); Assert(db.Status == Draft, "Остановка согласования при отсутствии преподавателя");
            db.Absences.Clear();
            var alternative = db.Teachers.First(t => t.Name != l.Teacher && !engine.Check(l with { Teacher = t.Name }, db.Draft).Any());
            SaveLesson(l with { Teacher = alternative.Name, ReplacementFor = l.Teacher });
            Assert(db.Live.Contains(l), "Изоляция черновика");
            SetStatus(Review); Enter(db.Accounts[3]); SetStatus(Approved); Enter(db.Accounts[2]); Publish();
            Assert(!db.Live.Contains(l) && db.History.Count == 2 && db.Outbox.Any(), "Замена, согласование, публикация и очередь уведомлений");
            Assert(gateway.Load().Live.SequenceEqual(db.Live), "Повторная загрузка состояния");
            var rows = db.Plan.Select(Values).ToList();
            foreach (string suffix in new[] { "xlsx", "csv" })
            {
                var path = Path.Combine(folder, "plan." + suffix);
                WriteTable(path, columns[3], rows);
                var parsed = ParseTable(path, columns[3]).Select(ParseRow<Course>).ToList();
                Assert(parsed.SequenceEqual(db.Plan), "Обмен учебным планом без потерь · " + suffix);
            }
            WritePdf(Path.Combine(folder, "check.pdf"), rows);
            Assert(File.ReadAllBytes(Path.Combine(folder, "check.pdf")).Take(4).SequenceEqual("%PDF"u8.ToArray()), "Экспорт PDF · заголовок файла");
            CalendarFile(Path.Combine(folder, "check.ics"), [("demo", a.Start, a.End, a.Title, a.Room)]);
            Assert(File.ReadAllText(Path.Combine(folder, "check.ics")).Contains("END:VCALENDAR"), "Экспорт iCal");
            Enter(db.Accounts[1]);
            var account = me;
            ChangeAccount(me with { Email = "teacher2@college.ru", Name = "Елена Петрова", Photo = "Portrait0.jpg" });
            Assert(db.Accounts[0].Photo == "" && gateway.Load().Accounts[1].Photo == "Portrait0.jpg" &&
                db.Live.Any(x => x.Teacher == "Елена Петрова"), "Независимые профили, смена ФИО, почты и фотографии");
            var lesson = db.Live.First(x => x.Group == "ДИ-31" && x.Teacher == me.Name && x.Day <= today);
            Attendance(lesson); UpdateLayout();
            var entries = Walk(Dialog).OfType<ComboBox>().ToArray();
            entries[0].SelectedItem = "5";
            entries[1].SelectedItem = "Опоздал";
            await Capture("attendance");
            Walk(Dialog).OfType<CheckBox>().Single().IsChecked = true;
            Walk(Dialog).OfType<Button>().Single(b => Walk(b).OfType<TextBlock>().Any(x => x.Text == "Сохранить журнал"))
                .RaiseEvent(new RoutedEventArgs(Button.ClickEvent));
            Assert(db.Completed.Contains(lesson.Id) && gateway.Load().Marks.Any(x => x.Value == "5" && x.Presence == "Опоздал"), "Ввод оценки и учёт фактически проведённой пары");
            Button ActionButton(string caption) => Walk(Dialog).OfType<Button>().Single(b =>
                Walk(b).OfType<TextBlock>().Any(x => x.Text == caption));
            void Click(string caption)
            {
                UpdateLayout();
                ActionButton(caption).RaiseEvent(new RoutedEventArgs(Button.ClickEvent));
            }
            Deadlines();
            await Capture("teacher-homework");
            EditAssignment(null);
            Click("Опубликовать");
            Assert(!db.Assignments.Any(x => x.Author == me.Name && x.Title == ""), "Пустая форма не публикуется");
            var boxes = Walk(Dialog).OfType<TextBox>().ToArray();
            boxes[0].Text = "Проверочное задание";
            Walk(Dialog).OfType<ComboBox>().Single().SelectedItem = "ДИ-31";
            boxes[1].Text = lesson.Subject; boxes[2].Text = "Обосновать выбор компонентов";
            Click("Опубликовать");
            var task = gateway.Load().Assignments.Single(x => x.Title == "Проверочное задание");
            Enter(db.Accounts[0]);
            Go("Учёба"); await Capture("study");
            Go("Оценки"); await Capture("grades");
            Deadlines(); await Capture("homework");
            OpenHomework(task); UpdateLayout();
            Walk(Dialog).OfType<TextBox>().Single().Text = "Готовый ответ";
            Click("Сдать задание");
            Assert(gateway.Load().Submissions.Any(x => x.TaskId == task.Id && x.Answer == "Готовый ответ"), "Ответ студента сохраняется");
            Enter(db.Accounts[1]);
            var answer = db.Submissions.Single(x => x.TaskId == task.Id);
            ReviewHomework(task, answer, db.Accounts[0].Name); UpdateLayout();
            var review = Walk(Dialog).OfType<TextBox>().ToArray();
            review[0].Text = "4"; review[1].Text = "Добавить пример";
            Click("Сохранить оценку");
            Assert(gateway.Load().Submissions.Any(x => x.TaskId == task.Id && x.Points == 4 && x.Feedback == "Добавить пример"),
                "Проверка ДЗ и обратная связь сохраняются");
            Width = 1024; Height = 700;
            await Dispatcher.InvokeAsync(() => { }, DispatcherPriority.ApplicationIdle);
            Enter(db.Accounts[0]);
            foreach (string screen in new[] { "Главная", "Расписание", "События", "Профиль", "Уведомления", "Учёба", "Оценки", "Домашние задания", "Вход" })
            { Go(screen); await Capture("small-" + screen); }
            Go("Расписание"); VerifyCalendar();
            Go("События"); showAll = true; Render(); VerifyEvents();
            if (File.ReadAllLines(log).Any(x => x.Contains("обрезка текста: ") && !x.EndsWith("обрезка текста: "))) throw new Exception("Проверьте обрезку текста");
            Log("PASS"); Application.Current.Shutdown(0);
        }
        catch (Exception ex) { Log("ERROR " + ex); Application.Current.Shutdown(1); }
    }
}
