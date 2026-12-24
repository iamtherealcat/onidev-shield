using System.Collections.ObjectModel;
using System.Globalization;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using System.Windows.Input;
using System.Windows.Threading;
using Onidev.Shield.Assistent.Darstellung;
using Onidev.Shield.Assistent.Einstellungen;
using Onidev.Shield.Assistent.Gespraech;
using Onidev.Shield.Assistent.Sicherheit;
using Onidev.Shield.Core.Engine;

namespace Onidev.Shield.Assistent.Oberflaeche;

public sealed class AssistentViewModel : BeobachtbaresObjekt, IDisposable
{
    public const string SchluesselSeite = "https://platform.claude.com/settings/keys";

    public const string DatenText =
        "Der Verlauf liegt nur auf diesem PC, verschlüsselt für dein Windows-Konto. "
        + "Jede Frage geht zusammen mit dem bisherigen Gespräch und Daten aus deinen Scans (Dateipfade, Registry-Einträge, Hashes, "
        + "Ausschnitte aus Dateien) an Anthropic und wird dort nach Anthropics Regeln verarbeitet. "
        + "Claude Fable 5.2 setzt dabei eine Datenaufbewahrung von 30 Tagen voraus. "
        + "Löschen entfernt den Verlauf hier.";

    public const string EinwilligungsText = "Bevor du fragst: " + DatenText;

    public const string EinwilligungsTextGeaendert = "Der Hinweis zur Datenweitergabe hat sich seit deiner Zustimmung geändert. " + DatenText;

    public const string LadeText = "Das letzte Gespräch wird geladen …";

    public const string DetailsText = DatenText
        + " „Neues Gespräch“ beginnt von vorn und löscht das bisherige Gespräch hier."
        + " Mit der Websuche sucht Claude zusätzlich im Internet, etwa nach Dateinamen und Hashes; persönliche Daten gehören nicht in die Suche."
        + " Claude kann auf deinem PC nur lesen und nichts verändern.";

    public const string FussText = "Deine Frage, das bisherige Gespräch und Scan-Daten gehen an Anthropic.";

    public const string LeerText =
        "Claude liest deine Scan-Ergebnisse, sucht bei Bedarf im Web und schätzt ein, wie gefährlich die Funde sind; ändern kann Claude nichts.";

    public const string SchluesselHinweis =
        "Claude fragen nutzt deinen eigenen Schlüssel von Anthropic. Du bekommst ihn auf der Schlüssel-Seite von Anthropic. "
        + "Er wird verschlüsselt nur für dein Windows-Konto gespeichert und nie angezeigt.";

    public const string UntertitelText = "Frag Claude, was ein Fund bedeutet und was du tun kannst.";

    public static string EinwilligungsVersion { get; } =
        Convert.ToHexStringLower(SHA256.HashData(Encoding.UTF8.GetBytes(DatenText)))[..16];

    internal const string FrageVorlage = "Was hältst du von diesem Fund: {0} ({1})?";
    internal const int MaxTitelZeichen = 200;
    internal static readonly TimeSpan PufferTakt = TimeSpan.FromMilliseconds(50);
    private static readonly TimeSpan LoeschZeitlimit = TimeSpan.FromSeconds(30);

    private readonly GespraechsSteuerung _steuerung;
    private readonly SchluesselSpeicher _schluessel;
    private readonly AssistentEinstellungenSpeicher _einstellungenSpeicher;
    private readonly AssistentEinstellungen _einstellungen;
    private readonly DispatcherTimer _takt;
    private readonly List<AntwortEintragViewModel> _laufendeAntworten = [];
    private readonly Befehl _senden;
    private readonly Befehl _stopp;
    private readonly Befehl _neuesGespraech;
    private readonly Befehl _gespraechLoeschen;
    private GespraechsVerlauf? _verlauf;
    private (string Frage, bool AusEingabe, AssistentModell? EinmalModell)? _wartend;
    private AssistentModell _modell;
    private bool _websuche;
    private string _eingabe = "";
    private bool _laeuft;
    private string? _meldung;
    private string _verbrauchText = "";
    private string? _schluesselEndung;
    private string? _schluesselProblem;
    private bool _schluesselBereichOffen;
    private string? _schluesselFehler;
    private bool _einwilligungOffen;
    private bool _detailsOffen;
    private bool _loeschBestaetigungOffen;
    private bool _entsorgt;

