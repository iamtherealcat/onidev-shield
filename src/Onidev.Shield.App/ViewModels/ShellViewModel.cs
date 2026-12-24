using System.Collections.ObjectModel;
using System.ComponentModel;
using System.Diagnostics;
using System.IO;
using System.Text.Json;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Threading;
using Onidev.Shield.App.Controls;
using Onidev.Shield.App.Infrastruktur;
using Onidev.Shield.App.Mvvm;
using Onidev.Shield.App.Services;
using Onidev.Shield.Core.Berichte;
using Onidev.Shield.Core.Engine;
using Onidev.Shield.Core.Infrastruktur;

namespace Onidev.Shield.App.ViewModels;

public sealed record Hinweis(string Titel, string Text, Ton Ton, string Glyph, string? AktionText = null, ICommand? AktionCommand = null)
{
    public bool HatAktion => AktionCommand is not null && AktionText is not null;

    public override string ToString() => Titel + ". " + Text;
}

public sealed class ShellViewModel : ObservableObject
{
    private const int MaxBerichte = 12;

    private SeiteViewModel? _claudeHerkunft;
    private Task? _berichteAufgabe;
    private bool _berichteNachholen;

    public ShellViewModel(AppKontext kontext, Dispatcher dispatcher)
    {
        Kontext = kontext;
        Ablauf = new FundAktionsAblauf(kontext.Engine, kontext.Dialoge, kontext.Toasts, kontext.Log);
        Scan = new ScanViewModel(kontext, Ablauf, dispatcher);
        Komplett = new KomplettScanViewModel(kontext, Ablauf, dispatcher);
        Quarantaene = new QuarantaeneViewModel(kontext);
        Dashboard = new DashboardViewModel(kontext, Scan, Komplett, Quarantaene, VollscanAsync);
        Claude = new ClaudeViewModel(kontext);
        Einstellungen = new EinstellungenViewModel(kontext, Claude.SchluesselVerwalten);
        foreach (var seite in new SeiteViewModel[] { Dashboard, Scan, Komplett, Quarantaene, Claude, Einstellungen })
        {
            kontext.Navigation.Seiten.Add(seite);
        }

        ClaudeFragenCommand = new RelayCommand(p => ClaudeFragen(p as FundViewModel));
        Scan.Sitzung.Funde.ClaudeFragenCommand = ClaudeFragenCommand;
        Komplett.Sitzung.Funde.ClaudeFragenCommand = ClaudeFragenCommand;
        Claude.FundOeffnenAngefordert += (_, id) => FundOeffnen(id);

        Ablauf.QuarantaeneGeaendert += (_, _) =>
        {
            Dashboard.AlsVeraltetMarkieren();
            Quarantaene.AlsVeraltetMarkieren();
        };
        Quarantaene.Geaendert += (_, _) => Dashboard.AlsVeraltetMarkieren();
        Scan.Sitzung.Beendet += (_, _) => Dashboard.AlsVeraltetMarkieren();
        Komplett.Sitzung.Beendet += (_, _) => Dashboard.AlsVeraltetMarkieren();
        kontext.Navigation.PropertyChanged += (_, e) =>
        {
            if (e.PropertyName == nameof(NavigationDienst.Aktuell))
            {
                Melden(nameof(AktuelleSeite));
            }
        };

        AdminNeustartCommand = new AsyncRelayCommand(AdminNeustartAsync, () => !Kontext.IstAdmin);
        EngineOrdnerOeffnenCommand = new RelayCommand(
            () =>
            {
                if (Kontext.Engine.PruefHinweis?.Ordner is { } ordner)
                {
                    Kontext.SystemZugriff.OrdnerOeffnen(ordner);
                }
            },
            () => Kontext.Engine.PruefHinweis?.Ordner is not null);
        kontext.Engine.PropertyChanged += EngineGeaendert;
        kontext.Engine.DatenordnerGeaendert += DatenordnerGeaendert;
        HinweiseAktualisieren();
        DevOverlay = new DevOverlayViewModel(kontext, dispatcher);
    }

    public AppKontext Kontext { get; }

    public FundAktionsAblauf Ablauf { get; }

    public DashboardViewModel Dashboard { get; }

    public ScanViewModel Scan { get; }

    public KomplettScanViewModel Komplett { get; }

