using Onidev.Shield.Core.Engine;

namespace Onidev.Shield.Core.Infrastruktur;

public static class InstallationsOrt
{
    public const string Empfehlung = @"C:\Program Files\ONIDEV\Shield";

    public static IReadOnlyList<string> GeschuetzteOrdner() =>
    [
        Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles),
        Environment.GetFolderPath(Environment.SpecialFolder.ProgramFilesX86),
    ];

    public static bool IstGeschuetzt(string appOrdner, IEnumerable<string?> geschuetzt)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(appOrdner);
        ArgumentNullException.ThrowIfNull(geschuetzt);
        string ordner;
        try
        {
            ordner = Path.GetFullPath(LangerPfad.Anzeige(appOrdner));
        }
        catch (Exception ex) when (ex is ArgumentException or NotSupportedException or PathTooLongException)
        {
            return false;
        }
        var mitTrenner = Path.TrimEndingDirectorySeparator(ordner) + Path.DirectorySeparatorChar;
        return geschuetzt.Any(g => !string.IsNullOrWhiteSpace(g)
                                   && Path.IsPathFullyQualified(g)
                                   && mitTrenner.StartsWith(Path.TrimEndingDirectorySeparator(g) + Path.DirectorySeparatorChar,
                                       StringComparison.OrdinalIgnoreCase));
    }

    public static string? AdminWarnung(string appOrdner, IEnumerable<string?> geschuetzt) =>
        IstGeschuetzt(appOrdner, geschuetzt) ? null
            : "Die App läuft mit Administratorrechten aus einem Ordner, den auch normale Programme verändern können ("
              + Anzeige(appOrdner) + $"). Installiere sie für die Nutzung mit Administratorrechten nach {Empfehlung}.";

    public static string? NeustartAblehnen(string appOrdner, IEnumerable<string?> geschuetzt) =>
        IstGeschuetzt(appOrdner, geschuetzt) ? null
            : "Die App liegt in einem Ordner, den auch normale Programme verändern können (" + Anzeige(appOrdner) + "). "
              + "Mit Administratorrechten startet sie von dort nicht, denn ein Schadprogramm könnte ihre Dateien vorher austauschen. "
              + $"Installiere die App nach {Empfehlung} und starte sie von dort, dann kannst du sie als Administrator neu starten.";

    private static string Anzeige(string ordner) => IdPruefung.Anzeigen(LangerPfad.Anzeige(Path.TrimEndingDirectorySeparator(ordner)), 300);
}
