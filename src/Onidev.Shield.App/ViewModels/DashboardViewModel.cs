using System.Collections.ObjectModel;
using System.ComponentModel;
using System.Windows.Input;
using Onidev.Shield.App.Controls;
using Onidev.Shield.App.Infrastruktur;
using Onidev.Shield.App.Mvvm;
using Onidev.Shield.App.Services;
using Onidev.Shield.Core.Engine;
using Onidev.Shield.Core.Modelle;

namespace Onidev.Shield.App.ViewModels;

public sealed class DefenderPunkt : ObservableObject
{
    private Ton _ton = Ton.Neutral;
    private string _wert = "Unbekannt";

    public DefenderPunkt(string name, string mitArtikel)
    {
        Name = name;
        MitArtikel = mitArtikel;
    }

    public string Name { get; }

    public string MitArtikel { get; }

    public string Wert => _wert;

    public Ton Ton => _ton;

    public string Glyph => _ton switch
    {
        Ton.Ok => Glyphen.Haken,
        Ton.Kritisch => Glyphen.KreisX,
        Ton.Hoch => Glyphen.Warnung,
        _ => Glyphen.Unbekannt,
    };

    public bool IstAus { get; private set; }

    public string Beschreibung => Name + ": " + _wert;

    public override string ToString() => Beschreibung;

    public void Setzen(Ton ton, string wert, bool istAus = false)
    {
        _ton = ton;
        _wert = wert;
        IstAus = istAus;
        MeldenAlle(nameof(Ton), nameof(Wert), nameof(Glyph), nameof(Beschreibung), nameof(IstAus));
    }

    public void Schalter(bool? an, Ton wennAus) =>
        Setzen(an switch { true => Ton.Ok, false => wennAus, _ => Ton.Neutral },
            an switch { true => "Aktiv", false => "Aus", _ => "Unbekannt" },
            an == false && wennAus == Ton.Kritisch);
}

public sealed record LegendenEintrag(string Name, int Anzahl, Ton Ton)
{
    public string AnzahlText => Anzahl.ToString("N0", Format.De);

    public override string ToString() => Name + ": " + AnzahlText;
}

public sealed class OffenerFund
{
    public OffenerFund(FundViewModel fund, FundListeViewModel liste, SeiteViewModel seite)
    {
        Fund = fund;
        Liste = liste;
        Seite = seite;
    }

    public FundViewModel Fund { get; }

    public FundListeViewModel Liste { get; }

    public SeiteViewModel Seite { get; }

    public string AktionText => Fund.AktionMoeglich ? Fund.AktionKurzText : "Ansehen";

    public override string ToString() => Fund.ToString();
}

public enum UebersichtZustand
{
    Laedt,
    EngineFehlt,
    Funde,
    Defender,
    KeinScan,
    InOrdnung,
    Unklar,
    Unvollstaendig,
}

public sealed class DashboardViewModel : SeiteViewModel
{
    private const int TabellenZeilen = 5;

    private readonly ScanViewModel _scan;
    private readonly KomplettScanViewModel _komplett;
    private readonly QuarantaeneViewModel _quarantaene;
    private StatusEreignis? _status;
    private string? _fehlerText;
    private bool _laedt;
    private bool _veraltet = true;
    private Task? _ladeAufgabe;
    private UebersichtZustand _zustand = UebersichtZustand.Laedt;
    private string _statusTitel = "Status wird geprüft";
    private string _statusText = "Die Engine fragt den Schutzstatus ab.";
    private SchwereZaehlung _zaehlung = new();
    private string? _letzterScanZeit;
    private string _fundeAnzahlText = "0";
    private string _fundeZusatz = "Funde";
    private bool _hatLetztenScan;
    private int? _quarantaeneAnzahl;
    private IReadOnlyList<LegendenEintrag> _legende = [];
    private string _alleFundeText = "Alle Funde ansehen";
    private string? _letzterScanHinweis;
    private bool _unvollstaendigImKomplett;
    private bool _berichteWerdenGeladen;

