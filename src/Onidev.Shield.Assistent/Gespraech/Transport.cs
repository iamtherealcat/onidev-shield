using System.Security.Cryptography;
using System.Text;
using System.Text.Json.Nodes;
using Onidev.Shield.Assistent.Werkzeuge;

namespace Onidev.Shield.Assistent.Gespraech;

internal interface IAssistentTransport
{
    Task<IAssistentSitzung> SitzungStartenAsync(SitzungsOptionen optionen, CancellationToken abbruch);

    Task<GeladenesGespraech?> GespraechLadenAsync(CancellationToken abbruch);
}

internal interface IAssistentSitzung : IAsyncDisposable
{
    IAsyncEnumerable<TransportEreignis> SendenAsync(SitzungsEingabe eingabe, CancellationToken abbruch);

    Task OptionenAendernAsync(SitzungsOptionen optionen, CancellationToken abbruch);

    Task UnterbrechenAsync(CancellationToken abbruch);

    Task LoeschenAsync(CancellationToken abbruch);
}

internal sealed record GeladenesGespraech(IAssistentSitzung Sitzung, IReadOnlyList<VerlaufEintrag> Eintraege, NutzungEreignis Verbrauch);

internal sealed record SitzungsOptionen(
    AssistentModell Modell,
    bool WebsucheErlaubt,
    string SystemPrompt,
    IReadOnlyList<WerkzeugDefinition> Werkzeuge)
{
    public string Effort => AssistentModelle.Effort;

    public string VorspannHash()
    {
        var werkzeuge = new JsonArray();
        foreach (var w in Werkzeuge)
        {
            werkzeuge.Add(new JsonObject
            {
                ["name"] = w.Name,
                ["beschreibung"] = w.Beschreibung,
                ["schema"] = w.Schema(),
                ["strikt"] = w.Strikt,
                ["eager"] = true,
            });
        }
        var text = new JsonObject
        {
            ["system"] = SystemPrompt,
            ["werkzeuge"] = werkzeuge,
            ["websuche"] = WebsucheErlaubt
                ? new JsonObject { ["typ"] = MessagesTransport.WebsucheTyp, ["max_uses"] = MessagesTransport.WebsucheMaxSuchen }
                : null,
        }.ToJsonString();
        return Convert.ToHexStringLower(SHA256.HashData(Encoding.UTF8.GetBytes(text)))[..16];
    }
}

internal abstract record SitzungsEingabe;

internal sealed record FrageEingabe(string Text) : SitzungsEingabe
{
    public AssistentModell? WiederholtMit { get; init; }
}

internal sealed record WerkzeugAntwort(string AufrufId, string Inhalt, bool IstFehler);

internal sealed record WerkzeugErgebnisEingabe(IReadOnlyList<WerkzeugAntwort> Antworten) : SitzungsEingabe;

internal abstract record TransportEreignis;

internal sealed record TextDelta(string Text) : TransportEreignis;

internal sealed record WerkzeugAufruf(string AufrufId, string Name, string EingabeJson) : TransportEreignis
{
    public string? FehlerInhalt { get; init; }
}

internal sealed record ServerWerkzeugSchritt(string Text) : TransportEreignis;

internal sealed record NutzungEreignis(long Eingabe, long Ausgabe, long CacheLesen, long CacheSchreiben) : TransportEreignis;

internal enum ZugEndeGrund
{
    Fertig,
    WerkzeugErgebnisseNoetig,
    Abgelehnt,
    Unterbrochen,
    Fehler,
}

internal sealed record ZugEnde(ZugEndeGrund Grund) : TransportEreignis
{
    public string? Kategorie { get; init; }

    public FehlerArt? Fehler { get; init; }

    public string? Detail { get; init; }

    public string? Hinweis { get; init; }
}
