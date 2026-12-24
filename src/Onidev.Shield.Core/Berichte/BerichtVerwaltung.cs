using System.Globalization;
using System.Text.Json;
using Onidev.Shield.Core.Engine;
using Onidev.Shield.Core.Infrastruktur;
using Onidev.Shield.Core.Modelle;

namespace Onidev.Shield.Core.Berichte;

public sealed record BerichtEintrag(string Name, DateTime Zeitpunkt, string? HtmlPfad, string? JsonPfad, long GroesseBytes);

public sealed class BerichtInhalt
{
    public string? Pfad { get; init; }

    public DateTime? Zeit { get; init; }

    public string? Modus { get; init; }

    public bool IstDemo { get; init; }

    public IReadOnlyList<Fund> Funde { get; init; } = [];

    public SchwereZaehlung Zaehlung => SchwereZaehlung.Aus(Funde);

    public ScanVollstaendigkeit Vollstaendigkeit { get; init; } = ScanVollstaendigkeit.Vollstaendig;
}

public static class BerichtVerwaltung
{
    public const string NamensPraefix = "Bericht_";
    public const string ZeitFormat = "yyyyMMdd_HHmmss";

    public static IReadOnlyList<BerichtEintrag> Auflisten(string berichteOrdner)
    {
        if (string.IsNullOrWhiteSpace(berichteOrdner) || PfadPruefung.IstNetzwerkpfad(berichteOrdner) || !Directory.Exists(berichteOrdner))
        {
            return [];
        }

        var gruppen = new Dictionary<string, (string? Html, string? Json, long Groesse, DateTime Geaendert)>(StringComparer.OrdinalIgnoreCase);
        IEnumerable<string> dateien;
        try
        {
            dateien = Directory.EnumerateFiles(berichteOrdner, NamensPraefix + "*.*", SearchOption.TopDirectoryOnly).ToList();
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
            return [];
        }

        foreach (var datei in dateien)
        {
            var endung = Path.GetExtension(datei);
            var istHtml = endung.Equals(".html", StringComparison.OrdinalIgnoreCase) || endung.Equals(".htm", StringComparison.OrdinalIgnoreCase);
            var istJson = endung.Equals(".json", StringComparison.OrdinalIgnoreCase);
            if (!istHtml && !istJson)
            {
                continue;
            }
            var basis = Path.GetFileNameWithoutExtension(datei);
            long groesse = 0;
            var geaendert = DateTime.MinValue;
            try
            {
                var info = new FileInfo(datei);
                groesse = info.Length;
                geaendert = info.LastWriteTime;
            }
            catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
            {
            }
            gruppen.TryGetValue(basis, out var g);
            g.Groesse += groesse;
            if (geaendert > g.Geaendert)
            {
                g.Geaendert = geaendert;
            }
            if (istHtml)
            {
                g.Html = datei;
            }
            else
            {
                g.Json = datei;
            }
            gruppen[basis] = g;
        }

        return gruppen
            .Select(kv => new BerichtEintrag(
                kv.Key,
                TryZeitAusName(kv.Key, out var zeit) ? zeit : kv.Value.Geaendert,
                kv.Value.Html,
                kv.Value.Json,
                kv.Value.Groesse))
            .OrderByDescending(b => b.Zeitpunkt)
            .ThenByDescending(b => b.Name, StringComparer.OrdinalIgnoreCase)
            .ToList();
    }

    public static bool TryZeitAusName(string basisName, out DateTime zeit)
    {
        zeit = default;
        if (string.IsNullOrEmpty(basisName) || !basisName.StartsWith(NamensPraefix, StringComparison.OrdinalIgnoreCase))
        {
            return false;
        }
        var rest = basisName.AsSpan(NamensPraefix.Length);
        if (rest.Length < ZeitFormat.Length)
        {
            return false;
        }
        return DateTime.TryParseExact(rest[..ZeitFormat.Length], ZeitFormat, CultureInfo.InvariantCulture, DateTimeStyles.None, out zeit);
    }

    public static Task<BerichtInhalt> LadenAsync(string jsonPfad, CancellationToken abbruch = default) =>
        Task.Run(() => Laden(jsonPfad), abbruch);

