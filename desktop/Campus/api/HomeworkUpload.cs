using Campus;
using Microsoft.AspNetCore.Http.Features;
using System.IO.Compression;

internal static class HomeworkUpload
{
    public static (int Length, string Name) Validate(HttpRequest request)
    {
        if (request.Query["fileName"].Count > 1)
            throw new ApiError(400, "file_count", "Можно загрузить только один файл.");
        var name = request.Query["fileName"].ToString();
        if (name.Length != 0 && !HomeworkFile.Allowed(name))
            throw new ApiError(415, "file_format", HomeworkFile.FormatMessage);
        if (!string.Equals(request.ContentType, "application/octet-stream", StringComparison.OrdinalIgnoreCase))
            throw new ApiError(415, "file_content_type", "Отправьте один файл как application/octet-stream.");
        var limit = name.Length == 0 ? HomeworkFile.LegacyMaxBytes : HomeworkFile.MaxBytes;
        if (request.ContentLength is not long length || length < 1 || length > limit)
            throw new ApiError(413, "file_size", name.Length == 0
                ? "Укажите fileName для загрузки файла размером до 100 МБ." : HomeworkFile.SizeMessage);
        if (request.HttpContext.Features.Get<IHttpMaxRequestBodySizeFeature>() is { IsReadOnly: false } feature)
            feature.MaxRequestBodySize = limit;
        return ((int)length, name);
    }

    public static void CheckFormat(Stream file, string name)
    {
        if (name.Length == 0) return;
        Span<byte> header = stackalloc byte[8];
        var read = file.ReadAtLeast(header, header.Length, throwOnEndOfStream: false);
        file.Position = 0;
        var bytes = header[..read];
        var extension = Path.GetExtension(name).ToLowerInvariant();
        var valid = extension switch
        {
            ".7z" => bytes.StartsWith(new byte[] { 0x37, 0x7a, 0xbc, 0xaf, 0x27, 0x1c }),
            ".png" => bytes.StartsWith(new byte[] { 0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a }),
            ".jpg" or ".jpeg" => bytes.StartsWith(new byte[] { 0xff, 0xd8, 0xff }),
            ".pdf" => bytes.StartsWith("%PDF-"u8),
            ".txt" => !bytes.Contains((byte)0) || bytes.StartsWith(new byte[] { 0xff, 0xfe }) ||
                bytes.StartsWith(new byte[] { 0xfe, 0xff }),
            ".zip" or ".docx" or ".xlsx" or ".pptx" => CheckZip(file, extension),
            _ => false
        };
        if (!valid) throw new ApiError(415, "file_format", "Содержимое файла не соответствует расширению.");
    }

    static bool CheckZip(Stream file, string extension)
    {
        try
        {
            using var zip = new ZipArchive(file, ZipArchiveMode.Read, leaveOpen: true);
            _ = zip.Entries;
            return extension switch
            {
                ".docx" => zip.GetEntry("word/document.xml") is not null,
                ".xlsx" => zip.GetEntry("xl/workbook.xml") is not null,
                ".pptx" => zip.GetEntry("ppt/presentation.xml") is not null,
                _ => true
            };
        }
        catch (InvalidDataException) { return false; }
    }
}
