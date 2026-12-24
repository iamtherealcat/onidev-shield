using System.IO;
using System.Text;
using System.Text.Json;
using System.Text.Json.Serialization;
using System.Windows.Threading;
using Onidev.Shield.Core.Infrastruktur;

namespace Onidev.Shield.App.Services;

public enum Darstellung
{
    System,
    Hell,
    Dunkel,
}

public sealed class WurzelEintrag
{
    public string Pfad { get; set; } = "";

    public bool Aktiv { get; set; } = true;
}

public sealed class GuiEinstellungen
{
    public const int AktuelleVersion = 1;

    public int Version { get; set; } = AktuelleVersion;

    public Darstellung Darstellung { get; set; } = Darstellung.System;

    public List<WurzelEintrag>? KomplettScanOrdner { get; set; }

    public bool KomplettScanMitDefender { get; set; }

    public GuiEinstellungen Normalisieren()
    {
        Version = AktuelleVersion;
        if (!Enum.IsDefined(Darstellung))
        {
            Darstellung = Darstellung.System;
        }
        if (KomplettScanOrdner is not null)
        {
            var gesehen = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            KomplettScanOrdner = KomplettScanOrdner
                .Where(e => e is not null && !string.IsNullOrWhiteSpace(e.Pfad) && !e.Pfad.Contains('|', StringComparison.Ordinal))
                .Select(e => new WurzelEintrag { Pfad = e.Pfad.Trim(), Aktiv = e.Aktiv })
                .Where(e => gesehen.Add(e.Pfad))
                .Take(200)
                .ToList();
        }
        return this;
    }

    public GuiEinstellungen Kopie() => new()
    {
        Version = Version,
        Darstellung = Darstellung,
        KomplettScanOrdner = KomplettScanOrdner?.Select(e => new WurzelEintrag { Pfad = e.Pfad, Aktiv = e.Aktiv }).ToList(),
        KomplettScanMitDefender = KomplettScanMitDefender,
    };
}

public sealed class GuiEinstellungenDienst
{
    private const long MaxBytes = 256 * 1024;

    private static readonly JsonSerializerOptions JsonOptionen = new()
    {
        WriteIndented = true,
        PropertyNamingPolicy = JsonNamingPolicy.CamelCase,
        PropertyNameCaseInsensitive = true,
        ReadCommentHandling = JsonCommentHandling.Skip,
        AllowTrailingCommas = true,
        Converters = { new JsonStringEnumConverter() },
    };

    private readonly string? _datei;
    private readonly GuiLog _log;
    private readonly DispatcherTimer _takt;
    private bool _geaendert;

    public GuiEinstellungenDienst(string? datei, GuiLog log, Dispatcher dispatcher)
    {
        _datei = datei;
        _log = log;
        _takt = new DispatcherTimer(DispatcherPriority.Background, dispatcher) { Interval = TimeSpan.FromMilliseconds(400) };
        _takt.Tick += (_, _) =>
        {
            _takt.Stop();
            Speichern();
        };
    }

    public GuiEinstellungen Aktuell { get; private set; } = new GuiEinstellungen().Normalisieren();

    public void Laden()
    {
        LadeHinweis = null;
        if (_datei is null)
        {
            return;
        }
        try
        {
            var roh = SichereDatei.Lesen(_datei, MaxBytes);
            if (roh is null)
            {
                return;
            }
            var text = Encoding.UTF8.GetString(roh).TrimStart((char)0xFEFF);
            Aktuell = (JsonSerializer.Deserialize<GuiEinstellungen>(text, JsonOptionen) ?? new GuiEinstellungen()).Normalisieren();
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or ArgumentException or JsonException or NotSupportedException)
        {
            _log.Warnung("Darstellungs-Einstellungen nicht lesbar, es gelten die Standardwerte: " + ex.Message);
            LadeHinweis = "Deine Darstellungs-Einstellungen ließen sich nicht lesen, es gelten die Standardwerte: " + ex.Message;
            Aktuell = new GuiEinstellungen().Normalisieren();
        }
    }

    public string? LadeHinweis { get; private set; }

    public void Aendern(Action<GuiEinstellungen> aenderung)
    {
        ArgumentNullException.ThrowIfNull(aenderung);
        aenderung(Aktuell);
        Aktuell.Normalisieren();
        _geaendert = true;
        if (_datei is not null)
        {
            _takt.Stop();
            _takt.Start();
        }
    }

    public void SofortSpeichern()
    {
        _takt.Stop();
        Speichern();
    }

    private void Speichern()
    {
        if (_datei is null || !_geaendert)
        {
            return;
        }
        _geaendert = false;
        try
        {
            var json = JsonSerializer.Serialize(Aktuell.Kopie(), JsonOptionen);
            SichereDatei.Ersetzen(_datei, new UTF8Encoding(false).GetBytes(json));
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or ArgumentException or NotSupportedException)
        {
            _log.Warnung("Darstellungs-Einstellungen konnten nicht gespeichert werden: " + ex.Message);
            SpeicherFehler?.Invoke(this, "Deine Darstellungs-Einstellungen konnten nicht gespeichert werden und gelten nur bis zum Beenden. " + ex.Message);
        }
    }

    public event EventHandler<string>? SpeicherFehler;
}
