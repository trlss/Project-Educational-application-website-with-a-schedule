namespace Campus;

public partial class MainWindow
{
    void RunServerChecks(string folder)
    {
        Directory.CreateDirectory(folder);
        var log=Path.Combine(folder,"online-check.txt");
        void Log(string message) => File.AppendAllText(log,message+Environment.NewLine);
        File.WriteAllText(log,"");
        void Snapshot(string name)
        {
            UpdateLayout();
            var png = new PngBitmapEncoder();
            var bitmap = new RenderTargetBitmap((int)Viewport.ActualWidth, (int)Viewport.ActualHeight, 96, 96, PixelFormats.Pbgra32);
            bitmap.Render(Viewport);
            png.Frames.Add(BitmapFrame.Create(bitmap));
            using var output=File.Create(Path.Combine(folder,"online-"+name+".png"));
            png.Save(output);
            var clipped=Walk(Page).OfType<TextBlock>().Count(e=>e.IsVisible && VisualTreeHelper.GetClip(e) is Geometry clip &&
                (clip.Bounds.Width+2<e.ActualWidth || clip.Bounds.Height+2<e.ActualHeight));
            if(clipped>0) Log($"{name} · обрезка текста {clipped}");
        }
        try
        {
            EnterCollege(gateway.Load());
            Go("Расписание"); Snapshot("guest");
            Go("Вход");
            foreach(var role in new[]{"s1","t1","d1","p1","v1"})
            {
                var mail=role+"@example.test";
                var password=Environment.GetEnvironmentVariable("CAMPUS_QA_"+role) ?? throw new Exception("Missing QA account");
                if(gateway.Login(mail,password)==null) throw new Exception("Login failed");
                EnterCollege(gateway.Load());
                if(me.Email!=mail || !db.Live.Any()) throw new Exception("Unexpected API profile");
                Log($"{me.Role} · {db.Live.Count} занятий · {db.Marks.Count} отметок · {db.Assignments.Count} ДЗ");
                foreach(var screen in new[]{"Главная","Расписание","Домашние задания","Уведомления","Профиль","События"})
                {
                    Go(screen);
                    Snapshot(role+"-"+screen);
                }
                if (Planner)
                {
                    if (db.SubjectDepartments.Count == 0) throw new Exception("Нет направлений предметов");
                    var colors = Visible(db.Draft).Where(x => Schedule.Week(x.Day,today)).Select(Direction).Distinct().Count();
                    Log($"Цветовых направлений за неделю · {colors}");
                }
                if(Learner)
                {
                    Go("Учёба"); UpdateLayout();
                    Go("Оценки"); Snapshot(role+"-grades");
                }
                if(Teacher)
                {
                    Go("Журнал");
                    Attendance(db.Live.First(l=>l.Group=="ДИ-31"));
                    Snapshot("attendance");
                    Dismiss();
                }
                if(Staff)
                {
                    foreach(var name in new[]{"Версии","Справочники","Отчёты","Замены","Журнал"})
                    { Go(name); Snapshot(role+"-"+name); }
                    Go("Расписание");
                    if(Planner)
                    {
                        Generate(); Snapshot("build"); Dismiss();
                        var sample=gateway.Preview(new PlanRequest("build",Schedule.Monday(today),1,group));
                        ShowPlan(sample,new PlanRequest("build",Schedule.Monday(today),1,group),today,"QA");
                        Snapshot("preview"); Dismiss();
                    }
                }
                if(Planner)
                {
                    var issues=engine.Issues(db.Draft);
                    var response=gateway.Preview(new PlanRequest("check"));
                    if(!response.Issues.SequenceEqual(issues.Distinct()) || response.Total!=db.Draft.Count)
                        throw new Exception("Разные результаты проверки в WPF и API");
                    Log($"WPF и API · {response.Total} пар, замечаний {issues.Count}, штраф {response.Before}");
                    if(issues.Count>0) throw new Exception(string.Join(", ",issues.Take(4)));
                }
                Go("Вход");
            }
            Log("PASS");
            Application.Current.Shutdown(0);
        }
        catch(Exception ex)
        {
            Log(ex.ToString());
            Application.Current.Shutdown(1);
        }
    }
}
