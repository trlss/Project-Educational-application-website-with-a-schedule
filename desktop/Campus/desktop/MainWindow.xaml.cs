using System.Windows.Threading;

namespace Campus;

public partial class MainWindow : Window
{
    readonly ApiGateway gateway = null!;
    College db;
    Schedule engine;
    Person me;
    readonly DateOnly today = DateOnly.FromDateTime(DateTime.Today);
    DateOnly selected;
    string page = "Вход", group = "", filterTeacher = "", category = "Все";
    string query = "", department = "Все", period = "Все даты";
    HashSet<string> kinds = [];
    bool freeOnly, showAll, dayMode, draftView, showTeachers = true;
    Activity? current;
    int profileTab, directoryTab, reportTab;
    readonly DispatcherTimer timer = new() { Interval = TimeSpan.FromSeconds(4) };
    bool Staff => me.Role is "Диспетчер" or "Завуч";
    bool Planner => me.Role == "Диспетчер";
    bool CanEdit => Planner && draftView && db.Status == "Черновик";
    bool Guest => me.Role == "Гость";
    bool Teacher => me.Role == "Преподаватель";
    DateOnly Monday => Schedule.Monday(selected);
    string FullDate(DateOnly day) => day.ToString("dddd, d MMMM yyyy").ToUpper();
    IEnumerable<Ticket> Mine => db.Tickets.Where(t => t.User == me.Email);
    IEnumerable<Notice> Inbox => db.Notices.Where(n => n.Recipient == me.Email);
    int Unread => Inbox.Count(n => !n.Read);
    List<Lesson> Source => Staff && draftView ? db.Draft : db.Live;

    public MainWindow()
    {
        CultureInfo.CurrentCulture = CultureInfo.GetCultureInfo("ru-RU");
        InitializeComponent();

        var qa = Environment.GetCommandLineArgs().Contains("--check");
        var onlineCheck = Environment.GetCommandLineArgs().Contains("--server-check");
        var folder = Path.GetFullPath("work/check");
        try
        {
            gateway = new ApiGateway(qa);
            Title = !gateway.Remote ? "jornal_sw · Локальный API" :
                Environment.GetCommandLineArgs().Contains("--postgres-local") ? "jornal_sw · Локальный PostgreSQL" : "jornal_sw · projdnev-api.duckdns.org";
            db = gateway.Remote ? ApiGateway.Empty() : gateway.Load();
        }
        catch (Exception ex) when (ex is GatewayException or IOException or UnauthorizedAccessException or System.Text.Json.JsonException or System.ComponentModel.Win32Exception)
        {
            if (qa) Console.Error.WriteLine(ex);
            else MessageBox.Show(ex.Message, "Кампус · API", MessageBoxButton.OK, MessageBoxImage.Error);
            Application.Current.Shutdown(1);
            db = new College(); engine = new(db); me = new("", "", "");
            return;
        }
        engine = new(db);
        me = db.Accounts.FirstOrDefault(x => x.Email == db.Remembered) ?? db.Accounts[0];
        selected = today;
        timer.Tick += (_, _) => { timer.Stop(); Toast.Visibility = Visibility.Collapsed; };
        Width = Math.Min(Width, SystemParameters.WorkArea.Width);
        Height = Math.Min(Height, SystemParameters.WorkArea.Height);
        Closed += (_, _) => gateway.Dispose();
        if (!qa && !onlineCheck) Dispatcher.UnhandledException += (_, e) =>
        {
            if (e.Exception is not GatewayException error) return;
            e.Handled = true;
            MessageBox.Show(error.Message, "Кампус · API", MessageBoxButton.OK, MessageBoxImage.Warning);
            if (gateway.Remote && error.Message.Contains("401")) { Go("Вход"); return; }
            try { ReloadCollege(); }
            catch (GatewayException) { Dismiss(); Page.IsEnabled = false; Say("API недоступен. Нажмите F5 после запуска сервера."); }
        };
        PreviewKeyDown += (_, e) => { if (e.Key == Key.F5) { e.Handled = true; ReloadCollege(); } };
        Viewport.SizeChanged += (_, _) => Resize();
        KeyDown += (_, e) => { if (e.Key == Key.Escape) Dismiss(); };
        Loaded += async (_, _) =>
        {
            Resize();
            Go("Вход");
            if (qa) await RunChecks(folder);
            else if (onlineCheck) RunServerChecks(folder);
        };
    }

    void Resize()
    {
        if (Viewport.ActualWidth < 1 || Viewport.ActualHeight < 1) return;
        // Keep the design grid stable. On panoramic windows reserve enough height for dialogs.
        double scale = Math.Min(Viewport.ActualWidth / 1440, Viewport.ActualHeight / 720);
        Surface.Width = Math.Min(1680, Viewport.ActualWidth / scale);
        Surface.Height = Viewport.ActualHeight / scale;
        Scale.ScaleX = Scale.ScaleY = scale;
        if (Dialog.Child is StackPanel modal && modal.Children[2] is ScrollViewer scroller)
            scroller.MaxHeight = Math.Max(230, Surface.Height - 170);
    }

