using System.Net.Http;
using System.Runtime.CompilerServices;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;
using Anthropic;
using Anthropic.Core;
using Anthropic.Exceptions;
using Anthropic.Helpers;
using Anthropic.Models.Messages;
using Onidev.Shield.Assistent.Sicherheit;
using Onidev.Shield.Assistent.Werkzeuge;

namespace Onidev.Shield.Assistent.Gespraech;

internal sealed class MessagesTransport : IAssistentTransport, IDisposable
{
    public const string WebsucheTyp = "web_search_20260209";

    public const string WebsucheName = "web_search";

    public const int WebsucheMaxSuchen = 5;

    public const long MaxTokens = 64_000;

    public const int MaxFortsetzungen = 5;

    internal static readonly TimeSpan StandardLeerlauf = TimeSpan.FromMinutes(10);

    private readonly SchluesselSpeicher _schluessel;
    private readonly HttpClient _http;
    private readonly int? _maxWiederholungen;
    private readonly TimeSpan? _zeitlimit;
    private int _entsorgt;

    public MessagesTransport(SchluesselSpeicher schluessel, GespraechsSpeicher speicher)
        : this(schluessel, speicher, NeuerHandler(), maxWiederholungen: null, zeitlimit: null, StandardLeerlauf)
    {
    }

    internal MessagesTransport(
        SchluesselSpeicher schluessel,
        GespraechsSpeicher speicher,
        HttpMessageHandler handler,
        int? maxWiederholungen,
        TimeSpan? zeitlimit,
        TimeSpan leerlauf)
    {
        _schluessel = schluessel ?? throw new ArgumentNullException(nameof(schluessel));
        Speicher = speicher ?? throw new ArgumentNullException(nameof(speicher));
        ArgumentNullException.ThrowIfNull(handler);
        _maxWiederholungen = maxWiederholungen;
        _zeitlimit = zeitlimit;
        Leerlauf = leerlauf > TimeSpan.Zero ? leerlauf : StandardLeerlauf;
        _http = new HttpClient(new LebenszeichenHandler(handler, Lebenszeichen), disposeHandler: true)
        {
            Timeout = System.Threading.Timeout.InfiniteTimeSpan,
        };
    }

    internal GespraechsSpeicher Speicher { get; }

    internal Lebenszeichen Lebenszeichen { get; } = new();

    internal TimeSpan Leerlauf { get; }

    public Task<IAssistentSitzung> SitzungStartenAsync(SitzungsOptionen optionen, CancellationToken abbruch)
    {
        ArgumentNullException.ThrowIfNull(optionen);
        ObjectDisposedException.ThrowIf(Volatile.Read(ref _entsorgt) != 0, this);
        abbruch.ThrowIfCancellationRequested();
        SchluesselLaden();
        return Task.FromResult<IAssistentSitzung>(new MessagesSitzung(this, GespraechsDaten.Neu(), optionen));
    }

    public Task<GeladenesGespraech?> GespraechLadenAsync(CancellationToken abbruch) => Task.Run(() => GespraechLaden(), abbruch);

    internal GeladenesGespraech? GespraechLaden()
    {
        ObjectDisposedException.ThrowIf(Volatile.Read(ref _entsorgt) != 0, this);
        var daten = Speicher.NeuestesLaden();
        if (daten is null)
        {
            return null;
        }
        var sitzung = new MessagesSitzung(this, daten, optionen: null);
        var eintraege = sitzung.Anzeige();
        return eintraege.Count == 0 ? null : new GeladenesGespraech(sitzung, eintraege, daten.Verbrauch.AlsEreignis());
    }

    public void Dispose()
    {
        if (Interlocked.Exchange(ref _entsorgt, 1) == 0)
        {
            _http.Dispose();
        }
    }

    internal string SchluesselLaden()
    {
        string? schluessel;
        try
        {
            schluessel = _schluessel.Laden();
        }
        catch (InvalidDataException ex)
        {
            throw new AssistentTransportFehler(FehlerArt.KeinSchluessel, ex.Message, ex);
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
            throw new AssistentTransportFehler(FehlerArt.KeinSchluessel, "Der gespeicherte Schlüssel ist nicht lesbar. Trag ihn neu ein.", ex);
        }
        if (string.IsNullOrWhiteSpace(schluessel))
        {
            throw new AssistentTransportFehler(FehlerArt.KeinSchluessel);
        }
        return schluessel;
    }

    internal AnthropicClient ClientErzeugen(string schluessel) => new()
    {
        ApiKey = schluessel,
        BaseUrl = EnvironmentUrl.Production,
        HttpClient = _http,
        MaxRetries = _maxWiederholungen,
        Timeout = _zeitlimit,
        OpenTelemetry = false,
    };

    private static SocketsHttpHandler NeuerHandler() => new()
    {
        AllowAutoRedirect = false,
        UseCookies = false,
        ConnectTimeout = TimeSpan.FromSeconds(30),
    };
}

