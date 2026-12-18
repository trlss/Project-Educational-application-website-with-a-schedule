namespace Campus;

public partial class MainWindow
{
    void ResetFilters()
    {
        query = ""; department = "Все"; kinds.Clear(); freeOnly = false; showAll = false; period = "Все даты";
    }
    void OpenEvent(Activity item) { current = item; Go("Карточка"); }
    IEnumerable<Activity> Filtered() => db.Events.Where(a =>
        (department == "Все" || a.Department == department) && (kinds.Count == 0 || kinds.Contains(a.Kind)) &&
        (!freeOnly || db.Free(a) > 0 && a.Start > DateTime.Now) && (period == "Все даты" || period == "Сегодня" && DateOnly.FromDateTime(a.Start) == today ||
            period == "На неделе" && Schedule.Week(DateOnly.FromDateTime(a.Start), today)) &&
        $"{a.Title} {a.Host} {a.Description}".Contains(query, StringComparison.OrdinalIgnoreCase));
    FrameworkElement Catalog()
    {
        var items = Filtered().ToList();
        void ClearAll() { ResetFilters(); Render(); }
        var top = Header(V(Heading("События и мастер-классы"), T($"Всего событий — {db.Events.Count}  ·  Со свободными местами — {db.Events.Count(a => db.Free(a) > 0 && a.Start > DateTime.Now)}", 13, Muted)),
            H(Teacher || Planner ? Soft("Создать", NewActivity, AddIcon).MarginOf(0, 0, 9) : Gap(0),
            SearchBox("Найти событие", query, s => { query = s; showAll = false; Render(); }, 328)));
        var filters = V(Between(T("Фильтры", 17, Ink, 800), Link("Сбросить", ClearAll)), Gap(34));
        void Choices(string label, string[] options, Func<string, bool> active, Action<string> choose)
        {
            filters.Children.Add(T(label, 11, Muted, 700));
            foreach (var value in options)
            {
                var radio = label != "ТИП СОБЫТИЯ";
                var check = new CheckBox { IsChecked = active(value), Content = T(value, 14, Ink, 500) };
                check.Click += (_, _) => { choose(value); showAll = false; Render(); };
                FrameworkElement item = radio ? Tap(H(Icon(active(value) ? "\uECCB" : "\uECCA", 17, active(value) ? Blue : "#B9D2EA"),
                    T(value, 14, active(value) ? Blue : Ink, active(value) ? 800 : 500).MarginOf(9)), () => { choose(value); Render(); }) : check;
                filters.Children.Add(item.MarginOf(0, 16));
            }
            filters.Children.Add(Rule());
        }
        Choices("ОТДЕЛЕНИЕ", ["Все", "IT и разработка", "Дизайн", "Маркетинг"], s => s == department, s => department = s);
        Choices("ТИП СОБЫТИЯ", ["Мастер-класс", "Лекция-встреча", "Воркшоп", "Консультация"], s => kinds.Contains(s), s => { if (!kinds.Add(s)) kinds.Remove(s); });
        Choices("КОГДА", ["Все даты", "Сегодня", "На неделе"], s => period == s, s => period = s);
        filters.Children.Add(Between(T("Есть свободные места", 13, Ink, 700), Toggle(freeOnly, b => { freeOnly = b; Render(); })));
        var tags = Wrap();
        void Tag(string name, Action reset) => tags.Children.Add(Btn(name + "   ×", () => { reset(); Render(); }, Blue, White, 35, "", 12).MarginOf(0, 0, 8, 7));
        if (department != "Все") Tag(department, () => department = "Все");
        foreach (var kind in kinds) Tag(kind, () => kinds.Remove(kind));
        if (period != "Все даты") Tag(period, () => period = "Все даты");
        if (freeOnly) Tag("Есть места", () => freeOnly = false);
        if (items.Count == 0)
        {
            var chips = H(new[] { "Все", "Дизайн", "IT и разработка", "Маркетинг" }.Select(label => Pill(
                label == "Все" ? "Все отделения" : label, department == label, () => { department = label; Render(); })).ToArray());
            var detail = query == "" ? "Измените фильтры, чтобы увидеть больше событий." : $"По запросу «{query}» событий нет. Проверьте раскладку или попробуйте другое слово — например, «дизайн» или «Figma».";
            var empty = Card(V(Gap(52), Illustration("EmptyArt").Center(), Gap(37),
                T("Ничего не найдено", 30, Ink, 700).Center(), Gap(12),
                new TextBlock { Text = detail, TextWrapping = TextWrapping.Wrap, TextAlignment = TextAlignment.Center, MaxWidth = 610, FontSize = 16, Foreground = Paint(Muted) }.Center(),
                Gap(22), H(Btn("Сбросить запрос", ClearAll, height: 52).WidthOf(220), Btn("Всё расписание", () => Go("Расписание"), Pale, Blue, 52).WidthOf(220).MarginOf(20)).Center(),
                Gap(27), T("ПОПУЛЯРНЫЕ ЗАПРОСЫ", 11, Muted, 600).Center(), Gap(11),
                H(new[] { "Мастер-класс", "Figma", "Портфолио", "Анимация", "Бренд" }.Select(s => Pill(s, false, () => { ResetFilters(); query = s; Render(); })).ToArray()).Center(), Gap(10)), 1, 28, true);
            return V(top, Gap(14), chips, Gap(21), empty);
        }
        var grid = new UniformGrid { Columns = 3 };
        int i = 0;
        foreach (var a in items.Take(showAll ? int.MaxValue : 6))
        {
            var badge = Badge(a.Kind, "#40FFFFFF", White, 12).Left();
            var theme = new[] { 1, 1, 2, 3, 1, 2 }[i++ % 6];
            var cover = Banner(badge.Top(), 17, 22, theme, topOnly: true).HeightOf(128);
            var title = T(a.Title.Split(':')[0], 16, Ink, 700);
            title.MinHeight = 42; title.VerticalAlignment = VerticalAlignment.Top;
            var info = V(T($"{a.Start:ddd, d MMM} · {a.Start:HH:mm}–{a.End:HH:mm} · ауд. {a.Room}", 12, "#0B6FAF", 600),
                Gap(7), title).MarginOf(18, 14, 16, 8);
            var host = Col((36, Avatar(new(a.Host, "", ""), 28)), (-1, T(a.Host, 12, Ink, 500)));
            var footer = Between(host, db.Free(a) == 0 ? Badge("Мест нет", "#FFEDEF", Red, 11).MarginOf(7) : Gap(0));
            var body = VerticalTile(cover, info, footer.MarginOf(18, 0, 16, 16));
            var tile = StretchCard(body, () => OpenEvent(a), 24);
            tile.Uid = "EventCard"; tile.MinHeight = 276;
            grid.Children.Add(tile.MarginOf(0, 0, 18, 16));
        }
        tags.MinHeight = 36;
        var list = V(Between(tags, T($"Найдено событий: {items.Count}", 13, Muted)), Gap(18), grid.MarginOf(0, 0, -18));
        if (items.Count > 6) list.Children.Add(Btn(showAll ? "Свернуть" : $"Показать ещё {items.Count - 6}   ⌄", () => { showAll = !showAll; Render(); }, White, "#0B6FAF", 50));
        var sidebar = Card(filters, 23, 24, true).MarginOf(0, 0, 24);
        sidebar.MinHeight = 740;
        return V(top, Col((Math.Max(264, Surface.Width * .20), sidebar), (-1, list)));
    }
    void NewActivity()
    {
        var name = Entry(); var kind = Choice(["Мастер-класс", "Воркшоп", "Лекция-встреча", "Консультация"]);
        var dept = Choice(["Дизайн", "IT и разработка", "Маркетинг"]);
        var start = Entry(today.AddDays(1).ToString("dd.MM.yyyy") + " 15:00");
        var room = Choice(db.Rooms.Select(r => r.Number)); var seats = Entry("15"); var note = Entry();
        void Add()
        {
            if (!DateTime.TryParse(start.Text, out var date) || date <= DateTime.Now || date.Date != date.AddHours(2).Date || name.Text.Trim() == "" ||
               !int.TryParse(seats.Text, out int count) || count < 1 || count > db.Rooms.Single(r => r.Number == room.Text).Seats)
            { Say("Укажите название, будущую дату и число мест в пределах вместимости."); return; }
            var a = new Activity(name.Text.Trim(), kind.Text, dept.Text, date, 120, room.Text, me.Name, count, 0, note.Text);
            if (db.Events.Any(x => x.Id == a.Id || (x.Room == a.Room || x.Host == a.Host) && x.Start < a.End && a.Start < x.End) ||
               db.Live.Any(l => l.Active && l.Day == DateOnly.FromDateTime(date) && (l.Room == a.Room || l.Teacher == me.Name) &&
                db.Time(l) is Bell t && t.Start < TimeOnly.FromDateTime(a.End) && t.End > TimeOnly.FromDateTime(date)))
            { Say("В это время ведущий или аудитория заняты."); return; }
            db.Events.Add(a); Save("Создано событие " + a.Title); ResetFilters(); OpenEvent(a);
        }
        Modal("Создать событие", V(Field("Название", name), Row(Field("Тип", kind), Field("Отделение", dept)), Field("Начало · длительность 2 часа", start),
            Row(Field("Аудитория", room), Field("Мест", seats)), Field("Описание", note), Btn("Опубликовать", Add)));
    }
    FrameworkElement Detail(Activity a)
    {
        var ticket = Mine.FirstOrDefault(t => t.EventId == a.Id);
        var reminder = new CheckBox { Content = "Напомнить до начала", IsChecked = true };
        var remaining = db.Free(a);
        var host = me.Name == a.Host || Planner;
        var booked = db.Tickets.Where(t => t.EventId == a.Id).Select(t => db.Accounts.Find(p => p.Email == t.User)?.Name);
        var lead = Banner(V(H(Badge(a.Kind, "#35FFFFFF", White, 13), Badge(a.Department, White, Blue, 13).MarginOf(12)),
            Gap(20), T(a.Title.Replace(": ", ":\n"), 38, White, 700), Gap(36),
            T($"{a.Start:d MMMM yyyy} · {a.Start:HH:mm} — {a.End:HH:mm} · ауд. {a.Room}", 16, White, 600)), 35, 28, 1);
        lead.MinHeight = 268;
        var description = T(a.Description, 15, "#33475B"); description.LineHeight = 24;
        var info = V(T("О событии", 20, Ink, 700), Gap(10), description, Gap(26));
        var outcomes = gateway.Remote ? a.Outcomes : a.Title.Contains("Figma")
            ? ["Собирать палитру и проверять контрастность по WCAG", "Настраивать стили и типографическую шкалу в Figma", "Делать компоненты с вариантами и авто-лейаутом", "Передавать макет разработчикам без лишних вопросов"]
            : new[] {"Применять приёмы из практики ведущего", "Разбирать собственные примеры и получать обратную связь"};
        if (outcomes.Length > 0) info.Children.Add(V(T("Чему научитесь", 16, Ink, 800), Gap(15)));
        foreach (var s in outcomes) info.Children.Add(Col((31, Tile(Check, "#DDF9ED", Green, 21)), (-1, T(s, 14))).MarginOf(0, 0, 0, 13));
        var audience = Wrap(Badge(a.Department));
        foreach (var label in a.Audience) audience.Children.Add(Badge(label).MarginOf(9));
        info.Children.Add(V(Gap(14), T("Для кого", 16, Ink, 800), Gap(), audience));
        if (host && gateway.Remote) info.Children.Add(V(Gap(20), T($"Записались · {a.Seats - remaining} из {a.Seats}", 16, Ink, 800)));
        if (host && !gateway.Remote) info.Children.Add(V(Gap(20), T("Записи в приложении", 16, Ink, 800), T(string.Join(", ", booked.DefaultIfEmpty("Пока пусто")))));
        FrameworkElement LineItem(string icon, string label, string text) => Col((52, Tile(icon, Bg, Blue, 39)), (-1, V(T(label, 12, Muted), T(text, 14, Ink, 600)))).MarginOf(0, 0, 0, 19);
        var action = ticket != null ? Btn("Открыть запись", () => Go("Готово")) : Btn(Guest ? "Войти для записи" : remaining == 0 ? "Все места заняты" : "Записаться",
            () => { if (Guest) Go("Вход"); else Book(a, reminder.IsChecked == true); }, height: 54, size: 16);
        if (ticket == null && !Guest && me.Role != "Студент" && gateway.Remote) action = Soft("Только для студентов", () => { });
        else if (ticket == null && a.Start <= DateTime.Now) action = Soft("Запись закрыта", () => { });
        action.IsEnabled = ticket != null || remaining > 0 && a.Start > DateTime.Now && (!gateway.Remote || Guest || me.Role == "Студент");
        var panel = V(T("Запись на событие", 18, Ink, 800), Gap(21),
            LineItem(CalendarIcon, "Когда", $"{a.Start:d MMMM, dddd} · {a.Start:HH:mm} — {a.End:HH:mm}"),
            LineItem(Pin, "Где", $"Аудитория {a.Room}"), LineItem(UserIcon, "Ведущий", a.Host),
            LineItem(Apps, "Места", $"Осталось {remaining} из {a.Seats}"), Bar(1 - (double)remaining / a.Seats), Gap(7),
            T($"{100 * (a.Seats - remaining) / a.Seats}% мест уже занято", 12, Muted), Rule(), ticket == null ? reminder : Badge(ticket.Number), Gap(15), action, Gap(7),
            T("Отменить можно в «Моих записях»", 12, Muted).Center());
        return V(Header(Soft("К событиям", () => Go("События"), Back).Left()), lead, Gap(36),
            Col((-672, info.MarginOf(0, 0, 48)), (-452, Card(panel, 27, 24, true).Top())));
    }
    void Book(Activity a, bool remind)
    {
        if (Guest || db.Free(a) < 1 || Mine.Any(t => t.EventId == a.Id) || a.Start <= DateTime.Now) { Say("Запись недоступна."); return; }
        if (Visible(db.Live).Any(l => l.Active && !Staff && l.Day == DateOnly.FromDateTime(a.Start) && db.Time(l) is Bell t &&
            a.Start < l.Day.ToDateTime(t.End) && l.Day.ToDateTime(t.Start) < a.End))
        { Say("На это время уже назначено занятие."); return; }
        if (Booked().Any(x => x.Start < a.End && a.Start < x.End))
        { Say("В это время у вас уже есть запись."); return; }
        db.Tickets.Add(new(me.Email, a.Id, $"KMP-{a.Start.Year}-{db.Sequence++:0000}", remind));
        db.Notify(me, "События", "Запись подтверждена", a.Title);
        Save("Запись на " + a.Title); current = a; Go("Готово");
    }
    FrameworkElement Success(Activity a)
    {
        var t = Mine.FirstOrDefault(t => t.EventId == a.Id);
        if (t == null) return Missing();
        var hero = Banner(V(Box(Icon(Check, 35, Green), White, 48, 20).Center(), Gap(11), T("Вы записаны!", 30, White, 700).Center()), 36, 31, 1, topOnly: true);
        var fields = Row(Box(V(T("Когда", 12, Muted), T($"{a.Start:d MMMM}\n{a.Start:HH:mm} — {a.End:HH:mm}", 14, Ink, 800)), Bg, 16, 16),
            Box(V(T("Где", 12, Muted), T($"Аудитория {a.Room}", 14, Ink, 800)), Bg, 16, 16),
            Box(V(T("Номер записи", 12, Muted), T(t.Number, 14, Ink, 800)), Bg, 16, 16));
        fields.MinHeight = 108;
        var body = V(T(a.Title, 22, Ink, 700).Center(), Gap(30), fields, Gap(25), T("Что дальше?", 15, Ink, 800), Gap(13),
            T("•   " + (t.Remind ? "Напоминание включено." : "Напоминание отключено.") + "\n\n•   Если планы изменятся, отмените запись в личном кабинете.\n\n•   Возьмите студенческий билет и приходите за 10 минут до начала."),
            Gap(31), H(Btn("В расписание", () => { selected = DateOnly.FromDateTime(a.Start); Go("Расписание"); }, height: 54).WidthOf(260),
                Btn("Мои записи", () => { profileTab = 1; Go("Профиль"); }, Pale, Blue, 54).WidthOf(260).MarginOf(16)).Center());
        return V(Header(H(Link("Выбор события", () => Go("События")), Link("Подтверждение", () => OpenEvent(a)).MarginOf(34), Badge("Готово", Blue, White).MarginOf(34))),
            Gap(20), Card(V(hero, body.MarginOf(48, 30, 48, 33)), 0, 32, true).WidthOf(760).MarginOf(100).Left(), Gap(15), Link("Добавить в календарь (.ics)", () => ExportEvent(a)).MarginOf(100).Left());
    }
}
