using System.Collections.ObjectModel;
using System.Diagnostics;
using System.IO;
using System.Text.Json;
using System.Windows.Threading;
using Onidev.Shield.App.Controls;
using Onidev.Shield.App.Infrastruktur;
using Onidev.Shield.App.Mvvm;
using Onidev.Shield.App.Services;
using Onidev.Shield.Core.Berichte;
using Onidev.Shield.Core.Engine;
using Onidev.Shield.Core.Modelle;

namespace Onidev.Shield.App.ViewModels;

public enum ScanPhase
{
    Bereit,
    Laeuft,
    Fertig,
    Abgebrochen,
    Fehler,
}

public sealed class ScanSitzung : ObservableObject
{
    private readonly AppKontext _kontext;
    private readonly bool _komplett;
    private readonly string _leerText;
    private readonly Dictionary<string, ModulZeileViewModel> _module = new(StringComparer.OrdinalIgnoreCase);
    private ScanVollstaendigkeit _vollstaendigkeit = ScanVollstaendigkeit.Vollstaendig;
    private ScanVollstaendigkeit? _engineAbschluss;
    private readonly DispatcherTimer _uhrTakt;
    private readonly Stopwatch _uhr = new();
    private CancellationTokenSource? _abbruch;
    private EndeEreignis? _ende;
    private ScanPhase _phase;
    private string _bezeichnung;
    private string? _fehlerText;
    private string? _fehlerDetails;
    private string? _stillstandText;
    private readonly List<string> _startHinweise = [];
    private string? _auswahlHinweis;
    private int _startHinweiseWeitere;
    private bool _startHinweisKritisch;
    private string? _startHinweisText;
    private string? _berichtHtml;
    private string? _berichtJson;
    private DateTime? _abschluss;
    private TimeSpan? _dauer;
    private bool _ausBericht;

    public ScanSitzung(AppKontext kontext, FundAktionsAblauf ablauf, Dispatcher dispatcher, string leerText,
        IReadOnlyList<FilterChip> filter, bool komplett)
    {
        _kontext = kontext;
        _komplett = komplett;
        _leerText = leerText;
        _bezeichnung = komplett ? "Complete Scan" : "Scan";
        Funde = new FundListeViewModel(ablauf, kontext.SystemZugriff, dispatcher, leerText, filter, m => ModulNamen.Anzeige(m, komplett));
        _uhrTakt = new DispatcherTimer(DispatcherPriority.Background, dispatcher) { Interval = TimeSpan.FromSeconds(1) };
        _uhrTakt.Tick += (_, _) => MeldenAlle(nameof(LaufzeitText), nameof(Zusammenfassung));
        StopCommand = new RelayCommand(Stoppen, () => Laeuft);
        BerichtOeffnenCommand = new RelayCommand(
            () =>
            {
                if (_berichtHtml is { Length: > 0 } html)
                {
                    _kontext.SystemZugriff.DateiOeffnen(html);
                }
            },
            () => HatBericht);
        LogKopierenCommand = new RelayCommand(() => _kontext.SystemZugriff.Kopieren(Log.AlsText(), "Das Protokoll"));
        Funde.BerichtOeffnenCommand = BerichtOeffnenCommand;
    }

    public ObservableCollection<ModulZeileViewModel> Module { get; } = [];

    public LogViewModel Log { get; } = new();

    public FundListeViewModel Funde { get; }

    public RelayCommand StopCommand { get; }

    public RelayCommand BerichtOeffnenCommand { get; }

    public RelayCommand LogKopierenCommand { get; }

    public event EventHandler<EngineErgebnis>? Beendet;

    public ScanPhase Phase
    {
        get => _phase;
        private set
        {
            if (Setzen(ref _phase, value))
            {
                MeldenAlle(nameof(Laeuft), nameof(HatLauf), nameof(PhaseText), nameof(PhaseTon), nameof(Zusammenfassung), nameof(HatModule));
                VollstaendigkeitMelden();
                StopCommand.Aktualisieren();
            }
        }
    }

    public ScanVollstaendigkeit Vollstaendigkeit => _vollstaendigkeit;

    public bool IstUnvollstaendig => !_vollstaendigkeit.IstVollstaendig
                                     && (_phase == ScanPhase.Fertig || (_phase == ScanPhase.Bereit && _ausBericht));