    public QuarantaeneViewModel Quarantaene { get; }

    public ClaudeViewModel Claude { get; }

    public EinstellungenViewModel Einstellungen { get; }

    public DevOverlayViewModel DevOverlay { get; }

    public NavigationDienst Navigation => Kontext.Navigation;

    public EngineDienst Engine => Kontext.Engine;

    public DialogDienst Dialoge => Kontext.Dialoge;

    public ToastDienst Toasts => Kontext.Toasts;

    public SeiteViewModel? AktuelleSeite
    {
        get => Kontext.Navigation.Aktuell;
        set
        {
            if (value is not null && !ReferenceEquals(value, Kontext.Navigation.Aktuell))
            {
                Kontext.Navigation.Zeigen(value);
            }
        }
    }

    public ObservableCollection<Hinweis> Hinweise { get; } = [];

    public bool IstDemo => Kontext.IstDemo;

    public bool IstAdmin => Kontext.IstAdmin;

    public bool OhneAdmin => !Kontext.IstAdmin;

    public string AdminTitel => Kontext.IstAdmin ? "Mit Administratorrechten" : "Ohne Administratorrechte";

    public string AdminText => Kontext.IstAdmin
        ? "Der Scan prüft auch Dienste und Aufgaben anderer Benutzer."
        : "Dienste und Aufgaben anderer Benutzer lassen sich nur eingeschränkt prüfen.";

    public string VersionText => $"Version {Kontext.Version} von {EinstellungenViewModel.Autor}";

    public string FensterTitel => Kontext.IstDemo ? EinstellungenViewModel.Produkt + " (Demo-Daten)" : EinstellungenViewModel.Produkt;

    public AsyncRelayCommand AdminNeustartCommand { get; }

    public RelayCommand EngineOrdnerOeffnenCommand { get; }

    public RelayCommand ClaudeFragenCommand { get; }

    public void SeiteZeigen(int index)
    {
        if (index >= 0 && index < Kontext.Navigation.Seiten.Count)
        {
            Kontext.Navigation.Zeigen(Kontext.Navigation.Seiten[index]);
        }
    }

    public async Task VollscanAsync()
    {
        Kontext.Navigation.Zeigen(Scan);
        await Scan.StartenAsync();
    }

    public Task LetzteBerichteLadenAsync()
    {
        if (_berichteAufgabe is { IsCompleted: false } laufend)
        {
            return laufend;
        }
        _berichteAufgabe = LetzteBerichteLadenInternAsync();
        return _berichteAufgabe;
    }

    private async Task LetzteBerichteLadenInternAsync()
    {
        Dashboard.BerichteWerdenGeladen = true;
        try
        {
            if (Kontext.Engine.Datenordner.Aktuell is null && Kontext.Engine.Verfuegbar)
            {
                await Dashboard.AktualisierenAsync();
            }
            await BerichteLadenAsync();
        }
        finally
        {
            Dashboard.BerichteWerdenGeladen = false;
        }
    }

    private void DatenordnerGeaendert(object? sender, EventArgs e)
    {
        HinweiseAktualisieren();
        if (_berichteNachholen && Kontext.Engine.Datenordner.Aktuell is not null)
        {
            _ = BerichteNachholenAsync();
        }
    }

    private async Task BerichteNachholenAsync()
    {
        try
        {
            await LetzteBerichteLadenAsync();
        }
        catch (Exception ex) when (ex is not OutOfMemoryException)
        {
            Kontext.Log.Fehler("Gespeicherte Berichte ließen sich nicht laden.", ex);
        }
    }