    void Save(string change = "")
    {
        if (change != "") db.Log.Insert(0, new(DateTime.Now, me.Name, change));
        gateway.Save(db);
        if(gateway.Remote)
        {
            db = gateway.Load();
            engine = new(db);
            me = db.Accounts[0];
        }
    }

    void ReloadCollege()
    {
        if (gateway.Remote && page=="Вход") { Go("Вход"); return; }
        var latest = gateway.Load();
        var account = latest.Accounts.Find(a => a.Email == me.Email);
        db = latest;
        engine = new(db);
        me = account ?? db.Accounts[0];
        if (page == "Вход" || account == null) Go("Вход");
        else
        {
            if (current != null) current = db.Events.Find(x => x.Id == current.Id);
            if (page is "Карточка" or "Готово" && current == null) page = "События";
            if (!Teacher && !db.Groups.Any(g => g.Name == group)) group = db.Groups.FirstOrDefault()?.Name ?? "";
            Go(page);
        }
        Say("Данные обновлены через API");
    }

    void Say(string text)
    {
        Toast.Child = T(text, 14, White, 700);
        Toast.Visibility = Visibility.Visible;
        timer.Stop(); timer.Start();
    }
    void Dismiss()
    {
        Shade.Visibility = Visibility.Collapsed;
        Dialog.Child = null;
        Page.IsEnabled = true;
    }
    void Modal(string title, FrameworkElement body, double width = 570)
    {
        Page.IsEnabled = false;
        Dialog.Width = Math.Min(width, Surface.Width - 60);
        var scroll = Scroll(body);
        scroll.MaxHeight = Math.Max(230, Surface.Height - 170);
        Dialog.Child = V(Between(T(title, 22, Ink, 800), Circle(CloseIcon, Dismiss, "Закрыть")), Gap(16), scroll);
        Shade.Visibility = Visibility.Visible;
    }
    void Confirm(string title, string body, Action accept, string label = "Подтвердить") =>
        Modal(title, V(T(body, 15, Muted), Gap(24), Row(Soft("Назад", Dismiss), Btn(label, () => { Dismiss(); accept(); }))));
    void Pick(string title, IEnumerable<string> options, Action<string> choose)
    {
        var list = V();
        foreach (var value in options.Distinct())
            list.Children.Add(Tap(Between(T(value, 15, Ink, 700), Icon(Next)), () => { Dismiss(); choose(value); }, Bg, 12, Clear, 14).MarginOf(0, 0, 0, 7));
        Modal(title, list);
    }

    void Enter(Person person)
    {
        me = person;
        group = Teacher ? "" : string.IsNullOrEmpty(me.Group) ? db.Groups.FirstOrDefault()?.Name ?? "" : me.Group;
        homeworkFilter = "Все задания"; homeworkPage = 0; homeworkQuery = "";
        filterTeacher = "";
        selected = today;
        draftView = Staff;
        dayMode = false; profileTab = 0; reportTab = 0; directoryTab = 0;
        category = "Все"; ResetFilters();
        Go("Главная");
    }
    void Go(string target)
    {
        Dismiss();
        Toast.Visibility = Visibility.Collapsed;
        if (target == "Вход")
        {
            current = null;
            if (gateway.Remote)
            {
                gateway.Logout();
                db = ApiGateway.Empty();
                me = db.Accounts[0];
                engine = new(db);
            }
        }
        if (target == "События" && page != "Карточка" && page != "Готово") showAll = false;
        if (Guest && target is "Профиль" or "Уведомления" or "Мои записи") target = "Вход";
        page = target;
        Render();
    }
    void Render()
    {
        Page.Content = page switch
        {
            "Вход" => Login(),
            "О сервисе" => Landing(),
            "404" => Missing(),
            _ => Shell(page switch
            {
                "Главная" => Dashboard(),
                "Расписание" => Timetable(),
                "События" => Catalog(),
                "Карточка" when current != null => Detail(current),
                "Готово" when current != null => Success(current),
                "Профиль" => Profile(),
                "Уведомления" => Notifications(),
                "Отделения" => Departments(),
                "Справочники" when Staff => DirectoryPage(),
                "Замены" when Staff => Substitutions(),
                "Отчёты" when Staff => Reports(),
                "Версии" when Staff => Versions(),
                "Журнал" when !Guest => Journal(),
                "Учёба" when Learner => StudyScreen(false),
                "Оценки" when Learner => StudyScreen(true),
                "Домашние задания" when !Guest => HomeworkPage(),
                _ => Missing()
            })
        };
    }
    public IEnumerable<Lesson> Visible(IEnumerable<Lesson> lessons)
    {
        if (Teacher) return lessons.Where(l => (l.Teacher == me.Name || l.ReplacementFor == me.Name) && (group == "" || group == l.Group));
        if (Staff && filterTeacher != "") return lessons.Where(l => l.Teacher == filterTeacher);
        return lessons.Where(l => l.Group == (Staff || Guest ? group : me.Group) &&
            (Staff || Guest || Schedule.Matches(l.Subgroup, me.Subgroup)));
    }

