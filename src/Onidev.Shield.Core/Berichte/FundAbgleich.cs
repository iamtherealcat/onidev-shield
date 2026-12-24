using Onidev.Shield.Core.Engine;
using Onidev.Shield.Core.Modelle;

namespace Onidev.Shield.Core.Berichte;

public sealed class FundAbgleichErgebnis
{
    public IReadOnlyList<Fund> Funde { get; init; } = [];

    public bool AusBericht { get; init; }

    public IReadOnlyList<string> NurImStrom { get; init; } = [];

    public int SchwereGeaendert { get; init; }

    public string? Fehler { get; init; }
}

public static class FundAbgleich
{
    public static async Task<FundAbgleichErgebnis> NachEndeAsync(IEnumerable<Fund> live, EndeEreignis? ende, CancellationToken abbruch = default)
    {
        ArgumentNullException.ThrowIfNull(live);
        var liste = live.ToList();
        if (string.IsNullOrWhiteSpace(ende?.BerichtJson))
        {
            return new FundAbgleichErgebnis { Funde = liste };
        }
        BerichtInhalt bericht;
        try
        {
            bericht = await BerichtVerwaltung.LadenAsync(ende.BerichtJson, abbruch).ConfigureAwait(false);
        }
        catch (InvalidDataException ex)
        {
            return new FundAbgleichErgebnis { Funde = liste, Fehler = ex.Message };
        }
        return MitBericht(liste, bericht);
    }

    public static FundAbgleichErgebnis MitBericht(IEnumerable<Fund> live, BerichtInhalt bericht)
    {
        ArgumentNullException.ThrowIfNull(live);
        ArgumentNullException.ThrowIfNull(bericht);
        var ausBericht = new List<Fund>(bericht.Funde.Count);
        var nachId = new Dictionary<string, Fund>(StringComparer.OrdinalIgnoreCase);
        foreach (var f in bericht.Funde)
        {
            if (string.IsNullOrEmpty(f.Id))
            {
                ausBericht.Add(f);
            }
            else if (nachId.TryAdd(f.Id, f))
            {
                ausBericht.Add(f);
            }
        }

        var nurImStrom = new List<string>();
        var gesehen = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        var geaendert = 0;
        foreach (var f in live)
        {
            if (string.IsNullOrEmpty(f.Id) || !gesehen.Add(f.Id))
            {
                continue;
            }
            if (!nachId.TryGetValue(f.Id, out var b))
            {
                nurImStrom.Add(f.Id);
            }
            else if (b.Schwere != f.Schwere)
            {
                geaendert++;
            }
        }
        return new FundAbgleichErgebnis
        {
            Funde = ausBericht,
            AusBericht = true,
            NurImStrom = nurImStrom,
            SchwereGeaendert = geaendert,
        };
    }
}
