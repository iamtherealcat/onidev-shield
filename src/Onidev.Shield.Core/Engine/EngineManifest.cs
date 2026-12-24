using System.Reflection;
using System.Security.Cryptography;

namespace Onidev.Shield.Core.Engine;

public sealed class EngineManifest
{
    public const string RessourcenName = "Onidev.Shield.EngineManifest";

    public static IReadOnlyList<string> DatenOrdnerNamen { get; } = ["Berichte", "Quarantaene"];

    private const int MaxTiefe = 32;

    private readonly Dictionary<string, string> _eintraege;

    private EngineManifest(Dictionary<string, string> eintraege)
    {
        _eintraege = eintraege;
    }

    public IReadOnlyDictionary<string, string> Eintraege => _eintraege;

    public bool IstLeer => _eintraege.Count == 0;

    public string LaengsterEintrag => _eintraege.Keys.OrderByDescending(k => k.Length).ThenBy(k => k, StringComparer.Ordinal).FirstOrDefault() ?? string.Empty;

    public static EngineManifest Parse(string? text)
    {
        var eintraege = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        foreach (var roh in (text ?? string.Empty).Split('\n'))
        {
            var zeile = roh.Trim();
            var trenner = zeile.IndexOf(' ', StringComparison.Ordinal);
            if (zeile.Length == 0 || zeile.StartsWith('#') || trenner <= 0)
            {
                continue;
            }
            var hash = zeile[..trenner].Trim().ToLowerInvariant();
            var pfad = Normalisieren(zeile[trenner..].Trim());
            if (hash.Length == 64 && pfad.Length > 0)
            {
                eintraege[pfad] = hash;
            }
        }
        return new EngineManifest(eintraege);
    }

