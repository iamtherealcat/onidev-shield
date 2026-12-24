using System.Text.Json.Serialization;
using Onidev.Shield.Core.Modelle;

namespace Onidev.Shield.Core.Engine;

public abstract class EngineEreignis
{
    public string? Typ { get; set; }

    [JsonIgnore]
    public string Zeile { get; internal set; } = "";
}

public sealed class StartEreignis : EngineEreignis
{
    public string? Version { get; set; }

    public string? Modus { get; set; }

    public bool? IstAdmin { get; set; }

    public DateTime? Zeit { get; set; }

    public List<string>? Module { get; set; }
}

public sealed class ModulEreignis : EngineEreignis
{
    private string? _statusText;

    public string? Name { get; set; }

    [JsonPropertyName("status")]
    public string? StatusText
    {
        get => _statusText;
        set
        {
            _statusText = value;
            Status = StatusTextHelfer.ModulStatusLesen(value);
        }
    }

    [JsonIgnore]
    public ModulStatus Status { get; private set; } = ModulStatus.Wartet;

    public long? DauerMs { get; set; }

    public int? Anzahl { get; set; }

    public string? Fehler { get; set; }
}

public sealed class FortschrittEreignis : EngineEreignis
{
    public string? Modul { get; set; }

    public string? Text { get; set; }

    public double? Prozent { get; set; }
}

public sealed class LogEreignis : EngineEreignis
{
    private string? _stufeText;

    [JsonPropertyName("stufe")]
    public string? StufeText
    {
        get => _stufeText;
        set
        {
            _stufeText = value;
            Stufe = StatusTextHelfer.LogStufeLesen(value);
        }
    }

    [JsonIgnore]
    public LogStufe Stufe { get; private set; } = LogStufe.Info;

    public string? Text { get; set; }

    [JsonIgnore]
    public bool DirektNachStart { get; internal set; }
}

public sealed class FundEreignis : EngineEreignis
{
    public Fund? Fund { get; set; }

    public bool Gekuerzt { get; set; }
}

public sealed class StatusEreignis : EngineEreignis
{
    public bool? IstAdmin { get; set; }

    public DefenderStatus? Defender { get; set; }

    public DateTime? LetzterScan { get; set; }

    public SchwereZaehlung? LetzterScanFunde { get; set; }

    public int? QuarantaeneAnzahl { get; set; }

    public string? EngineVersion { get; set; }

    public DateTime? LetzterKomplettScan { get; set; }

    public SchwereZaehlung? LetzterKomplettScanFunde { get; set; }
}

public sealed class VorschauEreignis : EngineEreignis
{
    private string? _aktionTypText;

    public string? Id { get; set; }

    public string? Titel { get; set; }

    [JsonPropertyName("aktionTyp")]
    public string? AktionTypText
    {
        get => _aktionTypText;
        set
        {
            _aktionTypText = value;
            AktionTyp = AktionTypHelfer.Parse(value);
        }
    }

    [JsonIgnore]
    public AktionTyp AktionTyp { get; private set; } = AktionTyp.Keine;

    public string? Ort { get; set; }

    public string? Text { get; set; }

    public string? Fehler { get; set; }
}

public sealed class AktionEreignis : EngineEreignis
{
    private string? _ergebnisText;

    public string? Id { get; set; }

    [JsonPropertyName("ergebnis")]
    public string? ErgebnisText
    {
        get => _ergebnisText;
        set
        {
            _ergebnisText = value;
            Ergebnis = StatusTextHelfer.AktionErgebnisLesen(value);
        }
    }

    [JsonIgnore]
    public AktionErgebnis Ergebnis { get; private set; } = AktionErgebnis.Unbekannt;

    public string? Text { get; set; }

    public string? Sicherung { get; set; }

    public string? QuarantaeneId { get; set; }
}

public sealed class QuarantaeneEintragEreignis : EngineEreignis
{
    private string? _aktionTypText;

    public string? QuarantaeneId { get; set; }

    public string? FundId { get; set; }

    public string? Titel { get; set; }

    [JsonPropertyName("aktionTyp")]
    public string? AktionTypText
    {
        get => _aktionTypText;
        set
        {
            _aktionTypText = value;
            AktionTyp = AktionTypHelfer.Parse(value);
        }
    }

    [JsonIgnore]
    public AktionTyp AktionTyp { get; private set; } = AktionTyp.Keine;

    public string? Ort { get; set; }

    public DateTime? Zeitpunkt { get; set; }

    public bool? Wiederherstellbar { get; set; }
}

public sealed class EndeEreignis : EngineEreignis
{
    public string? Modus { get; set; }

    public int? AnzahlFunde { get; set; }

    public SchwereZaehlung? Zaehlung { get; set; }

    public string? BerichtHtml { get; set; }

    public string? BerichtJson { get; set; }

    public long? DauerMs { get; set; }
}

public sealed class UnbekanntesEreignis : EngineEreignis
{
}

public sealed class TextAusgabe : EngineEreignis
{
    public string Text { get; init; } = "";

    public bool IstFehlerAusgabe { get; init; }
}

public sealed class DefekteZeile : EngineEreignis
{
    public string Grund { get; init; } = "";

    public bool ZuLang { get; init; }

    public long Laenge { get; init; }
}

public sealed class StillstandEreignis : EngineEreignis
{
    public const string TypName = "stillstand";

    public TimeSpan OhneAusgabe { get; init; }

    public bool Beendet { get; init; }
}
