namespace Campus;

public partial class App : Application
{
    Mutex? singleSession;

    protected override void OnStartup(StartupEventArgs e)
    {
        if (!e.Args.Contains("--check"))
        {
            singleSession = new Mutex(true, @"Local\JornalSW.CampusDemo.Desktop", out var firstInstance);
            if (!firstInstance)
            {
                MessageBox.Show("Кампус уже открыт. Переключитесь на запущенное окно.", "Кампус");
                Shutdown();
                return;
            }
        }
        base.OnStartup(e);
    }

    protected override void OnExit(ExitEventArgs e)
    {
        singleSession?.Dispose();
        base.OnExit(e);
    }
}
