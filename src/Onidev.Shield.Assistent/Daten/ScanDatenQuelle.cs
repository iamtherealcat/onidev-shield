using System.Text;
using System.Text.Json;
using System.Windows.Threading;
using Onidev.Shield.Assistent.Sicherheit;
using Onidev.Shield.Core.Berichte;
using Onidev.Shield.Core.Engine;
using Onidev.Shield.Core.Infrastruktur;
using Onidev.Shield.Core.Modelle;

namespace Onidev.Shield.Assistent.Daten;

internal sealed class ScanDatenQuelle : IScanDatenQuelle
{
    internal const long MaxBerichtBytes = 64L * 1024 * 1024;

    internal const int MaxBerichte = 12;

    internal const string NurOnlineMeldung =
        "Der Bericht liegt nur online (z. B. OneDrive-Platzhalter) und wird nicht gelesen; schon das Lesen würde ihn herunterladen.";

    internal const string KeinOrdnerMeldung =
        "Der Berichtsordner ist gerade nicht verfügbar, zum Beispiel weil die Engine ihn in dieser Sitzung noch nicht geprüft hat. "
        + "Starte einen Scan und frag danach noch einmal.";

    internal const string NetzwerkOrdnerMeldung = "Der Berichtsordner liegt auf einem Netzwerkpfad und wird nicht gelesen.";

    private readonly Func<string?> _berichteOrdner;
    private readonly EngineAufruf? _engine;
    private readonly Dispatcher? _dispatcher;

    public ScanDatenQuelle(string berichteOrdner, EngineAufruf? engine, Dispatcher? dispatcher)
        : this(FesterOrdner(berichteOrdner), engine, dispatcher)
    {
    }

    public ScanDatenQuelle(Func<string?> berichteOrdner, EngineAufruf? engine, Dispatcher? dispatcher)
    {
        _berichteOrdner = berichteOrdner ?? throw new ArgumentNullException(nameof(berichteOrdner));
        _engine = engine;
        _dispatcher = dispatcher;
    }

    public Task<BerichtStand> BerichteLadenAsync(CancellationToken abbruch)
    {
        var ordner = OrdnerErfragen(out var grund);
        if (ordner is null)
        {
            return Task.FromResult(new BerichtStand { Lesefehler = grund });
        }
        return Task.Run(() => BerichteLesen(ordner, abbruch), abbruch);
    }

    private static Func<string?> FesterOrdner(string berichteOrdner)
    {
        ArgumentNullException.ThrowIfNull(berichteOrdner);
        return () => berichteOrdner;
    }

    private string? OrdnerErfragen(out string? grund)
    {
        string? ordner;
        try
        {
            ordner = _berichteOrdner();
        }
        catch (Exception ex) when (ex is InvalidOperationException or IOException or UnauthorizedAccessException
                                       or ArgumentException or NotSupportedException)
        {
            ordner = null;
        }
        if (string.IsNullOrWhiteSpace(ordner))
        {
            grund = KeinOrdnerMeldung;
            return null;
        }
        if (NetzwerkPfade.IstNetzwerkForm(ordner))
        {
            grund = NetzwerkOrdnerMeldung;
            return null;
        }
        grund = null;
        return ordner;
    }

    public async Task<StatusDaten> StatusLadenAsync(CancellationToken abbruch)
    {
        if (_engine is null)
        {
            return StatusDaten.NichtVerfuegbar("Die Engine ist nicht verfügbar.");
        }
        var (ergebnis, ereignisse, fehler) = await EngineAusfuehrenAsync(EngineAuftrag.Status(), abbruch).ConfigureAwait(false);
        var status = ereignisse.OfType<StatusEreignis>().LastOrDefault();
        if (status is null)
        {
            var grund = fehler ?? (ergebnis is { Erfolgreich: false } e ? e.Beschreibung : null);
            return StatusDaten.NichtVerfuegbar(grund ?? "Die Engine hat keinen Status geliefert.");
        }
        return new StatusDaten
        {
            Verfuegbar = true,
            IstAdmin = status.IstAdmin,
            Defender = status.Defender,
            LetzterScan = status.LetzterScan,
            LetzterScanFunde = status.LetzterScanFunde,
            QuarantaeneAnzahl = status.QuarantaeneAnzahl,
            EngineVersion = status.EngineVersion,
            LetzterKomplettScan = status.LetzterKomplettScan,
            LetzterKomplettScanFunde = status.LetzterKomplettScanFunde,
        };
    }

