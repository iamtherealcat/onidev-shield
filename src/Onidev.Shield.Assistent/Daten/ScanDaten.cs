using System.Text.Json;
using Onidev.Shield.Core.Engine;
using Onidev.Shield.Core.Modelle;

namespace Onidev.Shield.Assistent.Daten;

public delegate Task<EngineErgebnis> EngineAufruf(
    EngineAuftrag auftrag,
    Action<IReadOnlyList<EngineEreignis>>? beiStapel,
    CancellationToken abbruch);

internal enum BerichtArt
{
    Scan,
    KomplettScan,
}

internal sealed class BerichtDaten
{
    public required string DateiName { get; init; }

    public DateTime? Zeit { get; init; }

    public string? Modus { get; init; }

    public bool IstDemo { get; init; }

    public required IReadOnlyList<Fund> Funde { get; init; }

    public required IReadOnlyDictionary<string, JsonElement> RohFunde { get; init; }

    public string? Hinweis { get; init; }

    public SchwereZaehlung Zaehlung => SchwereZaehlung.Aus(Funde);
}

internal sealed class BerichtStand
{
    public BerichtDaten? Scan { get; init; }

    public BerichtDaten? KomplettScan { get; init; }

    public string? Lesefehler { get; init; }

    public BerichtDaten? Von(BerichtArt art) => art == BerichtArt.KomplettScan ? KomplettScan : Scan;
}

internal sealed class StatusDaten
{
    public bool Verfuegbar { get; init; }

    public string? Fehler { get; init; }

    public bool? IstAdmin { get; init; }

    public DefenderStatus? Defender { get; init; }

    public DateTime? LetzterScan { get; init; }

    public SchwereZaehlung? LetzterScanFunde { get; init; }

    public int? QuarantaeneAnzahl { get; init; }

    public string? EngineVersion { get; init; }

    public DateTime? LetzterKomplettScan { get; init; }

    public SchwereZaehlung? LetzterKomplettScanFunde { get; init; }

    public static StatusDaten NichtVerfuegbar(string fehler) => new() { Verfuegbar = false, Fehler = fehler };
}

internal sealed record QuarantaeneEintrag(
    string? QuarantaeneId,
    string? FundId,
    string? Titel,
    string? Aktion,
    string? Ort,
    DateTime? Zeitpunkt,
    bool? Wiederherstellbar);

internal sealed class QuarantaeneDaten
{
    public bool Verfuegbar { get; init; }

    public string? Fehler { get; init; }

    public IReadOnlyList<QuarantaeneEintrag> Eintraege { get; init; } = [];

    public static QuarantaeneDaten NichtVerfuegbar(string fehler) => new() { Verfuegbar = false, Fehler = fehler };
}

internal interface IScanDatenQuelle
{
    Task<BerichtStand> BerichteLadenAsync(CancellationToken abbruch);

    Task<StatusDaten> StatusLadenAsync(CancellationToken abbruch);

    Task<QuarantaeneDaten> QuarantaeneLadenAsync(CancellationToken abbruch);
}
