using System.Security.Cryptography;
using System.Text.Json;
using System.Text.Json.Serialization;
using Onidev.Shield.Assistent.Sicherheit;

namespace Onidev.Shield.Assistent.Gespraech;

internal sealed class GespraechsDaten
{
    public const int AktuelleVersion = 1;

    public int Version { get; set; } = AktuelleVersion;

    public string Id { get; set; } = "";

    public DateTimeOffset Erstellt { get; set; }

    public DateTimeOffset Geaendert { get; set; }

    public string? Vorspann { get; set; }

    public VerbrauchDaten Verbrauch { get; set; } = new();

    public List<NachrichtDaten> Nachrichten { get; set; } = [];

    public static GespraechsDaten Neu()
    {
        var jetzt = DateTimeOffset.Now;
        return new GespraechsDaten { Id = Guid.NewGuid().ToString("N"), Erstellt = jetzt, Geaendert = jetzt };
    }
}

internal sealed class NachrichtDaten
{
    public const string Nutzer = "user";
    public const string Assistent = "assistant";

    public JsonElement Nachricht { get; set; }

    public string? Modell { get; set; }

    public string? WiederholtMit { get; set; }

    [JsonIgnore]
    public string? Rolle =>
        Nachricht.ValueKind == JsonValueKind.Object && Nachricht.TryGetProperty("role", out var r) && r.ValueKind == JsonValueKind.String
            ? r.GetString()
            : null;

    [JsonIgnore]
    public JsonElement Inhalt =>
        Nachricht.ValueKind == JsonValueKind.Object && Nachricht.TryGetProperty("content", out var c) ? c : default;

    [JsonIgnore]
    public bool IstFrage => string.Equals(Rolle, Nutzer, StringComparison.Ordinal) && Inhalt.ValueKind == JsonValueKind.String;

    [JsonIgnore]
    public bool IstAntwort => string.Equals(Rolle, Assistent, StringComparison.Ordinal);

    public static NachrichtDaten Frage(string text, string modell, string? wiederholtMit) => new()
    {
        Nachricht = JsonSerializer.SerializeToElement(new Dictionary<string, string> { ["role"] = Nutzer, ["content"] = text }),
        Modell = modell,
        WiederholtMit = wiederholtMit,
    };

    public static NachrichtDaten Mit(string rolle, JsonElement inhalt, string? modell = null) => new()
    {
        Nachricht = JsonSerializer.SerializeToElement(new Dictionary<string, JsonElement>
        {
            ["role"] = JsonSerializer.SerializeToElement(rolle),
            ["content"] = inhalt,
        }),
        Modell = modell,
    };
}

internal sealed class VerbrauchDaten
{
    public long Eingabe { get; set; }

    public long Ausgabe { get; set; }

    public long CacheLesen { get; set; }

    public long CacheSchreiben { get; set; }

    public void Addieren(NutzungEreignis n)
    {
        ArgumentNullException.ThrowIfNull(n);
        Eingabe += Math.Max(0, n.Eingabe);
        Ausgabe += Math.Max(0, n.Ausgabe);
        CacheLesen += Math.Max(0, n.CacheLesen);
        CacheSchreiben += Math.Max(0, n.CacheSchreiben);
    }

    public NutzungEreignis AlsEreignis() => new(Eingabe, Ausgabe, CacheLesen, CacheSchreiben);
}

internal sealed class GespraechsSpeicher
{
    internal const string Praefix = "gespraech-";
    internal const string Endung = ".dat";
    internal const string OrdnerName = "gespraeche";
    internal const int MaxDateiBytes = 64 * 1024 * 1024;

    private static readonly JsonSerializerOptions JsonOptionen = new()
    {
        PropertyNamingPolicy = JsonNamingPolicy.CamelCase,
        MaxDepth = 64,
        WriteIndented = false,
    };

    private readonly SichererSpeicher _speicher;

    internal GespraechsSpeicher(SichererSpeicher speicher)
    {
        _speicher = speicher ?? throw new ArgumentNullException(nameof(speicher));
    }

    private static ReadOnlySpan<byte> Kennung => "AFG1"u8;

    private static ReadOnlySpan<byte> Entropie => "ONIDEV.Antifucker.Assistent.Gespraech.v1"u8;

    public static GespraechsSpeicher Standard() => new(SichererSpeicher.Standard().Unterordner(OrdnerName));

    public string Ordner => _speicher.Ordner;

    internal static bool IstGueltigeId(string? id)
    {
        if (id is not { Length: 32 })
        {
            return false;
        }
        foreach (var c in id)
        {
            if (c is not ((>= '0' and <= '9') or (>= 'a' and <= 'f')))
            {
                return false;
            }
        }
        return true;
    }