    internal AssistentViewModel(
        GespraechsSteuerung steuerung,
        SchluesselSpeicher schluessel,
        AssistentEinstellungenSpeicher einstellungenSpeicher,
        Dispatcher dispatcher)
    {
        _steuerung = steuerung ?? throw new ArgumentNullException(nameof(steuerung));
        _schluessel = schluessel ?? throw new ArgumentNullException(nameof(schluessel));
        _einstellungenSpeicher = einstellungenSpeicher ?? throw new ArgumentNullException(nameof(einstellungenSpeicher));
        ArgumentNullException.ThrowIfNull(dispatcher);

        _einstellungen = einstellungenSpeicher.Laden();
        _modell = AssistentModelle.Finden(_einstellungen.Modell) ?? AssistentModelle.Standard;
        _websuche = _einstellungen.WebsucheErlaubt;

        _takt = new DispatcherTimer(DispatcherPriority.Background, dispatcher) { Interval = PufferTakt };
        _takt.Tick += (_, _) => PufferUebernehmen();

        _senden = new Befehl(Senden, () => KannSenden);
        _stopp = new Befehl(_steuerung.Abbrechen, () => Laeuft);
        _neuesGespraech = new Befehl(() => _ = NeuesGespraechAsync(), () => HatEintraege || _steuerung.HatSitzung);
        _gespraechLoeschen = new Befehl(() => LoeschBestaetigungOffen = true, () => HatEintraege || _steuerung.HatSitzung);
        LoeschenBestaetigenBefehl = new Befehl(() => _ = LoeschenAsync());
        LoeschenAbbrechenBefehl = new Befehl(() => LoeschBestaetigungOffen = false);
        BeispielFrageBefehl = new Befehl(BeispielFrage);
        EinwilligenBefehl = new Befehl(Einwilligen);
        EinwilligungAbbrechenBefehl = new Befehl(EinwilligungAbbrechen);
        DetailsBefehl = new Befehl(() => DetailsOffen = !DetailsOffen);
        DetailsSchliessenBefehl = new Befehl(() => DetailsOffen = false);
        SchluesselBereichBefehl = new Befehl(() => SchluesselBereichOffen = true);
        SchluesselSchliessenBefehl = new Befehl(() =>
        {
            SchluesselBereichOffen = false;
            SchluesselFehler = null;
        });
        SchluesselLoeschenBefehl = new Befehl(SchluesselLoeschen, () => HatSchluessel);
        SchluesselSeiteBefehl = new Befehl(() => LinkAnfordern(new Uri(SchluesselSeite)));
        MeldungSchliessenBefehl = new Befehl(() => Meldung = null);

        _steuerung.ZustandGeaendert += SteuerungGeaendert;
        VerlaufAnbinden();
        SchluesselAktualisieren();
        _ = GespraechLadenAsync();
    }

    public event Action<string>? FundOeffnenAngefordert;

    public event Action<Uri>? LinkOeffnenAngefordert;

    internal event Action? EingabeFokusAngefordert;

    public ObservableCollection<EintragViewModel> Eintraege { get; } = [];

    public bool HatEintraege => Eintraege.Count > 0;

    public bool IstLeer => Eintraege.Count == 0 && !Laedt;

    public bool Laedt => _steuerung.Laedt;

    public IReadOnlyList<AssistentModell> Modelle => AssistentModelle.Alle;

    public AssistentModell GewaehltesModell
    {
        get => _modell;
        set
        {
            if (value is null || !Setzen(ref _modell, value))
            {
                return;
            }
            _einstellungen.Modell = value.Id;
            EinstellungenSpeichern();
        }
    }

    public bool KannModellWaehlen => !Laeuft;

    public bool WebsucheErlaubt
    {
        get => _websuche;
        set
        {
            if (!Setzen(ref _websuche, value))
            {
                return;
            }
            _einstellungen.WebsucheErlaubt = value;
            EinstellungenSpeichern();
        }
    }

