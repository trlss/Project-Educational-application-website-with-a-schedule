using Microsoft.Win32;
using ClosedXML.Excel;
using PdfSharp.Pdf;
using PdfSharp.Drawing;
using System.Text;
using Microsoft.VisualBasic.FileIO;

namespace Campus;

public partial class MainWindow
{
    const string TableFilter = "Excel (*.xlsx)|*.xlsx|CSV (*.csv)|*.csv";
    static List<string[]>? ReadTable(string[] labels)
    {
        var open = new OpenFileDialog { Filter = TableFilter };
        if (open.ShowDialog() != true) return null;
        return ParseTable(open.FileName, labels);
    }
    static List<string[]> ParseTable(string path, string[] labels)
    {
        List<string[]> rows = [];
        if (Path.GetExtension(path).Equals(".csv", StringComparison.OrdinalIgnoreCase))
        {
            using var parser = new TextFieldParser(path, Encoding.UTF8, true);
            parser.SetDelimiters(File.ReadLines(path).First().Contains(';') ? ";" : ",");
            while (!parser.EndOfData) rows.Add(parser.ReadFields()!);
        }
        else
        {
            using var book = new XLWorkbook(path);
            var sheet = book.Worksheet(1);
            if (sheet.LastColumnUsed()?.ColumnNumber() != labels.Length) throw new FormatException("Проверьте число колонок.");
            foreach (var row in sheet.RowsUsed())
                rows.Add(Enumerable.Range(1, labels.Length).Select(i => row.Cell(i).GetFormattedString()).ToArray());
        }
        if (!rows.Any() || !rows[0].SequenceEqual(labels)) throw new FormatException("Используйте заголовки из экспорта этого справочника.");
        return rows.Skip(1).ToList();
    }
    void ExportTable(string name, string[] columns, List<string[]> rows) => SaveAs(name, TableFilter, p => WriteTable(p, columns, rows));
    void SaveAs(string name, string filter, Action<string> write)
    {
        var dialog = new SaveFileDialog { FileName = name, Filter = filter };
        if (dialog.ShowDialog() != true) return;
        var path = dialog.FileName;
        var temp = Path.Combine(Path.GetDirectoryName(path)!, Guid.NewGuid() + Path.GetExtension(path));
        try { write(temp); File.Move(temp, path, true); Say("Файл сохранён · " + Path.GetFileName(path)); }
        catch (Exception e) { Say("Не удалось сохранить файл. " + e.Message); }
        finally { if (File.Exists(temp)) File.Delete(temp); }
    }
    static void WriteTable(string path, string[] labels, List<string[]> rows)
    {
        if (Path.GetExtension(path).ToLower() == ".csv")
        {
            string Csv(string s) => "\"" + s.Replace("\"", "\"\"") + "\"";
            File.WriteAllLines(path, rows.Prepend(labels).Select(r => string.Join(";", r.Select(Csv))), new UTF8Encoding(true)); return;
        }
        using var book = new XLWorkbook();
        var sheet = book.AddWorksheet("Кампус");
        int n = 1;
        foreach (var row in rows.Prepend(labels))
        {
            for (int j = 0; j < row.Length; j++) sheet.Cell(n, j + 1).Value = row[j];
            n++;
        }
        var header = sheet.Range(1, 1, 1, labels.Length);
        header.Style.Fill.BackgroundColor = XLColor.FromHtml(Blue); header.Style.Font.FontColor = XLColor.White; header.Style.Font.Bold = true;
        sheet.Row(1).Height = 25; sheet.SheetView.FreezeRows(1); sheet.Columns().AdjustToContents(10, 65);
        sheet.RangeUsed()!.SetAutoFilter(); book.SaveAs(path);
    }