    internal static string DateiName(string id) =>
        IstGueltigeId(id) ? Praefix + id + Endung : throw new ArgumentException("Ungültige Gesprächs-Id.", nameof(id));

    public IReadOnlyList<string> Ids()
    {
        var liste = new List<(string Id, DateTime Zeit)>();
        foreach (var (name, zeit) in _speicher.Auflisten(Praefix, Endung))
        {
            var id = name[Praefix.Length..^Endung.Length];
            if (IstGueltigeId(id) && string.Equals(name, Praefix + id + Endung, StringComparison.Ordinal))
            {
                liste.Add((id, zeit));
            }
        }
        return liste
            .OrderByDescending(e => e.Zeit)
            .ThenBy(e => e.Id, StringComparer.Ordinal)
            .Select(e => e.Id)
            .ToList();
    }

    public void Speichern(GespraechsDaten daten)
    {
        ArgumentNullException.ThrowIfNull(daten);
        var name = DateiName(daten.Id);
        var klar = JsonSerializer.SerializeToUtf8Bytes(daten, JsonOptionen);
        try
        {
            if (klar.Length > MaxDateiBytes - 4096)
            {
                throw new IOException("Das Gespräch ist zu groß zum Speichern. Beginn ein neues Gespräch.");
            }
            byte[] blob;
            try
            {
                blob = Dpapi.Schuetzen(klar, Entropie);
            }
            catch (CryptographicException ex)
            {
                throw new CryptographicException("Das Gespräch ließ sich nicht verschlüsseln.", ex);
            }
            var datei = new byte[Kennung.Length + blob.Length];
            Kennung.CopyTo(datei);
            blob.CopyTo(datei.AsSpan(Kennung.Length));
            _speicher.Schreiben(name, datei);
        }
        finally
        {
            CryptographicOperations.ZeroMemory(klar);
        }
    }

    public GespraechsDaten? NeuestesLaden()
    {
        var ids = Ids();
        return ids.Count == 0 ? null : Laden(ids[0]);
    }

    public GespraechsDaten? Laden(string id)
    {
        var datei = _speicher.Lesen(DateiName(id), MaxDateiBytes);
        if (datei is null)
        {
            return null;
        }
        if (datei.Length <= Kennung.Length || !datei.AsSpan(0, Kennung.Length).SequenceEqual(Kennung))
        {
            throw new InvalidDataException("Die Gesprächsdatei ist beschädigt.");
        }
        byte[] klar;
        try
        {
            klar = Dpapi.Entschluesseln(datei.AsSpan(Kennung.Length), Entropie);
        }
        catch (CryptographicException ex)
        {
            throw new InvalidDataException("Die Gesprächsdatei ist nicht lesbar (anderer Benutzer oder beschädigt).", ex);
        }
        try
        {
            GespraechsDaten? daten;
            try
            {
                daten = JsonSerializer.Deserialize<GespraechsDaten>(klar, JsonOptionen);
            }
            catch (JsonException ex)
            {
                throw new InvalidDataException("Die Gesprächsdatei ist beschädigt.", ex);
            }
            Pruefen(daten, id);
            return daten;
        }
        finally
        {
            CryptographicOperations.ZeroMemory(klar);
        }
    }

    public bool Loeschen(string id) => _speicher.Loeschen(DateiName(id));

    private static void Pruefen([System.Diagnostics.CodeAnalysis.NotNull] GespraechsDaten? daten, string id)
    {
        if (daten is null)
        {
            throw new InvalidDataException("Die Gesprächsdatei ist leer.");
        }
        if (daten.Version != GespraechsDaten.AktuelleVersion)
        {
            throw new InvalidDataException("Die Gesprächsdatei stammt aus einer anderen Version der App.");
        }
        if (!string.Equals(daten.Id, id, StringComparison.Ordinal))
        {
            throw new InvalidDataException("Die Gesprächsdatei passt nicht zu ihrem Namen.");
        }
        daten.Verbrauch ??= new VerbrauchDaten();
        daten.Nachrichten ??= [];
        foreach (var n in daten.Nachrichten)
        {
            if (n is null || !(n.IstAntwort || string.Equals(n.Rolle, NachrichtDaten.Nutzer, StringComparison.Ordinal))
                || n.Inhalt.ValueKind is not (JsonValueKind.String or JsonValueKind.Array))
            {
                throw new InvalidDataException("Die Gesprächsdatei enthält eine ungültige Nachricht.");
            }
        }
    }
}