    public DashboardViewModel(AppKontext kontext, ScanViewModel scan, KomplettScanViewModel komplett, QuarantaeneViewModel quarantaene,
        Func<Task> scanStarten)
        : base(kontext, "Übersicht", Glyphen.Uebersicht, "Schutzstatus deines PCs und das Ergebnis des letzten Scans.", "1")
    {
        _scan = scan;
        _komplett = komplett;
        _quarantaene = quarantaene;
        DefenderPunkte =
        [
            new DefenderPunkt("Echtzeitschutz", "der Echtzeitschutz"),
            new DefenderPunkt("Verhaltensüberwachung", "die Verhaltensüberwachung"),
            new DefenderPunkt("Manipulationsschutz", "der Manipulationsschutz"),
            new DefenderPunkt("Cloudschutz", "der Cloudschutz"),
            new DefenderPunkt("Schutz vor unerwünschten Apps", "der Schutz vor unerwünschten Apps"),
            new DefenderPunkt("Probenübermittlung", "die Probenübermittlung"),
            new DefenderPunkt("Signaturen", "die Signaturen"),
        ];

        AktualisierenCommand = new AsyncRelayCommand(AktualisierenAsync, () => Kontext.Engine.Verfuegbar);
        ScanStartenCommand = new AsyncRelayCommand(scanStarten, () => Kontext.Engine.Verfuegbar && !Kontext.Engine.ScanLaeuft);
        FundePruefenCommand = new RelayCommand(FundePruefen);
        WindowsSicherheitCommand = new RelayCommand(() => Kontext.SystemZugriff.LinkOeffnen("windowsdefender://threatsettings"));
        BerichtOeffnenCommand = new RelayCommand(() =>
        {
            if (_scan.Sitzung.BerichtHtml is { Length: > 0 } html)
            {
                Kontext.SystemZugriff.DateiOeffnen(html);
            }
        }, () => _scan.Sitzung.HatBericht);
        QuarantaeneOeffnenCommand = new RelayCommand(() => Kontext.Navigation.Zeigen(_quarantaene));
        KomplettOeffnenCommand = new RelayCommand(() => Kontext.Navigation.Zeigen(_komplett));
        AlleFundeCommand = new RelayCommand(() => Kontext.Navigation.Zeigen(_scan.Sitzung.Funde.Anzahl == 0 && _komplett.Sitzung.Funde.Anzahl > 0 ? _komplett : _scan));
        ZeileCommand = new AsyncRelayCommand(p => p is OffenerFund z ? ZeileAusfuehrenAsync(z) : Task.CompletedTask)
        {
            ErlaubtParallel = true,
        };
        FundZeigenCommand = new RelayCommand(p =>
        {
            if (p is OffenerFund z)
            {
                FundZeigen(z);
            }
        });

        foreach (var sitzung in new[] { _scan.Sitzung, _komplett.Sitzung })
        {
            sitzung.Funde.Geaendert += (_, _) => Neuberechnen();
            sitzung.PropertyChanged += SitzungGeaendert;
        }
        _quarantaene.ListeGeaendert += (_, _) => QuarantaeneUebernehmen();
        Kontext.Engine.PropertyChanged += (_, e) =>
        {
            if (e.PropertyName is nameof(EngineDienst.ScanLaeuft) or nameof(EngineDienst.Zustand))
            {
                ScanStartenCommand.Aktualisieren();
                AktualisierenCommand.Aktualisieren();
            }
        };
        Neuberechnen();
    }

    public IReadOnlyList<DefenderPunkt> DefenderPunkte { get; }

    public ObservableCollection<OffenerFund> OffeneFunde { get; } = [];

    public ObservableCollection<QuarantaeneEintragViewModel> NeuesteQuarantaene { get; } = [];

    public AsyncRelayCommand AktualisierenCommand { get; }

    public AsyncRelayCommand ScanStartenCommand { get; }

    public RelayCommand FundePruefenCommand { get; }

    public RelayCommand WindowsSicherheitCommand { get; }

    public RelayCommand BerichtOeffnenCommand { get; }

    public RelayCommand QuarantaeneOeffnenCommand { get; }

    public RelayCommand KomplettOeffnenCommand { get; }

    public RelayCommand AlleFundeCommand { get; }

    public AsyncRelayCommand ZeileCommand { get; }

    public RelayCommand FundZeigenCommand { get; }

    public bool Laedt
    {
        get => _laedt;
        private set => Setzen(ref _laedt, value);
    }

    public UebersichtZustand Zustand
    {
        get => _zustand;
        private set
        {
            if (Setzen(ref _zustand, value))
            {
                MeldenAlle(nameof(StatusTon), nameof(StatusZeichen), nameof(StatusName), nameof(PrimaerText), nameof(ZeigtPrimaer),
                    nameof(PrimaerCommand), nameof(ZeigtSekundaer));
            }
        }
    }