internal sealed class MessagesSitzung : IAssistentSitzung
{
    private const string TypText = "text";
    private const string TypThinking = "thinking";
    private const string TypRedactedThinking = "redacted_thinking";
    private const string TypToolUse = "tool_use";
    private const string TypServerToolUse = "server_tool_use";
    private const string KeineAntwort = "Claude hat keine Antwort geschrieben. Versuch es noch einmal.";

    private static readonly JsonElement LeereListe = JsonSerializer.SerializeToElement(Array.Empty<int>());

    private readonly MessagesTransport _transport;
    private readonly object _sperre = new();
    private readonly GespraechsDaten _daten;
    private SitzungsOptionen? _optionen;

    private int? _zugStart;

    private List<string>? _offen;

    private CancellationTokenSource? _laufAbbruch;
    private TaskCompletionSource? _laufEnde;
    private bool _laeuft;
    private bool _geloescht;
    private bool _entsorgt;

    internal MessagesSitzung(MessagesTransport transport, GespraechsDaten daten, SitzungsOptionen? optionen)
    {
        _transport = transport ?? throw new ArgumentNullException(nameof(transport));
        _daten = daten ?? throw new ArgumentNullException(nameof(daten));
        _optionen = optionen;
        Reparieren();
    }

    internal IReadOnlyList<NachrichtDaten> Nachrichten
    {
        get
        {
            lock (_sperre)
            {
                return _daten.Nachrichten.ToList();
            }
        }
    }

    internal string Id => _daten.Id;

    public async IAsyncEnumerable<TransportEreignis> SendenAsync(
        SitzungsEingabe eingabe, [EnumeratorCancellation] CancellationToken abbruch)
    {
        ArgumentNullException.ThrowIfNull(eingabe);
        CancellationTokenSource laufAbbruch;
        TaskCompletionSource laufEnde;
        lock (_sperre)
        {
            Beginnen(eingabe);
            laufAbbruch = new CancellationTokenSource();
            laufEnde = new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously);
            _laufAbbruch = laufAbbruch;
            _laufEnde = laufEnde;
            _laeuft = true;
        }