    public string? UnvollstaendigText => IstUnvollstaendig ? _vollstaendigkeit.Meldung("Der " + _bezeichnung, _komplett) : null;

    public string? UnvollstaendigDetails => IstUnvollstaendig ? _vollstaendigkeit.Details(_komplett) : null;

    public bool Laeuft => _phase == ScanPhase.Laeuft;

    public bool HatLauf => _phase != ScanPhase.Bereit || _ausBericht;

    public bool AusBericht => _ausBericht;

    public string Bezeichnung => _bezeichnung;

    public string PhaseText => _phase switch
    {
        ScanPhase.Laeuft => "Läuft",
        ScanPhase.Fertig => IstUnvollstaendig ? "Unvollständig" : "Abgeschlossen",
        ScanPhase.Abgebrochen => "Abgebrochen",
        ScanPhase.Fehler => "Fehlgeschlagen",
        _ => "Bereit",
    };

    public Ton PhaseTon => _phase switch
    {
        ScanPhase.Laeuft => Ton.Brand,
        ScanPhase.Fertig => IstUnvollstaendig ? Ton.Hoch : Ton.Ok,
        ScanPhase.Abgebrochen => Ton.Hoch,
        ScanPhase.Fehler => Ton.Kritisch,
        _ => Ton.Neutral,
    };

    public string LaufzeitText => Format.Laufzeit(_uhr.Elapsed);

    public string? Zusammenfassung
    {
        get
        {
            var dauer = _dauer is { } d ? Format.DauerLang((long)d.TotalMilliseconds) : null;
            switch (_phase)
            {
                case ScanPhase.Laeuft:
                    return _uhr.Elapsed.TotalSeconds < 1
                        ? _bezeichnung + " läuft."
                        : Format.Satz(_bezeichnung + " läuft seit " + Format.DauerLang((long)_uhr.Elapsed.TotalMilliseconds));
                case ScanPhase.Fertig when IstUnvollstaendig:
                    return Format.Satz($"{_bezeichnung} unvollständig beendet {Format.ZeitpunktSatz(_abschluss)}" + (dauer is null ? "" : $" nach {dauer}"))
                           + " " + _vollstaendigkeit.Kurzmeldung(_komplett);
                case ScanPhase.Fertig:
                    return Format.Satz($"{_bezeichnung} abgeschlossen {Format.ZeitpunktSatz(_abschluss)}" + (dauer is null ? "" : $" nach {dauer}"));
                case ScanPhase.Abgebrochen:
                    return Format.Satz($"{_bezeichnung} abgebrochen" + (dauer is null ? "" : $" nach {dauer}")) + " Die Funde sind unvollständig.";
                case ScanPhase.Fehler:
                    return $"{_bezeichnung} fehlgeschlagen {Format.ZeitpunktSatz(_abschluss)}.";
                default:
                    if (!_ausBericht)
                    {
                        return null;
                    }
                    return IstUnvollstaendig
                        ? $"Letzter {_bezeichnung} {Format.ZeitpunktSatz(_abschluss)}, unvollständig. {_vollstaendigkeit.Kurzmeldung(_komplett)}"
                        : $"Letzter {_bezeichnung} {Format.ZeitpunktSatz(_abschluss)}.";
            }
        }
    }

    public string? FehlerText
    {
        get => _fehlerText;
        private set
        {
            if (Setzen(ref _fehlerText, value))
            {
                Melden(nameof(HatFehler));
            }
        }
    }

    public string? FehlerDetails
    {
        get => _fehlerDetails;
        private set
        {
            if (Setzen(ref _fehlerDetails, value))
            {
                Melden(nameof(HatFehlerDetails));
            }
        }
    }

    public bool HatFehler => _fehlerText is not null;

    public bool HatFehlerDetails => _fehlerDetails is not null;

    public string? StillstandText
    {
        get => _stillstandText;
        private set
        {
            if (Setzen(ref _stillstandText, value))
            {
                Melden(nameof(HatStillstand));
            }
        }
    }

    public bool HatStillstand => _stillstandText is not null;

    public string? StartHinweisText
    {
        get => _startHinweisText;
        private set
        {
            if (Setzen(ref _startHinweisText, value))
            {
                Melden(nameof(HatStartHinweis));
            }
        }
    }