    public Ton StatusTon => _zustand switch
    {
        UebersichtZustand.EngineFehlt => Ton.Kritisch,
        UebersichtZustand.Funde => SchwersterOffenerTon(),
        UebersichtZustand.Defender => DefenderTon(),
        UebersichtZustand.Unvollstaendig => Ton.Hoch,
        UebersichtZustand.InOrdnung => Ton.Ok,
        _ => Ton.Info,
    };

    public LogoZeichen StatusZeichen => _zustand switch
    {
        UebersichtZustand.EngineFehlt or UebersichtZustand.Funde or UebersichtZustand.Defender or UebersichtZustand.Unvollstaendig =>
            LogoZeichen.Ausrufezeichen,
        UebersichtZustand.InOrdnung => LogoZeichen.Haken,
        _ => LogoZeichen.Keins,
    };

    public string StatusName => _zustand switch
    {
        UebersichtZustand.EngineFehlt or UebersichtZustand.Funde or UebersichtZustand.Defender or UebersichtZustand.Unvollstaendig =>
            "Warnung",
        UebersichtZustand.InOrdnung => "In Ordnung",
        _ => "Status",
    };

    public string StatusTitel
    {
        get => _statusTitel;
        private set => Setzen(ref _statusTitel, value);
    }

    public string StatusText
    {
        get => _statusText;
        private set => Setzen(ref _statusText, value);
    }

    public string? PrimaerText => _zustand switch
    {
        UebersichtZustand.Funde => "Funde prüfen",
        UebersichtZustand.Defender => "Windows-Sicherheit öffnen",
        UebersichtZustand.KeinScan => "Scan starten",
        UebersichtZustand.Unklar => "Erneut prüfen",
        UebersichtZustand.Unvollstaendig => _unvollstaendigImKomplett ? "Complete Scan öffnen" : "Scan erneut starten",
        _ => null,
    };

    public ICommand? PrimaerCommand => _zustand switch
    {
        UebersichtZustand.Funde => FundePruefenCommand,
        UebersichtZustand.Defender => WindowsSicherheitCommand,
        UebersichtZustand.KeinScan => ScanStartenCommand,
        UebersichtZustand.Unklar => AktualisierenCommand,
        UebersichtZustand.Unvollstaendig => _unvollstaendigImKomplett ? KomplettOeffnenCommand : ScanStartenCommand,
        _ => null,
    };

    public bool ZeigtPrimaer => PrimaerText is not null;

    public bool ZeigtSekundaer => _zustand is UebersichtZustand.Funde or UebersichtZustand.Defender or UebersichtZustand.InOrdnung
        or UebersichtZustand.Unklar || (_zustand == UebersichtZustand.Unvollstaendig && _unvollstaendigImKomplett);

    public string? LetzterScanHinweis
    {
        get => _letzterScanHinweis;
        private set => Setzen(ref _letzterScanHinweis, value);
    }

    public bool BerichteWerdenGeladen
    {
        get => _berichteWerdenGeladen;
        set
        {
            if (Setzen(ref _berichteWerdenGeladen, value))
            {
                Neuberechnen();
            }
        }
    }

    public string? FehlerText
    {
        get => _fehlerText;
        private set => Setzen(ref _fehlerText, value);
    }

    public bool HatLetztenScan
    {
        get => _hatLetztenScan;
        private set => Setzen(ref _hatLetztenScan, value);
    }

    public string? LetzterScanZeit
    {
        get => _letzterScanZeit;
        private set => Setzen(ref _letzterScanZeit, value);
    }

    public string FundeAnzahlText
    {
        get => _fundeAnzahlText;
        private set => Setzen(ref _fundeAnzahlText, value);
    }

    public string FundeZusatz
    {
        get => _fundeZusatz;
        private set => Setzen(ref _fundeZusatz, value);
    }

    public SchwereZaehlung Zaehlung
    {
        get => _zaehlung;
        private set => Setzen(ref _zaehlung, value);
    }

    public IReadOnlyList<LegendenEintrag> Legende
    {
        get => _legende;
        private set => Setzen(ref _legende, value);
    }

    public string QuarantaeneAnzahlText => _quarantaeneAnzahl is { } q ? q.ToString("N0", Format.De) : "0";