    private async Task BerichteLadenAsync()
    {
        if (Kontext.Engine.Datenordner.BerichteOrdner is not { } ordner)
        {
            _berichteNachholen = true;
            Kontext.Log.Warnung("Gespeicherte Berichte werden noch nicht gelesen: "
                                + (Kontext.Engine.Datenordner.Grund ?? DatenOrdnerStand.NochNichtGeprueft));
            return;
        }
        _berichteNachholen = false;
        IReadOnlyList<BerichtEintrag> eintraege;
        try
        {
            eintraege = await Task.Run(() => BerichtVerwaltung.Auflisten(ordner));
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or ArgumentException)
        {
            Kontext.Log.Warnung("Berichte ließen sich nicht auflisten: " + ex.Message);
            return;
        }

        var scanDa = false;
        var komplettDa = false;
        foreach (var eintrag in eintraege.Where(e => e.JsonPfad is not null).Take(MaxBerichte))
        {
            if (scanDa && komplettDa)
            {
                break;
            }
            var json = eintrag.JsonPfad!;
            BerichtInhalt inhalt;
            try
            {
                inhalt = await BerichtVerwaltung.LadenAsync(json);
            }
            catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or InvalidDataException or JsonException or FormatException
                                           or ArgumentException)
            {
                Kontext.Log.Warnung($"Bericht {eintrag.Name} ließ sich nicht lesen: {ex.Message}");
                continue;
            }
            if (inhalt.IstDemo && !Kontext.IstDemo)
            {
                continue;
            }
            if (!scanDa && string.Equals(inhalt.Modus, "Scan", StringComparison.OrdinalIgnoreCase))
            {
                Scan.Sitzung.BerichtUebernehmen(inhalt, json, eintrag.HtmlPfad, eintrag.Zeitpunkt);
                scanDa = true;
            }
            else if (!komplettDa && string.Equals(inhalt.Modus, "KomplettScan", StringComparison.OrdinalIgnoreCase))
            {
                Komplett.Sitzung.BerichtUebernehmen(inhalt, json, eintrag.HtmlPfad, eintrag.Zeitpunkt);
                komplettDa = true;
            }
        }
        if (scanDa || komplettDa)
        {
            Dashboard.AlsVeraltetMarkieren();
        }
    }

    public async Task<bool> BeendenVorbereitenAsync(bool neustart)
    {
        var engine = Kontext.Engine;
        while (true)
        {
            if (engine.AenderungLaeuft)
            {
                var warten = await Kontext.Dialoge.ZeigenAsync(new DialogViewModel
                {
                    Art = DialogArt.Warnung,
                    Titel = "Eine Änderung läuft noch",
                    Text = "Die Engine verschiebt gerade einen Fund in die Quarantäne oder stellt einen Eintrag wieder her. "
                           + (neustart ? "Die App startet neu, sobald das fertig ist." : "Die App schließt, sobald das fertig ist."),
                    BestaetigenText = neustart ? "Danach neu starten" : "Danach schließen",
                    AbbrechenText = "Weiterarbeiten",
                });
                if (!warten)
                {
                    return false;
                }
                if (engine.AenderungLaeuft)
                {
                    Kontext.Toasts.Zeigen("Warte auf die Engine",
                        neustart ? "Die App startet neu, sobald die Änderung fertig ist." : "Die App schließt, sobald die Änderung fertig ist.",
                        ToastArt.Info);
                    await AenderungAbwartenAsync();
                }
                continue;
            }
            if (engine.ScanLaeuft)
            {
                var abbrechen = await Kontext.Dialoge.ZeigenAsync(new DialogViewModel
                {
                    Art = DialogArt.Warnung,
                    Titel = "Ein Scan läuft noch",
                    Text = (neustart ? "Für den Neustart wird der Scan abgebrochen." : "Beim Schließen wird der Scan abgebrochen.")
                           + " Seine Funde sind dann unvollständig.",
                    BestaetigenText = neustart ? "Scan abbrechen und neu starten" : "Scan abbrechen und schließen",
                    AbbrechenText = "Weiter scannen",
                });
                if (!abbrechen)
                {
                    return false;
                }
                if (engine.AenderungLaeuft)
                {
                    continue;
                }
            }
            return true;
        }
    }

    public async Task AdminNeustartAsync()
    {
        if (Kontext.IstAdmin)
        {
            return;
        }
        if (InstallationsOrt.NeustartAblehnen(AppKontext.AppOrdner, InstallationsOrt.GeschuetzteOrdner()) is { } unsicher)
        {
            Kontext.Log.Warnung("Neustart als Administrator nicht angeboten: " + unsicher);
            await Kontext.Dialoge.ZeigenAsync(new DialogViewModel
            {
                Art = DialogArt.Warnung,
                Titel = "Neustart mit Administratorrechten nicht möglich",
                Text = unsicher,
                OrtTitel = "Ordner der App",
                Ort = AppKontext.AppOrdner,
                NurOk = true,
                BestaetigenText = "Schließen",
            });
            return;
        }
        var engine = Kontext.Engine;
        if (!engine.ScanLaeuft && !engine.AenderungLaeuft)
        {
            var neustart = await Kontext.Dialoge.ZeigenAsync(new DialogViewModel
            {
                Art = DialogArt.Frage,
                Titel = "Mit Administratorrechten neu starten?",
                Text = "Die App schließt sich und startet mit Administratorrechten neu. Windows fragt dich gleich, ob du das erlaubst. "
                       + "Mit Administratorrechten prüft der Scan auch Bereiche für alle Benutzer und speichert Berichte und Quarantäne im "
                       + "geschützten Ordner unter ProgramData.",
                BestaetigenText = "Neu starten",
                AbbrechenText = "Abbrechen",
            });
            if (!neustart)
            {
                return;
            }
        }
        if (await BeendenVorbereitenAsync(neustart: true))
        {
            Kontext.SystemZugriff.AlsAdminNeuStarten();
        }
    }

    private Task AenderungAbwartenAsync()
    {
        var engine = Kontext.Engine;
        if (!engine.AenderungLaeuft)
        {
            return Task.CompletedTask;
        }
        var fertig = new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously);
        void Pruefen(object? sender, PropertyChangedEventArgs e)
        {
            if (e.PropertyName == nameof(EngineDienst.AenderungLaeuft) && !engine.AenderungLaeuft)
            {
                engine.PropertyChanged -= Pruefen;
                fertig.TrySetResult();
            }
        }
        engine.PropertyChanged += Pruefen;
        return fertig.Task;
    }

    private void ClaudeFragen(FundViewModel? fund)
    {
        if (fund is null)
        {
            return;
        }
        _claudeHerkunft = Komplett.Sitzung.Funde.Alle.Contains(fund) ? Komplett : Scan;
        Claude.FrageZuFund(fund.Id, fund.Titel);
        Kontext.Navigation.Zeigen(Claude);
    }

    public bool FundOeffnen(string fundId)
    {
        (SeiteViewModel Seite, FundListeViewModel Liste)[] reihenfolge = ReferenceEquals(_claudeHerkunft, Komplett)
            ? [(Komplett, Komplett.Sitzung.Funde), (Scan, Scan.Sitzung.Funde)]
            : [(Scan, Scan.Sitzung.Funde), (Komplett, Komplett.Sitzung.Funde)];
        foreach (var (seite, liste) in reihenfolge)
        {
            if (liste.Auswaehlen(f => string.Equals(f.Id, fundId, StringComparison.Ordinal)))
            {
                Kontext.Navigation.Zeigen(seite);
                return true;
            }
        }
        Kontext.Toasts.Zeigen("Fund nicht mehr in der Liste",
            "Der Fund gehört zu einem früheren Scan. Seine Angaben stehen im Bericht dieses Scans.", ToastArt.Info);
        return false;
    }

    private void EngineGeaendert(object? sender, PropertyChangedEventArgs e)
    {
        if (e.PropertyName is nameof(EngineDienst.PruefHinweis))
        {
            HinweiseAktualisieren();
            EngineOrdnerOeffnenCommand.Aktualisieren();
        }
    }

    private void HinweiseAktualisieren()
    {
        var liste = new List<Hinweis>();
        if (!Kontext.Engine.Verfuegbar)
        {
            liste.Add(new Hinweis("Die Engine fehlt", Kontext.Engine.FehltText, Ton.Kritisch, Glyphen.KreisX));
        }
        else if (Kontext.Engine.PfadFehler is { } pfadFehler)
        {
            liste.Add(new Hinweis("Installationsordner zu tief", pfadFehler, Ton.Kritisch, Glyphen.KreisX));
        }
        if (Kontext.Engine.PruefHinweis is { } befund)
        {
            liste.Add(new Hinweis(befund.Titel, befund.Text, befund.IstFehler ? Ton.Kritisch : Ton.Hoch,
                befund.IstFehler ? Glyphen.KreisX : Glyphen.Warnung,
                befund.Ordner is null ? null : "Engine-Ordner öffnen", befund.Ordner is null ? null : EngineOrdnerOeffnenCommand));
        }
        if (Kontext.SicherheitsWarnung is { } warnung)
        {
            liste.Add(new Hinweis("Unsicherer Installationsort", warnung, Ton.Hoch, Glyphen.Warnung));
        }
        if (Kontext.Pfade.Warnung is { } ordnerWarnung)
        {
            liste.Add(new Hinweis("Logs und Einstellungen werden nicht gespeichert", ordnerWarnung, Ton.Hoch, Glyphen.Warnung));
        }
        var datenordner = Kontext.Engine.Datenordner;
        if (datenordner.Ersatz is { } ersatz)
        {
            liste.Add(new Hinweis("Datenordner blockiert",
                $"Ein Programm ohne Administratorrechte blockiert vermutlich den Datenordner {datenordner.Standard}. Die Engine nutzt deshalb "
                + $"den geschützten Ersatzordner {ersatz}, Berichte und Quarantäne liegen dort. Prüf, welches Programm den Ordner festhält.",
                Ton.Hoch, Glyphen.Warnung));
        }
        else if (datenordner.Aktuell is null && datenordner.Grund is { } grund
                 && !string.Equals(grund, DatenOrdnerStand.NochNichtGeprueft, StringComparison.Ordinal))
        {
            liste.Add(new Hinweis("Datenordner nicht geprüft", grund + " Gespeicherte Berichte liest die App deshalb nicht.",
                Ton.Hoch, Glyphen.Warnung));
        }
        if (Kontext.IstDemo)
        {
            liste.Add(new Hinweis("Demo-Daten",
                "Alle Ergebnisse stammen aus der MockEngine und sind nicht echt. Dieser PC wurde nicht geprüft.", Ton.Mittel, Glyphen.Info));
        }
        Hinweise.Clear();
        foreach (var h in liste)
        {
            Hinweise.Add(h);
        }
    }
}