    public string Eingabe
    {
        get => _eingabe;
        set
        {
            if (Setzen(ref _eingabe, value ?? ""))
            {
                _senden.Aktualisieren();
            }
        }
    }

    public bool Laeuft
    {
        get => _laeuft;
        private set
        {
            if (!Setzen(ref _laeuft, value))
            {
                return;
            }
            Melden(nameof(KeinLauf));
            Melden(nameof(KannModellWaehlen));
            BefehleAktualisieren();
        }
    }

    public bool KeinLauf => !Laeuft;

    public bool KannSenden => !Laeuft && !Laedt && Eingabe.Trim().Length > 0;

    public IReadOnlyList<string> BeispielFragen { get; } =
    [
        "Wie gefährlich sind die Funde aus meinem letzten Scan?",
        "Ist mein PC nach dem letzten Scan noch kompromittiert?",
        "Welche Funde soll ich in Quarantäne verschieben?",
    ];

    public string? Meldung
    {
        get => _meldung;
        private set
        {
            if (Setzen(ref _meldung, string.IsNullOrWhiteSpace(value) ? null : value))
            {
                Melden(nameof(HatMeldung));
            }
        }
    }

    public bool HatMeldung => _meldung is not null;

    public string VerbrauchText
    {
        get => _verbrauchText;
        private set
        {
            if (Setzen(ref _verbrauchText, value ?? ""))
            {
                Melden(nameof(HatVerbrauch));
            }
        }
    }

    public bool HatVerbrauch => _verbrauchText.Length > 0;

    public bool HatSchluessel => _schluesselEndung is not null;

    public string SchluesselText => _schluesselEndung is { } endung
        ? "Gespeichert ist ein Schlüssel, der auf " + endung + " endet."
        : _schluesselProblem ?? "Noch kein Schlüssel eingetragen.";

    public string SchluesselSpeichernText => HatSchluessel ? "Schlüssel ersetzen" : "Schlüssel speichern";

    public bool SchluesselBereichOffen
    {
        get => _schluesselBereichOffen;
        private set
        {
            if (Setzen(ref _schluesselBereichOffen, value))
            {
                Melden(nameof(SchluesselPanelSichtbar));
            }
        }
    }

    public bool SchluesselPanelSichtbar => !HatSchluessel || _schluesselBereichOffen;

    public string? SchluesselFehler
    {
        get => _schluesselFehler;
        private set
        {
            if (Setzen(ref _schluesselFehler, value))
            {
                Melden(nameof(HatSchluesselFehler));
            }
        }
    }

    public bool HatSchluesselFehler => _schluesselFehler is not null;

    public bool EinwilligungOffen
    {
        get => _einwilligungOffen;
        private set => Setzen(ref _einwilligungOffen, value);
    }

    public bool EinwilligungGegeben => _einstellungen.EinwilligungGegeben
        && string.Equals(_einstellungen.EinwilligungVersion, EinwilligungsVersion, StringComparison.Ordinal);

    public string EinwilligungsAnzeige => _einstellungen.EinwilligungGegeben && !EinwilligungGegeben
        ? EinwilligungsTextGeaendert
        : EinwilligungsText;

    public bool DetailsOffen
    {
        get => _detailsOffen;
        private set => Setzen(ref _detailsOffen, value);
    }

    public bool LoeschBestaetigungOffen
    {
        get => _loeschBestaetigungOffen;
        private set
        {
            if (Setzen(ref _loeschBestaetigungOffen, value))
            {
                Melden(nameof(LoeschFrage));
            }
        }
    }

    public string LoeschFrage => _steuerung.HatSitzung
        ? "Gespräch löschen? Der Verlauf wird auf diesem PC gelöscht. Das lässt sich nicht rückgängig machen."
        : "Gespräch löschen? Der Verlauf wird hier gelöscht.";

    public ICommand SendenBefehl => _senden;

    public ICommand StoppBefehl => _stopp;

    public ICommand NeuesGespraechBefehl => _neuesGespraech;