    public string QuarantaeneZusatz => _quarantaeneAnzahl == 1 ? "gesicherter Eintrag" : "gesicherte Einträge";

    public string QuarantaeneText => (_quarantaeneAnzahl ?? 0) == 0 ? "Nichts in Quarantäne."
        : !_quarantaene.Geladen || _quarantaene.Eintraege.Count == 0 ? "Die Einträge findest du in der Quarantäne."
        : _quarantaene.Eintraege.All(e => e.Wiederherstellbar) ? "Alles hier ist gesichert und lässt sich mit einem Klick wiederherstellen."
        : _quarantaene.WiederherstellText;

    public bool HatOffeneFunde => OffeneFunde.Count > 0;

    public string AlleFundeText
    {
        get => _alleFundeText;
        private set => Setzen(ref _alleFundeText, value);
    }

    public bool ZeigtAlleFunde => _scan.Sitzung.Funde.Anzahl + _komplett.Sitzung.Funde.Anzahl > 0;

    public string OffeneLeerText => _scan.Sitzung.HatLauf || _komplett.Sitzung.HatLauf || _status?.LetzterScan is not null
        ? "Keine offenen Funde mit Entscheidungsbedarf."
        : "Nach dem ersten Scan stehen hier die Funde, die deine Entscheidung brauchen.";

    public void AlsVeraltetMarkieren()
    {
        _veraltet = true;
        Neuberechnen();
        if (IstAktiv)
        {
            _ = SicherAusfuehren(AktualisierenAsync);
        }
    }

    protected override Task BeimErstenAnzeigenAsync() => AktualisierenAsync();

    protected override Task BeimErneutAnzeigenAsync()
    {
        Neuberechnen();
        return _veraltet ? AktualisierenAsync() : Task.CompletedTask;
    }

    public Task AktualisierenAsync()
    {
        if (_ladeAufgabe is { IsCompleted: false } laufend)
        {
            return laufend;
        }
        _ladeAufgabe = AktualisierenIntern();
        return _ladeAufgabe;
    }

    private async Task AktualisierenIntern()
    {
        if (!Kontext.Engine.Verfuegbar)
        {
            Neuberechnen();
            return;
        }
        _veraltet = false;
        Laedt = true;
        Neuberechnen();
        try
        {
            StatusEreignis? status = null;
            var ergebnis = await Kontext.Engine.AusfuehrenAsync(EngineAuftrag.Status(), stapel =>
            {
                foreach (var e in stapel)
                {
                    if (e is StatusEreignis s)
                    {
                        status = s;
                    }
                }
            });
            if (status is null)
            {
                FehlerText = "Die Engine hat keinen Status geliefert. " + ergebnis.Beschreibung;
                _veraltet = true;
            }
            else
            {
                FehlerText = null;
                _status = status;
                Kontext.Engine.VersionMelden(status.EngineVersion);
                DefenderUebernehmen(status.Defender);
                _quarantaeneAnzahl = status.QuarantaeneAnzahl ?? _quarantaeneAnzahl;
                MeldenAlle(nameof(QuarantaeneAnzahlText), nameof(QuarantaeneZusatz), nameof(QuarantaeneText));
            }
        }
        finally
        {
            Laedt = false;
            Neuberechnen();
        }

        if ((_quarantaeneAnzahl ?? 0) > 0 || _quarantaene.Geladen)
        {
            await _quarantaene.BeiBedarfLadenAsync();
        }
        QuarantaeneUebernehmen();
    }

    private void DefenderUebernehmen(DefenderStatus? d)
    {
        DefenderPunkte[0].Schalter(d?.Echtzeit, Ton.Kritisch);
        DefenderPunkte[1].Schalter(d?.Verhalten, Ton.Kritisch);
        DefenderPunkte[2].Schalter(d?.Manipulationsschutz, Ton.Kritisch);
        DefenderPunkte[3].Schalter(d?.Cloud, Ton.Hoch);
        DefenderPunkte[4].Schalter(d?.Pua, Ton.Hoch);
        DefenderPunkte[5].Schalter(d?.ProbenUebermittlung, Ton.Hoch);
        var alter = d?.SignaturAlterTage;
        DefenderPunkte[6].Setzen(
            alter switch { null => Ton.Neutral, <= 1 => Ton.Ok, <= 3 => Ton.Hoch, _ => Ton.Kritisch },
            alter switch
            {
                null => "Unbekannt",
                <= 0 => "Heute aktualisiert",
                1 => "Gestern aktualisiert",
                _ => $"Vor {alter.Value.ToString(Format.De)} Tagen aktualisiert",
            },
            alter > 3);
    }

