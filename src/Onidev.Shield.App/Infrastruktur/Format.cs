using System.Globalization;
using System.Text;

namespace Onidev.Shield.App.Infrastruktur;

public static class Format
{
    public static readonly CultureInfo De = CultureInfo.GetCultureInfo("de-DE");

    public static string Dauer(long? ms)
    {
        if (ms is not { } wert || wert < 0)
        {
            return "unbekannt";
        }
        if (wert < 1000)
        {
            return wert.ToString(De) + " ms";
        }
        if (wert < 60_000)
        {
            return (wert / 1000.0).ToString("0.0", De) + " s";
        }
        return TimeSpan.FromMilliseconds(wert).ToString(@"m\:ss", De) + " min";
    }

    public static string DauerLang(long? ms)
    {
        if (ms is not { } wert || wert < 0)
        {
            return "unbekannter Zeit";
        }
        var t = TimeSpan.FromMilliseconds(wert);
        if (t.TotalSeconds < 1)
        {
            return "unter 1 Sek.";
        }
        if (t.TotalMinutes < 1)
        {
            return ((int)t.TotalSeconds).ToString(De) + " Sek.";
        }
        if (t.TotalHours < 1)
        {
            return t.Seconds == 0
                ? t.Minutes.ToString(De) + " Min."
                : t.Minutes.ToString(De) + " Min. " + t.Seconds.ToString(De) + " Sek.";
        }
        return ((int)t.TotalHours).ToString(De) + " Std. " + t.Minutes.ToString(De) + " Min.";
    }

    public static string Satz(string text) => text.EndsWith('.') ? text : text + ".";

    public static string Laufzeit(TimeSpan t) =>
        t.TotalHours >= 1 ? t.ToString(@"h\:mm\:ss", De) : t.ToString(@"mm\:ss", De);

    public static string Zeitpunkt(DateTime? zeit)
    {
        if (zeit is not { } t)
        {
            return "unbekannt";
        }
        var heute = DateTime.Today;
        if (t.Date == heute)
        {
            return "heute, " + t.ToString("HH:mm", De);
        }
        if (t.Date == heute.AddDays(-1))
        {
            return "gestern, " + t.ToString("HH:mm", De);
        }
        return t.ToString("dd.MM.yyyy, HH:mm", De);
    }

    public static string ZeitpunktSatz(DateTime? zeit)
    {
        if (zeit is not { } t)
        {
            return "zu unbekannter Zeit";
        }
        var heute = DateTime.Today;
        if (t.Date == heute)
        {
            return "heute um " + t.ToString("HH:mm", De);
        }
        if (t.Date == heute.AddDays(-1))
        {
            return "gestern um " + t.ToString("HH:mm", De);
        }
        return "am " + t.ToString("dd.MM.yyyy", De) + " um " + t.ToString("HH:mm", De);
    }

    public static string ZeitKompakt(DateTime? zeit)
    {
        if (zeit is not { } t)
        {
            return string.Empty;
        }
        return t.Date == DateTime.Today ? t.ToString("HH:mm", De) : t.ToString("dd.MM.", De);
    }

    public static string Uhrzeit(DateTime zeit) => zeit.ToString("HH:mm:ss", De);

    public static string Anzahl(int n, string einzahl, string mehrzahl) =>
        n.ToString("N0", De) + " " + (n == 1 ? einzahl : mehrzahl);

    public static string Groesse(long bytes)
    {
        if (bytes < 1024)
        {
            return bytes.ToString(De) + " B";
        }
        if (bytes < 1024 * 1024)
        {
            return (bytes / 1024.0).ToString("0.#", De) + " KB";
        }
        return (bytes / (1024.0 * 1024.0)).ToString("0.#", De) + " MB";
    }

    public static string Zahl(double wert, string format = "0.00") => wert.ToString(format, De);

    public static string Sichtbar(string text, int max)
    {
        ArgumentNullException.ThrowIfNull(text);
        var sb = new StringBuilder(Math.Min(text.Length, max + 8));
        foreach (var c in text.Length > max ? text[..max] : text)
        {
            if (CharUnicodeInfo.GetUnicodeCategory(c) is UnicodeCategory.Control or UnicodeCategory.Format
                or UnicodeCategory.Surrogate or UnicodeCategory.LineSeparator or UnicodeCategory.ParagraphSeparator
                or UnicodeCategory.PrivateUse or UnicodeCategory.OtherNotAssigned)
            {
                sb.Append("\\u").Append(((int)c).ToString("X4", CultureInfo.InvariantCulture));
            }
            else
            {
                sb.Append(c);
            }
        }
        if (text.Length > max)
        {
            sb.Append("… (").Append(text.Length.ToString(CultureInfo.InvariantCulture)).Append(" Zeichen)");
        }
        return sb.ToString();
    }
}