    public ICommand GespraechLoeschenBefehl => _gespraechLoeschen;

    public ICommand LoeschenBestaetigenBefehl { get; }

    public ICommand LoeschenAbbrechenBefehl { get; }

    public ICommand BeispielFrageBefehl { get; }

    public ICommand EinwilligenBefehl { get; }

    public ICommand EinwilligungAbbrechenBefehl { get; }

    public ICommand DetailsBefehl { get; }

    public ICommand DetailsSchliessenBefehl { get; }

    public ICommand SchluesselBereichBefehl { get; }

    public ICommand SchluesselSchliessenBefehl { get; }

    public ICommand SchluesselLoeschenBefehl { get; }

    public ICommand SchluesselSeiteBefehl { get; }

    public ICommand MeldungSchliessenBefehl { get; }

    public void FrageZuFund(string fundId, string titel)
    {
        if (!IdPruefung.IstGueltigeFundId(fundId))
        {
            return;
        }
        var t = MarkdownParser.AnzeigeText(titel).Replace('\n', ' ').Replace('\t', ' ').Trim();
        if (t.Length > MaxTitelZeichen)
        {
            var schnitt = char.IsHighSurrogate(t[MaxTitelZeichen - 1]) ? MaxTitelZeichen - 1 : MaxTitelZeichen;
            t = t[..schnitt] + "…";
        }
        if (t.Length == 0)
        {
            t = "ohne Titel";
        }
        Eingabe = string.Format(CultureInfo.InvariantCulture, FrageVorlage, t, fundId);
        EingabeFokusAngefordert?.Invoke();
    }

    public void Dispose()
    {
        if (_entsorgt)
        {
            return;
        }
        _entsorgt = true;
        _takt.Stop();
        _steuerung.ZustandGeaendert -= SteuerungGeaendert;
        if (_verlauf is not null)
        {
            _verlauf.EintragHinzugefuegt -= EintragHinzugefuegt;
        }
        _ = EntsorgenAsync();
    }

    internal bool SchluesselSpeichern(string? schluessel)
    {
        var fehler = SchluesselSpeicher.FormatFehler(schluessel);
        if (fehler is not null)
        {
            SchluesselFehler = fehler;
            return false;
        }
        try
        {
            _schluessel.Speichern(schluessel!);
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or CryptographicException or ArgumentException
            or InvalidDataException)
        {
            SchluesselFehler = "Der Schlüssel ließ sich nicht speichern. " + Geheimnisfilter.Schwaerzen(ex.Message);
            return false;
        }
        SchluesselFehler = null;
        SchluesselBereichOffen = false;
        SchluesselAktualisieren();
        if (string.Equals(Meldung, KeinSchluesselMeldung, StringComparison.Ordinal))
        {
            Meldung = null;
        }
        return true;
    }

    internal void FundLinkAnfordern(string fundId)
    {
        if (IdPruefung.IstGueltigeFundId(fundId))
        {
            FundOeffnenAngefordert?.Invoke(fundId);
        }
    }

    internal void LinkAnfordern(Uri uri)
    {
        if (LinkFilter.IstErlaubt(uri))
        {
            LinkOeffnenAngefordert?.Invoke(uri);
        }
    }

    internal GespraechsSteuerung Steuerung => _steuerung;

    private const string KeinSchluesselMeldung = "Trag zuerst deinen Anthropic-Schlüssel ein.";

    private void Senden() => _ = FrageSendenAsync(Eingabe, ausEingabe: true, einmalModell: null);

    private void BeispielFrage(object? parameter)
    {
        if (parameter is string frage && !Laeuft)
        {
            Eingabe = frage;
            Senden();
        }
    }

