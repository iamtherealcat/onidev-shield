using System.Text;
using System.Text.Json.Nodes;
using Microsoft.Win32.SafeHandles;

namespace Onidev.Shield.Assistent.Werkzeuge;

internal static class TextAusschnitt
{
    public const int MaxTextBytes = 8 * 1024;
    internal const long MaxUeberspringen = 50_000_000;
    private const int ProbeBytes = 8 * 1024;

    private static readonly string[] BinaerEndungen =
    [
        ".exe", ".dll", ".sys", ".scr", ".ocx", ".cpl", ".drv", ".efi", ".msi", ".msp", ".cab", ".zip", ".7z", ".rar",
        ".lnk", ".jar", ".class", ".pyc", ".png", ".jpg", ".jpeg", ".gif", ".bmp", ".ico", ".pdf", ".com", ".mui", ".node",
    ];

    public static string? EndungPruefen(string pfad)
    {
        var endung = Path.GetExtension(pfad);
        foreach (var e in BinaerEndungen)
        {
            if (string.Equals(endung, e, StringComparison.OrdinalIgnoreCase))
            {
                return $"Binärdateien werden nicht gelesen (Endung {e}). Für Binärdateien gibt es datei_pruefen.";
            }
        }
        return null;
    }

    public static JsonObject Lesen(SafeFileHandle datei, string pfad, long abZeile, CancellationToken abbruch)
    {
        var laenge = RandomAccess.GetLength(datei);
        var probe = new byte[(int)Math.Min(ProbeBytes, laenge)];
        var probeLaenge = 0;
        while (probeLaenge < probe.Length)
        {
            var n = RandomAccess.Read(datei, probe.AsSpan(probeLaenge), probeLaenge);
            if (n <= 0)
            {
                break;
            }
            probeLaenge += n;
        }
        var kopf = probe.AsSpan(0, probeLaenge);
        var (kodierung, kodierungName, bomLaenge) = KodierungErkennen(kopf);
        if (bomLaenge == 0 || kodierungName.StartsWith("UTF-8", StringComparison.Ordinal))
        {
            if (kopf.Length >= 2 && kopf[0] == (byte)'M' && kopf[1] == (byte)'Z')
            {
                throw new InvalidDataException("Die Datei ist ein Programm (MZ-Kopf) und wird nicht als Text gelesen. Nutze datei_pruefen.");
            }
            if (kopf.Contains((byte)0))
            {
                throw new InvalidDataException("Die Datei enthält NUL-Bytes (Binärdaten) und wird nicht als Text gelesen.");
            }
        }
        var probeText = kodierung.GetString(kopf[bomLaenge..]);
        if (SteuerzeichenAnteil(probeText) > 0.05)
        {
            throw new InvalidDataException("Die Datei sieht nach Binärdaten aus und wird nicht als Text gelesen.");
        }

        var decoder = kodierung.GetDecoder();
        var bytes = new byte[64 * 1024];
        var zeichen = new char[kodierung.GetMaxCharCount(bytes.Length) + 2];
        long position = bomLaenge;
        long zeile = 1;
        long uebersprungen = 0;
        var text = new StringBuilder();
        var textBytes = 0;
        var gekuerzt = false;
        var fertig = false;
        while (!fertig)
        {
            abbruch.ThrowIfCancellationRequested();
            var n = RandomAccess.Read(datei, bytes, position);
            var ende = n <= 0;
            position += Math.Max(n, 0);
            var anzahl = decoder.GetChars(bytes, 0, Math.Max(n, 0), zeichen, 0, flush: ende);
            for (var i = 0; i < anzahl; i++)
            {
                var c = zeichen[i];
                if (zeile < abZeile)
                {
                    if (c == '\n')
                    {
                        zeile++;
                    }
                    if (++uebersprungen > MaxUeberspringen)
                    {
                        throw new InvalidDataException("Die gewünschte Zeile liegt zu weit hinten in der Datei.");
                    }
                    continue;
                }
                var groesse = c < 0x80 ? 1 : c < 0x800 ? 2 : char.IsSurrogate(c) ? 2 : 3;
                if (textBytes + groesse > MaxTextBytes)
                {
                    gekuerzt = true;
                    fertig = true;
                    break;
                }
                text.Append(c);
                textBytes += groesse;
            }
            if (ende)
            {
                break;
            }
        }
        if (zeile < abZeile)
        {
            throw new InvalidDataException($"Die Datei endet vor Zeile {abZeile}.");
        }
        if (text.Length > 0 && char.IsHighSurrogate(text[^1]))
        {
            text.Length--;
        }
        var ausschnitt = text.ToString();
        var umbrueche = ausschnitt.Count(c => c == '\n');
        var bisZeile = abZeile + umbrueche - (ausschnitt.EndsWith('\n') ? 1 : 0);
        return new JsonObject
        {
            ["pfad"] = pfad,
            ["kodierung"] = kodierungName,
            ["abZeile"] = abZeile,
            ["bisZeile"] = Math.Max(abZeile, bisZeile),
            ["gekuerztAmEnde"] = gekuerzt,
            ["unsichtbareZeichen"] = UnsichtbareZeichen.Zaehlen(ausschnitt),
            ["text"] = ausschnitt,
        };
    }

    private static (Encoding Kodierung, string Name, int BomLaenge) KodierungErkennen(ReadOnlySpan<byte> kopf)
    {
        if (kopf.Length >= 3 && kopf[0] == 0xEF && kopf[1] == 0xBB && kopf[2] == 0xBF)
        {
            return (new UTF8Encoding(false, false), "UTF-8 (BOM)", 3);
        }
        if (kopf.Length >= 2 && kopf[0] == 0xFF && kopf[1] == 0xFE)
        {
            return (new UnicodeEncoding(bigEndian: false, byteOrderMark: false, throwOnInvalidBytes: false), "UTF-16 LE", 2);
        }
        if (kopf.Length >= 2 && kopf[0] == 0xFE && kopf[1] == 0xFF)
        {
            return (new UnicodeEncoding(bigEndian: true, byteOrderMark: false, throwOnInvalidBytes: false), "UTF-16 BE", 2);
        }
        if (IstGueltigesUtf8(kopf))
        {
            return (new UTF8Encoding(false, false), "UTF-8", 0);
        }
        var ansi = CodePagesEncodingProvider.Instance.GetEncoding(1252);
        return ansi is not null ? (ansi, "Windows-1252", 0) : (Encoding.Latin1, "Latin-1", 0);
    }

    private static bool IstGueltigesUtf8(ReadOnlySpan<byte> kopf)
    {
        var decoder = new UTF8Encoding(false, throwOnInvalidBytes: true).GetDecoder();
        try
        {
            decoder.GetCharCount(kopf, flush: false);
            return true;
        }
        catch (DecoderFallbackException)
        {
            return false;
        }
    }

    private static double SteuerzeichenAnteil(string text)
    {
        if (text.Length == 0)
        {
            return 0;
        }
        var steuer = 0;
        foreach (var c in text)
        {
            if ((c < 0x20 && c is not ('\t' or '\n' or '\r' or '\f')) || c == 0x7F)
            {
                steuer++;
            }
        }
        return (double)steuer / text.Length;
    }
}
