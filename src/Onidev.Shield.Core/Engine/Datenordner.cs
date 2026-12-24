using System.Text.RegularExpressions;

namespace Onidev.Shield.Core.Engine;

public static class ErsatzDatenOrdner
{
    public const string Kennung = "Dieser Lauf nutzt den geschuetzten Ersatzordner ";

    private const string StandardEndung = @"\ONIDEV\Shield";

    private static readonly Regex Form = new(@"^ONIDEV-[0-9a-f]{16}\\Shield\z",
        RegexOptions.IgnoreCase | RegexOptions.CultureInvariant, TimeSpan.FromSeconds(1));

    public static string? Basis(string? standardOrdner)
    {
        if (string.IsNullOrWhiteSpace(standardOrdner))
        {
            return null;
        }
        var s = Path.TrimEndingDirectorySeparator(standardOrdner.Trim());
        return s.Length > StandardEndung.Length && s.EndsWith(StandardEndung, StringComparison.OrdinalIgnoreCase)
            ? s[..^StandardEndung.Length]
            : null;
    }

    public static bool IstErsatz(string? pfad, string? standardOrdner)
    {
        if (string.IsNullOrEmpty(pfad) || Basis(standardOrdner) is not { } basis)
        {
            return false;
        }
        var kopf = basis + @"\";
        return pfad.Length > kopf.Length && pfad.StartsWith(kopf, StringComparison.OrdinalIgnoreCase) && Form.IsMatch(pfad[kopf.Length..]);
    }

    public static bool Erwaehnt(string? text) => text is not null && text.Contains(Kennung, StringComparison.Ordinal);

    public static string? AusMeldung(string? text, string? standardOrdner)
    {
        if (text is null || !Erwaehnt(text))
        {
            return null;
        }
        var rest = text[(text.LastIndexOf(Kennung, StringComparison.Ordinal) + Kennung.Length)..].Trim();
        if (rest.EndsWith('.'))
        {
            rest = rest[..^1];
        }
        return IstErsatz(rest, standardOrdner) ? rest : null;
    }
}

public sealed class DatenOrdnerStand
{
    public const string NochNichtGeprueft = "Die Engine hat den Datenordner in dieser Sitzung noch nicht geprüft.";

    private readonly object _sperre = new();
    private readonly bool _pruefungNoetig;
    private string? _aktuell;
    private string? _grund;

    public DatenOrdnerStand(string standardOrdner, bool pruefungNoetig)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(standardOrdner);
        Standard = Path.TrimEndingDirectorySeparator(Path.GetFullPath(standardOrdner));
        _pruefungNoetig = pruefungNoetig;
        _aktuell = pruefungNoetig ? null : Standard;
        _grund = pruefungNoetig ? NochNichtGeprueft : null;
    }

    public string Standard { get; }

    public bool PruefungNoetig => _pruefungNoetig;

    public string? Aktuell
    {
        get
        {
            lock (_sperre)
            {
                return _aktuell;
            }
        }
    }

    public string? Ersatz
    {
        get
        {
            lock (_sperre)
            {
                return _aktuell is { } a && !string.Equals(a, Standard, StringComparison.OrdinalIgnoreCase) ? a : null;
            }
        }
    }

    public string? Grund
    {
        get
        {
            lock (_sperre)
            {
                return _grund;
            }
        }
    }

    public string? BerichteOrdner => Aktuell is { } a ? Path.Combine(a, "Berichte") : null;

    public bool Uebernehmen(EngineErgebnis ergebnis)
    {
        ArgumentNullException.ThrowIfNull(ergebnis);
        if (!_pruefungNoetig || ergebnis.Start is null)
        {
            return false;
        }
        string? aktuell;
        string? grund = null;
        if (ergebnis.ErsatzDatenOrdner is { } ersatz && ErsatzDatenOrdner.IstErsatz(ersatz, Standard))
        {
            aktuell = ersatz;
        }
        else if (ergebnis.ErsatzOrdnerGemeldet)
        {
            aktuell = null;
            grund = "Die Engine meldet einen Ersatzordner, den die App nicht als geschützten Ordner unter "
                    + (ErsatzDatenOrdner.Basis(Standard) ?? Standard) + " erkennt.";
        }
        else
        {
            aktuell = Standard;
        }
        lock (_sperre)
        {
            var geaendert = !string.Equals(_aktuell, aktuell, StringComparison.Ordinal) || !string.Equals(_grund, grund, StringComparison.Ordinal);
            _aktuell = aktuell;
            _grund = grund;
            return geaendert;
        }
    }

    public string? BerichtAblehnen(string? berichtPfad)
    {
        if (!_pruefungNoetig || string.IsNullOrWhiteSpace(berichtPfad))
        {
            return null;
        }
        if (BerichteOrdner is not { } ordner)
        {
            return (Grund ?? NochNichtGeprueft) + " Starte einen neuen Scan und wiederhole die Aktion danach.";
        }
        string? eltern;
        try
        {
            eltern = Path.GetDirectoryName(Path.GetFullPath(berichtPfad));
        }
        catch (Exception ex) when (ex is ArgumentException or NotSupportedException or PathTooLongException)
        {
            return "Der Pfad des Berichts ist ungültig: " + ex.Message;
        }
        return eltern is not null && string.Equals(Path.TrimEndingDirectorySeparator(eltern), ordner, StringComparison.OrdinalIgnoreCase)
            ? null
            : $"Der Bericht stammt nicht aus dem geprüften Datenordner ({ordner}). Starte einen neuen Scan und wiederhole die Aktion danach.";
    }
}
