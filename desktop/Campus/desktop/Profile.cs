using Microsoft.Win32;
using System.Net.Mail;

namespace Campus;

public partial class MainWindow
{
    FrameworkElement Profile()
    {
        var avatar = Box(Avatar(me, 98), White, 60, 5).MarginOf(32, 36, 24, 22);
        var head = Card(Layer(Banner(Gap(64), 0, 27, topOnly: true).Top(), Col((165, avatar), (-1, V(T(me.Name, 26, Ink, 700), Gap(3),
            H(T(me.Role + (me.Group == "" ? "" : $"  ·  {db.Groups.Find(g => g.Name == me.Group)?.Department}  ·  группа {me.Group} · {db.Groups.Find(g => g.Name == me.Group)?.Year} курс"), 14, Muted), Badge("Активен", "#D9F9EB", Green).MarginOf(19))).MarginOf(0, 69)),
            (235, Soft("Изменить фото", Photo, Edit).MarginOf(0, 66, 33)))), 0, 25, true);
        var tabs = H();
        foreach (var (label, index) in new[] { "Профиль", "Мои записи", "Уведомления", "Настройки" }.Select((x, i) => (x, i)))
        {
            bool active = profileTab == index;
            var caption = T(label, 14, active ? Ink : Muted, 600);
            var underline = Box(Gap(3), active ? Blue : Clear, 2);
            var tab = Tap(V(caption, Gap(12), underline), () =>
            {
                profileTab = index; Render();
            }, radius: 0);
            tab.Uid = "ProfileTab";
            tab.Template = (ControlTemplate)FindResource("TabButton");
            tab.Margin = new Thickness(0, 0, 52, 0);
            tabs.Children.Add(tab);
        }
        FrameworkElement content = profileTab switch { 1 => MyBookings(), 2 => PreferencePanel(), 3 => PersonalCard(), _ => ProfileForm() };
        return V(Header(Heading("Профиль")), head, Gap(30), Layer(Box(Gap(1), Line).MarginOf(0, 31), tabs), Gap(24), content, Gap(15),
            Card(Between(H(Icon(LogoutIcon, 21, Muted), V(T("Выйти из аккаунта", 15, Ink, 800), T("Понадобится снова ввести пароль, чтобы войти.", 13, Muted)).MarginOf(15)),
            Btn("Выйти", () => Go("Вход"), Red).WidthOf(150)), 15));
    }
    void Register()
    {
        var email = Entry();
        var roster = db.Students.Where(p => !db.Accounts.Any(a => a.Name == p.Name)).ToList();
        var teachers = db.Teachers.Where(t => !db.Accounts.Any(a => a.Name == t.Name)).ToList();
        var names = roster.Select(p => p.Name).Concat(teachers.Select(t => t.Name)).ToList();
        if (names.Count == 0) { Say("Все участники справочника уже имеют профили."); return; }
        var picker = Choice(names);
        void Create()
        {
            var address = email.Text.Trim();
            if (!MailAddress.TryCreate(address, out var valid) || address != valid.Address ||
                db.Accounts.Any(a => a.Email.Equals(address, StringComparison.OrdinalIgnoreCase)))
            { Say("Укажите свободный адрес электронной почты."); return; }
            var pupil = roster.Find(p => p.Name == picker.Text);
            var person = pupil == null ? new Person(picker.Text, "Преподаватель", address) :
                new Person(pupil.Name, "Студент", address, pupil.Group, pupil.Subgroup);
            db.Accounts.Add(person); Enter(person); Save("Создан демопрофиль");
        }
        Modal("Регистрация в локальном режиме", V(Field("Участник из справочника колледжа", picker),
            Field("Учебная почта", email), T("Для повторного входа используйте свой пароль.", 13, Muted), Gap(16),
            Btn("Создать профиль", Create)));
    }

