namespace Campus;

public partial class MainWindow
{
    bool Learner => me.Role is "Студент" or "Родитель";
    Person? LearningStudent => me.Role == "Родитель" ? db.Accounts.Find(a => a.Email == db.Children.GetValueOrDefault(me.Email)) : me;
    string PupilName => me.Role=="Родитель" ? db.Accounts.Find(a=>a.Email==db.Children.GetValueOrDefault(me.Email))?.Name??"" : me.Name;
    IEnumerable<Grade> PersonalMarks() => db.Marks.Where(m=>m.Student==PupilName && db.Live.Any(l=>l.Id==m.LessonId));
    static string AttendanceValue(Grade? mark) => mark?.Presence ??
        (mark?.Value switch { "Присутствует"=>"Пришёл","Н"=>"Не пришёл","Уважительная"=>"Уважительная",_=>"—" });
    static bool IsScore(string? value) => value is "2" or "3" or "4" or "5" or "Зачёт" or "Незачёт";
    static string Average(IEnumerable<string> values)
    {
        var numbers=values.Where(v=>int.TryParse(v,out _)).Select(int.Parse).ToArray();
        return numbers.Length==0?"—":numbers.Average().ToString("0.0");
    }
    static Border ScoreBadge(string value) => Badge(value,value switch
    {
        "5" or "Зачёт"=>"#DDF5EC","4"=>Pale,"3"=>"#FFF4DC","2" or "Незачёт"=>"#FFEAED",_=>Bg
    },value switch {"2" or "Незачёт"=>Red,"5" or "Зачёт"=>Green,"3"=>"#935400",_=>Blue});
    FrameworkElement StudyScreen(bool grades)
    {
        var marks=PersonalMarks().ToArray();
        var scores=marks.Where(m=>IsScore(m.Value)).ToArray();
        var presence=marks.Select(AttendanceValue).Where(v=>v!="—").ToArray();
        int present=presence.Count(v=>v is "Пришёл" or "Опоздал");
        var rate=presence.Length==0?"—":$"{100.0*present/presence.Length:0}%";
        var tasks=Assignments().ToArray();
        var metrics=Row(
            Metric("Средний балл",Average(scores.Select(m=>m.Value))),
            Metric("Оценки",scores.Length.ToString()),
            Metric("Домашние задания",tasks.Length.ToString()),
            Metric("Посещаемость",rate));
        var table=V(Card(Col((-4,T("Предмет",12,Muted,600)),(-3,T("Оценки",12,Muted,600)),(100,T("Средний",12,Muted,600))),14,16));
        foreach(var subject in db.Live.Where(l=>l.Active && l.Group==LearningStudent?.Group && Schedule.Matches(l.Subgroup, LearningStudent.Subgroup)).GroupBy(l=>l.Subject))
        {
            var ids=subject.Select(l=>l.Id).ToHashSet();
            var items=scores.Where(m=>ids.Contains(m.LessonId)).ToArray();
            table.Children.Add(Card(Col((-4,V(T(subject.Key,14,Ink,700),T(subject.First().Teacher,12,Muted))),
                (-3,Wrap(items.Select(m=>ScoreBadge(m.Value).MarginOf(0,0,6,6)).ToArray())),
                (100,T(Average(items.Select(m=>m.Value)),21,Ink,800))),14,14).MarginOf(0,4));
        }
        var homework=V(Between(T("Домашние задания",20,Ink,800),Link("Все задания →",Deadlines)),Gap(12));
        foreach(var task in tasks.Take(5)) homework.Children.Add(HomeworkRow(task));
        var summary=grades ? null : V(Between(T("Оценки по предметам",20,Ink,800),Link("Все оценки →",()=>Go("Оценки"))),Gap(12),table,Gap(14),
            Card(V(T("Посещаемость за семестр",17,Ink,700),T(rate,28,Blue,800),T($"Посещено {present} из {presence.Length} отмеченных занятий",13,Muted),Gap(10),Bar(presence.Length==0?0:(double)present/presence.Length))));
        return V(Header(V(Heading(grades?"Оценки":"Учёба"),T($"Личный кабинет · {me.Group}",13,Muted)),
            grades?Link("← К сводке",()=>Go("Учёба")):null),metrics,Gap(25),
            grades?table:Col((-65,summary!.MarginOf(0,0,24)),(-35,homework)));
    }
    FrameworkElement Metric(string title,string value) => Card(V(T(value,28,Blue,800),Gap(4),T(title,13,Muted)),18,18,true);
}