    public static BerichtInhalt Laden(string jsonPfad)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(jsonPfad);
        if (PfadPruefung.NetzwerkGrund(jsonPfad) is { } grund)
        {
            throw new InvalidDataException($"Der Bericht wird nicht geöffnet, er liegt im Netzwerk: {grund}.");
        }
        if (PfadPruefung.IstNurOnline(jsonPfad))
        {
            throw new InvalidDataException(
                "Der Bericht wird nicht geöffnet, die Datei liegt nur online (z. B. OneDrive-Platzhalter); schon das Lesen würde sie herunterladen. Starte einen neuen Scan.");
        }
        string json;
        try
        {
            json = File.ReadAllText(jsonPfad);
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
            throw new InvalidDataException($"Der Bericht konnte nicht gelesen werden: {ex.Message}", ex);
        }
        return Parse(json, jsonPfad);
    }

    public static BerichtInhalt Parse(string json, string? pfad = null)
    {
        JsonDocument dokument;
        try
        {
            dokument = JsonDocument.Parse(json, new JsonDocumentOptions
            {
                AllowTrailingCommas = true,
                CommentHandling = JsonCommentHandling.Skip,
                MaxDepth = 128,
            });
        }
        catch (JsonException ex)
        {
            throw new InvalidDataException($"Der Bericht ist kein gültiges JSON: {ex.Message}", ex);
        }

        using (dokument)
        {
            var wurzel = dokument.RootElement;
            JsonElement? fundListe = null;
            DateTime? zeit = null;
            string? modus = null;
            var demo = false;
            var vollstaendigkeit = ScanVollstaendigkeit.Vollstaendig;

            if (wurzel.ValueKind == JsonValueKind.Array)
            {
                fundListe = wurzel;
            }
            else if (wurzel.ValueKind == JsonValueKind.Object)
            {
                foreach (var p in wurzel.EnumerateObject())
                {
                    if (p.Name.Equals("funde", StringComparison.OrdinalIgnoreCase) && p.Value.ValueKind == JsonValueKind.Array)
                    {
                        fundListe = p.Value;
                    }
                    else if ((p.Name.Equals("zeit", StringComparison.OrdinalIgnoreCase) || p.Name.Equals("erstellt", StringComparison.OrdinalIgnoreCase))
                        && p.Value.ValueKind == JsonValueKind.String)
                    {
                        zeit ??= TolerantJson.DatumLesen(p.Value.GetString());
                    }
                    else if (p.Name.Equals("modus", StringComparison.OrdinalIgnoreCase) && p.Value.ValueKind == JsonValueKind.String)
                    {
                        modus = p.Value.GetString();
                    }
                    else if (p.Name.Equals("demo", StringComparison.OrdinalIgnoreCase) && p.Value.ValueKind == JsonValueKind.True)
                    {
                        demo = true;
                    }
                    else if (p.Name.Equals("module", StringComparison.OrdinalIgnoreCase) && p.Value.ValueKind == JsonValueKind.Array)
                    {
                        vollstaendigkeit = ModuleLesen(p.Value);
                    }
                }
                fundListe ??= FundArraySuchen(wurzel, 0);
            }
            else
            {
                throw new InvalidDataException("Der Bericht enthält weder ein Objekt noch eine Liste.");
            }

            if (fundListe is not { } liste)
            {
                throw new InvalidDataException("Im Bericht wurde keine Fundliste gefunden.");
            }

            var funde = new List<Fund>();
            foreach (var element in liste.EnumerateArray())
            {
                if (element.ValueKind != JsonValueKind.Object)
                {
                    continue;
                }
                try
                {
                    var fund = element.Deserialize<Fund>(TolerantJson.Optionen);
                    if (fund is not null)
                    {
                        if (string.IsNullOrEmpty(fund.Id))
                        {
                            fund.Id = string.Empty;
                        }
                        funde.Add(fund);
                    }
                }
                catch (JsonException)
                {
                }
            }

            return new BerichtInhalt { Pfad = pfad, Zeit = zeit, Modus = modus, IstDemo = demo, Funde = funde, Vollstaendigkeit = vollstaendigkeit };
        }
    }

    private static ScanVollstaendigkeit ModuleLesen(JsonElement liste)
    {
        var module = new List<EngineEreignis>();
        foreach (var element in liste.EnumerateArray())
        {
            if (element.ValueKind != JsonValueKind.Object)
            {
                continue;
            }
            try
            {
                if (element.Deserialize<ModulEreignis>(TolerantJson.Optionen) is { } m)
                {
                    module.Add(m);
                }
            }
            catch (JsonException)
            {
                module.Add(new ModulEreignis { Name = "Engine", StatusText = "fehler", Fehler = "Ein Modul-Eintrag im Bericht ist unlesbar." });
            }
        }
        return ScanVollstaendigkeit.AusEreignissen(module);
    }

    private static JsonElement? FundArraySuchen(JsonElement element, int tiefe)
    {
        if (tiefe > 6)
        {
            return null;
        }
        switch (element.ValueKind)
        {
            case JsonValueKind.Object:
                foreach (var p in element.EnumerateObject())
                {
                    if (FundArraySuchen(p.Value, tiefe + 1) is { } gefunden)
                    {
                        return gefunden;
                    }
                }
                return null;
            case JsonValueKind.Array:
                foreach (var e in element.EnumerateArray())
                {
                    if (e.ValueKind == JsonValueKind.Object && SiehtAusWieFund(e))
                    {
                        return element;
                    }
                    break;
                }
                return null;
            default:
                return null;
        }
    }

    private static bool SiehtAusWieFund(JsonElement objekt)
    {
        var treffer = 0;
        foreach (var p in objekt.EnumerateObject())
        {
            if (p.Name.Equals("schwere", StringComparison.OrdinalIgnoreCase)
                || p.Name.Equals("titel", StringComparison.OrdinalIgnoreCase)
                || p.Name.Equals("id", StringComparison.OrdinalIgnoreCase))
            {
                treffer++;
            }
        }
        return treffer >= 2;
    }
}