    Grid Shell(FrameworkElement content)
    {
        var nav = V(Brand().MarginOf(9, 11, 0, 45), T("МЕНЮ", 11, Muted, 700).MarginOf(11, 0, 0, 10));
        void Add(string name, string icon)
        {
            bool active = name == page || name == "Учёба" && page == "Оценки" || name == "События" && page is "Карточка" or "Готово";
            var color = active ? "#0B5FA5" : "#33475B";
            var line = Col((32, Icon(icon, 20, color)), (-1, T(name, 15, color, active ? 600 : 500).MarginOf(4)));
            FrameworkElement item = name == "События" ? Between(line, Badge(db.Events.Count.ToString(), "#DDEDF8", Ink, 11)) : line;
            var button = Tap(item, () => Go(name), active ? Pale : Clear, 13, Clear, 9);
            button.MinHeight = 46;
            button.Uid = "Nav-" + name;
            nav.Children.Add(button.MarginOf(0, 0, 0, 4));
        }
        Add("Главная", HomeIcon); Add("Расписание", CalendarIcon); Add("События", EventIcon); Add("Отделения", Apps);
        if (Learner) Add("Учёба", UI.Book);
        if (Staff || Teacher || me.Role == "Куратор") Add("Журнал", UI.Book);
        if (!Guest) Add("Домашние задания", Flag);
        if (Staff)
        {
            nav.Children.Add(Rule());
            Add("Справочники", FileIcon); Add("Замены", Refresh); Add("Отчёты", Chart); Add("Версии", "\uE81C");
        }
        if (!Guest && !Staff)
        {
            var dept = db.Groups.Find(g => g.Name == me.Group)?.Department ?? "Кафедра";
            var task = NextDeadline();
            nav.Children.Add(V(Rule(), T(Teacher ? "КАБИНЕТ" : "МОЁ ОТДЕЛЕНИЕ", 11, Muted, 700).MarginOf(11), Gap(10),
                Tap(Col((37, Tile("\uE790", Blue, White, 37)), (-1, V(T(dept, 14, Ink, 800), T(Teacher ? "Преподаватель" : me.Group + " · " + db.Groups.Find(g => g.Name == me.Group)?.Year + " курс", 12, Muted)).MarginOf(9))), () => Go("Отделения"), Bg, 15, Clear, 12),
                Gap(18), Tap(Banner(V(T("БЛИЖАЙШИЙ ДЕДЛАЙН", 10, White, 700), Gap(6), T(task?.Title ?? "Нет заданий", 15, White, 800),
                T(task == null ? "Посмотреть журнал" : $"Сдать до {task.DueAt:d MMMM, HH:mm}", 12, White), Gap(10), Bar(task == null ? 0 : 1 - (task.DueAt - DateTime.Now).TotalDays / 7, White)), 14, 16, 3), Deadlines)));
        }
        var footer = V(Rule(), Between(Tap(Col((45, Avatar(me)), (-1, V(T(me.Name, 14, Ink, 600), T(me.Role + (me.Group == "" ? "" : " · " + me.Group), 12, Muted)).MarginOf(7).Middle())),
            () => Go(Guest ? "Вход" : "Профиль")), Tap(Icon(LogoutIcon, 18, Muted), () => Go("Вход"), pad: 5).Hint("Выйти")));
        footer.Margin = new Thickness(7, 0, 10, 23);
        var side = new DockPanel();
        DockPanel.SetDock(footer, Dock.Bottom); side.Children.Add(footer); side.Children.Add(Scroll(nav));
        var sidebar = Box(side, White, 0, 15, Line);
        sidebar.BorderThickness = new(0, 0, 1, 0);
        return Col((244, sidebar), (-1, Scroll(content.MarginOf(36, 16, 36, 16))));
    }
    Grid Header(FrameworkElement heading, FrameworkElement? extra = null)
    {
        var right = H();
        if (extra != null) right.Children.Add(extra.MarginOf(0, 0, 13));
        if (!Guest)
        {
            if (page != "Уведомления")
            {
                var bell = Layer(Circle(BellIcon, () => Go("Уведомления"), "Уведомления"));
                if (Unread > 0)
                {
                    var dot = Box(Gap(8), Red, 8).WidthOf(8).Top().MarginOf(22, 0);
                    dot.IsHitTestVisible = false; bell.Children.Add(dot);
                }
                right.Children.Add(bell);
            }
            right.Children.Add(Tap(Avatar(me, 40), () => Go("Профиль")).MarginOf(12).Hint("Профиль"));
        }
        else right.Children.Add(Soft("Войти", () => Go("Вход")));
        return Between(heading, right).MarginOf(0, 0, 0, page switch { "Карточка" => 16, "Уведомления" => 20, _ => 24 });
    }
    TextBlock Heading(string title) => T(title, 24, Ink, 700);
    Button Pill(string label, bool active, Action click) => Btn(label, click, active ? Blue : White, active ? White : Ink, 37, "", 13).MarginOf(0, 0, 9, 6);
}
