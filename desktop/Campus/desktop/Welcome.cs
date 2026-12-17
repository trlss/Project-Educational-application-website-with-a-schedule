namespace Campus;

public partial class MainWindow
{
    Canvas Illustration(string key) => (Canvas)FindResource(key);
    static void PlaceAt(Canvas canvas, FrameworkElement child, double x, double y)
    {
        Canvas.SetLeft(child, x);
        Canvas.SetTop(child, y);
        canvas.Children.Add(child);
    }
    static FrameworkElement Full(Canvas content) => new Viewbox
    {
        Child = content,
        Stretch = Stretch.Uniform,
        VerticalAlignment = VerticalAlignment.Center,
        HorizontalAlignment = HorizontalAlignment.Center
    };
    void ActionAt(Canvas scene, string key, double x, double y, string caption, Action action)
    {
        var face = Illustration(key);
        PlaceAt(scene, Tap(face, action, radius: face.Height / 2).Hint(caption), x, y);
    }
    FrameworkElement Login()
    {
        var email = Entry(db.Remembered == "" ? db.Accounts[0].Email : db.Remembered);
        var password = new PasswordBox { Password = "campus-demo", PasswordChar = '•', FontSize = 14 };
        var revealed = Entry();
        var remember = new CheckBox { Content = "Запомнить меня", IsChecked = db.Remembered != "" };
        var eye = Circle("\uE7B3", () =>
        {
            if (password.Visibility == Visibility.Visible)
            {
                revealed.Text = password.Password;
                password.Visibility = Visibility.Collapsed; revealed.Visibility = Visibility.Visible;
            }
            else
            {
                password.Password = revealed.Text;
                password.Visibility = Visibility.Visible; revealed.Visibility = Visibility.Collapsed;
            }
        }, "Показать или скрыть пароль");
        eye.Background = Paint(Clear); eye.BorderThickness = new(0); eye.HorizontalAlignment = HorizontalAlignment.Right;
        revealed.Visibility = Visibility.Collapsed;
        void Submit()
        {
            var account = gateway.Login(db, email.Text, password.IsVisible ? password.Password : revealed.Text);
            if (account == null) { Say("Проверьте почту и пароль. Демо-пароль — campus-demo"); return; }
            db.Remembered = remember.IsChecked == true ? account.Email : "";
            Save(); Enter(account);
        }
        void Choose()
        {
            var list = V();
            foreach (var p in db.Accounts)
                list.Children.Add(Tap(Col((56, Avatar(p, 46)), (-1, V(T(p.Name, 16, Ink, 800), T(p.Email, 12, Muted))), (0, Badge(p.Role))),
                    () => { email.Text = p.Email; password.Password = revealed.Text = "campus-demo"; Dismiss(); email.Focus(); }, Bg, 15, Clear, 12).MarginOf(0, 0, 0, 8));
            Modal("Выберите профиль", V(list, Gap(8), T("Демо-пароль для всех профилей — campus-demo", 13, Muted)));
        }
        var panel = Illustration("LoginPanel");
        PlaceAt(panel, Tap(Gap(46).WidthOf(160), () => Go("О сервисе")).Hint("О сервисе"), 50, 42);
        var pageCanvas = new Canvas { Width = 1440, Height = 900, Background = Paint(White) };
        PlaceAt(pageCanvas, panel, 0, 0);
        void FormRow(FrameworkElement element, double y) => PlaceAt(pageCanvas, element.WidthOf(400), 760, y);
        FormRow(T("ЛИЧНЫЙ КАБИНЕТ", 11, Blue, 700), 150);
        FormRow(T("Вход в Кампус", 38, Ink, 700), 174);
        FormRow(T("Введите почту и пароль, которые выдали в колледже.", 14, Muted), 236);
        FormRow(T("Почта", 14, Ink, 600), 300);
        var mailIcon = Icon(Mail, 20, Muted).MarginOf(338);
        mailIcon.IsHitTestVisible = false;
        FormRow(Layer(email.HeightOf(56), mailIcon), 326);
        FormRow(T("Пароль", 14, Ink, 600), 408);
        eye.Click += (_, _) => eye.Content = Icon(password.Visibility == Visibility.Visible ? "\uE7B3" : "eyeOff", 20, Blue);
        FormRow(Layer(password.HeightOf(56), revealed.HeightOf(56), eye.MarginOf(0, 0, 7)), 434);
        FormRow(Between(remember, Link("Забыли пароль?", () => Modal("Восстановление доступа",
            V(T("Демо-пароль — campus-demo. Для восстановления почты нужен сервер колледжа."), Gap(17), Soft("Выбрать профиль", Choose))))), 511);
        var submit = Btn("Войти", Submit, height: 56, size: 16); submit.IsDefault = true;
        FormRow(submit, 560);
        FormRow(Col((-1, Rule()), (80, T("или", 13, Muted).Center()), (-1, Rule())), 634);
        FormRow(Btn("Продолжить как гость", () => Enter(new("Гость", "Гость", "")), Pale, "#0B5FA5", 56, "", 15), 676);
        FormRow(Layer(T("Гостевой режим открывает расписание и события без записи", 12.5, "#8296AA").Center()), 744);
        FormRow(Layer(H(T("Нет аккаунта?  ", 14, Muted), Link("Зарегистрироваться", Register)).Center()), 800);
        FormRow(Layer(H(T("Вход для преподавателей — ", 13, Muted), Link("выбрать роль", Choose)).Center()), 830);
        return Full(pageCanvas);
    }
    FrameworkElement Landing()
    {
        var scene = Illustration("Welcome");
        ActionAt(scene, "btnEnter", 1256, 42, "Войти", () => Go("Вход"));
        ActionAt(scene, "ctaPrimary", 80, 580, "Начать", () => Enter(new("Гость", "Гость", "")));
        ActionAt(scene, "ctaGhost", 328, 580, "Войти", () => Go("Вход"));
        return Full(scene);
    }
    FrameworkElement Missing()
    {
        var scene = Illustration("NotFound");
        ActionAt(scene, "helpBtn", 1212, 46, "Помощь", () => Modal("Помощь", T("Проверьте ссылку или выберите раздел в меню.")));
        ActionAt(scene, "toHome", 80, 640, "На главную", () => Go("Главная"));
        ActionAt(scene, "toSched", 332, 640, "Расписание", () => Go("Расписание"));
        ActionAt(scene, "hintChip13", 80, 784, "События недели", () => Go("События"));
        ActionAt(scene, "hintChip14", 306, 784, "Профиль", () => Go("Профиль"));
        ActionAt(scene, "hintChip15", 532, 784, "Уведомления", () => Go("Уведомления"));
        return Full(scene);
    }
}
