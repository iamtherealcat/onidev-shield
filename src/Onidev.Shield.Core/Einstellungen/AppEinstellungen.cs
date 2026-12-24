namespace Onidev.Shield.Core.Einstellungen;

public sealed class AppEinstellungen
{
    public const int AktuelleVersion = 1;
    public const int TageMinimum = 1;
    public const int TageMaximum = 3650;
    public const int TageStandard = 30;

    public int Version { get; set; } = AktuelleVersion;

    public List<string> ProjektOrdner { get; set; } = [];

    public int ScanTage { get; set; } = TageStandard;

    public bool ScanSchnell { get; set; }

    public bool ScanProjekteEinbeziehen { get; set; } = true;

    public AppEinstellungen Normalisieren()
    {
        Version = AktuelleVersion;
        ScanTage = Math.Clamp(ScanTage, TageMinimum, TageMaximum);
        var gesehen = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        var ordner = new List<string>();
        foreach (var o in ProjektOrdner ?? [])
        {
            var p = o is null ? null : Infrastruktur.PfadPruefung.RandEntfernen(o);
            if (!string.IsNullOrEmpty(p) && !p.Contains('|', StringComparison.Ordinal) && gesehen.Add(p))
            {
                ordner.Add(p);
            }
        }
        ProjektOrdner = ordner;
        return this;
    }

    public AppEinstellungen Kopie() => new()
    {
        Version = Version,
        ProjektOrdner = [.. ProjektOrdner],
        ScanTage = ScanTage,
        ScanSchnell = ScanSchnell,
        ScanProjekteEinbeziehen = ScanProjekteEinbeziehen,
    };
}
