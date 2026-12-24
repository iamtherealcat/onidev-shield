namespace Onidev.Shield.Core.Infrastruktur;

public enum LangerPfadBefund
{
    InOrdnung,
    ZuLang,
    Geraeteform,
}

public static class LangerPfad
{
    public const int MaxLaenge = 260;

    private const string Praefix = @"\\?\";

    public static string Normalform(string pfad)
    {
        ArgumentNullException.ThrowIfNull(pfad);
        if (pfad.Length < Praefix.Length + 3
            || !pfad.StartsWith(Praefix, StringComparison.Ordinal)
            || !char.IsAsciiLetter(pfad[4]) || pfad[5] != ':' || pfad[6] != '\\')
        {
            return pfad;
        }
        var kandidat = pfad[Praefix.Length..];
        return kandidat.Length < MaxLaenge && WindowsLiestGleich(kandidat) ? kandidat : pfad;
    }

    public static LangerPfadBefund Pruefen(string pfad, out int laenge)
    {
        ArgumentNullException.ThrowIfNull(pfad);
        var anzeige = Anzeige(pfad);
        laenge = anzeige.Length;
        if (laenge >= MaxLaenge)
        {
            return LangerPfadBefund.ZuLang;
        }
        return IstGeraeteform(pfad) ? LangerPfadBefund.Geraeteform : LangerPfadBefund.InOrdnung;
    }

    public static string Anzeige(string pfad)
    {
        ArgumentNullException.ThrowIfNull(pfad);
        return pfad.Length >= Praefix.Length + 2 && pfad.StartsWith(Praefix, StringComparison.Ordinal)
               && char.IsAsciiLetter(pfad[4]) && pfad[5] == ':'
            ? pfad[Praefix.Length..]
            : pfad;
    }

    private static bool IstGeraeteform(string pfad) =>
        pfad.StartsWith(Praefix, StringComparison.Ordinal)
        || pfad.StartsWith(@"\\.\", StringComparison.Ordinal)
        || pfad.StartsWith(@"\??\", StringComparison.Ordinal);

    private static bool WindowsLiestGleich(string pfad)
    {
        if (pfad.Contains('/', StringComparison.Ordinal))
        {
            return false;
        }
        var teile = pfad[3..].Split('\\');
        for (var i = 0; i < teile.Length; i++)
        {
            var teil = teile[i];
            if (teil.Length == 0)
            {
                if (i == teile.Length - 1)
                {
                    continue;
                }
                return false;
            }
            if (teil[^1] is '.' or ' ' or '\u0085' or '\u00A0')
            {
                return false;
            }
            foreach (var c in teil)
            {
                if (char.IsControl(c))
                {
                    return false;
                }
            }
        }
        try
        {
            return string.Equals(Path.GetFullPath(pfad), pfad, StringComparison.Ordinal);
        }
        catch (Exception ex) when (ex is ArgumentException or NotSupportedException or IOException)
        {
            return false;
        }
    }
}