        var sauber = false;
        try
        {
            using var waechter = new LeerlaufWaechter(_transport.Lebenszeichen, _transport.Leerlauf);
            using var verbund = CancellationTokenSource.CreateLinkedTokenSource(abbruch, laufAbbruch.Token, waechter.Token);
            for (var fortsetzung = 0; ; fortsetzung++)
            {
                var schluessel = _transport.SchluesselLaden();
                MessageCreateParams parameter;
                string modellId;
                lock (_sperre)
                {
                    var optionen = _optionen!;
                    VorspannAbgleichen(optionen, schluessel);
                    parameter = ParameterBauen(optionen, _daten.Nachrichten);
                    modellId = optionen.Modell.Id;
                }
                var client = _transport.ClientErzeugen(schluessel);
                var sammler = new MessageContentAggregator();
                var bloecke = new Dictionary<long, BlockStand>();
                var ausgaben = new List<TransportEreignis>();
                var unterbrochen = false;
                string? kaputt = null;
                waechter.Neustart();

                var zeiger = sammler.CollectAsync(client.Messages.CreateStreaming(parameter, verbund.Token))
                    .GetAsyncEnumerator(verbund.Token);
                await using (zeiger.ConfigureAwait(false))
                {
                    while (true)
                    {
                        try
                        {
                            if (!await zeiger.MoveNextAsync().ConfigureAwait(false))
                            {
                                break;
                            }
                            Verarbeiten(zeiger.Current, bloecke, ausgaben);
                        }
                        catch (OperationCanceledException) when (!abbruch.IsCancellationRequested && laufAbbruch.IsCancellationRequested)
                        {
                            unterbrochen = true;
                            break;
                        }
                        catch (OperationCanceledException ex) when (!abbruch.IsCancellationRequested
                            && (waechter.Abgelaufen || ex.InnerException is TimeoutException))
                        {
                            throw new AssistentTransportFehler(FehlerArt.Zeitueberschreitung, null, ex);
                        }
                        catch (AnthropicInvalidDataException ex)
                        {
                            kaputt = Geheimnisfilter.Schwaerzen(ex.Message);
                            break;
                        }
                        foreach (var ausgabe in ausgaben)
                        {
                            yield return ausgabe;
                        }
                        ausgaben.Clear();
                    }
                }

                if (unterbrochen)
                {
                    lock (_sperre)
                    {
                        ZugZuruecknehmen();
                        Speichern();
                        sauber = true;
                    }
                    yield return new ZugEnde(ZugEndeGrund.Unterbrochen);
                    yield break;
                }

                IReadOnlyDictionary<string, JsonElement>? roh = null;
                if (kaputt is null)
                {
                    try
                    {
                        roh = sammler.Message().RawData;
                    }
                    catch (AnthropicInvalidDataException ex)
                    {
                        kaputt = Geheimnisfilter.Schwaerzen(ex.Message);
                    }
                }
                if (roh is null)
                {
                    lock (_sperre)
                    {
                        ZugZuruecknehmen();
                        Speichern();
                        sauber = true;
                    }
                    yield return new ZugEnde(ZugEndeGrund.Fehler) { Fehler = FehlerArt.AntwortAbgebrochen, Detail = kaputt };
                    yield break;
                }

                var inhalt = roh.TryGetValue("content", out var c) && c.ValueKind == JsonValueKind.Array ? c.Clone() : LeereListe;
                var grund = roh.TryGetValue("stop_reason", out var s) && s.ValueKind == JsonValueKind.String ? s.GetString() : null;
                var nutzung = NutzungLesen(roh);
                lock (_sperre)
                {
                    _daten.Verbrauch.Addieren(nutzung);
                }
                yield return nutzung;
                abbruch.ThrowIfCancellationRequested();

                ZugEnde ende;
                switch (grund)
                {
                    case "end_turn":
                    case "stop_sequence":
                    {
                        string? hinweis;
                        lock (_sperre)
                        {
                            hinweis = Abschliessen(inhalt, modellId);
                            sauber = true;
                        }
                        yield return new ZugEnde(ZugEndeGrund.Fertig) { Hinweis = hinweis };
                        yield break;
                    }

                    case "tool_use":
                    {
                        List<WerkzeugAufruf> aufrufe;
                        lock (_sperre)
                        {
                            aufrufe = WerkzeugAufrufe(inhalt, bloecke, _optionen!.Werkzeuge);
                            if (aufrufe.Count > 0)
                            {
                                AntwortAnhaengen(inhalt, modellId);
                                _offen = aufrufe.Select(a => a.AufrufId).ToList();
                                sauber = true;
                            }
                        }
                        if (aufrufe.Count == 0)
                        {
                            ende = new ZugEnde(ZugEndeGrund.Fehler)
                            {
                                Fehler = FehlerArt.Unbekannt,
                                Detail = "stop_reason tool_use ohne eigenen Werkzeugaufruf",
                            };
                            break;
                        }
                        foreach (var aufruf in aufrufe)
                        {
                            yield return aufruf;
                        }
                        yield return new ZugEnde(ZugEndeGrund.WerkzeugErgebnisseNoetig);
                        yield break;
                    }

                    case "pause_turn" when fortsetzung < MessagesTransport.MaxFortsetzungen && inhalt.GetArrayLength() > 0:
                        lock (_sperre)
                        {
                            AntwortAnhaengen(inhalt, modellId);
                        }
                        continue;

                    case "pause_turn":
                        ende = new ZugEnde(ZugEndeGrund.Fehler) { Fehler = FehlerArt.ZuVieleSchritte, Detail = "pause_turn" };
                        break;

                    case "max_tokens":
                        ende = new ZugEnde(ZugEndeGrund.Fehler) { Fehler = FehlerArt.BudgetErschoepft, Detail = "max_tokens" };
                        break;

                    case "refusal":
                        ende = new ZugEnde(ZugEndeGrund.Abgelehnt) { Kategorie = Kategorie(roh) };
                        break;

                    case "model_context_window_exceeded":
                        ende = new ZugEnde(ZugEndeGrund.Fehler) { Fehler = FehlerArt.ZuGross, Detail = grund };
                        break;

                    default:
                        ende = new ZugEnde(ZugEndeGrund.Fehler)
                        {
                            Fehler = FehlerArt.Unbekannt,
                            Detail = "stop_reason " + Kurz(UnsichtbareZeichen.SichtbarMachen(grund ?? "fehlt"), 60),
                        };
                        break;
                }

                lock (_sperre)
                {
                    ZugZuruecknehmen();
                    Speichern();
                    sauber = true;
                }
                yield return ende;
                yield break;
            }
        }
        finally
        {
            lock (_sperre)
            {
                if (!sauber)
                {
                    ZugZuruecknehmen();
                    Speichern();
                }
                _laeuft = false;
                _laufAbbruch = null;
                _laufEnde = null;
            }
            laufEnde.TrySetResult();
            laufAbbruch.Dispose();
        }
    }

    public Task OptionenAendernAsync(SitzungsOptionen optionen, CancellationToken abbruch)
    {
        ArgumentNullException.ThrowIfNull(optionen);
        lock (_sperre)
        {
            ObjectDisposedException.ThrowIf(_entsorgt, this);
            _optionen = optionen;
        }
        return Task.CompletedTask;
    }

    public async Task UnterbrechenAsync(CancellationToken abbruch)
    {
        lock (_sperre)
        {
            if (!_laeuft)
            {
                if (_zugStart is not null)
                {
                    ZugZuruecknehmen();
                    Speichern();
                }
                return;
            }
        }
        await LaufBeendenAsync(abbruch).ConfigureAwait(false);
    }

    public async Task LoeschenAsync(CancellationToken abbruch)
    {
        await LaufBeendenAsync(abbruch).ConfigureAwait(false);
        lock (_sperre)
        {
            var speicher = _transport.Speicher;
            speicher.Loeschen(_daten.Id);
            foreach (var id in speicher.Ids())
            {
                speicher.Loeschen(id);
            }
            _daten.Nachrichten.Clear();
            _daten.Verbrauch = new VerbrauchDaten();
            _daten.Vorspann = null;
            _zugStart = null;
            _offen = null;
            _geloescht = true;
        }
    }

    public ValueTask DisposeAsync()
    {
        CancellationTokenSource? lauf = null;
        lock (_sperre)
        {
            if (_entsorgt)
            {
                return ValueTask.CompletedTask;
            }
            _entsorgt = true;
            if (_laeuft)
            {
                lauf = _laufAbbruch;
            }
            else if (_zugStart is not null)
            {
                ZugZuruecknehmen();
                Speichern();
            }
        }
        Abbrechen(lauf);
        return ValueTask.CompletedTask;
    }

    internal IReadOnlyList<VerlaufEintrag> Anzeige()
    {
        lock (_sperre)
        {
            var eintraege = new List<VerlaufEintrag>();
            ClaudeAntwort? aktuell = null;
            var abschnitte = 0;
            foreach (var n in _daten.Nachrichten)
            {
                if (n.IstFrage)
                {
                    AbschnittBeenden(ref aktuell);
                    abschnitte = 0;
                    eintraege.Add(new NutzerNachricht(n.Inhalt.GetString() ?? "", AssistentModelle.Finden(n.WiederholtMit)));
                    continue;
                }
                if (!n.IstAntwort)
                {
                    continue;
                }
                var modell = AssistentModelle.Finden(n.Modell) ?? AssistentModelle.Standard;
                foreach (var block in Bloecke(n.Inhalt))
                {
                    var typ = Feld(block, "type");
                    if (string.Equals(typ, TypText, StringComparison.Ordinal))
                    {
                        var text = Feld(block, "text");
                        if (string.IsNullOrEmpty(text))
                        {
                            continue;
                        }
                        if (aktuell is null)
                        {
                            aktuell = new ClaudeAntwort(modell, istFortsetzung: abschnitte > 0);
                            abschnitte++;
                            eintraege.Add(aktuell);
                        }
                        aktuell.Puffern(text);
                    }
                    else if (string.Equals(typ, TypToolUse, StringComparison.Ordinal))
                    {
                        AbschnittBeenden(ref aktuell);
                        var eingabe = block.TryGetProperty("input", out var e) ? e.GetRawText() : null;
                        eintraege.Add(new WerkzeugSchritt(WerkzeugKatalog.SchrittText(Feld(block, "name") ?? "", eingabe), istServerWerkzeug: false));
                    }
                    else if (string.Equals(typ, TypServerToolUse, StringComparison.Ordinal)
                        && string.Equals(Feld(block, "name"), MessagesTransport.WebsucheName, StringComparison.Ordinal))
                    {
                        AbschnittBeenden(ref aktuell);
                        var anfrage = block.TryGetProperty("input", out var e) ? Feld(e, "query") : null;
                        eintraege.Add(new WerkzeugSchritt(WerkzeugKatalog.WebsucheText(anfrage), istServerWerkzeug: true));
                    }
                }
            }
            AbschnittBeenden(ref aktuell);
            return eintraege;
        }
    }

    private void Beginnen(SitzungsEingabe eingabe)
    {
        ObjectDisposedException.ThrowIf(_entsorgt, this);
        if (_geloescht)
        {
            throw new InvalidOperationException("Das Gespräch wurde gelöscht.");
        }
        if (_laeuft)
        {
            throw new InvalidOperationException("Es läuft schon eine Anfrage.");
        }
        if (_optionen is null)
        {
            throw new InvalidOperationException("Die Sitzung hat noch keine Optionen.");
        }
        switch (eingabe)
        {
            case FrageEingabe frage:
                ZugZuruecknehmen();
                _zugStart = _daten.Nachrichten.Count;
                _daten.Nachrichten.Add(NachrichtDaten.Frage(frage.Text, _optionen.Modell.Id, frage.WiederholtMit?.Id));
                break;
            case WerkzeugErgebnisEingabe ergebnisse:
                if (_offen is not { } offen || _zugStart is null)
                {
                    throw new InvalidOperationException("Es wartet kein Werkzeugaufruf auf Ergebnisse.");
                }
                _daten.Nachrichten.Add(NachrichtDaten.Mit(NachrichtDaten.Nutzer, ErgebnisBloecke(offen, ergebnisse.Antworten)));
                _offen = null;
                break;
            default:
                throw new ArgumentException("Unbekannte Eingabe.", nameof(eingabe));
        }
    }

    private void ZugZuruecknehmen()
    {
        if (_zugStart is { } start && start <= _daten.Nachrichten.Count)
        {
            _daten.Nachrichten.RemoveRange(start, _daten.Nachrichten.Count - start);
        }
        _zugStart = null;
        _offen = null;
    }

    private string? Abschliessen(JsonElement inhalt, string modellId)
    {
        if (inhalt.GetArrayLength() > 0)
        {
            AntwortAnhaengen(inhalt, modellId);
        }
        var liste = _daten.Nachrichten;
        var letzte = _zugStart is { } start && liste.Count > start + 1 ? liste[^1] : null;
        if (letzte is null || !letzte.IstAntwort || !HatText(letzte.Inhalt) || EnthaeltTyp(letzte.Inhalt, TypToolUse))
        {
            ZugZuruecknehmen();
            Speichern();
            return KeineAntwort;
        }
        _zugStart = null;
        _offen = null;
        return Speichern();
    }

    private void AntwortAnhaengen(JsonElement inhalt, string modellId)
    {
        var liste = _daten.Nachrichten;
        if (_zugStart is { } start && liste.Count > start + 1 && liste[^1].IstAntwort)
        {
            var bloecke = new List<JsonElement>(Bloecke(liste[^1].Inhalt));
            bloecke.AddRange(Bloecke(inhalt));
            liste[^1] = NachrichtDaten.Mit(NachrichtDaten.Assistent, JsonSerializer.SerializeToElement(bloecke), modellId);
        }
        else
        {
            liste.Add(NachrichtDaten.Mit(NachrichtDaten.Assistent, inhalt, modellId));
        }
    }

    private void VorspannAbgleichen(SitzungsOptionen optionen, string schluessel)
    {
        var vorspann = optionen.VorspannHash() + ":" + KontoKennung(schluessel);
        if (_daten.Vorspann is { } bisher && !string.Equals(bisher, vorspann, StringComparison.Ordinal))
        {
            ThinkingEntfernen();
        }
        _daten.Vorspann = vorspann;
    }

    private void ThinkingEntfernen()
    {
        var liste = _daten.Nachrichten;
        for (var i = 0; i < liste.Count; i++)
        {
            var n = liste[i];
            if (!n.IstAntwort || !Bloecke(n.Inhalt).Any(IstThinking))
            {
                continue;
            }
            var rest = Bloecke(n.Inhalt).Where(b => !IstThinking(b)).ToList();
            if (rest.Count == 0)
            {
                continue;
            }
            liste[i] = NachrichtDaten.Mit(NachrichtDaten.Assistent, JsonSerializer.SerializeToElement(rest), n.Modell);
        }
    }

    private void Reparieren()
    {
        var liste = _daten.Nachrichten;
        var gueltig = 0;
        var i = 0;
        while (i < liste.Count && liste[i].IstFrage)
        {
            var ende = -1;
            var j = i + 1;
            while (j < liste.Count && liste[j].IstAntwort && Bloecke(liste[j].Inhalt).Any(b => !IstThinking(b)))
            {
                if (!EnthaeltTyp(liste[j].Inhalt, TypToolUse))
                {
                    if (HatText(liste[j].Inhalt))
                    {
                        ende = j + 1;
                    }
                    break;
                }
                if (j + 1 >= liste.Count || !IstErgebnis(liste[j + 1]))
                {
                    break;
                }
                j += 2;
            }
            if (ende < 0)
            {
                break;
            }
            gueltig = ende;
            i = ende;
        }
        if (gueltig < liste.Count)
        {
            liste.RemoveRange(gueltig, liste.Count - gueltig);
        }
    }

    private string? Speichern()
    {
        if (_geloescht)
        {
            return null;
        }
        try
        {
            if (_daten.Nachrichten.Count == 0)
            {
                _transport.Speicher.Loeschen(_daten.Id);
            }
            else
            {
                _daten.Geaendert = DateTimeOffset.Now;
                _transport.Speicher.Speichern(_daten);
            }
            return null;
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or CryptographicException)
        {
            return "Der Verlauf ließ sich auf diesem PC nicht speichern. " + Geheimnisfilter.Schwaerzen(ex.Message);
        }
    }

    private async Task LaufBeendenAsync(CancellationToken abbruch)
    {
        CancellationTokenSource? lauf;
        Task? ende;
        lock (_sperre)
        {
            if (!_laeuft)
            {
                return;
            }
            lauf = _laufAbbruch;
            ende = _laufEnde?.Task;
        }
        Abbrechen(lauf);
        if (ende is not null)
        {
            await ende.WaitAsync(abbruch).ConfigureAwait(false);
        }
    }

    private static void Abbrechen(CancellationTokenSource? lauf)
    {
        try
        {
            lauf?.Cancel();
        }
        catch (ObjectDisposedException)
        {
        }
    }

    private static MessageCreateParams ParameterBauen(SitzungsOptionen optionen, List<NachrichtDaten> nachrichten)
    {
        var werkzeuge = new List<ToolUnion>(optionen.Werkzeuge.Count + 1);
        foreach (var w in optionen.Werkzeuge)
        {
            werkzeuge.Add(new Tool
            {
                Name = w.Name,
                Description = w.Beschreibung,
                InputSchema = InputSchema.FromRawUnchecked(Woerterbuch(JsonSerializer.SerializeToElement(w.Schema()))),
                EagerInputStreaming = true,
                Strict = w.Strikt,
            });
        }
        if (optionen.WebsucheErlaubt)
        {
            werkzeuge.Add(new WebSearchTool20260209 { MaxUses = MessagesTransport.WebsucheMaxSuchen });
        }
        var verlauf = new List<MessageParam>(nachrichten.Count);
        foreach (var n in nachrichten)
        {
            var roh = Woerterbuch(n.Nachricht);
            if (n.IstAntwort)
            {
                verlauf.Add(AssistantMessageParam.FromRawUnchecked(roh));
            }
            else
            {
                verlauf.Add(UserMessageParam.FromRawUnchecked(roh));
            }
        }
        return new MessageCreateParams
        {
            Model = optionen.Modell.Id,
            MaxTokens = MessagesTransport.MaxTokens,
            System = new List<TextBlockParam> { new() { Text = optionen.SystemPrompt, CacheControl = new CacheControlEphemeral() } },
            Tools = werkzeuge,
            Thinking = new ThinkingConfigAdaptive(),
            OutputConfig = new OutputConfig { Effort = EffortWert(optionen.Effort) },
            Messages = verlauf,
            CacheControl = new CacheControlEphemeral(),
        };
    }

    private static Effort EffortWert(string? effort) => effort switch
    {
        "low" => Effort.Low,
        "medium" => Effort.Medium,
        "xhigh" => Effort.Xhigh,
        "max" => Effort.Max,
        _ => Effort.High,
    };

    private static Dictionary<string, JsonElement> Woerterbuch(JsonElement objekt) =>
        objekt.Deserialize<Dictionary<string, JsonElement>>() ?? new Dictionary<string, JsonElement>();

    private static string KontoKennung(string schluessel) =>
        Convert.ToHexStringLower(SHA256.HashData(Encoding.UTF8.GetBytes("ONIDEV.Antifucker.Konto.v1\n" + schluessel)))[..16];

    private static void Verarbeiten(RawMessageStreamEvent ereignis, Dictionary<long, BlockStand> bloecke, List<TransportEreignis> ausgaben)
    {
        if (ereignis.TryPickContentBlockStart(out var start))
        {
            var block = start.ContentBlock.Json;
            bloecke[start.Index] = new BlockStand(Feld(block, "type"), Feld(block, "name"));
        }
        else if (ereignis.TryPickContentBlockDelta(out var delta))
        {
            if (delta.Delta.TryPickText(out var text))
            {
                if (!string.IsNullOrEmpty(text.Text))
                {
                    ausgaben.Add(new TextDelta(text.Text));
                }
            }
            else if (delta.Delta.TryPickInputJson(out var json) && bloecke.TryGetValue(delta.Index, out var stand))
            {
                stand.Anhaengen(json.PartialJson);
            }
        }
        else if (ereignis.TryPickContentBlockStop(out var stopp)
            && bloecke.TryGetValue(stopp.Index, out var fertig)
            && string.Equals(fertig.Typ, TypServerToolUse, StringComparison.Ordinal)
            && string.Equals(fertig.Name, MessagesTransport.WebsucheName, StringComparison.Ordinal))
        {
            ausgaben.Add(new ServerWerkzeugSchritt(WerkzeugKatalog.WebsucheText(Anfrage(fertig.Eingabe))));
        }
    }

    private static List<WerkzeugAufruf> WerkzeugAufrufe(
        JsonElement inhalt, Dictionary<long, BlockStand> bloecke, IReadOnlyList<WerkzeugDefinition> definitionen)
    {
        var aufrufe = new List<WerkzeugAufruf>();
        var index = 0L;
        foreach (var block in Bloecke(inhalt))
        {
            if (string.Equals(Feld(block, "type"), TypToolUse, StringComparison.Ordinal))
            {
                var id = Feld(block, "id") ?? "";
                var name = Feld(block, "name") ?? "";
                string roh;
                var zuGross = false;
                if (bloecke.TryGetValue(index, out var stand) && string.Equals(stand.Typ, TypToolUse, StringComparison.Ordinal))
                {
                    roh = stand.Eingabe;
                    zuGross = stand.ZuGross;
                }
                else
                {
                    roh = block.TryGetProperty("input", out var e) ? e.GetRawText() : "";
                }
                if (string.IsNullOrWhiteSpace(roh))
                {
                    roh = "{}";
                }
                var fehler = zuGross ? "Die Eingabe ist zu groß." : EingabeFehler(roh, name, definitionen);
                aufrufe.Add(new WerkzeugAufruf(id, name, roh) { FehlerInhalt = fehler is null ? null : FehlerInhalt(roh, fehler) });
            }
            index++;
        }
        return aufrufe;
    }

    private static string? EingabeFehler(string roh, string name, IReadOnlyList<WerkzeugDefinition> definitionen)
    {
        try
        {
            using var dokument = JsonDocument.Parse(roh);
            if (dokument.RootElement.ValueKind != JsonValueKind.Object)
            {
                return "Die Eingabe muss ein JSON-Objekt sein.";
            }
        }
        catch (JsonException)
        {
            return "Die Eingabe ist kein gültiges JSON (abgeschnitten oder fehlerhaft).";
        }
        foreach (var d in definitionen)
        {
            if (string.Equals(d.Name, name, StringComparison.Ordinal))
            {
                return EingabePruefung.Pruefen(roh, d.Felder, out _, out var fehler) ? null : fehler ?? "Ungültige Eingabe.";
            }
        }
        return null;
    }

    internal static string FehlerInhalt(string roh, string fehler)
    {
        var text = roh.Length <= EingabePruefung.MaxEingabeZeichen ? roh : roh[..EingabePruefung.MaxEingabeZeichen];
        return new JsonObject
        {
            ["INVALID_JSON"] = OhneHalbeZeichen(text),
            ["fehler"] = fehler,
        }.ToJsonString();
    }

    private static JsonElement ErgebnisBloecke(List<string> offen, IReadOnlyList<WerkzeugAntwort> antworten)
    {
        ArgumentNullException.ThrowIfNull(antworten);
        var liste = new JsonArray();
        foreach (var id in offen)
        {
            WerkzeugAntwort? antwort = null;
            foreach (var a in antworten)
            {
                if (string.Equals(a.AufrufId, id, StringComparison.Ordinal))
                {
                    antwort = a;
                    break;
                }
            }
            var block = new JsonObject
            {
                ["type"] = "tool_result",
                ["tool_use_id"] = id,
                ["content"] = OhneHalbeZeichen(string.IsNullOrEmpty(antwort?.Inhalt) ? "Für diesen Aufruf gibt es kein Ergebnis." : antwort.Inhalt),
            };
            if (antwort is null || antwort.IstFehler)
            {
                block["is_error"] = true;
            }
            liste.Add(block);
        }
        return JsonSerializer.SerializeToElement(liste);
    }

    private static NutzungEreignis NutzungLesen(IReadOnlyDictionary<string, JsonElement> roh)
    {
        if (!roh.TryGetValue("usage", out var u) || u.ValueKind != JsonValueKind.Object)
        {
            return new NutzungEreignis(0, 0, 0, 0);
        }
        return new NutzungEreignis(
            Zahl(u, "input_tokens"),
            Zahl(u, "output_tokens"),
            Zahl(u, "cache_read_input_tokens"),
            Zahl(u, "cache_creation_input_tokens"));
    }

    private static long Zahl(JsonElement objekt, string name) =>
        objekt.TryGetProperty(name, out var w) && w.ValueKind == JsonValueKind.Number && w.TryGetInt64(out var z) ? Math.Max(0, z) : 0;

    private static string? Kategorie(IReadOnlyDictionary<string, JsonElement> roh) =>
        roh.TryGetValue("stop_details", out var details) ? Feld(details, "category") : null;

    private static string? Anfrage(string json)
    {
        try
        {
            using var dokument = JsonDocument.Parse(json);
            return Feld(dokument.RootElement, "query");
        }
        catch (JsonException)
        {
            return null;
        }
    }

    private static IEnumerable<JsonElement> Bloecke(JsonElement inhalt)
    {
        if (inhalt.ValueKind != JsonValueKind.Array)
        {
            yield break;
        }
        foreach (var block in inhalt.EnumerateArray())
        {
            yield return block;
        }
    }

    private static string? Feld(JsonElement objekt, string name) =>
        objekt.ValueKind == JsonValueKind.Object && objekt.TryGetProperty(name, out var w) && w.ValueKind == JsonValueKind.String
            ? w.GetString()
            : null;

    private static bool IstThinking(JsonElement block) => Feld(block, "type") is TypThinking or TypRedactedThinking;

    private static bool EnthaeltTyp(JsonElement inhalt, string typ) =>
        Bloecke(inhalt).Any(b => string.Equals(Feld(b, "type"), typ, StringComparison.Ordinal));

    private static bool HatText(JsonElement inhalt) =>
        Bloecke(inhalt).Any(b => string.Equals(Feld(b, "type"), TypText, StringComparison.Ordinal)
            && !string.IsNullOrWhiteSpace(Feld(b, "text")));

    private static bool IstErgebnis(NachrichtDaten n) =>
        string.Equals(n.Rolle, NachrichtDaten.Nutzer, StringComparison.Ordinal) && n.Inhalt.ValueKind == JsonValueKind.Array;

    private static void AbschnittBeenden(ref ClaudeAntwort? aktuell)
    {
        aktuell?.StatusSetzen(AntwortStatus.Fertig);
        aktuell = null;
    }

    private static string OhneHalbeZeichen(string text) => Encoding.UTF8.GetString(Encoding.UTF8.GetBytes(text));

    private static string Kurz(string text, int max) => text.Length <= max ? text : string.Concat(text.AsSpan(0, max), "…");
}