    public static EngineManifest AusRessource(Assembly assembly)
    {
        ArgumentNullException.ThrowIfNull(assembly);
        using var strom = assembly.GetManifestResourceStream(RessourcenName);
        if (strom is null)
        {
            return new EngineManifest(new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase));
        }
        using var leser = new StreamReader(strom);
        return Parse(leser.ReadToEnd());
    }

    public string? Pruefen(string engineOrdner)
    {
        using var pruefung = PruefenUndSperren(engineOrdner);
        return pruefung.Fehler;
    }

    public ManifestPruefung PruefenUndSperren(string engineOrdner, string? skriptPfad = null)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(engineOrdner);
        var ordner = Path.TrimEndingDirectorySeparator(Path.GetFullPath(engineOrdner));
        if (IstLeer)
        {
            return ManifestPruefung.Abgelehnt(ordner, "Dieser Build enthält kein Engine-Manifest. Die Engine-Dateien können nicht geprüft werden.");
        }
        if (!Directory.Exists(ordner))
        {
            return ManifestPruefung.Abgelehnt(ordner, "Der Engine-Ordner fehlt: " + ordner);
        }
        if (IstVerknuepfung(ordner))
        {
            return ManifestPruefung.Abgelehnt(ordner,
                "Der Engine-Ordner ist eine Verknüpfung (Junction oder symbolischer Link). Aus Sicherheitsgründen wird die Engine nicht gestartet: " + ordner);
        }
        if (skriptPfad is not null && !LiegtIn(Path.GetFullPath(skriptPfad), ordner))
        {
            return ManifestPruefung.Abgelehnt(ordner, "Das Engine-Skript liegt nicht im geprüften Engine-Ordner: " + skriptPfad);
        }

        var probleme = new List<string>();
        var daten = new List<string>();
        var sperren = new List<FileStream>(_eintraege.Count);
        var behalten = false;
        try
        {
            foreach (var (pfad, erwartet) in _eintraege)
            {
                var datei = Path.GetFullPath(Path.Combine(ordner, pfad));
                if (!LiegtIn(datei, ordner))
                {
                    probleme.Add("ungültiger Manifest-Eintrag: " + pfad);
                    continue;
                }
                FileStream strom;
                try
                {
                    strom = new FileStream(datei, FileMode.Open, FileAccess.Read, FileShare.Read, 1, FileOptions.SequentialScan);
                }
                catch (Exception ex) when (ex is FileNotFoundException or DirectoryNotFoundException)
                {
                    probleme.Add("fehlt: " + pfad);
                    continue;
                }
                catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
                {
                    probleme.Add($"nicht lesbar: {pfad} ({ex.Message})");
                    continue;
                }
                sperren.Add(strom);
                string ist;
                try
                {
                    ist = Convert.ToHexStringLower(SHA256.HashData(strom));
                }
                catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
                {
                    probleme.Add($"nicht lesbar: {pfad} ({ex.Message})");
                    continue;
                }
                if (!string.Equals(ist, erwartet, StringComparison.OrdinalIgnoreCase))
                {
                    probleme.Add("verändert: " + pfad);
                }
            }

            try
            {
                Durchsuchen(ordner, ordner, 0, probleme, daten);
            }
            catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or System.Security.SecurityException)
            {
                probleme.Add("Ordner nicht vollständig lesbar: " + ex.Message);
            }

            if (probleme.Count > 0)
            {
                return new ManifestPruefung(ordner, FehlerText(probleme, daten), null, daten, probleme, null);
            }
            behalten = true;
            return new ManifestPruefung(ordner, null, daten.Count > 0 ? DatenHinweis(ordner, daten) : null, daten, probleme, sperren);
        }
        finally
        {
            if (!behalten)
            {
                foreach (var s in sperren)
                {
                    s.Dispose();
                }
            }
        }
    }

    public static string HashBerechnen(string datei)
    {
        using var strom = new FileStream(datei, FileMode.Open, FileAccess.Read, FileShare.Read, 81920, FileOptions.SequentialScan);
        return Convert.ToHexStringLower(SHA256.HashData(strom));
    }

    private void Durchsuchen(string wurzel, string ordner, int tiefe, List<string> probleme, List<string> daten)
    {
        if (tiefe > MaxTiefe)
        {
            probleme.Add("zu tief verschachtelt: " + Normalisieren(Path.GetRelativePath(wurzel, ordner)));
            return;
        }
        var optionen = new EnumerationOptions
        {
            RecurseSubdirectories = false,
            AttributesToSkip = 0,
            IgnoreInaccessible = false,
            ReturnSpecialDirectories = false,
        };
        foreach (var eintrag in new DirectoryInfo(ordner).EnumerateFileSystemInfos("*", optionen))
        {
            var relativ = Normalisieren(Path.GetRelativePath(wurzel, eintrag.FullName));
            if ((eintrag.Attributes & FileAttributes.ReparsePoint) != 0)
            {
                probleme.Add("Verknüpfung (nicht erlaubt): " + relativ);
                continue;
            }
            if (eintrag is DirectoryInfo)
            {
                Durchsuchen(wurzel, eintrag.FullName, tiefe + 1, probleme, daten);
                continue;
            }
            if (_eintraege.ContainsKey(relativ))
            {
                continue;
            }
            if (IstDatenPfad(relativ))
            {
                daten.Add(relativ);
            }
            else
            {
                probleme.Add("unbekannte Datei: " + relativ);
            }
        }
    }

    internal static bool IstDatenPfad(string relativ)
    {
        var trenner = relativ.IndexOf('\\', StringComparison.Ordinal);
        if (trenner <= 0 || trenner == relativ.Length - 1)
        {
            return false;
        }
        var erster = relativ[..trenner];
        return DatenOrdnerNamen.Any(n => string.Equals(n, erster, StringComparison.OrdinalIgnoreCase));
    }

    private static string FehlerText(List<string> probleme, List<string> daten)
    {
        var liste = string.Join(Environment.NewLine, probleme.Take(8).Select(p => "• " + p));
        if (probleme.Count > 8)
        {
            liste += Environment.NewLine + $"• … {probleme.Count - 8} weitere";
        }
        var text = "Die Engine-Dateien stimmen nicht mit diesem Build überein. Aus Sicherheitsgründen wird die Engine nicht gestartet."
                   + Environment.NewLine + liste + Environment.NewLine;
        if (daten.Count > 0)
        {
            text += "Achtung: Im Engine-Ordner liegen außerdem Daten (" + DatenZusammenfassung(daten)
                    + "), z.B. Quarantäne-Sicherungen. Diese Ordner vor einer Neuinstallation sichern, sonst gehen sie verloren."
                    + Environment.NewLine;
        }
        return text + "Bitte die Anwendung neu installieren (bei Admin-Nutzung nach C:\\Program Files).";
    }

    private static string DatenHinweis(string ordner, List<string> daten) =>
        "Im Engine-Ordner liegen Daten eines früheren Engine-Laufs ohne eigenen Datenordner (z.B. über Start-Waechter.cmd): "
        + DatenZusammenfassung(daten) + ". Die Programmdateien der Engine sind unverändert, die Engine startet normal. "
        + "Eine Neuinstallation ist nicht nötig; sie könnte diese Daten (auch Quarantäne-Sicherungen) löschen. "
        + "Bitte die Ordner bei Gelegenheit sichern und aus dem Engine-Ordner verschieben: " + ordner;

    private static string DatenZusammenfassung(List<string> daten) =>
        string.Join(", ", daten
            .GroupBy(d => d[..d.IndexOf('\\', StringComparison.Ordinal)], StringComparer.OrdinalIgnoreCase)
            .Select(g => $"{g.Key}\\ ({g.Count()} {(g.Count() == 1 ? "Datei" : "Dateien")})"));

    private static bool IstVerknuepfung(string pfad)
    {
        try
        {
            return (File.GetAttributes(pfad) & FileAttributes.ReparsePoint) != 0;
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
            return true;
        }
    }

    private static bool LiegtIn(string pfad, string ordner) =>
        pfad.Length > ordner.Length + 1
        && pfad.StartsWith(ordner, StringComparison.OrdinalIgnoreCase)
        && pfad[ordner.Length] == Path.DirectorySeparatorChar;

    private static string Normalisieren(string pfad)
    {
        var p = pfad.Replace('/', '\\').Trim().TrimStart('\\');
        if (p.StartsWith(EngineLocator.EngineOrdner + "\\", StringComparison.OrdinalIgnoreCase))
        {
            p = p[(EngineLocator.EngineOrdner.Length + 1)..];
        }
        return p;
    }
}

public sealed class ManifestPruefung : IDisposable
{
    private List<FileStream>? _sperren;

    internal ManifestPruefung(string engineOrdner, string? fehler, string? hinweis, IReadOnlyList<string> datenDateien,
        IReadOnlyList<string> probleme, List<FileStream>? sperren)
    {
        EngineOrdner = engineOrdner;
        Fehler = fehler;
        Hinweis = hinweis;
        DatenDateien = datenDateien;
        Probleme = probleme;
        _sperren = sperren;
    }

    internal static ManifestPruefung Abgelehnt(string ordner, string fehler) => new(ordner, fehler, null, [], [fehler], null);

    public string EngineOrdner { get; }

    public string? Fehler { get; }

    public bool StartErlaubt => Fehler is null;

    public string? Hinweis { get; }

    public IReadOnlyList<string> DatenDateien { get; }

    public IReadOnlyList<string> Probleme { get; }

    public int AnzahlGesperrt => Volatile.Read(ref _sperren)?.Count ?? 0;

    public void Dispose()
    {
        var sperren = Interlocked.Exchange(ref _sperren, null);
        if (sperren is null)
        {
            return;
        }
        foreach (var s in sperren)
        {
            s.Dispose();
        }
    }
}
