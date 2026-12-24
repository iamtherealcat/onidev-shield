using System.Collections.ObjectModel;
using System.ComponentModel;
using System.IO;
using System.Windows;
using System.Windows.Threading;
using Microsoft.Win32;
using Onidev.Shield.App.Controls;
using Onidev.Shield.App.Infrastruktur;
using Onidev.Shield.App.Mvvm;
using Onidev.Shield.App.Services;
using Onidev.Shield.Core.Engine;

namespace Onidev.Shield.App.ViewModels;

public sealed class WurzelViewModel : ObservableObject
{
    private readonly Action _geaendert;
    private bool _aktiv;

    public WurzelViewModel(string pfad, bool aktiv, Action geaendert)
    {
        Pfad = pfad;
        _aktiv = aktiv;
        _geaendert = geaendert;
        IstBibliothek = BibliotheksOrdner(pfad);
    }

    public string Pfad { get; }

    public bool Aktiv
    {
        get => _aktiv;
        set
        {
            if (Setzen(ref _aktiv, value))
            {
                _geaendert();
            }
        }
    }

    public bool IstBibliothek { get; }

    public string ArtText => IstBibliothek ? "Bibliotheken" : "Projekte und Bibliotheken";

    public override string ToString() => Pfad;

    private static bool BibliotheksOrdner(string pfad)
    {
        var p = pfad.Replace('/', '\\');
        return p.Contains(@"\.nuget\packages", StringComparison.OrdinalIgnoreCase)
               || p.Contains(@"\.vscode\extensions", StringComparison.OrdinalIgnoreCase)
               || (p.Contains(@"\Microsoft\VisualStudio\", StringComparison.OrdinalIgnoreCase)
                   && p.Contains(@"\Extensions", StringComparison.OrdinalIgnoreCase));
    }
}

public sealed class KomplettScanViewModel : SeiteViewModel
{
    private static readonly string[] Module = ["Projekte", "Bibliotheken"];

    private WurzelViewModel? _ausgewaehlt;
    private bool _ordnerGeladen;
    private bool _beispielOrdner;
    private Task? _ladeAufgabe;

    public KomplettScanViewModel(AppKontext kontext, FundAktionsAblauf ablauf, Dispatcher dispatcher)
        : base(kontext, "Complete Scan", Glyphen.KomplettScan,
            "Prüft Visual-Studio-Projekte, Bibliotheken (DLL, LIB, NuGet) und Erweiterungen auf versteckten Schadcode.", "3")
    {
        Sitzung = new ScanSitzung(kontext, ablauf, dispatcher, "Noch keine Funde. Wähl die Ordner und starte den Complete Scan.",
            FundFilter.KomplettScan(), komplett: true);
        Sitzung.PropertyChanged += SitzungGeaendert;
        HinzufuegenCommand = new RelayCommand(OrdnerWaehlen, () => !Sitzung.Laeuft);
        EntfernenCommand = new RelayCommand(p =>
        {
            if ((p as WurzelViewModel ?? Ausgewaehlt) is { } w)
            {
                var index = Ordner.IndexOf(w);
                Ordner.Remove(w);
                Ausgewaehlt = Ordner.Count == 0 ? null : Ordner[Math.Clamp(index, 0, Ordner.Count - 1)];
                Speichern();
            }
        }, p => !Sitzung.Laeuft && (p as WurzelViewModel ?? Ausgewaehlt) is not null);
        StandardCommand = new AsyncRelayCommand(StandardWiederherstellenAsync, () => !Sitzung.Laeuft);
        StartCommand = new AsyncRelayCommand(StartenAsync, () => KannStarten);
        Kontext.Engine.PropertyChanged += (_, e) =>
        {
            if (e.PropertyName is nameof(EngineDienst.ScanLaeuft) or nameof(EngineDienst.Zustand))
            {
                BefehleAktualisieren();
            }
        };
    }

    public ScanSitzung Sitzung { get; }

    public ObservableCollection<WurzelViewModel> Ordner { get; } = [];