    public bool HatStartHinweis => _startHinweisText is not null;

    public Ton StartHinweisTon => _startHinweisKritisch ? Ton.Kritisch : Ton.Hoch;

    public string StartHinweisGlyph => _startHinweisKritisch ? Glyphen.KreisX : Glyphen.Warnung;

    public string? BerichtHtml => _berichtHtml;

    public string? BerichtJson => _berichtJson;

    public bool HatBericht => _berichtHtml is { Length: > 0 };

    public EndeEreignis? Ende => _ende;

    public DateTime? Abschluss => _abschluss;

    public TimeSpan? Dauer => _dauer;

    public bool HatModule => Module.Count > 0;

    public Task<EngineErgebnis?> AusfuehrenAsync(EngineAuftrag auftrag, string bezeichnung, string startText,
        IEnumerable<string>? erwarteteModule = null, string? auswahlHinweis = null)
    {
        ArgumentNullException.ThrowIfNull(auftrag);
        var engine = _kontext.Engine;
        return LaufenAsync(bezeichnung, startText + (engine.IstDemo ? " (Demo-Daten der MockEngine)" : string.Empty), erwarteteModule,
            (verarbeiten, token) => engine.AusfuehrenAsync(auftrag, verarbeiten, token), auswahlHinweis);
    }