    private void QuarantaeneUebernehmen()
    {
        if (_quarantaene.Geladen)
        {
            _quarantaeneAnzahl = _quarantaene.Eintraege.Count;
        }
        NeuesteQuarantaene.Clear();
        foreach (var e in _quarantaene.Neueste(3))
        {
            NeuesteQuarantaene.Add(e);
        }
        MeldenAlle(nameof(QuarantaeneAnzahlText), nameof(QuarantaeneZusatz), nameof(QuarantaeneText));
    }

    private void SitzungGeaendert(object? sender, PropertyChangedEventArgs e)
    {
        if (e.PropertyName is nameof(ScanSitzung.Phase) or nameof(ScanSitzung.AusBericht) or nameof(ScanSitzung.HatBericht)
            or nameof(ScanSitzung.IstUnvollstaendig))
        {
            Neuberechnen();
            BerichtOeffnenCommand.Aktualisieren();
        }
    }

    private void Neuberechnen()
    {
        TabelleAktualisieren();
        LetztenScanAktualisieren();
        StatusbandAktualisieren();
        MeldenAlle(nameof(StatusTon), nameof(OffeneLeerText), nameof(ZeigtAlleFunde));
    }

    private void TabelleAktualisieren()
    {
        var zeilen = new List<OffenerFund>();
        zeilen.AddRange(_scan.Sitzung.Funde.OffeneWichtige(TabellenZeilen).Select(f => new OffenerFund(f, _scan.Sitzung.Funde, _scan)));
        zeilen.AddRange(_komplett.Sitzung.Funde.OffeneWichtige(TabellenZeilen).Select(f => new OffenerFund(f, _komplett.Sitzung.Funde, _komplett)));
        zeilen.Sort((a, b) => FundVergleicher.Instanz.Compare(a.Fund.Fund, b.Fund.Fund));
        OffeneFunde.Clear();
        foreach (var z in zeilen.Take(TabellenZeilen))
        {
            OffeneFunde.Add(z);
        }
        var gesamt = _scan.Sitzung.Funde.Anzahl + _komplett.Sitzung.Funde.Anzahl;
        AlleFundeText = gesamt == 1 ? "Fund ansehen" : $"Alle {gesamt.ToString("N0", Format.De)} Funde ansehen";
        Melden(nameof(HatOffeneFunde));
    }

    private void LetztenScanAktualisieren()
    {
        var s = _scan.Sitzung;
        var ausSitzung = s.Phase == ScanPhase.Fertig || (s.Phase == ScanPhase.Bereit && s.AusBericht);
        SchwereZaehlung? z;
        DateTime? zeit;
        TimeSpan? dauer = null;
        if (ausSitzung)
        {
            z = s.Funde.Zaehlung();
            zeit = s.Abschluss;
            dauer = s.Dauer;
        }
        else
        {
            z = _status?.LetzterScan is null ? null : _status.LetzterScanFunde ?? new SchwereZaehlung();
            zeit = _status?.LetzterScan;
        }
        LetzterScanHinweis = ausSitzung && s.IstUnvollstaendig ? "Unvollständig: " + s.Vollstaendigkeit.Kurzmeldung() : null;
        HatLetztenScan = z is not null;
        z ??= new SchwereZaehlung();
        Zaehlung = z;
        LetzterScanZeit = zeit is null ? null : Format.Zeitpunkt(zeit);
        FundeAnzahlText = z.Summe.ToString("N0", Format.De);
        var wort = z.Summe == 1 ? "Fund" : "Funde";
        FundeZusatz = dauer is { } d ? $"{wort} in {Format.DauerLang((long)d.TotalMilliseconds)}" : wort;
        Legende =
        [
            new LegendenEintrag("Kritisch", z.Kritisch, Ton.Kritisch),
            new LegendenEintrag("Hoch", z.Hoch, Ton.Hoch),
            new LegendenEintrag("Mittel", z.Mittel, Ton.Mittel),
            new LegendenEintrag("Niedrig", z.Niedrig, Ton.Niedrig),
            new LegendenEintrag("Info", z.Info, Ton.Info),
        ];
    }

