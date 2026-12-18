namespace Campus;

public partial class App : Application
{
    Mutex? singleSession;

    protected override void OnStartup(StartupEventArgs e)
    {
        if (!e.Args.Contains("--check") && !e.Args.Contains("--server-check"))
        {
            singleSession = new Mutex(true, @"Local\JornalSW.CampusConnected.Desktop", out var firstInstance);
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