    static void CalendarFile(string path, IEnumerable<(string Id, DateTime Start, DateTime End, string Name, string Place)> entries)
    {
        var lines = new List<string> { "BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//JornalSW//Campus//RU", "CALSCALE:GREGORIAN" };
        string Escape(string s) => s.Replace("\\", "\\\\").Replace(",", "\\,").Replace(";", "\\;").Replace("\r", "").Replace("\n", "\\n");
        foreach (var e in entries)
        {
            lines.AddRange(["BEGIN:VEVENT","UID:"+e.Id+"@campus.local","DTSTAMP:"+DateTime.UtcNow.ToString("yyyyMMdd'T'HHmmss'Z'"),
                "DTSTART:"+e.Start.ToString("yyyyMMdd'T'HHmmss"),"DTEND:"+e.End.ToString("yyyyMMdd'T'HHmmss"),
                "SUMMARY:"+Escape(e.Name),"LOCATION:"+Escape(e.Place),"END:VEVENT"]);
        }
        lines.Add("END:VCALENDAR");
        using var output = new StreamWriter(path, false, new UTF8Encoding(false));
        foreach (var line in lines)
        {
            int length = 0;
            foreach (var rune in line.EnumerateRunes())
            {
                if (length + rune.Utf8SequenceLength > 75) { output.Write("\r\n "); length = 1; }
                output.Write(rune.ToString()); length += rune.Utf8SequenceLength;
            }
            output.Write("\r\n");
        }
    }
    void ExportEvent(Activity a) => SaveAs("Событие", "iCalendar|*.ics", p => CalendarFile(p, [(a.Start.Ticks.ToString(), a.Start, a.End, a.Title, a.Room)]));
    void ExportSchedule()
    {
        var lessons = Visible(Source).Where(l => dayMode ? l.Day == selected : Schedule.Week(l.Day, selected)).OrderBy(l => l.Day).ThenBy(l => l.Slot).ToList();
        string[] labels = ["Дата", "Время", "Группа", "Предмет", "Преподаватель", "Место", "Формат"];
        var rows = lessons.Select(l => new[] { l.Day.ToShortDateString(), TimeLabel(l), l.Group, l.Subject, l.HasTeacher ? l.Teacher : "", l.InRoom ? l.Room : l.Link, l.Format }).ToList();
        SaveAs("Расписание", TableFilter + "|PDF|*.pdf|iCalendar|*.ics", path =>
        {
            switch (Path.GetExtension(path).ToLower())
            {
                case ".pdf": WritePdf(path, rows); break;
                case ".ics":
                    CalendarFile(path, lessons.Where(l => l.Active && db.Time(l) != null).Select(l => (l.Id, l.Day.ToDateTime(db.Time(l)!.Start),
                        l.Day.ToDateTime(db.Time(l)!.End), l.Subject + " · " + l.Teacher, l.InRoom ? l.Room : l.Link))); break;
                default: WriteTable(path, labels, rows); break;
            }
        });
    }
    static void WritePdf(string path, List<string[]> rows)
    {
        using var doc = new PdfDocument();
        var heading = new XFont("Segoe UI", 21, XFontStyleEx.Bold);
        var text = new XFont("Segoe UI", 11);
        XGraphics? canvas = null;
        double y = 0;
        void NewPage()
        {
            canvas?.Dispose();
            var sheet = doc.AddPage(); canvas = XGraphics.FromPdfPage(sheet);
            canvas.DrawString("Кампус   /   Расписание", heading, XBrushes.SteelBlue, 34, 52); y = 87;
        }
        NewPage();
        foreach (var row in rows)
        {
            string line = "";
            foreach (char ch in string.Join("   ·   ", row.Where(s => s != "")))
            {
                if (canvas!.MeasureString(line + ch, text).Width > 515)
                {
                    if (y > 780) NewPage();
                    canvas!.DrawString(line, text, XBrushes.Black, 34, y); line = ""; y += 17;
                }
                line += ch;
            }
            if (y > 780) NewPage();
            canvas!.DrawString(line, text, XBrushes.Black, 34, y); y += 26;
            canvas.DrawLine(XPens.LightBlue, 34, y - 13, 556, y - 13);
        }
        canvas?.Dispose(); doc.Save(path);
    }
}
