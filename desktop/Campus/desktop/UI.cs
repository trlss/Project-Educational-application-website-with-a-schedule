global using System.Windows;
global using System.Windows.Controls;
global using System.Windows.Controls.Primitives;
global using System.Windows.Media;
global using System.Windows.Input;
global using System.Windows.Media.Imaging;
global using System.Globalization;
global using System.IO;
global using static Campus.UI;
using System.Windows.Media.Effects;
using System.Windows.Shapes;
using System.Windows.Automation;

namespace Campus;

public static class UI
{
    public const string Ink = "#0E2238", Muted = "#5B7085", Blue = "#0C7BBF", Pale = "#EAF4FB", Line = "#DCE8F1",
        Bg = "#F4F9FC", White = "#FFFFFF", Clear = "Transparent", Red = "#C93C4A", Green = "#05856A", Sky = "#00A5FA";
    public const string HomeIcon = "\uE80F", CalendarIcon = "\uE787", EventIcon = "\uE945", Apps = "\uECAA",
        BellIcon = "\uEA8F", Arrow = "\uE72A", Back = "\uE72B", Next = "\uE76C", Prev = "\uE76B", UserIcon = "\uE77B",
        LogoutIcon = "\uF3B1", Mail = "\uE715", Pin = "\uE707", Clock = "\uE823", Flag = "\uE7C1", Check = "\uE73E",
        SearchIcon = "\uE721", CloseIcon = "\uE711", Edit = "\uE70F", AddIcon = "\uE710", FileIcon = "\uE8A5", Down = "\uE70D",
        Chart = "\uE9D2", Download = "\uE896", Book = "\uE82D", Bin = "\uE74D", Refresh = "\uE72C", Help = "\uE897";
    static readonly Dictionary<string, SolidColorBrush> ColorsCache = [];
    public static SolidColorBrush Paint(string hex)
    {
        if (!ColorsCache.TryGetValue(hex, out var brush))
        {
            brush = new((Color)ColorConverter.ConvertFromString(hex));
            brush.Freeze();
            ColorsCache.Add(hex, brush);
        }
        return brush;
    }
    public static LinearGradientBrush Gradient(string from = "#0A7AC3", string to = "#073966") =>
        new(Paint(from).Color, Paint(to).Color, new Point(0, 0), new Point(1, 1));
    public static TextBlock T(string text, double size = 14, string color = Ink, int weight = 400) =>
        new()
        {
            Text = text,
            FontSize = size,
            Foreground = Paint(color),
            TextWrapping = TextWrapping.Wrap,
            FontWeight = FontWeight.FromOpenTypeWeight(weight),
            VerticalAlignment = VerticalAlignment.Center
        };
    public static FrameworkElement Icon(string glyph, double size = 17, string color = Blue)
    {
        string? key = glyph switch
        {
            HomeIcon => "home",
            CalendarIcon => "calendar",
            EventIcon => "sparkles",
            Apps => "grid",
            BellIcon => "bell",
            Arrow => "arrowRight",
            Back => "arrowLeft",
            Next => "chevronRight",
            Prev => "chevronLeft",
            UserIcon => "user",
            LogoutIcon => "logout",
            Mail => "mail",
            Pin => "pin",
            Clock => "clock",
            Flag => "flag",
            Check => "check",
            SearchIcon => "search",
            CloseIcon => "x",
            AddIcon => "plus",
            Down => "chevronDown",
            Book => "book",
            Refresh => "refresh",
            Help => "info",
            "\uE790" => "palette",
            "\uE789" => "megaphone",
            "\uE943" => "code",
            "\uE7B3" => "eye",
            "eyeOff" => "eyeOff",
            "ticket" => "ticket",
            "cap" => "cap",
            "board" => "board",
            _ => null
        };
        if (key == null) return new TextBlock
        {
            Text = glyph,
            FontFamily = new("Segoe Fluent Icons, Segoe MDL2 Assets"),
            FontSize = size,
            Foreground = Paint(color),
            VerticalAlignment = VerticalAlignment.Center,
            HorizontalAlignment = HorizontalAlignment.Center
        };
        var shape = new System.Windows.Shapes.Path
        {
            Data = (Geometry)Application.Current.FindResource("ic_" + key),
            Stroke = Paint(color),
            StrokeThickness = 1.8,
            StrokeStartLineCap = PenLineCap.Round,
            StrokeEndLineCap = PenLineCap.Round,
            StrokeLineJoin = PenLineJoin.Round
        };
        var icon = new Canvas { Width = 24, Height = 24 };
        icon.Children.Add(shape);
        return new Viewbox { Child = icon, Width = size, Height = size, VerticalAlignment = VerticalAlignment.Center, HorizontalAlignment = HorizontalAlignment.Center };
    }
    public static TElement WidthOf<TElement>(this TElement e, double width) where TElement : FrameworkElement { e.Width = width; return e; }
    public static TElement HeightOf<TElement>(this TElement e, double height) where TElement : FrameworkElement { e.Height = height; return e; }
    public static TElement Left<TElement>(this TElement e) where TElement : FrameworkElement { e.HorizontalAlignment = HorizontalAlignment.Left; return e; }
    public static TElement Center<TElement>(this TElement e) where TElement : FrameworkElement { e.HorizontalAlignment = HorizontalAlignment.Center; return e; }
    public static TElement Middle<TElement>(this TElement e) where TElement : FrameworkElement { e.VerticalAlignment = VerticalAlignment.Center; return e; }
    public static TElement Top<TElement>(this TElement e) where TElement : FrameworkElement { e.VerticalAlignment = VerticalAlignment.Top; return e; }
    public static TElement MarginOf<TElement>(this TElement e, double left, double top = 0, double right = 0, double bottom = 0) where TElement : FrameworkElement
    { e.Margin = new(left, top, right, bottom); return e; }
    public static TElement Hint<TElement>(this TElement e, string hint) where TElement : FrameworkElement
    { e.ToolTip = hint; AutomationProperties.SetName(e, hint); return e; }
    public static Border Gap(double n = 12) => new() { Height = n };
    public static StackPanel V(params UIElement[] elements)
    {
        var panel = new StackPanel();
        foreach (var e in elements) panel.Children.Add(e);
        return panel;
    }
    public static StackPanel H(params UIElement[] elements)
    {
        var panel = V(elements);
        panel.Orientation = Orientation.Horizontal;
        return panel.Middle();
    }
    public static WrapPanel Wrap(params UIElement[] elements)
    {
        var panel = new WrapPanel();
        foreach (var e in elements) panel.Children.Add(e);
        return panel;
    }
    public static Grid Layer(params UIElement[] elements)
    {
        var grid = new Grid();
        foreach (var e in elements) grid.Children.Add(e);
        return grid;
    }
    // Positive widths are fixed, negative widths are proportional, zero measures the content.
    public static Grid Col(params (double Width, FrameworkElement Element)[] columns)
    {
        var grid = new Grid();
        foreach (var (w, e) in columns)
        {
            Grid.SetColumn(e, grid.ColumnDefinitions.Count);
            grid.ColumnDefinitions.Add(new() { Width = w < 0 ? new(-w, GridUnitType.Star) : w == 0 ? GridLength.Auto : new(w) });
            grid.Children.Add(e);
        }
        return grid;
    }
    // Use the middle row for variable length content, keeping footers aligned.
    public static Grid VerticalTile(FrameworkElement header, FrameworkElement body, FrameworkElement footer)
    {
        var grid = new Grid();
        grid.RowDefinitions.Add(new() { Height = GridLength.Auto });
        grid.RowDefinitions.Add(new() { Height = new GridLength(1, GridUnitType.Star) });
        grid.RowDefinitions.Add(new() { Height = GridLength.Auto });
        Grid.SetRow(body, 1); Grid.SetRow(footer, 2);
        grid.Children.Add(header); grid.Children.Add(body); grid.Children.Add(footer);
        return grid;
    }
    public static Button StretchCard(FrameworkElement content, Action activate, double radius, string fill = White, string border = Line, double pad = 0)
    {
        var tile = Tap(content, activate, fill, radius, border, pad);
        tile.VerticalContentAlignment = VerticalAlignment.Stretch;
        return tile;
    }
    public static Grid Between(FrameworkElement left, FrameworkElement right) => Col((-1, left), (0, right));
    public static Grid Row(params FrameworkElement[] elements) =>
        Col(elements.Select((e, i) => (-1d, (FrameworkElement)Box(e).MarginOf(0, 0, i == elements.Length - 1 ? 0 : 16))).ToArray());
    public static Border Box(UIElement child, string bg = Clear, double radius = 0, double pad = 0, string border = Clear) =>
        new()
        {
            Child = child,
            Background = Paint(bg),
            CornerRadius = new(radius),
            Padding = new(pad),
            BorderBrush = Paint(border),
            BorderThickness = new(border == Clear ? 0 : 1)
        };
    public static Border Card(UIElement child, double pad = 20, double radius = 21, bool shadow = false)
    {
        var card = Box(child, White, radius, pad, Line);
        if (shadow) card.Effect = new DropShadowEffect { Color = Paint("#174264").Color, Opacity = .09, BlurRadius = 19, ShadowDepth = 5, Direction = 270 };
        return card;
    }
    public static Border Banner(FrameworkElement child, double pad = 28, double radius = 28, int theme = 0, bool topOnly = false)
    {
        var colors = new[] { ("#0C74BC", "#0A3F6E"), ("#22A8E8", "#0B5A9E"), ("#14B1E6", "#0E5490"), ("#117DC5", "#0B3360") };
        var (start, end) = colors[theme % 4];
        var canvas = new Canvas { IsHitTestVisible = false };
        var circle = new Ellipse { Fill = Paint("#16FFFFFF") };
        var small = new Ellipse { Fill = Paint("#16FFFFFF") };
        canvas.Children.Add(circle); canvas.Children.Add(small);
        var wrapper = Box(child, Clear, 0, pad);
        var layout = Layer(canvas, wrapper);
        layout.SizeChanged += (_, _) =>
        {
            double w = layout.ActualWidth, h = layout.ActualHeight;
            var size = Math.Min(w * .75, h * 2.25);
            circle.Width = circle.Height = size;
            Canvas.SetLeft(circle, w - size * .73); Canvas.SetTop(circle, -size * .33);
            small.Width = small.Height = size * .65;
            Canvas.SetLeft(small, w < 360 ? -size * .29 : w - size * .39); Canvas.SetTop(small, h - size * .32);
            layout.Clip = new RectangleGeometry(new Rect(0, 0, w, topOnly ? h + radius : h), radius, radius);
        };
        var b = Box(layout, Clear, radius);
        if (topOnly) b.CornerRadius = new CornerRadius(radius, radius, 0, 0);
        b.Background = Gradient(start, end);
        return b;
    }
    public static Border Rule() => Box(Gap(1), Line).MarginOf(0, 14, 0, 14);
    public static Border Badge(string text, string bg = Pale, string fg = Blue, double size = 12) =>
        Box(T(text, size, fg, 700).MarginOf(10, 4, 10, 4), bg, 18).Middle();
    public static Border Tile(string icon, string bg = Pale, string fg = Blue, double size = 42) =>
        Box(Icon(icon, size * .45, fg), bg, Math.Round(size * .3)).WidthOf(size).HeightOf(size).Middle();
    public static Button Tap(FrameworkElement content, Action click, string bg = Clear, double radius = 14, string line = Clear, double pad = 0)
    {
        var b = new Button
        {
            Content = content,
            Background = Paint(bg),
            Tag = new CornerRadius(radius),
            Padding = new(pad),
            BorderThickness = new(line == Clear ? 0 : 1),
            BorderBrush = Paint(line),
            HorizontalContentAlignment = HorizontalAlignment.Stretch
        };
        b.Click += (_, _) => click();
        return b;
    }
    public static Button Btn(string label, Action click, string bg = Blue, string fg = White, double height = 44, string icon = "", double size = 14)
    {
        var text = T(label, size, fg, 600);
        FrameworkElement content = icon == "" ? text : H(Icon(icon, size + 1, fg).MarginOf(0, 0, 8), text);
        return Tap(content.Center().MarginOf(17, 0, 17), click, bg, height / 2, bg == White && fg != Blue ? Line : Clear).HeightOf(height);
    }
    public static Button Soft(string text, Action action, string icon = "") => Btn(text, action, Pale, Blue, 42, icon);
    public static Button Link(string text, Action action, string color = Blue) => Tap(T(text, 13, color, 700), action).Middle();
    public static Button Circle(string glyph, Action action, string hint) => Tap(Icon(glyph, 20, "#33475B"), action, White, 25, Line)
        .WidthOf(44).HeightOf(44).Middle().Hint(hint);
    public static TextBox Entry(string value = "") => new() { Text = value };
    public static Grid DecoratedEntry(TextBox input, string glyph)
    {
        var icon = Icon(glyph, 20, Muted).MarginOf(0, 0, 17);
        icon.IsHitTestVisible = false;
        icon.HorizontalAlignment = HorizontalAlignment.Right;
        return Layer(input.HeightOf(56), icon);
    }
    public static StackPanel Field(string title, FrameworkElement input) => V(T(title, 13, Ink, 700), Gap(7), input, Gap(14));
    public static ScrollViewer Scroll(FrameworkElement content) => new()
    {
        Content = content,
        VerticalScrollBarVisibility = ScrollBarVisibility.Auto,
        HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled,
        CanContentScroll = false,
        PanningMode = PanningMode.VerticalOnly
    };
    public static CheckBox Toggle(bool value, Action<bool> changed)
    {
        var c = new CheckBox { IsChecked = value, Style = (Style)Application.Current.MainWindow.FindResource("Switch"), VerticalAlignment = VerticalAlignment.Center };
        c.Click += (_, _) => changed(c.IsChecked == true);
        return c;
    }
    public static Border Bar(double fraction, string color = Blue)
    {
        var fill = Box(Gap(7), color, 6);
        var track = Box(fill, "#D5EBFB", 6);
        fill.HorizontalAlignment = HorizontalAlignment.Left;
        track.SizeChanged += (_, _) => fill.Width = track.ActualWidth * Math.Clamp(fraction, 0, 1);
        return track;
    }
    public static string Initials(string name) => string.Concat(name.Split(' ', StringSplitOptions.RemoveEmptyEntries).Take(2).Select(s => char.ToUpper(s[0])));
    public static Border Avatar(Person person, double size = 42)
    {
        var b = Box(T(Initials(person.Name), size * .34, White, 800).Center(), Clear, size).WidthOf(size).HeightOf(size).Middle();
        b.Background = Gradient("#09B0F5", "#0B5FA5");
        if (person.Photo != "")
        {
            try
            {
            var photo = new BitmapImage();
            photo.BeginInit();
            photo.CacheOption = BitmapCacheOption.OnLoad;
            if (person.Photo.StartsWith("Portrait")) photo.UriSource = new Uri("pack://application:,,,/" + person.Photo);
            else photo.StreamSource = new MemoryStream(Convert.FromBase64String(person.Photo));
            photo.EndInit();
            var portrait = new ImageBrush(photo) { Stretch = Stretch.UniformToFill };
            if (person.Photo is "Portrait0.jpg" or "Portrait1.jpg")
                portrait.Viewbox = new Rect(.265, .095, .56, .375);
            b.Background = portrait;
            b.Child = null;
            }
            catch (Exception ex) when (ex is IOException or FormatException or NotSupportedException or ArgumentException)
            { /* Keep initials when a stored photo cannot be decoded. */ }
        }
        return b;
    }
    public static StackPanel Brand(bool light = false, double size = 21)
    {
        var squares = H(Box(Gap(7), White, 2).WidthOf(7), Box(Gap(7), White, 2).WidthOf(7).MarginOf(2));
        var logo = Box(V(squares, Gap(2), Box(Gap(5), White, 3).WidthOf(16)).Middle().Center(), Clear, 10).WidthOf(32).HeightOf(32);
        logo.Background = Gradient("#09B0F5", "#0B5FA5");
        return H(logo, T("Кампус", size, light ? White : Ink, 700).MarginOf(10));
    }
}
