using System.Text.Json;
using System.Text.Json.Serialization;
using Onidev.Shield.Assistent.Sicherheit;

namespace Onidev.Shield.Assistent.Einstellungen;

internal sealed class AssistentEinstellungen
{
    public int Version { get; set; } = 1;

    public bool EinwilligungGegeben { get; set; }

    public string? EinwilligungVersion { get; set; }

    public DateTimeOffset? EinwilligungZeit { get; set; }

    public string? Modell { get; set; }

    public bool WebsucheErlaubt { get; set; } = true;
}

internal sealed class AssistentEinstellungenSpeicher
{
    internal const string DateiName = "einstellungen.json";
    private const int MaxBytes = 256 * 1024;

    private static readonly JsonSerializerOptions Optionen = new()
    {
        PropertyNamingPolicy = JsonNamingPolicy.CamelCase,
        DictionaryKeyPolicy = null,
        WriteIndented = true,
        DefaultIgnoreCondition = JsonIgnoreCondition.WhenWritingNull,
        ReadCommentHandling = JsonCommentHandling.Skip,
        AllowTrailingCommas = true,
        MaxDepth = 16,
    };

    private readonly SichererSpeicher _speicher;

    public AssistentEinstellungenSpeicher(SichererSpeicher speicher)
    {
        _speicher = speicher ?? throw new ArgumentNullException(nameof(speicher));
    }

    public static AssistentEinstellungenSpeicher Standard() => new(SichererSpeicher.Standard());

    public AssistentEinstellungen Laden()
    {
        try
        {
            var daten = _speicher.Lesen(DateiName, MaxBytes);
            if (daten is null)
            {
                return new AssistentEinstellungen();
            }
            return JsonSerializer.Deserialize<AssistentEinstellungen>(daten, Optionen) ?? new AssistentEinstellungen();
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or JsonException or InvalidDataException
            or NotSupportedException or ArgumentException)
        {
            return new AssistentEinstellungen();
        }
    }

    public void Speichern(AssistentEinstellungen einstellungen)
    {
        ArgumentNullException.ThrowIfNull(einstellungen);
        _speicher.Schreiben(DateiName, JsonSerializer.SerializeToUtf8Bytes(einstellungen, Optionen));
    }
}