    public async Task<QuarantaeneDaten> QuarantaeneLadenAsync(CancellationToken abbruch)
    {
        if (_engine is null)
        {
            return QuarantaeneDaten.NichtVerfuegbar("Die Engine ist nicht verfügbar.");
        }
        var (ergebnis, ereignisse, fehler) = await EngineAusfuehrenAsync(EngineAuftrag.QuarantaeneListe(), abbruch).ConfigureAwait(false);
        var eintraege = ereignisse.OfType<QuarantaeneEintragEreignis>()
            .Select(e => new QuarantaeneEintrag(e.QuarantaeneId, e.FundId, e.Titel, e.AktionTypText ?? e.AktionTyp.ToString(),
                e.Ort, e.Zeitpunkt, e.Wiederherstellbar))
            .ToList();
        if (eintraege.Count == 0 && (fehler is not null || ergebnis is not { Erfolgreich: true }))
        {
            return QuarantaeneDaten.NichtVerfuegbar(fehler ?? ergebnis?.Beschreibung ?? "Die Quarantäne-Liste ist nicht verfügbar.");
        }
        return new QuarantaeneDaten { Verfuegbar = true, Eintraege = eintraege };
    }

    internal static Dictionary<string, JsonElement> RohFundeLesen(string json)
    {
        var ergebnis = new Dictionary<string, JsonElement>(StringComparer.Ordinal);
        using var dokument = JsonDocument.Parse(json, new JsonDocumentOptions
        {
            AllowTrailingCommas = true,
            CommentHandling = JsonCommentHandling.Skip,
            MaxDepth = 128,
        });
        var wurzel = dokument.RootElement;
        JsonElement? liste = null;
        if (wurzel.ValueKind == JsonValueKind.Array)
        {
            liste = wurzel;
        }
        else if (wurzel.ValueKind == JsonValueKind.Object)
        {
            foreach (var p in wurzel.EnumerateObject())
            {
                if (p.Name.Equals("funde", StringComparison.OrdinalIgnoreCase) && p.Value.ValueKind == JsonValueKind.Array)
                {
                    liste = p.Value;
                }
            }
        }
        if (liste is not { } funde)
        {
            return ergebnis;
        }
        foreach (var e in funde.EnumerateArray())
        {
            if (e.ValueKind != JsonValueKind.Object)
            {
                continue;
            }
            foreach (var p in e.EnumerateObject())
            {
                if (p.Name.Equals("id", StringComparison.OrdinalIgnoreCase) && p.Value.ValueKind == JsonValueKind.String)
                {
                    if (p.Value.GetString() is { Length: > 0 } id)
                    {
                        ergebnis.TryAdd(id, e.Clone());
                    }
                    break;
                }
            }
        }
        return ergebnis;
    }

    private static BerichtStand BerichteLesen(string berichteOrdner, CancellationToken abbruch)
    {
        BerichtDaten? scan = null;
        BerichtDaten? andererScan = null;
        BerichtDaten? komplett = null;
        string? ersterFehler = null;
        foreach (var eintrag in BerichtVerwaltung.Auflisten(berichteOrdner).Where(b => b.JsonPfad is not null).Take(MaxBerichte))
        {
            abbruch.ThrowIfCancellationRequested();
            BerichtDaten bericht;
            try
            {
                bericht = BerichtLesen(eintrag, ersterFehler, abbruch);
            }
            catch (InvalidDataException ex)
            {
                ersterFehler ??= ex.Message;
                continue;
            }
            if (IstModus(bericht.Modus, nameof(EngineModus.KomplettScan)))
            {
                komplett ??= bericht;
            }
            else if (IstModus(bericht.Modus, nameof(EngineModus.Scan)))
            {
                scan ??= bericht;
            }
            else
            {
                andererScan ??= bericht;
            }
            if (scan is not null && komplett is not null)
            {
                break;
            }
        }
        return new BerichtStand { Scan = scan ?? andererScan, KomplettScan = komplett, Lesefehler = ersterFehler };
    }

    private static bool IstModus(string? modus, string erwartet) =>
        modus is not null && string.Equals(modus.Trim(), erwartet, StringComparison.OrdinalIgnoreCase);