    public WurzelViewModel? Ausgewaehlt
    {
        get => _ausgewaehlt;
        set
        {
            if (Setzen(ref _ausgewaehlt, value))
            {
                EntfernenCommand.Aktualisieren();
            }
        }
    }

    public RelayCommand HinzufuegenCommand { get; }

    public RelayCommand EntfernenCommand { get; }

    public AsyncRelayCommand StandardCommand { get; }

    public AsyncRelayCommand StartCommand { get; }

    public bool MitDefender
    {
        get => Kontext.GuiEinstellungen.Aktuell.KomplettScanMitDefender;
        set
        {
            if (value != MitDefender)
            {
                Kontext.GuiEinstellungen.Aendern(g => g.KomplettScanMitDefender = value);
                Melden();
            }
        }
    }

    public int AktiveOrdner => Ordner.Count(o => o.Aktiv);

    public bool KannStarten => Kontext.Engine.Verfuegbar && !Kontext.Engine.ScanLaeuft && AktiveOrdner > 0;

    public bool IstLeer => _ordnerGeladen && Ordner.Count == 0;

    public string OrdnerText
    {
        get
        {
            if (!_ordnerGeladen)
            {
                return "Ordner werden gesucht.";
            }
            if (Ordner.Count == 0)
            {
                return "Keine Ordner. Füg einen Ordner hinzu oder stell die Standardordner wieder her.";
            }
            var aktiv = AktiveOrdner;
            return aktiv == Ordner.Count
                ? (Ordner.Count == 1 ? "Der Ordner wird geprüft." : $"Alle {Ordner.Count.ToString(Format.De)} Ordner werden geprüft.")
                : $"{aktiv.ToString(Format.De)} von {Format.Anzahl(Ordner.Count, "Ordner", "Ordnern")} {(aktiv == 1 ? "wird" : "werden")} geprüft.";
        }
    }

    public string Kopfzeile => Sitzung.Zusammenfassung ?? Untertitel;

    public string StartText => Sitzung.HatLauf ? "Complete Scan erneut starten" : "Complete Scan starten";

    public async Task StartenAsync()
    {
        await OrdnerLadenAsync();
        var gewaehlt = Ordner.Where(o => o.Aktiv).Select(o => o.Pfad).ToArray();
        var nurVorhandene = !_beispielOrdner;
        var auswahl = await Task.Run(() => EngineArgumente.PfadeAuswaehlen(gewaehlt, nurVorhandene));
        if (auswahl.KeinerVerwendbar)
        {
            var grund = auswahl.Meldung ?? "Keiner der ausgewählten Ordner lässt sich prüfen, der Scan startet deshalb nicht.";
            Kontext.Log.Warnung("Complete Scan nicht gestartet: " + grund);
            Sitzung.StartVerweigert(grund);
            Kontext.Toasts.Zeigen("Complete Scan nicht gestartet",
                "Keiner der ausgewählten Ordner lässt sich prüfen. Was zu tun ist, steht auf der Seite Complete Scan.", ToastArt.Warnung);
            return;
        }
        var wurzeln = auswahl.Verwendbar;
        var mitDefender = MitDefender;
        var auftrag = EngineAuftrag.KomplettScan(wurzeln, mitDefender);
        var start = $"Complete Scan gestartet: {Format.Anzahl(wurzeln.Count, "Ordner", "Ordner")}"
                    + (mitDefender ? ", zusätzlich mit Windows Defender" : string.Empty);
        await Sitzung.AusfuehrenAsync(auftrag, "Complete Scan", start, Module, auswahl.Meldung);
    }

    internal void DemoOrdnerSetzen(IEnumerable<(string Pfad, bool Aktiv)> ordner, bool beispielPfade = true)
    {
        Ordner.Clear();
        foreach (var (pfad, aktiv) in ordner)
        {
            Ordner.Add(new WurzelViewModel(pfad, aktiv, AuswahlGeaendert));
        }
        _ordnerGeladen = true;
        _ladeAufgabe = Task.CompletedTask;
        _beispielOrdner = beispielPfade && Kontext.IstDemo;
        ZaehlerMelden();
    }

    protected override Task BeimErstenAnzeigenAsync() => OrdnerLadenAsync();

