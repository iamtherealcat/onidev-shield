using System.Globalization;
using System.Text;

namespace Onidev.Shield.Core.Infrastruktur;

public static class NotLog
{
    public const string DateiName = "start-fehler.log";

    public static string StandardOrdner => Path.Combine(Path.GetTempPath(), "OnidevShield");

    public static string? Schreiben(string ordner, string text, bool istAdmin, out string? fehler)
    {
        fehler = null;
        if (istAdmin)
        {
            fehler = "Mit Administratorrechten schreibt die App kein Notprotokoll in den Benutzerordner.";
            return null;
        }
        try
        {
            var datei = Path.Combine(ordner, DateiName);
            var zeile = string.Create(CultureInfo.InvariantCulture, $"{DateTime.Now:yyyy-MM-dd HH:mm:ss.fff} [FEHLER] {text}")
                        + Environment.NewLine;
            SichereDatei.Anhaengen(datei, Encoding.UTF8.GetBytes(zeile), Encoding.UTF8.Preamble);
            return datei;
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or ArgumentException or InvalidOperationException)
        {
            fehler = ex.Message;
            return null;
        }
    }
}