    public void StartVerweigert(string meldung)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(meldung);
        if (Laeuft)
        {
            return;
        }
        StartHinweiseLeeren();
        _startHinweisKritisch = true;
        _startHinweise.Add(meldung);
        StartHinweisAnzeigen();
    }

    internal Task<EngineErgebnis?> EinspeisenAsync(EngineAuftrag auftrag, string bezeichnung, IEnumerable<string> zeilen,
        IEnumerable<string>? erwarteteModule = null)
    {
        ArgumentNullException.ThrowIfNull(auftrag);
        ArgumentNullException.ThrowIfNull(zeilen);
        return LaufenAsync(bezeichnung, bezeichnung + " gestartet (Diagnose-Einspeisung, keine echten Funde)", erwarteteModule,
            (verarbeiten, token) => _kontext.Engine.EinspeisenAsync(auftrag, zeilen, verarbeiten, token));
    }

    public bool BerichtUebernehmen(BerichtInhalt inhalt, string json, string? html, DateTime zeitpunkt)
    {
        ArgumentNullException.ThrowIfNull(inhalt);
        if (_phase != ScanPhase.Bereit || _ausBericht)
        {
            return false;
        }
        _ausBericht = true;
        _berichtJson = json;
        _berichtHtml = html;
        _abschluss = inhalt.Zeit ?? zeitpunkt;
        _dauer = null;
        Funde.Ersetzen(inhalt.Funde, json);
        Log.Hinzufuegen(LogArt.Gui, $"Gespeicherten Bericht geladen: {Path.GetFileName(json)}, {Format.Anzahl(inhalt.Funde.Count, "Fund", "Funde")}");
        VollstaendigkeitSetzen(inhalt.Vollstaendigkeit);
        MeldenAlle(nameof(HatLauf), nameof(AusBericht), nameof(Zusammenfassung), nameof(HatBericht), nameof(BerichtHtml),
            nameof(BerichtJson), nameof(Abschluss), nameof(Dauer));
        BerichtOeffnenCommand.Aktualisieren();
        return true;
    }

    private void VollstaendigkeitSetzen(ScanVollstaendigkeit vollstaendigkeit)
    {
        var vorher = _vollstaendigkeit.Meldung("Der " + _bezeichnung, _komplett);
        _vollstaendigkeit = vollstaendigkeit;
        if (vollstaendigkeit.Meldung("Der " + _bezeichnung, _komplett) is { } meldung && !string.Equals(meldung, vorher, StringComparison.Ordinal))
        {
            Log.Hinzufuegen(LogArt.Warnung, meldung);
        }
        Funde.LeerText = vollstaendigkeit.IstVollstaendig
            ? _leerText
            : "Keine Funde in den Prüfungen, die gelaufen sind. Der Scan ist unvollständig, der Hinweis oben nennt die fehlenden Prüfungen.";
        VollstaendigkeitMelden();
    }

    private void VollstaendigkeitMelden() =>
        MeldenAlle(nameof(Vollstaendigkeit), nameof(IstUnvollstaendig), nameof(UnvollstaendigText), nameof(UnvollstaendigDetails),
            nameof(PhaseText), nameof(PhaseTon), nameof(Zusammenfassung));

    public void Stoppen()
    {
        if (_abbruch is { IsCancellationRequested: false } a)
        {
            Log.Hinzufuegen(LogArt.Gui, "Abbruch angefordert");
            a.Cancel();
        }
    }

    private async Task<EngineErgebnis?> LaufenAsync(
        string bezeichnung,
        string startText,
        IEnumerable<string>? erwarteteModule,
        Func<Action<IReadOnlyList<EngineEreignis>>, CancellationToken, Task<EngineErgebnis>> quelle,
        string? auswahlHinweis = null)
    {
        var engine = _kontext.Engine;
        if (!engine.ScanBeanspruchen())
        {
            _kontext.Toasts.Zeigen("Scan läuft bereits", "Es kann immer nur ein Scan gleichzeitig laufen. Warte, bis er fertig ist, oder brich ihn ab.",
                ToastArt.Info);
            return null;
        }

        _abbruch = new CancellationTokenSource();
        try
        {
            Zuruecksetzen(bezeichnung);
            foreach (var name in erwarteteModule ?? [])
            {
                ModulHolen(name);
            }
            if (!string.IsNullOrWhiteSpace(auswahlHinweis))
            {
                _auswahlHinweis = auswahlHinweis;
                _startHinweise.Add(auswahlHinweis);
                StartHinweisAnzeigen();
            }
            _uhr.Restart();
            Phase = ScanPhase.Laeuft;
            _uhrTakt.Start();
            Log.Hinzufuegen(LogArt.Gui, startText);
            if (_auswahlHinweis is { } hinweis)
            {
                Log.Hinzufuegen(LogArt.Warnung, hinweis);
            }

            var ergebnis = await quelle(Verarbeiten, _abbruch.Token);
            _uhr.Stop();
            _uhrTakt.Stop();
            _dauer = ergebnis.Ende?.DauerMs is long ms && ms >= 0 ? TimeSpan.FromMilliseconds(ms) : _uhr.Elapsed;
            _abschluss = DateTime.Now;
            await AbschliessenAsync(ergebnis);
            MeldenAlle(nameof(Dauer), nameof(Abschluss), nameof(Zusammenfassung), nameof(LaufzeitText));
            Beendet?.Invoke(this, ergebnis);
            return ergebnis;
        }
        finally
        {
            _uhrTakt.Stop();
            _abbruch.Dispose();
            _abbruch = null;
            engine.ScanFreigeben();
            StopCommand.Aktualisieren();
        }
    }

    private void Zuruecksetzen(string bezeichnung)
    {
        _bezeichnung = bezeichnung;
        _ende = null;
        _berichtHtml = null;
        _berichtJson = null;
        _abschluss = null;
        _dauer = null;
        _ausBericht = false;
        _engineAbschluss = null;
        FehlerText = null;
        FehlerDetails = null;
        StillstandText = null;
        StartHinweiseLeeren();
        StartHinweisAnzeigen();
        _module.Clear();
        Module.Clear();
        Log.Leeren();
        Funde.Leeren();
        VollstaendigkeitSetzen(ScanVollstaendigkeit.Vollstaendig);
        MeldenAlle(nameof(Bezeichnung), nameof(HatBericht), nameof(BerichtHtml), nameof(BerichtJson), nameof(Ende), nameof(AusBericht),
            nameof(HatLauf), nameof(Abschluss), nameof(Dauer), nameof(HatModule));
        BerichtOeffnenCommand.Aktualisieren();
    }

    private ModulZeileViewModel ModulHolen(string? name)
    {
        var schluessel = string.IsNullOrWhiteSpace(name) ? "Engine" : name.Trim();
        if (!_module.TryGetValue(schluessel, out var zeile))
        {
            zeile = new ModulZeileViewModel(schluessel, ModulNamen.Anzeige(schluessel, _komplett));
            _module.Add(schluessel, zeile);
            Module.Add(zeile);
            if (Module.Count == 1)
            {
                Melden(nameof(HatModule));
            }
        }
        return zeile;
    }

    private void Verarbeiten(IReadOnlyList<EngineEreignis> stapel)
    {
        List<Fund>? funde = null;
        List<LogZeile>? zeilen = null;
        var startHinweisNeu = false;
        void Zeile(LogArt art, string text) => (zeilen ??= []).Add(new LogZeile(art, text));

        foreach (var e in stapel)
        {
            switch (e)
            {
                case StartEreignis s:
                    _kontext.Engine.VersionMelden(s.Version);
                    foreach (var m in s.Module ?? [])
                    {
                        ModulHolen(m);
                    }
                    Zeile(LogArt.Gui, $"Engine {s.Version ?? "unbekannt"} im Modus {s.Modus ?? "unbekannt"}"
                                      + (s.IstAdmin == true ? ", mit Administratorrechten" : ", ohne Administratorrechte"));
                    break;
                case ModulEreignis m:
                    var modul = ModulHolen(m.Name);
                    modul.Uebernehmen(m);
                    if (m.Status == ModulStatus.Fertig)
                    {
                        Zeile(LogArt.Info, $"{modul.Anzeige}: {Format.Anzahl(m.Anzahl ?? 0, "Fund", "Funde")} in {Format.DauerLang(m.DauerMs)}");
                    }
                    else if (m.Status == ModulStatus.Fehler)
                    {
                        Zeile(LogArt.Fehler, $"{modul.Anzeige}: {(string.IsNullOrWhiteSpace(m.Fehler) ? "Fehler ohne Beschreibung" : m.Fehler)}");
                    }
                    break;
                case FortschrittEreignis f:
                    ModulHolen(f.Modul).Uebernehmen(f);
                    break;
                case LogEreignis l when !string.IsNullOrWhiteSpace(l.Text):
                    Zeile(LogZeile.Aus(l.Stufe), l.Text);
                    if (l.DirektNachStart && l.Stufe is (LogStufe.Warnung or LogStufe.Fehler))
                    {
                        startHinweisNeu |= StartHinweisAufnehmen(l.Text, l.Stufe == LogStufe.Fehler);
                    }
                    if (EngineAbschlussLesen(l.Text) is { } abschluss)
                    {
                        _engineAbschluss = _engineAbschluss is { } bisher ? ScanVollstaendigkeit.Vereinigen(bisher, abschluss) : abschluss;
                    }
                    break;
                case FundEreignis { Fund: { } fund }:
                    (funde ??= []).Add(fund);
                    break;
                case TextAusgabe t when !string.IsNullOrWhiteSpace(t.Text):
                    Zeile(t.IstFehlerAusgabe ? LogArt.Stderr : LogArt.Text, t.Text);
                    break;
                case DefekteZeile d:
                    Zeile(LogArt.Warnung, d.ZuLang ? "Eine zu lange Zeile der Engine wurde verworfen." : "Unlesbare Zeile der Engine: " + d.Grund);
                    break;
                case StillstandEreignis st:
                    var pause = Format.DauerLang((long)st.OhneAusgabe.TotalMilliseconds);
                    if (st.Beendet)
                    {
                        StillstandText = null;
                        Zeile(LogArt.Info, $"Die Engine meldet sich wieder (Pause {pause}).");
                    }
                    else
                    {
                        StillstandText = $"Die Engine hat seit {pause} nichts gemeldet. Der Scan läuft weiter, du kannst ihn aber abbrechen.";
                        Zeile(LogArt.Warnung, $"Die Engine hat seit {pause} nichts gemeldet.");
                    }
                    break;
                case UnbekanntesEreignis u:
                    Zeile(LogArt.Info, "Unbekanntes Ereignis der Engine übersprungen: " + (u.Typ ?? "ohne Typ"));
                    break;
                case EndeEreignis ende:
                    _ende = ende;
                    break;
            }
        }

        if (funde is not null)
        {
            Funde.Hinzufuegen(funde, null, ausLaufendemScan: true);
        }
        if (zeilen is not null)
        {
            Log.Hinzufuegen(zeilen);
        }
        if (startHinweisNeu)
        {
            StartHinweisAnzeigen();
        }
    }

    private bool StartHinweisAufnehmen(string text, bool fehler)
    {
        var geaendert = false;
        if (fehler && !_startHinweisKritisch)
        {
            _startHinweisKritisch = true;
            geaendert = true;
        }
        var anzeige = Format.Sichtbar(text.Trim(), EngineErgebnis.MaxStartWarnungZeichen);
        if (_startHinweise.Contains(anzeige, StringComparer.Ordinal))
        {
            return geaendert;
        }
        var vonDerEngine = _startHinweise.Count - (_auswahlHinweis is null ? 0 : 1);
        if (vonDerEngine < EngineErgebnis.MaxStartWarnungen)
        {
            _startHinweise.Add(anzeige);
        }
        else
        {
            _startHinweiseWeitere++;
        }
        return true;
    }

    private const int MaxAbschlussModule = 32;

    internal static ScanVollstaendigkeit? EngineAbschlussLesen(string? text)
    {
        var zeile = text?.Trim();
        if (string.IsNullOrEmpty(zeile))
        {
            return null;
        }
        string rest;
        if (zeile.StartsWith("Scan unvollstaendig:", StringComparison.OrdinalIgnoreCase))
        {
            rest = zeile["Scan unvollstaendig:".Length..];
        }
        else if (zeile.StartsWith("Scan unvollständig:", StringComparison.OrdinalIgnoreCase))
        {
            rest = zeile["Scan unvollständig:".Length..];
        }
        else
        {
            return null;
        }
        var fehlend = new List<FehlendePruefung>();
        foreach (var teil in rest.Split(';', StringSplitOptions.TrimEntries | StringSplitOptions.RemoveEmptyEntries))
        {
            var doppelpunkt = teil.IndexOf(':', StringComparison.Ordinal);
            if (doppelpunkt <= 0)
            {
                continue;
            }
            var art = teil[..doppelpunkt].Trim();
            var grund = art.Equals("nicht geladen", StringComparison.OrdinalIgnoreCase) ? "Die Engine konnte die Prüfung nicht laden."
                : art.Equals("abgebrochen", StringComparison.OrdinalIgnoreCase) ? "Die Prüfung ist mit einem Fehler abgebrochen."
                : zeile;
            foreach (var name in teil[(doppelpunkt + 1)..].Split(',', StringSplitOptions.TrimEntries | StringSplitOptions.RemoveEmptyEntries))
            {
                if (fehlend.Count < MaxAbschlussModule)
                {
                    fehlend.Add(new FehlendePruefung(name, grund));
                }
            }
        }
        if (fehlend.Count == 0)
        {
            fehlend.Add(new FehlendePruefung("Engine", zeile));
        }
        return new ScanVollstaendigkeit(fehlend);
    }

    private void StartHinweiseUebernehmen(IReadOnlyList<string> warnungen)
    {
        _startHinweise.Clear();
        _startHinweiseWeitere = 0;
        if (_auswahlHinweis is not null)
        {
            _startHinweise.Add(_auswahlHinweis);
        }
        foreach (var w in warnungen)
        {
            if (!string.IsNullOrWhiteSpace(w) && !_startHinweise.Contains(w, StringComparer.Ordinal))
            {
                _startHinweise.Add(w);
            }
        }
        StartHinweisAnzeigen();
    }

    private void StartHinweiseLeeren()
    {
        _startHinweise.Clear();
        _auswahlHinweis = null;
        _startHinweiseWeitere = 0;
        _startHinweisKritisch = false;
    }

    private void StartHinweisAnzeigen()
    {
        var eintraege = new List<string>(_startHinweise);
        if (_startHinweiseWeitere > 0)
        {
            eintraege.Add($"… und {_startHinweiseWeitere.ToString("N0", Format.De)} weitere Warnungen (siehe Protokoll).");
        }
        StartHinweisText = eintraege.Count switch
        {
            0 => null,
            1 => eintraege[0],
            _ => string.Join(Environment.NewLine, eintraege.Select(e => "• " + e)),
        };
        MeldenAlle(nameof(StartHinweisTon), nameof(StartHinweisGlyph));
    }

    private async Task AbschliessenAsync(EngineErgebnis ergebnis)
    {
        _ende ??= ergebnis.Ende;
        StillstandText = null;
        if (ergebnis.StartWarnungen.Count > 0)
        {
            StartHinweiseUebernehmen(ergebnis.StartWarnungen);
        }
        if (ergebnis.Abgebrochen)
        {
            foreach (var m in Module)
            {
                m.Abbrechen();
            }
            Funde.LeerText = "Keine Funde bis zum Abbruch. Der Scan ist unvollständig, starte ihn erneut.";
            Phase = ScanPhase.Abgebrochen;
            Log.Hinzufuegen(LogArt.Warnung, "Scan abgebrochen. Die bisherigen Funde sind unvollständig, Aktionen sind gesperrt.");
            _kontext.Toasts.Zeigen(_bezeichnung + " abgebrochen",
                "Die bisherigen Funde sind unvollständig. Aktionen gehen erst nach einem vollständigen Scan.", ToastArt.Warnung);
            return;
        }

        if (ergebnis.Erfolgreich && _ende is { } ende)
        {
            _berichtHtml = ende.BerichtHtml;
            _berichtJson = ende.BerichtJson;
            VollstaendigkeitSetzen(_engineAbschluss is { } abschluss
                ? ScanVollstaendigkeit.Vereinigen(ergebnis.Vollstaendigkeit, abschluss)
                : ergebnis.Vollstaendigkeit);
            if (ende.BerichtJson is { Length: > 0 } json)
            {
                if (!await BerichtLadenAsync(json))
                {
                    Funde.BerichtZuordnen(json);
                }
                Log.Hinzufuegen(LogArt.Gui, "Bericht gespeichert");
            }
            else
            {
                Funde.BerichtZuordnen(null);
                Log.Hinzufuegen(LogArt.Warnung, "Die Engine hat keinen Bericht gemeldet. Aktionen bleiben deshalb gesperrt.");
            }
            Phase = ScanPhase.Fertig;
            MeldenAlle(nameof(HatBericht), nameof(BerichtHtml), nameof(BerichtJson), nameof(Ende));
            BerichtOeffnenCommand.Aktualisieren();
            var r = ScanBewertung.Abschluss(_bezeichnung, Funde.Zaehlung(), _vollstaendigkeit, _komplett);
            _kontext.Toasts.Zeigen(r.Titel, r.Text, r.Warnung ? ToastArt.Warnung : ToastArt.Erfolg);
            return;
        }

        foreach (var m in Module)
        {
            m.Abbrechen();
        }
        var fehlschlag = ScanBewertung.Fehlschlag(_bezeichnung, ergebnis, _komplett);
        _vollstaendigkeit = ergebnis.Vollstaendigkeit;
        Funde.LeerText = "Keine Funde bis zum Fehler. Der Scan ist fehlgeschlagen und dein PC damit nicht vollständig geprüft, "
                         + "der Hinweis oben nennt den Grund.";
        FehlerText = fehlschlag.Text;
        FehlerDetails = fehlschlag.Details;
        Phase = ScanPhase.Fehler;
        Log.Hinzufuegen(LogArt.Fehler, fehlschlag.Text);
        _kontext.Toasts.Zeigen(fehlschlag.Titel, fehlschlag.Text, ToastArt.Fehler);
    }

    private async Task<bool> BerichtLadenAsync(string json)
    {
        var auswahl = Funde.Ausgewaehlt?.Id;
        try
        {
            var inhalt = await BerichtVerwaltung.LadenAsync(json);
            if (!inhalt.Vollstaendigkeit.IstVollstaendig)
            {
                VollstaendigkeitSetzen(ScanVollstaendigkeit.Vereinigen(_vollstaendigkeit, inhalt.Vollstaendigkeit));
            }
            if (inhalt.Funde.Count == 0 && Funde.Anzahl > 0)
            {
                Log.Hinzufuegen(LogArt.Warnung, "Im Bericht stehen keine Funde. Angezeigt werden die Funde aus dem Scan.");
                return false;
            }
            Funde.Ersetzen(inhalt.Funde, json);
            if (auswahl is not null)
            {
                Funde.Auswaehlen(f => string.Equals(f.Id, auswahl, StringComparison.Ordinal));
            }
            return true;
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or InvalidDataException or JsonException or FormatException
                                       or ArgumentException)
        {
            Log.Hinzufuegen(LogArt.Warnung, "Der Bericht ließ sich nicht lesen: " + ex.Message + " Angezeigt werden die Funde aus dem Scan.");
            return false;
        }
    }
}