    public Task OrdnerLadenAsync() => _ladeAufgabe ??= LadenAsync();

    private async Task LadenAsync()
    {
        var gespeichert = Kontext.GuiEinstellungen.Aktuell.KomplettScanOrdner;
        IReadOnlyList<(string Pfad, bool Aktiv)> liste = gespeichert is not null
            ? gespeichert.Select(e => (e.Pfad, e.Aktiv)).ToList()
            : (await Task.Run(() => KomplettScanWurzeln.Standard())).Select(p => (p, true)).ToList();
        Ordner.Clear();
        foreach (var (pfad, aktiv) in liste)
        {
            Ordner.Add(new WurzelViewModel(pfad, aktiv, AuswahlGeaendert));
        }
        _ordnerGeladen = true;
        _beispielOrdner = false;
        ZaehlerMelden();
    }

    private async Task StandardWiederherstellenAsync()
    {
        Kontext.GuiEinstellungen.Aendern(g => g.KomplettScanOrdner = null);
        _ladeAufgabe = null;
        _ordnerGeladen = false;
        ZaehlerMelden();
        await OrdnerLadenAsync();
        Kontext.Toasts.Zeigen("Standardordner wiederhergestellt",
            Ordner.Count == 0 ? "Auf diesem PC gibt es keinen der Standardordner." : OrdnerText, ToastArt.Info);
    }

    private void OrdnerWaehlen()
    {
        if (Kontext.SystemZugriff.Gesperrt)
        {
            Kontext.Log.Info("Entwicklungslauf: Ordnerauswahl gesperrt.");
            return;
        }
        var dialog = new OpenFolderDialog { Title = "Ordner für den Complete Scan wählen", Multiselect = true };
        if (dialog.ShowDialog(Application.Current?.MainWindow) != true)
        {
            return;
        }
        var abgelehnt = new List<string>();
        foreach (var roh in dialog.FolderNames)
        {
            if (string.IsNullOrWhiteSpace(roh))
            {
                continue;
            }
            if (EngineArgumente.PfadFehler(roh) is { } grund)
            {
                abgelehnt.Add(grund);
                continue;
            }
            var pfad = Path.TrimEndingDirectorySeparator(roh.Trim());
            if (!Ordner.Any(o => string.Equals(o.Pfad, pfad, StringComparison.OrdinalIgnoreCase)))
            {
                var neu = new WurzelViewModel(pfad, true, AuswahlGeaendert);
                Ordner.Add(neu);
                Ausgewaehlt = neu;
            }
        }
        _ordnerGeladen = true;
        Speichern();
        if (abgelehnt.Count > 0)
        {
            Kontext.Toasts.Zeigen("Ordner nicht übernommen", string.Join(" ", abgelehnt.Distinct()), ToastArt.Warnung);
        }
    }

    private void AuswahlGeaendert()
    {
        Speichern();
    }

    private void Speichern()
    {
        var liste = Ordner.Select(o => new WurzelEintrag { Pfad = o.Pfad, Aktiv = o.Aktiv }).ToList();
        Kontext.GuiEinstellungen.Aendern(g => g.KomplettScanOrdner = liste);
        ZaehlerMelden();
    }

    private void ZaehlerMelden()
    {
        MeldenAlle(nameof(AktiveOrdner), nameof(OrdnerText), nameof(IstLeer), nameof(KannStarten));
        BefehleAktualisieren();
    }

    private void BefehleAktualisieren()
    {
        Melden(nameof(KannStarten));
        StartCommand.Aktualisieren();
        HinzufuegenCommand.Aktualisieren();
        EntfernenCommand.Aktualisieren();
        StandardCommand.Aktualisieren();
    }

    private void SitzungGeaendert(object? sender, PropertyChangedEventArgs e)
    {
        switch (e.PropertyName)
        {
            case nameof(ScanSitzung.Laeuft):
                BefehleAktualisieren();
                break;
            case nameof(ScanSitzung.Zusammenfassung):
                Melden(nameof(Kopfzeile));
                break;
            case nameof(ScanSitzung.HatLauf):
                Melden(nameof(StartText));
                break;
        }
    }
}