internal sealed class BlockStand(string? typ, string? name)
{
    private readonly StringBuilder _eingabe = new();

    public string? Typ { get; } = typ;

    public string? Name { get; } = name;

    public bool ZuGross { get; private set; }

    public string Eingabe => _eingabe.ToString();

    public void Anhaengen(string? teil)
    {
        if (string.IsNullOrEmpty(teil) || ZuGross)
        {
            return;
        }
        var platz = EingabePruefung.MaxEingabeZeichen - _eingabe.Length;
        if (teil.Length <= platz)
        {
            _eingabe.Append(teil);
            return;
        }
        _eingabe.Append(teil, 0, platz);
        ZuGross = true;
    }
}

internal sealed class Lebenszeichen
{
    private long _letzte = Environment.TickCount64;

    public long Letzte => Interlocked.Read(ref _letzte);

    public void Melden() => Interlocked.Exchange(ref _letzte, Environment.TickCount64);
}

internal sealed class LebenszeichenHandler(HttpMessageHandler innen, Lebenszeichen zeichen) : DelegatingHandler(innen)
{
    protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken)
    {
        zeichen.Melden();
        var antwort = await base.SendAsync(request, cancellationToken).ConfigureAwait(false);
        zeichen.Melden();
        var alt = antwort.Content;
        var strom = await alt.ReadAsStreamAsync(cancellationToken).ConfigureAwait(false);
        var neu = new StreamContent(new MeldenderStrom(strom, alt, zeichen));
        foreach (var kopf in alt.Headers)
        {
            neu.Headers.TryAddWithoutValidation(kopf.Key, kopf.Value);
        }
        antwort.Content = neu;
        return antwort;
    }
}

