using System.Globalization;
using Onidev.Shield.Assistent.Sicherheit;
using Onidev.Shield.Assistent.Werkzeuge;

namespace Onidev.Shield.Assistent.Gespraech;

internal sealed class GespraechsSteuerung : IAsyncDisposable
{
    public const int MaxFrageZeichen = 20_000;
    public const int MaxWerkzeugRunden = 25;
    public const string StoppMeldung = "Du hast die Antwort angehalten.";
    public const string UngueltigerAufrufText = "Werkzeugaufruf mit ungültiger Eingabe, nicht ausgeführt";
    public const string LadeFehlerText = "Das gespeicherte Gespräch ließ sich nicht laden.";
    internal static readonly TimeSpan UnterbrechenZeitlimit = TimeSpan.FromSeconds(10);

    private readonly IAssistentTransport _transport;
    private readonly WerkzeugKatalog _werkzeuge;
    private readonly CancellationTokenSource _ladeAbbruch = new();
    private IAssistentSitzung? _sitzung;
    private SitzungsOptionen? _sitzungsOptionen;
    private CancellationTokenSource? _laufAbbruch;
    private Task _lauf = Task.CompletedTask;
    private Task _laden = Task.CompletedTask;
    private bool _entsorgt;

    public GespraechsSteuerung(IAssistentTransport transport, WerkzeugKatalog werkzeuge)
    {
        _transport = transport ?? throw new ArgumentNullException(nameof(transport));
        _werkzeuge = werkzeuge ?? throw new ArgumentNullException(nameof(werkzeuge));
    }

    public GespraechsVerlauf Verlauf { get; private set; } = new();

    public TokenVerbrauch Verbrauch { get; private set; } = new();

    public bool Laeuft { get; private set; }

    public bool Laedt { get; private set; }

    public bool HatSitzung => _sitzung is not null;

    public event EventHandler? ZustandGeaendert;