    private static BerichtDaten BerichtLesen(BerichtEintrag eintrag, string? neuererFehler, CancellationToken abbruch)
    {
        var pfad = eintrag.JsonPfad!;
        if (NetzwerkPfade.IstNetzwerkpfad(pfad))
        {
            throw new InvalidDataException(NetzwerkOrdnerMeldung);
        }
        if (PfadPruefung.IstNurOnline(pfad))
        {
            throw new InvalidDataException(NurOnlineMeldung);
        }
        string json;
        try
        {
            using var strom = new FileStream(pfad, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete);
            if (strom.Length > MaxBerichtBytes)
            {
                throw new InvalidDataException("Der Bericht ist zu groß (über 64 MB).");
            }
            using var leser = new StreamReader(strom, Encoding.UTF8, detectEncodingFromByteOrderMarks: true);
            json = leser.ReadToEnd();
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
            throw new InvalidDataException("Der Bericht konnte nicht gelesen werden: " + ex.Message, ex);
        }
        abbruch.ThrowIfCancellationRequested();
        var inhalt = BerichtVerwaltung.Parse(json, pfad);
        Dictionary<string, JsonElement> roh;
        try
        {
            roh = RohFundeLesen(json);
        }
        catch (JsonException)
        {
            roh = new Dictionary<string, JsonElement>(StringComparer.Ordinal);
        }
        return new BerichtDaten
        {
            DateiName = Path.GetFileName(pfad),
            Zeit = inhalt.Zeit ?? eintrag.Zeitpunkt,
            Modus = inhalt.Modus,
            IstDemo = inhalt.IstDemo,
            Funde = inhalt.Funde,
            RohFunde = roh,
            Hinweis = neuererFehler is null ? null : "Ein neuerer Bericht ließ sich nicht lesen: " + neuererFehler,
        };
    }

    private async Task<(EngineErgebnis? Ergebnis, List<EngineEreignis> Ereignisse, string? Fehler)> EngineAusfuehrenAsync(
        EngineAuftrag auftrag, CancellationToken abbruch)
    {
        var engine = _engine!;
        var ereignisse = new List<EngineEreignis>();
        var sperre = new object();
        void Sammeln(IReadOnlyList<EngineEreignis> stapel)
        {
            lock (sperre)
            {
                ereignisse.AddRange(stapel);
            }
        }
        Task<EngineErgebnis> Starten() => engine(auftrag, Sammeln, abbruch);

        EngineErgebnis? ergebnis = null;
        string? fehler = null;
        try
        {
            ergebnis = _dispatcher is null || _dispatcher.CheckAccess()
                ? await Starten().ConfigureAwait(false)
                : await _dispatcher.InvokeAsync(Starten).Task.Unwrap().ConfigureAwait(false);
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            fehler = "Die Engine ließ sich nicht abfragen: " + ex.Message;
        }
        abbruch.ThrowIfCancellationRequested();
        lock (sperre)
        {
            return (ergebnis, ereignisse.ToList(), fehler);
        }
    }
}

internal sealed class ZwischenspeicherQuelle : IScanDatenQuelle
{
    private readonly IScanDatenQuelle _quelle;
    private readonly object _sperre = new();
    private Task<BerichtStand>? _berichte;
    private Task<StatusDaten>? _status;
    private Task<QuarantaeneDaten>? _quarantaene;

    public ZwischenspeicherQuelle(IScanDatenQuelle quelle)
    {
        _quelle = quelle ?? throw new ArgumentNullException(nameof(quelle));
    }

    public void Leeren()
    {
        lock (_sperre)
        {
            _berichte = null;
            _status = null;
            _quarantaene = null;
        }
    }

    public Task<BerichtStand> BerichteLadenAsync(CancellationToken abbruch)
    {
        lock (_sperre)
        {
            return Gueltig(_berichte) ? _berichte! : _berichte = _quelle.BerichteLadenAsync(abbruch);
        }
    }

    public Task<StatusDaten> StatusLadenAsync(CancellationToken abbruch)
    {
        lock (_sperre)
        {
            return Gueltig(_status) ? _status! : _status = _quelle.StatusLadenAsync(abbruch);
        }
    }

    public Task<QuarantaeneDaten> QuarantaeneLadenAsync(CancellationToken abbruch)
    {
        lock (_sperre)
        {
            return Gueltig(_quarantaene) ? _quarantaene! : _quarantaene = _quelle.QuarantaeneLadenAsync(abbruch);
        }
    }

    private static bool Gueltig(Task? t) => t is not null && !t.IsFaulted && !t.IsCanceled;
}
