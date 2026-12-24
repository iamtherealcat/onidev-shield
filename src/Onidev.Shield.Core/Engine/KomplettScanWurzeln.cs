using Onidev.Shield.Core.Infrastruktur;

namespace Onidev.Shield.Core.Engine;

public static class KomplettScanWurzeln
{
    private static readonly EnumerationOptions NurOrdner = new()
    {
        RecurseSubdirectories = false,
        IgnoreInaccessible = true,
        ReturnSpecialDirectories = false,
        AttributesToSkip = 0,
        MatchType = MatchType.Simple,
        MatchCasing = MatchCasing.CaseInsensitive,
    };

    public static IReadOnlyList<string> Standard() => Standard(
        BekannterOrdner(Environment.SpecialFolder.UserProfile),
        BekannterOrdner(Environment.SpecialFolder.MyDocuments),
        BekannterOrdner(Environment.SpecialFolder.LocalApplicationData),
        PfadPruefung.IstNetzwerkpfad);

    internal static IReadOnlyList<string> Standard(string? profil, string? dokumente, string? lokal, Func<string, bool> istNetzwerk)
    {
        ArgumentNullException.ThrowIfNull(istNetzwerk);
        var ergebnis = new List<string>();
        var gesehen = new HashSet<string>(StringComparer.OrdinalIgnoreCase);

        var p = Basis(profil);
        var d = Basis(dokumente);
        var l = Basis(lokal);

        if (p is not null)
        {
            Aufnehmen(Path.Join(p, "source", "repos"));
        }
        if (d is not null && IstLokalerOrdner(d, istNetzwerk))
        {
            foreach (var vs in Unterordner(d, "Visual Studio *"))
            {
                if (vs.StartsWith("Visual Studio ", StringComparison.OrdinalIgnoreCase))
                {
                    Aufnehmen(Path.Join(d, vs, "Projects"));
                }
            }
        }
        if (p is not null)
        {
            Aufnehmen(Path.Join(p, ".nuget", "packages"));
        }
        if (l is not null)
        {
            var visualStudio = Path.Join(l, "Microsoft", "VisualStudio");
            if (IstLokalerOrdner(visualStudio, istNetzwerk))
            {
                foreach (var version in Unterordner(visualStudio, "*"))
                {
                    Aufnehmen(Path.Join(visualStudio, version, "Extensions"));
                }
            }
        }
        if (p is not null)
        {
            Aufnehmen(Path.Join(p, ".vscode", "extensions"));
        }
        return ergebnis;

        void Aufnehmen(string pfad)
        {
            if (!gesehen.Contains(pfad) && IstLokalerOrdner(pfad, istNetzwerk))
            {
                gesehen.Add(pfad);
                ergebnis.Add(pfad);
            }
        }
    }

    private static string? BekannterOrdner(Environment.SpecialFolder ordner)
    {
        var pfad = Environment.GetFolderPath(ordner, Environment.SpecialFolderOption.DoNotVerify);
        return string.IsNullOrWhiteSpace(pfad) ? null : pfad;
    }

    private static string? Basis(string? ordner) =>
        string.IsNullOrWhiteSpace(ordner) || !Path.IsPathFullyQualified(ordner) ? null : Path.TrimEndingDirectorySeparator(ordner);

    private static bool IstLokalerOrdner(string pfad, Func<string, bool> istNetzwerk)
    {
        if (istNetzwerk(pfad))
        {
            return false;
        }
        try
        {
            return Directory.Exists(pfad);
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or ArgumentException or NotSupportedException)
        {
            return false;
        }
    }

    private static List<string> Unterordner(string ordner, string muster)
    {
        try
        {
            var namen = new DirectoryInfo(ordner).EnumerateDirectories(muster, NurOrdner).Select(o => o.Name).ToList();
            namen.Sort(StringComparer.OrdinalIgnoreCase);
            return namen;
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or ArgumentException or NotSupportedException)
        {
            return [];
        }
    }
}