internal sealed class MeldenderStrom(Stream innen, HttpContent besitzer, Lebenszeichen zeichen) : Stream
{
    public override bool CanRead => true;

    public override bool CanSeek => false;

    public override bool CanWrite => false;

    public override long Length => throw new NotSupportedException();

    public override long Position
    {
        get => throw new NotSupportedException();
        set => throw new NotSupportedException();
    }

    public override void Flush()
    {
    }

    public override int Read(byte[] buffer, int offset, int count) => Gemeldet(innen.Read(buffer, offset, count));

    public override int Read(Span<byte> buffer) => Gemeldet(innen.Read(buffer));

    public override async Task<int> ReadAsync(byte[] buffer, int offset, int count, CancellationToken cancellationToken) =>
        Gemeldet(await innen.ReadAsync(buffer.AsMemory(offset, count), cancellationToken).ConfigureAwait(false));

    public override async ValueTask<int> ReadAsync(Memory<byte> buffer, CancellationToken cancellationToken = default) =>
        Gemeldet(await innen.ReadAsync(buffer, cancellationToken).ConfigureAwait(false));

    public override long Seek(long offset, SeekOrigin origin) => throw new NotSupportedException();

    public override void SetLength(long value) => throw new NotSupportedException();

    public override void Write(byte[] buffer, int offset, int count) => throw new NotSupportedException();