    void Photo()
    {
        var picker = new OpenFileDialog { Filter = "Изображения|*.png;*.jpg;*.jpeg;*.bmp" };
        if (picker.ShowDialog() != true) return;
        try
        {
            var photo = new BitmapImage();
            photo.BeginInit(); photo.CacheOption = BitmapCacheOption.OnLoad;
            photo.DecodePixelWidth = 480; photo.UriSource = new Uri(picker.FileName); photo.EndInit();
            var encoder = new JpegBitmapEncoder { QualityLevel = 90 }; encoder.Frames.Add(BitmapFrame.Create(photo));
            using var stream = new MemoryStream(); encoder.Save(stream);
            ChangeAccount(me with { Photo = Convert.ToBase64String(stream.ToArray()) });
        }
        catch (Exception ex) { Say("Не удалось открыть фото. " + ex.Message); }
    }
    void ChangeAccount(Person updated)
    {
        if ((Teacher && updated.Name != me.Name && db.Teachers.Any(t => t.Name == updated.Name)) ||
            (me.Role == "Студент" && updated.Name != me.Name && db.Students.Any(p => p.Name == updated.Name)) || updated.Name == "" || !MailAddress.TryCreate(updated.Email, out var mail) || mail.Address != updated.Email ||
            db.Accounts.Any(p => p != me && (p.Email.Equals(updated.Email, StringComparison.OrdinalIgnoreCase) || p.Name == updated.Name)))
        { Say("Проверьте имя и почту. Профиль с такими данными может уже существовать."); return; }
        if (updated.Email != me.Email)
        {
            if (db.Children.Remove(me.Email, out var child)) db.Children[updated.Email] = child;
            foreach (var parent in db.Children.Where(x => x.Value == me.Email).Select(x => x.Key).ToList())
                db.Children[parent] = updated.Email;
            if (db.Preferences.Remove(me.Email, out var settings)) db.Preferences[updated.Email] = settings;
            db.Outbox = db.Outbox.Select(t => t.To == me.Email ? t with { To = updated.Email } : t).ToList();
            db.Tickets = db.Tickets.Select(t => t.User == me.Email ? t with { User = updated.Email } : t).ToList();
            db.Notices = db.Notices.Select(t => t.Recipient == me.Email ? t with { Recipient = updated.Email } : t).ToList();
            if (db.Remembered == me.Email) db.Remembered = updated.Email;
        }
        if (me.Name != updated.Name)
        {
            if (Teacher) RenameTeacher(me.Name, updated.Name);
            if (me.Role == "Студент") RenamePupil(me.Name, updated.Name, me.Group);
            db.Events = db.Events.Select(a => a.Host == me.Name ? a with { Host = updated.Name } : a).ToList();
        }
        db.Accounts[db.Accounts.IndexOf(me)] = updated;
        me = updated; Save("Изменение профиля"); Render(); Say("Профиль сохранён");
    }
    FrameworkElement PersonalCard()
    {
        var bio = Entry(me.Bio); var city = Entry(me.City); var tags = Entry(me.Interests);
        return Col((-4, Banner(V(Avatar(me, 184).Center(), Gap(20), T(me.Name, 24, White, 800), T(me.Role + (me.City == "" ? "" : " · " + me.City), 15, White), Gap(18),
            T(me.Bio, 15, White), Gap(16), Wrap(me.Interests.Split(',', StringSplitOptions.RemoveEmptyEntries).Select(s => Badge(s.Trim(), "#26FFFFFF", White).MarginOf(0, 0, 5, 5)).ToArray())), 26).MarginOf(0, 0, 17)),
            (-6, Card(V(T("Карточка пользователя", 19, Ink, 800), Gap(19), Field("Город", city), Field("О себе", bio),
            Field("Интересы через запятую", tags), Row(Btn("Сохранить", () => ChangeAccount(me with { Bio = bio.Text, City = city.Text, Interests = tags.Text })),
            Soft("Сбросить фото", () => ChangeAccount(me with { Photo = "" })))))));
    }
    FrameworkElement ProfileForm()
    {
        var name = Entry(me.Name); var email = Entry(me.Email);
        var groupText = me.Group == "" ? me.Role : me.Group + "  ·  " + db.Groups.Find(g => g.Name == me.Group)?.Department + "  ·  " + me.Subgroup;
        var form = V(T("Личные данные", 18, Ink, 600), Gap(5), T("Эти данные видны преподавателям и куратору", 13, Muted), Gap(23),
            Field("Имя и фамилия", DecoratedEntry(name, UserIcon)), Field("Учебная почта", DecoratedEntry(email, Mail)),
            Field("Группа", Box(Between(H(Icon("cap", 20, Muted), T(groupText).MarginOf(10)), Badge("Из справочника", Pale, Muted)), Bg, 14, 14)), Gap(1),
            Row(Btn("Сохранить", () => ChangeAccount(me with { Name = name.Text.Trim(), Email = email.Text.Trim() })), Link("Отмена", Render).Center()));
        return Col((-644, Card(form, 24, 24, true).MarginOf(0, 0, 24)), (-480, PreferencePanel()));
    }
    FrameworkElement PreferencePanel()
    {
        var result = V(T("Уведомления", 18, Ink, 600), T("Выберите, о чём напоминать", 13, Muted), Gap(10));
        var opts = db.Options(me.Email);
        var names = new[] { "Расписание на следующий день", "Дедлайны и сдача работ", "Записи на мастер-классы", "Новости отделения", "Email-рассылка", "Мессенджер", "Push-уведомления" };
        var descriptions = new[] { "Изменения и замены", "За день и за 3 часа", "Напоминания о встречах", "Не чаще раза в неделю", "Дайджест по понедельникам", "Канал колледжа", "Уведомления на устройстве" };
        for (int i = 0; i < (profileTab == 0 ? 5 : names.Length); i++)
        {
            int n = i;
            var toggle = Toggle(opts[n], value => { opts[n] = value; db.Preferences[me.Email] = opts; Save(); });
            if (n > 0) result.Children.Add(Box(Gap(1), "#E9F1F7"));
            result.Children.Add(Between(V(T(names[n], 14, Ink, 600), T(descriptions[n], 12, Muted)).Middle(), toggle.Hint(names[n])).HeightOf(61));
        }
        return Card(result, 27, 24, true);
    }
    FrameworkElement MyBookings()
    {
        var list = V();
        var rows = new UniformGrid { Columns = 1 };
        foreach (var item in Booked())
        {
            var ticket = Mine.Single(t => t.EventId == item.Id);
            var text = V(T(item.Title, 17, Ink, 700), Gap(5), T($"{item.Start:d MMMM · HH:mm}  ·  {item.Room}  ·  {ticket.Number}", 14, Muted)).Middle();
            var actions = H(Soft("Открыть", () => OpenEvent(item)), Btn("Отменить запись", () => Confirm("Отменить запись?", item.Title, () =>
            {
                db.Tickets.Remove(ticket);
                db.Notify(me, "События", "Запись отменена", item.Title);
                Save("Отменена запись на " + item.Title); Render();
            }, "Отменить запись"), "#FFF0F1", Red).MarginOf(10));
            rows.Children.Add(Card(Between(text.MarginOf(0, 0, 20), actions), 20, 20).MarginOf(0, 0, 0, 12));
        }
        if (!Mine.Any()) list.Children.Add(Card(V(T("У вас пока нет записей", 18, Ink, 700), Gap(), Soft("Выбрать событие", () => Go("События")).Left())));
        else list.Children.Add(rows);
        return list;
    }
    FrameworkElement Notifications()
    {
        void Read(Notice? item)
        {
            db.Notices = db.Notices.Select(n => n.Recipient == me.Email && (item == null || item == n) ? n with { Read = true } : n).ToList();
            Save(); Render();
        }
        var tabs = H(new[] { "Все", "Расписание", "События", "Дедлайны", "Сообщения" }.Select(s => Pill(s, category == s, () => { category = s; Render(); })).ToArray());
        var list = V();
        foreach (var n in Inbox.Where(n => category == "Все" || category == n.Category))
        {
            var color = n.Category == "События" ? Green : n.Category == "Дедлайны" ? "#B57400" : Blue;
            var glyph = n.Category == "События" ? EventIcon : n.Category == "Дедлайны" ? Flag : CalendarIcon;
            var row = Col((56, Tile(glyph, n.Read ? "#E9F1F7" : color == Green ? "#DDF5EC" : color == Blue ? Pale : "#FFF4DC", n.Read ? Muted : color, 40)),
                (-1, V(T(n.Title, 15, Ink, n.Read ? 500 : 600), T(n.Body, 13, Muted))),
                (0, T($"{n.At:dd MMM, HH:mm}  " + (n.Read ? "" : " ●"), 12, n.Read ? Muted : Blue)));
            list.Children.Add(Tap(row, () => Read(n), n.Read ? Clear : White, 17, n.Read ? Clear : Line, 16).MarginOf(0, 0, 0, 10));
        }
        if (list.Children.Count == 0) list.Children.Add(Card(T("Здесь пока нет уведомлений", 16, Muted)));
        return V(Header(H(Heading("Уведомления"), Link("Отметить все прочитанными", () => Read(null)).MarginOf(25))),
            tabs, Gap(15), Col((-1, list.MarginOf(0, 0, 24)), (220, V(Banner(V(T("СЕГОДНЯ", 11, White), T($"{Unread} новых\nуведомлений", 26, White, 700), Gap(61),
            Btn("Настроить уведомления", () => { profileTab = 2; Go("Профиль"); }, White, Blue, 44, "", 12)), 15, 24, 0).HeightOf(232),
            Gap(24), Card(V(T("Нужна помощь?", 17, Ink, 700), Gap(), T(Learner ? "Сообщение получит куратор вашей группы." : "Проверьте настройки своего профиля.", 13, Muted),
                Gap(19), Learner ? Soft("Написать куратору", MessageCurator) : Soft("Открыть профиль", () => Go("Профиль"))), 20, 24).HeightOf(208)))));
    }
    void MessageCurator()
    {
        var body = Entry();
        body.AcceptsReturn = true; body.TextWrapping = TextWrapping.Wrap; body.MinHeight = 95; body.MaxLength = 2000;
        Modal("Сообщение куратору", V(Field("Текст сообщения", body), Btn("Отправить", () =>
        {
            if (string.IsNullOrWhiteSpace(body.Text)) { Say("Введите сообщение"); return; }
            if (gateway.Remote)
            {
                gateway.ContactCurator(body.Text.Trim());
                Dismiss(); Say("Сообщение отправлено куратору"); return;
            }
            var curator = db.Accounts.Find(p => p.Role == "Куратор" && p.Group == me.Group);
            if (curator == null || body.Text.Trim() == "") { Say("Проверьте сообщение и наличие куратора группы."); return; }
            db.Notify(curator, "Сообщения", me.Name, body.Text); Save(); Dismiss(); Say("Сообщение в локальном кабинете куратора");
        })));
    }
}
