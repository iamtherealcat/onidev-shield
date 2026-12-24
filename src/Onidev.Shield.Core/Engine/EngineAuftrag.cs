using Onidev.Shield.Core.Modelle;

namespace Onidev.Shield.Core.Engine;

public sealed record EngineAuftrag
{
    public required EngineModus Modus { get; init; }

    public IReadOnlyList<string> ProjektPfade { get; init; } = [];

    public int? Tage { get; init; }

    public bool Schnell { get; init; }

    public bool OhneProjekte { get; init; }

    public bool MitDefender { get; init; }

    public IReadOnlyList<string> Ids { get; init; } = [];

    public string? BerichtPfad { get; init; }

    public bool Bestaetigt { get; init; }

    public static EngineAuftrag Scan(int? tage = null, bool schnell = false, IEnumerable<string>? projektPfade = null) => new()
    {
        Modus = EngineModus.Scan,
        Tage = tage,
        Schnell = schnell,
        ProjektPfade = projektPfade?.ToArray() ?? [],
    };

    public static EngineAuftrag ScanOhneProjekte(int? tage = null, bool schnell = false) => new()
    {
        Modus = EngineModus.Scan,
        Tage = tage,
        Schnell = schnell,
        OhneProjekte = true,
    };

    public static EngineAuftrag ProjektScan(IEnumerable<string> projektPfade) => new()
    {
        Modus = EngineModus.ProjektScan,
        ProjektPfade = projektPfade.ToArray(),
    };

    public static EngineAuftrag KomplettScan(IEnumerable<string> wurzeln, bool mitDefender = false) => new()
    {
        Modus = EngineModus.KomplettScan,
        ProjektPfade = wurzeln.ToArray(),
        MitDefender = mitDefender,
    };

    public static EngineAuftrag Status() => new() { Modus = EngineModus.Status };

    public static EngineAuftrag Vorschau(IEnumerable<string> ids, string? berichtPfad = null) => new()
    {
        Modus = EngineModus.Vorschau,
        Ids = ids.ToArray(),
        BerichtPfad = berichtPfad,
    };

    public static EngineAuftrag Quarantaene(IEnumerable<string> ids, string? berichtPfad = null) => new()
    {
        Modus = EngineModus.Quarantaene,
        Ids = ids.ToArray(),
        BerichtPfad = berichtPfad,
        Bestaetigt = true,
    };

    public static EngineAuftrag QuarantaeneListe() => new() { Modus = EngineModus.QuarantaeneListe };

    public static EngineAuftrag Wiederherstellen(IEnumerable<string> quarantaeneIds) => new()
    {
        Modus = EngineModus.Wiederherstellen,
        Ids = quarantaeneIds.ToArray(),
        Bestaetigt = true,
    };

    public bool IstVeraendernd => Modus is EngineModus.Quarantaene or EngineModus.Wiederherstellen;
}