    private void StatusbandAktualisieren()
    {
        if (!Kontext.Engine.Verfuegbar)
        {
            Zustand = UebersichtZustand.EngineFehlt;
            StatusTitel = "Die Engine fehlt";
            StatusText = Kontext.Engine.FehltText;
            return;
        }
        if (_status is null && _laedt)
        {
            Zustand = UebersichtZustand.Laedt;
            StatusTitel = "Status wird geprüft";
            StatusText = "Die Engine fragt den Schutzstatus von Windows Defender und das Ergebnis des letzten Scans ab.";
            return;
        }

        var offen = OffeneAnzahl(out var quelle, out var mehrere, out var gefunden);
        var wichtig = gefunden.Kritisch + gefunden.Hoch;
        var bearbeitet = Math.Max(0, wichtig - offen);
        var aus = DefenderPunkte.Where(p => p.IstAus).ToList();
        var bedrohungen = _status?.Defender?.AktiveBedrohungen ?? 0;
        var luecke = LueckeSuchen();
        var imKomplett = luecke?.ImKomplett ?? false;
        if (imKomplett != _unvollstaendigImKomplett)
        {
            _unvollstaendigImKomplett = imKomplett;
            MeldenAlle(nameof(PrimaerText), nameof(PrimaerCommand), nameof(ZeigtSekundaer));
        }
        var zusatz = luecke is null ? string.Empty : " " + luecke.Zusatz;

        if (offen > 0)
        {
            Zustand = UebersichtZustand.Funde;
            StatusTitel = offen == 1 ? "1 Fund braucht deine Entscheidung" : $"{offen.ToString("N0", Format.De)} Funde brauchen deine Entscheidung";
            var satz = $"{quelle} {(mehrere ? "haben" : "hat")} {SchwereTeile(gefunden)} gefunden.";
            if (bearbeitet > 0)
            {
                satz += $" {bearbeitet.ToString("N0", Format.De)} davon hast du schon bearbeitet.";
            }
            if (bedrohungen > 0)
            {
                satz += bedrohungen == 1
                    ? " Außerdem meldet Windows Defender eine aktive Bedrohung."
                    : $" Außerdem meldet Windows Defender {bedrohungen.ToString("N0", Format.De)} aktive Bedrohungen.";
            }
            else if (aus.Count > 0)
            {
                satz += " " + AusAussage(aus, ausserdem: true);
            }
            StatusText = satz + zusatz;
            return;
        }
        if (bedrohungen > 0 || aus.Count > 0)
        {
            Zustand = UebersichtZustand.Defender;
            if (bedrohungen > 0)
            {
                StatusTitel = bedrohungen == 1
                    ? "Windows Defender meldet eine aktive Bedrohung"
                    : $"Windows Defender meldet {bedrohungen.ToString("N0", Format.De)} aktive Bedrohungen";
                StatusText = "Öffne die Windows-Sicherheit und folge dort den Empfehlungen im Schutzverlauf."
                             + (aus.Count > 0 ? " " + AusAussage(aus, ausserdem: true) : string.Empty) + zusatz;
            }
            else
            {
                StatusTitel = "Windows Defender ist nicht vollständig aktiv";
                StatusText = AusAussage(aus, ausserdem: false) + " In der Windows-Sicherheit kannst du das ändern." + zusatz;
            }
            return;
        }
        if (luecke is not null)
        {
            Zustand = UebersichtZustand.Unvollstaendig;
            StatusTitel = luecke.Titel;
            StatusText = luecke.Text;
            return;
        }
        if (_status is null)
        {
            Zustand = UebersichtZustand.Unklar;
            StatusTitel = "Status unklar";
            StatusText = _fehlerText ?? "Der Status ließ sich nicht abfragen.";
            return;
        }
        if (!HatLetztenScan && !_komplett.Sitzung.HatLauf)
        {
            Zustand = UebersichtZustand.KeinScan;
            StatusTitel = "Noch kein Scan";
            StatusText = "Starte einen Scan. Er prüft Autostarts, Systemeinstellungen und Projektordner auf versteckte Schadprogramme.";
            return;
        }
        if (_berichteWerdenGeladen && !SitzungDa(_scan.Sitzung) && !SitzungDa(_komplett.Sitzung))
        {
            Zustand = UebersichtZustand.Laedt;
            StatusTitel = "Status wird geprüft";
            StatusText = "Die App liest den Bericht des letzten Scans.";
            return;
        }
        if (_status.Defender?.Echtzeit == true)
        {
            Zustand = UebersichtZustand.InOrdnung;
            StatusTitel = "Alles in Ordnung";
            StatusText = wichtig > 0
                ? $"Windows Defender ist aktiv. {quelle} {(mehrere ? "haben" : "hat")} {SchwereTeile(gefunden)} gefunden, "
                  + $"du hast {(wichtig == 1 ? "ihn" : "alle")} schon bearbeitet."
                : $"Windows Defender ist aktiv, und {Klein(quelle)} {(mehrere ? "haben" : "hat")} nichts Kritisches gefunden.";
            return;
        }
        Zustand = UebersichtZustand.Unklar;
        StatusTitel = "Status unklar";
        StatusText = "Der Status von Windows Defender ließ sich nicht vollständig lesen."
                     + (Kontext.IstAdmin ? string.Empty : " Ohne Administratorrechte fehlen manche Angaben.");
    }