public sealed class DevOverlayViewModel : ObservableObject
{
    private readonly AppKontext _kontext;
    private readonly DispatcherTimer _takt;
    private readonly Stopwatch _fenster = new();
    private bool _sichtbar;
    private int _frames;
    private TimeSpan _letzteRenderZeit;
    private string _text = string.Empty;

    public DevOverlayViewModel(AppKontext kontext, Dispatcher dispatcher)
    {
        _kontext = kontext;
        _takt = new DispatcherTimer(DispatcherPriority.Background, dispatcher) { Interval = TimeSpan.FromMilliseconds(500) };
        _takt.Tick += (_, _) => Aktualisieren();
    }

    public bool Sichtbar
    {
        get => _sichtbar;
        set
        {
            if (!Setzen(ref _sichtbar, value))
            {
                return;
            }
            if (value)
            {
                _frames = 0;
                _fenster.Restart();
                CompositionTarget.Rendering += BeimRendern;
                _takt.Start();
                Aktualisieren();
            }
            else
            {
                CompositionTarget.Rendering -= BeimRendern;
                _takt.Stop();
            }
        }
    }

    public string Text
    {
        get => _text;
        private set => Setzen(ref _text, value);
    }

    private void BeimRendern(object? sender, EventArgs e)
    {
        if (e is RenderingEventArgs r && r.RenderingTime != _letzteRenderZeit)
        {
            _letzteRenderZeit = r.RenderingTime;
            _frames++;
        }
    }

    private void Aktualisieren()
    {
        var sekunden = Math.Max(0.001, _fenster.Elapsed.TotalSeconds);
        var bilder = _frames / sekunden;
        _frames = 0;
        _fenster.Restart();
        var de = Format.De;
        var e = _kontext.Engine;
        var zeilen = new List<string>
        {
            $"Bilder je Sekunde  {bilder.ToString("0", de)}",
            $"Engine-Ereignisse  {e.EreignisseGesamt.ToString("N0", de)} in {e.StapelGesamt.ToString("N0", de)} Stapeln",
            $"Größter Stapel     {e.GroessterStapel.ToString("N0", de)}, {e.LaengsterStapelMs.ToString("0.0", de)} ms",
            $"Bindungsfehler     {BindungsFehlerListener.Anzahl.ToString(de)}",
            $"Speicher           {Format.Groesse(GC.GetTotalMemory(false))}, GC0 {GC.CollectionCount(0).ToString(de)}",
        };
        if (Startmessung.ErsterFrameMs is { } start)
        {
            zeilen.Add($"Start              {start.ToString("0", de)} ms bis zum ersten Bild");
        }
        Text = string.Join(Environment.NewLine, zeilen);
    }
}
