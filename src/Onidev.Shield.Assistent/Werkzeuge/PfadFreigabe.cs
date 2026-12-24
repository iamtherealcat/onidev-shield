using Onidev.Shield.Assistent.Sicherheit;

namespace Onidev.Shield.Assistent.Werkzeuge;

internal static class PfadText
{
    public const int MaxLaenge = 2048;

    private static readonly string[] GeraeteNamen =
    [
        "CON", "PRN", "AUX", "NUL", "CONIN$", "CONOUT$", "CLOCK$",
        "COM0", "COM1", "COM2", "COM3", "COM4", "COM5", "COM6", "COM7", "COM8", "COM9", "COM¹", "COM²", "COM³",
        "LPT0", "LPT1", "LPT2", "LPT3", "LPT4", "LPT5", "LPT6", "LPT7", "LPT8", "LPT9", "LPT¹", "LPT²", "LPT³",
    ];

    public static string RandEntfernen(string? roh)
    {
        if (string.IsNullOrEmpty(roh))
        {
            return "";
        }
        var anfang = 0;
        var ende = roh.Length;
        while (anfang < ende && roh[anfang] is ' ' or '\t' or '\r' or '\n' or '"')
        {
            anfang++;
        }
        while (ende > anfang && roh[ende - 1] is ' ' or '\t' or '\r' or '\n' or '"')
        {
            ende--;
        }
        return roh[anfang..ende];
    }

    public static bool Kanonisch(string? roh, out string kanonisch, out string? fehler)
    {
        kanonisch = "";
        fehler = null;
        var s = RandEntfernen(roh);
        if (s.Length == 0)
        {
            fehler = "Kein Pfad angegeben.";
            return false;
        }
        if (s.Length > MaxLaenge)
        {
            fehler = "Der Pfad ist zu lang.";
            return false;
        }
        if (NetzwerkPfade.IstGeraetePfad(s))
        {
            fehler = NetzwerkPfade.GeraeteMeldung;
            return false;
        }
        foreach (var c in s)
        {
            if (c < 0x20 || c == 0x7F)
            {
                fehler = "Der Pfad enthält Steuerzeichen.";
                return false;
            }
        }
        if (s.Length < 3 || !char.IsAsciiLetter(s[0]) || s[1] != ':' || s[2] is not ('\\' or '/'))
        {
            fehler = @"Kein vollständiger lokaler Pfad. Erwartet wird zum Beispiel C:\Ordner\Datei.exe.";
            return false;
        }
        var rest = s[3..];
        if (rest.Contains(':', StringComparison.Ordinal))
        {
            fehler = "Alternative Datenströme (Doppelpunkt im Namen) werden nicht geprüft.";
            return false;
        }
        if (rest.AsSpan().IndexOfAny("*?<>|\"") >= 0)
        {
            fehler = "Ungültiges Zeichen im Pfad.";
            return false;
        }
        var teile = rest.Split(['\\', '/'], StringSplitOptions.RemoveEmptyEntries);
        foreach (var teil in teile)
        {
            if (teil is "." or "..")
            {
                fehler = "Der Pfad darf keine Teile „.“ oder „..“ enthalten.";
                return false;
            }
            if (teil.EndsWith('.') || teil.EndsWith(' '))
            {
                fehler = "Namen mit Punkt oder Leerzeichen am Ende werden nicht geprüft.";
                return false;
            }
            if (IstGeraeteName(teil))
            {
                fehler = NetzwerkPfade.GeraeteMeldung;
                return false;
            }
        }
        kanonisch = char.ToUpperInvariant(s[0]) + @":\" + string.Join('\\', teile);
        return true;
    }

    public static string[] Teile(string kanonisch) =>
        kanonisch.Length <= 3 ? [] : kanonisch[3..].Split('\\');

    public static bool HatGeraeteNamen(string text)
    {
        ArgumentNullException.ThrowIfNull(text);
        foreach (var teil in text.Split(['\\', '/'], StringSplitOptions.RemoveEmptyEntries))
        {
            if (IstGeraeteName(teil))
            {
                return true;
            }
        }
        return false;
    }

    private static bool IstGeraeteName(string teil)
    {
        var punkt = teil.IndexOf('.', StringComparison.Ordinal);
        var basis = (punkt >= 0 ? teil[..punkt] : teil).TrimEnd(' ');
        foreach (var name in GeraeteNamen)
        {
            if (string.Equals(basis, name, StringComparison.OrdinalIgnoreCase))
            {
                return true;
            }
        }
        return false;
    }
}

internal sealed class PfadFreigabe
{
    public const string NichtFreigegeben =
        "Pfad nicht freigegeben. Erlaubt sind nur Orte von Funden im neuesten Scan- oder KomplettScan-Bericht und Einträge der Quarantäne-Liste.";

    private readonly Dictionary<string, string> _erlaubt = new(StringComparer.OrdinalIgnoreCase);

    public PfadFreigabe(IEnumerable<string?> orte)
    {
        ArgumentNullException.ThrowIfNull(orte);
        Hinzufuegen(orte);
    }

    public int Anzahl => _erlaubt.Count;

    public void Hinzufuegen(IEnumerable<string?> orte)
    {
        ArgumentNullException.ThrowIfNull(orte);
        var neu = new List<string>();
        foreach (var ort in orte)
        {
            if (PfadText.Kanonisch(ort, out var k, out _) && _erlaubt.TryAdd(k, k))
            {
                neu.Add(k);
            }
        }
        foreach (var k in neu)
        {
            var sichtbar = UnsichtbareZeichen.SichtbarMachen(k);
            if (!string.Equals(sichtbar, k, StringComparison.Ordinal))
            {
                _erlaubt.TryAdd(sichtbar, k);
            }
        }
    }

    public bool Nachschlagen(string kanonischeAnfrage, out string echterPfad)
    {
        if (_erlaubt.TryGetValue(kanonischeAnfrage, out var gefunden))
        {
            echterPfad = gefunden;
            return true;
        }
        echterPfad = "";
        return false;
    }
}