    private sealed record Luecke(string Titel, string Text, string Zusatz, bool ImKomplett);

    private static bool SitzungDa(ScanSitzung s) => s.Phase == ScanPhase.Fertig || (s.Phase == ScanPhase.Bereit && s.AusBericht);

    private Luecke? LueckeSuchen()
    {
        foreach (var (sitzung, komplett) in new[] { (_scan.Sitzung, false), (_komplett.Sitzung, true) })
        {
            var subjekt = $"Der {sitzung.Bezeichnung} {Format.ZeitpunktSatz(sitzung.Abschluss)}";
            if (sitzung.IstUnvollstaendig)
            {
                var v = sitzung.Vollstaendigkeit;
                return new Luecke(komplett ? "Complete Scan unvollständig" : "Letzter Scan unvollständig",
                    v.Meldung(subjekt, komplett) ?? string.Empty,
                    $"Außerdem ist {Klein(subjekt)} unvollständig: {v.Kurzmeldung(komplett)}", komplett);
            }
            if (sitzung.Phase == ScanPhase.Fehler)
            {
                var kurz = sitzung.Vollstaendigkeit.Kurzmeldung(komplett);
                return new Luecke(komplett ? "Complete Scan fehlgeschlagen" : "Letzter Scan fehlgeschlagen",
                    $"{subjekt} ist fehlgeschlagen" + (kurz is null ? ", sein Ergebnis fehlt." : ": " + kurz)
                    + " Dein PC ist damit nicht vollständig geprüft. "
                    + $"Den Grund findest du auf der Seite {(komplett ? "Complete Scan" : "Scan")}.",
                    $"Außerdem ist {Klein(subjekt)} fehlgeschlagen" + (kurz is null ? "." : ": " + kurz), komplett);
            }
            if (sitzung.Phase == ScanPhase.Abgebrochen)
            {
                return new Luecke(komplett ? "Complete Scan abgebrochen" : "Letzter Scan abgebrochen",
                    $"{subjekt} wurde abgebrochen, seine Funde sind unvollständig. Starte ihn erneut, damit dein PC vollständig geprüft ist.",
                    $"Außerdem wurde {Klein(subjekt)} abgebrochen.", komplett);
            }
        }
        return null;
    }

    private int OffeneAnzahl(out string quelle, out bool mehrere, out SchwereZaehlung gefunden)
    {
        var scan = _scan.Sitzung;
        var komplett = _komplett.Sitzung;
        var scanDa = SitzungDa(scan);
        var komplettDa = SitzungDa(komplett);
        var offen = 0;
        mehrere = false;
        gefunden = new SchwereZaehlung();
        if (scanDa)
        {
            offen += scan.Funde.Alle.Count(f => f.IstOffen && f.Schwere <= Schweregrad.Hoch);
            Addieren(gefunden, scan.Funde.Zaehlung());
        }
        if (komplettDa)
        {
            offen += komplett.Funde.Alle.Count(f => f.IstOffen && f.Schwere <= Schweregrad.Hoch);
            Addieren(gefunden, komplett.Funde.Zaehlung());
        }
        if (scanDa && komplettDa)
        {
            quelle = "Die letzten Scans";
            mehrere = true;
            return offen;
        }
        if (scanDa || komplettDa)
        {
            var s = scanDa ? scan : komplett;
            quelle = $"Der {s.Bezeichnung} {Format.ZeitpunktSatz(s.Abschluss)}";
            return offen;
        }
        if (_status?.LetzterScanFunde is { } z && _status.LetzterScan is not null)
        {
            Addieren(gefunden, z);
            quelle = $"Der letzte Scan {Format.ZeitpunktSatz(_status.LetzterScan)}";
            return z.Kritisch + z.Hoch;
        }
        quelle = "Der letzte Scan";
        return 0;
    }