    public async Task FrageStellenAsync(string frage, AssistentModell modell, bool websucheErlaubt, bool wiederholung = false)
    {
        ArgumentNullException.ThrowIfNull(modell);
        if (Laeuft)
        {
            throw new InvalidOperationException("Es läuft schon eine Frage.");
        }
        if (Laedt)
        {
            throw new InvalidOperationException("Das gespeicherte Gespräch wird noch geladen.");
        }
        var text = frage?.Trim() ?? "";
        if (text.Length == 0)
        {
            return;
        }
        if (text.Length > MaxFrageZeichen)
        {
            Verlauf.Hinzufuegen(new HinweisEintrag(HinweisArt.Fehler,
                "Die Frage ist zu lang (höchstens " + MaxFrageZeichen.ToString("N0", CultureInfo.GetCultureInfo("de-DE")) + " Zeichen)."));
            return;
        }

        var fertig = new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously);
        _lauf = fertig.Task;
        using var laufAbbruch = new CancellationTokenSource();
        _laufAbbruch = laufAbbruch;
        var abbruch = laufAbbruch.Token;
        Laeuft = true;
        var verlauf = Verlauf;
        var abschnitte = new List<ClaudeAntwort>();
        ClaudeAntwort? aktuell = null;
        ZustandMelden();
        verlauf.Hinzufuegen(new NutzerNachricht(text, wiederholung ? modell : null));
        _werkzeuge.NeueFrage();
        try
        {
            var sitzung = await SitzungHolenAsync(new SitzungsOptionen(modell, websucheErlaubt, SystemPrompt.Text, _werkzeuge.Definitionen), abbruch)
                .ConfigureAwait(true);
            SitzungsEingabe eingabe = new FrageEingabe(text) { WiederholtMit = wiederholung ? modell : null };
            for (var runde = 0; ; runde++)
            {
                var aufrufe = new List<WerkzeugAufruf>();
                ZugEnde? ende = null;
                await foreach (var ereignis in sitzung.SendenAsync(eingabe, abbruch).WithCancellation(abbruch).ConfigureAwait(true))
                {
                    switch (ereignis)
                    {
                        case TextDelta delta:
                            if (aktuell is null)
                            {
                                aktuell = new ClaudeAntwort(modell, istFortsetzung: abschnitte.Count > 0);
                                abschnitte.Add(aktuell);
                                verlauf.Hinzufuegen(aktuell);
                            }
                            aktuell.Puffern(delta.Text);
                            break;
                        case WerkzeugAufruf aufruf:
                            aufrufe.Add(aufruf);
                            break;
                        case ServerWerkzeugSchritt schritt:
                            AbschnittBeenden(ref aktuell);
                            verlauf.Hinzufuegen(new WerkzeugSchritt(schritt.Text, istServerWerkzeug: true));
                            break;
                        case NutzungEreignis nutzung:
                            Verbrauch.Addieren(nutzung);
                            ZustandMelden();
                            break;
                        case ZugEnde zugEnde:
                            ende = zugEnde;
                            break;
                    }
                    if (ende is not null)
                    {
                        break;
                    }
                }
                abbruch.ThrowIfCancellationRequested();

                if (ende is null)
                {
                    Scheitern(verlauf, abschnitte, FehlerAbbildung.Text(FehlerArt.AntwortAbgebrochen, modell));
                    return;
                }
                switch (ende.Grund)
                {
                    case ZugEndeGrund.Fertig:
                        AbschnittBeenden(ref aktuell);
                        if (!string.IsNullOrWhiteSpace(ende.Hinweis))
                        {
                            verlauf.Hinzufuegen(new HinweisEintrag(HinweisArt.Info, ende.Hinweis));
                        }
                        return;

                    case ZugEndeGrund.WerkzeugErgebnisseNoetig:
                        AbschnittBeenden(ref aktuell);
                        if (aufrufe.Count == 0)
                        {
                            Scheitern(verlauf, abschnitte, FehlerAbbildung.Text(FehlerArt.Unbekannt, modell));
                            return;
                        }
                        if (runde >= MaxWerkzeugRunden)
                        {
                            Scheitern(verlauf, abschnitte, FehlerAbbildung.Text(FehlerArt.ZuVieleSchritte, modell));
                            await UnterbrechenBestEffortAsync(sitzung).ConfigureAwait(true);
                            return;
                        }
                        var ergebnisse = new List<WerkzeugAntwort>(aufrufe.Count);
                        foreach (var aufruf in aufrufe)
                        {
                            if (aufruf.FehlerInhalt is { } fehlerInhalt)
                            {
                                verlauf.Hinzufuegen(new WerkzeugSchritt(UngueltigerAufrufText, istServerWerkzeug: false));
                                ergebnisse.Add(new WerkzeugAntwort(aufruf.AufrufId, fehlerInhalt, IstFehler: true));
                                continue;
                            }
                            verlauf.Hinzufuegen(new WerkzeugSchritt(WerkzeugKatalog.SchrittText(aufruf.Name, aufruf.EingabeJson), istServerWerkzeug: false));
                            var ergebnis = await _werkzeuge.AusfuehrenAsync(aufruf.Name, aufruf.EingabeJson, abbruch).ConfigureAwait(true);
                            ergebnisse.Add(new WerkzeugAntwort(aufruf.AufrufId, ergebnis.Inhalt, ergebnis.IstFehler));
                        }
                        eingabe = new WerkzeugErgebnisEingabe(ergebnisse);
                        continue;

                    case ZugEndeGrund.Abgelehnt:
                        AbschnittBeenden(ref aktuell);
                        foreach (var a in abschnitte)
                        {
                            a.StatusSetzen(AntwortStatus.Abgelehnt);
                        }
                        verlauf.Hinzufuegen(new HinweisEintrag(HinweisArt.Ablehnung, FehlerAbbildung.AblehnungsText(ende.Kategorie))
                        {
                            WiederholungsModell = modell == AssistentModelle.Fable ? AssistentModelle.Opus : null,
                            WiederholungsFrage = text,
                        });
                        return;

                    case ZugEndeGrund.Unterbrochen:
                        AbbruchEintragen(verlauf, abschnitte, FehlerAbbildung.Text(FehlerArt.AntwortAbgebrochen));
                        return;

                    case ZugEndeGrund.Fehler:
                        Scheitern(verlauf, abschnitte, FehlerAbbildung.Text(ende.Fehler ?? FehlerArt.Unbekannt, modell));
                        return;

                    default:
                        Scheitern(verlauf, abschnitte, FehlerAbbildung.Text(FehlerArt.AntwortAbgebrochen, modell));
                        return;
                }
            }
        }
        catch (OperationCanceledException) when (abbruch.IsCancellationRequested)
        {
            AbbruchEintragen(verlauf, abschnitte, StoppMeldung);
            if (_sitzung is { } sitzung)
            {
                await UnterbrechenBestEffortAsync(sitzung).ConfigureAwait(true);
            }
        }
        catch (Exception ex) when (ex is not OperationCanceledException || !abbruch.IsCancellationRequested)
        {
            Scheitern(verlauf, abschnitte, FehlerAbbildung.Meldung(ex, modell));
        }
        finally
        {
            foreach (var a in abschnitte)
            {
                if (a.Status == AntwortStatus.Laeuft)
                {
                    a.StatusSetzen(AntwortStatus.Fertig);
                }
            }
            _laufAbbruch = null;
            Laeuft = false;
            ZustandMelden();
            fertig.TrySetResult();
        }
    }

    public void Abbrechen()
    {
        try
        {
            _laufAbbruch?.Cancel();
        }
        catch (ObjectDisposedException)
        {
        }
    }

    public async Task<string?> GespraechLadenAsync()
    {
        if (Laedt || Laeuft || _sitzung is not null || _entsorgt)
        {
            return null;
        }
        var fertig = new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously);
        _laden = fertig.Task;
        Laedt = true;
        ZustandMelden();
        try
        {
            GeladenesGespraech? geladen;
            try
            {
                geladen = await _transport.GespraechLadenAsync(_ladeAbbruch.Token).ConfigureAwait(true);
            }
            catch (OperationCanceledException) when (_ladeAbbruch.IsCancellationRequested)
            {
                return null;
            }
            catch (Exception ex) when (ex is InvalidDataException or IOException or UnauthorizedAccessException)
            {
                return LadeFehlerText + " " + Geheimnisfilter.Schwaerzen(ex.Message);
            }
            if (geladen is null)
            {
                return null;
            }
            if (_entsorgt)
            {
                await geladen.Sitzung.DisposeAsync().ConfigureAwait(true);
                return null;
            }
            var verlauf = new GespraechsVerlauf();
            foreach (var eintrag in geladen.Eintraege)
            {
                verlauf.Hinzufuegen(eintrag);
            }
            var verbrauch = new TokenVerbrauch();
            verbrauch.Addieren(geladen.Verbrauch);
            Verlauf = verlauf;
            Verbrauch = verbrauch;
            _sitzung = geladen.Sitzung;
            _sitzungsOptionen = null;
            return null;
        }
        finally
        {
            Laedt = false;
            if (!_entsorgt)
            {
                ZustandMelden();
            }
            fertig.TrySetResult();
        }
    }

    public async Task<string?> NeuesGespraechAsync()
    {
        await _laden.ConfigureAwait(true);
        await LaufBeendenAsync().ConfigureAwait(true);
        if (_sitzung is { } alt)
        {
            try
            {
                using var zeitlimit = new CancellationTokenSource(UnterbrechenZeitlimit);
                await alt.LoeschenAsync(zeitlimit.Token).ConfigureAwait(true);
            }
            catch (Exception ex) when (ex is not OutOfMemoryException)
            {
                return "Das bisherige Gespräch ließ sich auf diesem PC nicht löschen. " + LoeschGrund(ex);
            }
            _sitzung = null;
            _sitzungsOptionen = null;
            await alt.DisposeAsync().ConfigureAwait(true);
        }
        Verlauf = new GespraechsVerlauf();
        Verbrauch = new TokenVerbrauch();
        ZustandMelden();
        return null;
    }

    public async Task<string?> GespraechLoeschenAsync(CancellationToken abbruch)
    {
        await _laden.WaitAsync(abbruch).ConfigureAwait(true);
        await LaufBeendenAsync().ConfigureAwait(true);
        if (_sitzung is { } sitzung)
        {
            try
            {
                await sitzung.LoeschenAsync(abbruch).ConfigureAwait(true);
            }
            catch (Exception ex) when (ex is not OperationCanceledException)
            {
                return "Das Gespräch ließ sich auf diesem PC nicht löschen. " + LoeschGrund(ex);
            }
            _sitzung = null;
            _sitzungsOptionen = null;
            await sitzung.DisposeAsync().ConfigureAwait(true);
        }
        Verlauf = new GespraechsVerlauf();
        Verbrauch = new TokenVerbrauch();
        ZustandMelden();
        return null;
    }

    public async ValueTask DisposeAsync()
    {
        if (_entsorgt)
        {
            return;
        }
        _entsorgt = true;
        Abbrechen();
        _ladeAbbruch.Cancel();
        try
        {
            await _laden.ConfigureAwait(false);
            await _lauf.ConfigureAwait(false);
        }
        catch (Exception ex) when (ex is OperationCanceledException or AssistentTransportFehler)
        {
        }
        _ladeAbbruch.Dispose();
        if (_sitzung is { } sitzung)
        {
            _sitzung = null;
            await sitzung.DisposeAsync().ConfigureAwait(false);
        }
        (_transport as IDisposable)?.Dispose();
    }

    private static string LoeschGrund(Exception ex) =>
        ex is IOException or UnauthorizedAccessException
            ? Geheimnisfilter.Schwaerzen(ex.Message)
            : "Versuch es noch einmal.";

    private async Task<IAssistentSitzung> SitzungHolenAsync(SitzungsOptionen optionen, CancellationToken abbruch)
    {
        if (_sitzung is null)
        {
            _sitzung = await _transport.SitzungStartenAsync(optionen, abbruch).ConfigureAwait(true);
            _sitzungsOptionen = optionen;
            ZustandMelden();
        }
        else if (_sitzungsOptionen is not { } bisher
            || bisher.Modell != optionen.Modell
            || bisher.WebsucheErlaubt != optionen.WebsucheErlaubt)
        {
            await _sitzung.OptionenAendernAsync(optionen, abbruch).ConfigureAwait(true);
            _sitzungsOptionen = optionen;
        }
        return _sitzung;
    }

    private async Task LaufBeendenAsync()
    {
        if (Laeuft)
        {
            Abbrechen();
            await _lauf.ConfigureAwait(true);
        }
    }

    private static void AbschnittBeenden(ref ClaudeAntwort? aktuell)
    {
        aktuell?.StatusSetzen(AntwortStatus.Fertig);
        aktuell = null;
    }

    private static void Scheitern(GespraechsVerlauf verlauf, List<ClaudeAntwort> abschnitte, string meldung)
    {
        foreach (var a in abschnitte)
        {
            if (a.Status == AntwortStatus.Laeuft)
            {
                a.StatusSetzen(AntwortStatus.Fehler);
            }
        }
        verlauf.Hinzufuegen(new HinweisEintrag(HinweisArt.Fehler, meldung));
    }

    private static void AbbruchEintragen(GespraechsVerlauf verlauf, List<ClaudeAntwort> abschnitte, string meldung)
    {
        foreach (var a in abschnitte)
        {
            if (a.Status == AntwortStatus.Laeuft)
            {
                a.StatusSetzen(AntwortStatus.Abgebrochen);
            }
        }
        verlauf.Hinzufuegen(new HinweisEintrag(HinweisArt.Abgebrochen, meldung));
    }

    private static async Task UnterbrechenBestEffortAsync(IAssistentSitzung sitzung)
    {
        using var zeitlimit = new CancellationTokenSource(UnterbrechenZeitlimit);
        try
        {
            await sitzung.UnterbrechenAsync(zeitlimit.Token).ConfigureAwait(true);
        }
        catch (Exception ex) when (ex is not OutOfMemoryException)
        {
        }
    }

    private void ZustandMelden() => ZustandGeaendert?.Invoke(this, EventArgs.Empty);
}