    protected override void Dispose(bool disposing)
    {
        if (disposing)
        {
            innen.Dispose();
            besitzer.Dispose();
        }
        base.Dispose(disposing);
    }

    private int Gemeldet(int gelesen)
    {
        if (gelesen > 0)
        {
            zeichen.Melden();
        }
        return gelesen;
    }
}

internal sealed class LeerlaufWaechter : IDisposable
{
    private readonly Lebenszeichen _zeichen;
    private readonly long _grenzeMs;
    private readonly CancellationTokenSource _abbruch = new();
    private readonly System.Threading.Timer _uhr;
    private long _start = Environment.TickCount64;
    private int _abgelaufen;

    public LeerlaufWaechter(Lebenszeichen zeichen, TimeSpan grenze)
    {
        _zeichen = zeichen ?? throw new ArgumentNullException(nameof(zeichen));
        _grenzeMs = Math.Max(1, (long)grenze.TotalMilliseconds);
        var takt = TimeSpan.FromMilliseconds(Math.Clamp(grenze.TotalMilliseconds / 4, 10, 1000));
        _uhr = new System.Threading.Timer(Pruefen, null, takt, takt);
    }

    public CancellationToken Token => _abbruch.Token;

    public bool Abgelaufen => Volatile.Read(ref _abgelaufen) != 0;

    public void Neustart() => Interlocked.Exchange(ref _start, Environment.TickCount64);

    public void Dispose()
    {
        _uhr.Dispose();
        _abbruch.Dispose();
    }

    private void Pruefen(object? zustand)
    {
        var letzte = Math.Max(Interlocked.Read(ref _start), _zeichen.Letzte);
        if (Environment.TickCount64 - letzte <= _grenzeMs || Abgelaufen)
        {
            return;
        }
        Interlocked.Exchange(ref _abgelaufen, 1);
        try
        {
            _abbruch.Cancel();
        }
        catch (ObjectDisposedException)
        {
        }
        catch (AggregateException)
        {
        }
    }
}