    private static void Addieren(SchwereZaehlung ziel, SchwereZaehlung z)
    {
        foreach (var s in SchweregradHelfer.Alle)
        {
            ziel[s] += z[s];
        }
    }

    private static string SchwereTeile(SchwereZaehlung z)
    {
        var k = z.Kritisch;
        var h = z.Hoch;
        if (k > 0 && h > 0)
        {
            return $"{k.ToString("N0", Format.De)} {(k == 1 ? "kritischen" : "kritische")} und {h.ToString("N0", Format.De)} {(h == 1 ? "hohen Fund" : "hohe Funde")}";
        }
        if (k > 0)
        {
            return k == 1 ? "1 kritischen Fund" : $"{k.ToString("N0", Format.De)} kritische Funde";
        }
        return h == 1 ? "1 hohen Fund" : $"{h.ToString("N0", Format.De)} hohe Funde";
    }

    private static string AusAussage(IReadOnlyList<DefenderPunkt> aus, bool ausserdem)
    {
        var schalter = aus.Where(p => p.Name != "Signaturen").Select(p => p.MitArtikel).ToList();
        var signaturenAlt = aus.Any(p => p.Name == "Signaturen");
        var saetze = new List<string>();
        if (schalter.Count > 0)
        {
            var liste = schalter.Count == 1 ? schalter[0] : string.Join(", ", schalter.Take(schalter.Count - 1)) + " und " + schalter[^1];
            var verb = schalter.Count == 1 ? "ist" : "sind";
            saetze.Add(ausserdem ? $"Außerdem {verb} {liste} von Windows Defender ausgeschaltet." : $"{Gross(liste)} {verb} ausgeschaltet.");
        }
        if (signaturenAlt)
        {
            saetze.Add(ausserdem && saetze.Count == 0
                ? "Außerdem sind die Signaturen von Windows Defender veraltet."
                : "Die Signaturen sind veraltet.");
        }
        return string.Join(" ", saetze);
    }

    private static string Gross(string s) => s.Length == 0 ? s : char.ToUpper(s[0], Format.De) + s[1..];

    private static string Klein(string s) => s.Length == 0 ? s : char.ToLower(s[0], Format.De) + s[1..];

    private Ton SchwersterOffenerTon()
    {
        var kritisch = _scan.Sitzung.Funde.Alle.Any(f => f.IstOffen && f.Schwere == Schweregrad.Kritisch)
                       || _komplett.Sitzung.Funde.Alle.Any(f => f.IstOffen && f.Schwere == Schweregrad.Kritisch);
        if (!kritisch && !_scan.Sitzung.HatLauf && !_komplett.Sitzung.HatLauf)
        {
            kritisch = (_status?.LetzterScanFunde?.Kritisch ?? 0) > 0;
        }
        return kritisch ? Ton.Kritisch : Ton.Hoch;
    }

    private Ton DefenderTon() =>
        (_status?.Defender?.AktiveBedrohungen ?? 0) > 0 || DefenderPunkte.Any(p => p.IstAus && p.Ton == Ton.Kritisch) ? Ton.Kritisch : Ton.Hoch;

    private void FundePruefen()
    {
        if (OffeneFunde.FirstOrDefault() is { } erster)
        {
            FundZeigen(erster);
            return;
        }
        Kontext.Navigation.Zeigen(_scan);
    }

    private void FundZeigen(OffenerFund zeile)
    {
        Kontext.Navigation.Zeigen(zeile.Seite);
        zeile.Liste.Auswaehlen(f => ReferenceEquals(f, zeile.Fund));
    }

    private async Task ZeileAusfuehrenAsync(OffenerFund zeile)
    {
        if (zeile.Fund.KannAktion)
        {
            await zeile.Liste.Ablauf.AusfuehrenAsync(zeile.Fund);
            Neuberechnen();
            return;
        }
        FundZeigen(zeile);
    }
}
