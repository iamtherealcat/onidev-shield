using System.Buffers;
using System.Text.Json.Serialization;

namespace Onidev.Shield.Core.Modelle;

public sealed class Fund
{
    private static readonly SearchValues<char> HexZeichen = SearchValues.Create("0123456789abcdefABCDEF");

    private string? _schwereText;
    private string? _signaturText;

    public string Id { get; set; } = "";

    public string? Modul { get; set; }

    public string? Kategorie { get; set; }

    [JsonPropertyName("schwere")]
    public string? SchwereText
    {
        get => _schwereText;
        set
        {
            _schwereText = value;
            Schwere = SchweregradHelfer.Parse(value);
        }
    }

    [JsonIgnore]
    public Schweregrad Schwere { get; private set; } = Schweregrad.Info;

    public string? Titel { get; set; }

    public string? Beschreibung { get; set; }

    public string? Ort { get; set; }

    public string? Wert { get; set; }

    public string? Empfehlung { get; set; }

    public int? Zeile { get; set; }

    public List<string>? Indikatoren { get; set; }

    public FundAktion? Aktion { get; set; }

    public DateTime? Zeit { get; set; }

    public string? Name { get; set; }

    public int? SchwereRang { get; set; }

    public double? Punkte { get; set; }

    public string? Whitelist { get; set; }

    public bool Gekuerzt { get; set; }

    public string? Sha256 { get; set; }

    [JsonPropertyName("signatur")]
    public string? SignaturText
    {
        get => _signaturText;
        set
        {
            _signaturText = value;
            Signatur = StatusTextHelfer.SignaturLesen(value);
        }
    }

    [JsonIgnore]
    public SignaturStatus? Signatur { get; private set; }

    public string? Signierer { get; set; }

    public string? Dateityp { get; set; }

    [JsonIgnore]
    public bool HatSha256 => Sha256 is { Length: 64 } s && !s.AsSpan().ContainsAnyExcept(HexZeichen);

    [JsonIgnore]
    public bool IstBekannt =>
        !string.IsNullOrWhiteSpace(Whitelist)
        && !Whitelist.Trim().Equals("false", StringComparison.OrdinalIgnoreCase)
        && !Whitelist.Trim().Equals("null", StringComparison.OrdinalIgnoreCase);

    [JsonIgnore]
    public AktionTyp AktionTyp => Aktion?.Typ ?? AktionTyp.Keine;

    public override string ToString() => $"{Id} [{Schwere}] {Titel}";
}

public sealed class FundAktion
{
    private string? _typText;

    [JsonPropertyName("typ")]
    public string? TypText
    {
        get => _typText;
        set
        {
            _typText = value;
            Typ = AktionTypHelfer.Parse(value);
        }
    }

    [JsonIgnore]
    public AktionTyp Typ { get; private set; } = AktionTyp.Keine;
}

public sealed class DefenderStatus
{
    public bool? Echtzeit { get; set; }

    public bool? Verhalten { get; set; }

    public bool? Manipulationsschutz { get; set; }

    public bool? Cloud { get; set; }

    public bool? Pua { get; set; }

    public bool? ProbenUebermittlung { get; set; }

    public string? SignaturVersion { get; set; }

    public int? SignaturAlterTage { get; set; }

    public DateTime? LetzterSchnellscan { get; set; }

    public DateTime? LetzterVollscan { get; set; }

    public int? AktiveBedrohungen { get; set; }
}
