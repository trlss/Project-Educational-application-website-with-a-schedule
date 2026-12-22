namespace Campus;

public static class HomeworkFile
{
    public const int MaxBytes = 100 * 1024 * 1024;
    public const int LegacyMaxBytes = 20 * 1024 * 1024;
    public const string SizeMessage = "Допустимый размер файла — от 1 байта до 100 МБ.";
    public const string FormatMessage = "Допустимые форматы: 7z, zip, png, jpg, jpeg, pdf, docx, xlsx, pptx, txt.";
    const string Extensions = ".7z|.zip|.png|.jpg|.jpeg|.pdf|.docx|.xlsx|.pptx|.txt";

    public static bool Allowed(string name) =>
        name.Length is > 0 and <= 255 && !name.Any(c => char.IsControl(c) || c is '/' or '\\') &&
        Extensions.Split('|').Contains(Path.GetExtension(name), StringComparer.OrdinalIgnoreCase);
}