    private async Task FrageSendenAsync(string text, bool ausEingabe, AssistentModell? einmalModell)
    {
        var frage = text?.Trim() ?? "";
        if (frage.Length == 0 || _steuerung.Laeuft || _steuerung.Laedt || _entsorgt)
        {
            return;
        }
        Meldung = null;
        DetailsOffen = false;
        if (!EinwilligungGegeben)
        {
            _wartend = (frage, ausEingabe, einmalModell);
            EinwilligungOffen = true;
            return;
        }
        if (!HatSchluessel)
        {
            SchluesselBereichOffen = true;
            Meldung = KeinSchluesselMeldung;
            return;
        }
        if (ausEingabe)
        {
            Eingabe = "";
        }
        try
        {
            await _steuerung.FrageStellenAsync(frage, einmalModell ?? GewaehltesModell, WebsucheErlaubt, wiederholung: einmalModell is not null)
                .ConfigureAwait(true);
        }
        catch (Exception ex) when (ex is not OutOfMemoryException)
        {
            Meldung = ex is InvalidOperationException or AssistentTransportFehler
                ? "Die Frage ließ sich nicht senden. " + Geheimnisfilter.Schwaerzen(ex.Message)
                : "Die Frage ließ sich nicht senden. Versuch es noch einmal.";
        }
    }

    private void Einwilligen()
    {
        _einstellungen.EinwilligungGegeben = true;
        _einstellungen.EinwilligungVersion = EinwilligungsVersion;
        _einstellungen.EinwilligungZeit = DateTimeOffset.Now;
        EinstellungenSpeichern();
        Melden(nameof(EinwilligungGegeben));
        Melden(nameof(EinwilligungsAnzeige));
        EinwilligungOffen = false;
        if (_wartend is { } w)
        {
            _wartend = null;
            _ = FrageSendenAsync(w.Frage, w.AusEingabe, w.EinmalModell);
        }
    }

    private void EinwilligungAbbrechen()
    {
        _wartend = null;
        EinwilligungOffen = false;
    }

    private bool Wiederholen(HinweisEintragViewModel hinweis)
    {
        if (Laeuft || hinweis.Modell is null || string.IsNullOrWhiteSpace(hinweis.Frage))
        {
            return false;
        }
        _ = FrageSendenAsync(hinweis.Frage, ausEingabe: false, einmalModell: hinweis.Modell);
        return true;
    }

    private async Task GespraechLadenAsync()
    {
        string? fehler;
        try
        {
            fehler = await _steuerung.GespraechLadenAsync().ConfigureAwait(true);
        }
        catch (Exception ex) when (ex is not OutOfMemoryException)
        {
            fehler = GespraechsSteuerung.LadeFehlerText;
        }
        if (fehler is not null && !_entsorgt)
        {
            Meldung = fehler;
        }
    }

    private async Task NeuesGespraechAsync()
    {
        try
        {
            Meldung = await _steuerung.NeuesGespraechAsync().ConfigureAwait(true);
            LoeschBestaetigungOffen = false;
        }
        catch (Exception ex) when (ex is not OutOfMemoryException)
        {
            Meldung = "Ein neues Gespräch ließ sich nicht beginnen. Versuch es noch einmal.";
        }
    }

    private async Task LoeschenAsync()
    {
        LoeschBestaetigungOffen = false;
        using var zeitlimit = new CancellationTokenSource(LoeschZeitlimit);
        try
        {
            Meldung = await _steuerung.GespraechLoeschenAsync(zeitlimit.Token).ConfigureAwait(true);
        }
        catch (OperationCanceledException)
        {
            Meldung = "Das Löschen hat zu lange gedauert. Das Gespräch ist noch nicht gelöscht.";
        }
        catch (Exception ex) when (ex is not OutOfMemoryException)
        {
            Meldung = "Das Gespräch ließ sich nicht löschen. Versuch es noch einmal.";
        }
    }

    private void SchluesselLoeschen()
    {
        try
        {
            _schluessel.Loeschen();
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
            SchluesselFehler = "Der Schlüssel ließ sich nicht löschen. " + Geheimnisfilter.Schwaerzen(ex.Message);
            return;
        }
        SchluesselFehler = null;
        SchluesselAktualisieren();
    }

    private void SchluesselAktualisieren()
    {
        try
        {
            _schluesselEndung = _schluessel.Endung();
            _schluesselProblem = null;
        }
        catch (Exception ex) when (ex is InvalidDataException or IOException or UnauthorizedAccessException)
        {
            _schluesselEndung = null;
            _schluesselProblem = ex is InvalidDataException
                ? ex.Message
                : "Der gespeicherte Schlüssel ist nicht lesbar. Trag ihn neu ein.";
        }
        Melden(nameof(HatSchluessel));
        Melden(nameof(SchluesselText));
        Melden(nameof(SchluesselSpeichernText));
        Melden(nameof(SchluesselPanelSichtbar));
        BefehleAktualisieren();
    }

    private void EinstellungenSpeichern()
    {
        try
        {
            _einstellungenSpeicher.Speichern(_einstellungen);
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or NotSupportedException or ArgumentException
            or JsonException)
        {
            Meldung = "Die Einstellung ließ sich nicht speichern. Sie gilt nur, bis du die App schließt.";
        }
    }

    private void SteuerungGeaendert(object? sender, EventArgs e)
    {
        if (_entsorgt)
        {
            return;
        }
        VerlaufAnbinden();
        var laeuft = _steuerung.Laeuft;
        if (laeuft && !_takt.IsEnabled)
        {
            _takt.Start();
        }
        else if (!laeuft && _takt.IsEnabled)
        {
            _takt.Stop();
        }
        if (!laeuft)
        {
            PufferUebernehmen();
        }
        Laeuft = laeuft;
        VerbrauchText = _steuerung.Verbrauch.Text();
        Melden(nameof(Laedt));
        Melden(nameof(IstLeer));
        Melden(nameof(LoeschFrage));
        BefehleAktualisieren();
    }

    private void VerlaufAnbinden()
    {
        if (ReferenceEquals(_verlauf, _steuerung.Verlauf))
        {
            return;
        }
        if (_verlauf is not null)
        {
            _verlauf.EintragHinzugefuegt -= EintragHinzugefuegt;
        }
        _verlauf = _steuerung.Verlauf;
        _verlauf.EintragHinzugefuegt += EintragHinzugefuegt;
        _laufendeAntworten.Clear();
        Eintraege.Clear();
        foreach (var eintrag in _verlauf.Eintraege)
        {
            EintragAnzeigen(eintrag);
        }
        EintraegeGeaendert();
    }

    private void EintragHinzugefuegt(VerlaufEintrag eintrag)
    {
        EintragAnzeigen(eintrag);
        EintraegeGeaendert();
    }

    private void EintragAnzeigen(VerlaufEintrag eintrag)
    {
        EintragViewModel? vm = eintrag switch
        {
            NutzerNachricht n => new NutzerEintragViewModel(n),
            ClaudeAntwort a => new AntwortEintragViewModel(a),
            WerkzeugSchritt s => new SchrittEintragViewModel(s.Text, s.IstServerWerkzeug),
            HinweisEintrag h => new HinweisEintragViewModel(h, Wiederholen),
            _ => null,
        };
        if (vm is null)
        {
            return;
        }
        if (vm is AntwortEintragViewModel antwort && antwort.Laeuft)
        {
            _laufendeAntworten.Add(antwort);
        }
        Eintraege.Add(vm);
    }

    private void EintraegeGeaendert()
    {
        Melden(nameof(HatEintraege));
        Melden(nameof(IstLeer));
        BefehleAktualisieren();
    }

    internal void PufferUebernehmen()
    {
        for (var i = _laufendeAntworten.Count - 1; i >= 0; i--)
        {
            var antwort = _laufendeAntworten[i];
            antwort.Antwort.PufferUebernehmen();
            if (!antwort.Laeuft)
            {
                _laufendeAntworten.RemoveAt(i);
            }
        }
    }

    private void BefehleAktualisieren()
    {
        _senden.Aktualisieren();
        _stopp.Aktualisieren();
        _neuesGespraech.Aktualisieren();
        _gespraechLoeschen.Aktualisieren();
        ((Befehl)SchluesselLoeschenBefehl).Aktualisieren();
    }

    private async Task EntsorgenAsync()
    {
        try
        {
            await _steuerung.DisposeAsync().ConfigureAwait(false);
        }
        catch (Exception ex) when (ex is not OutOfMemoryException)
        {
        }
    }
}
