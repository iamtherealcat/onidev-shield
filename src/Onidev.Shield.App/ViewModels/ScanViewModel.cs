using System.ComponentModel;
using System.Windows.Threading;
using Onidev.Shield.App.Controls;
using Onidev.Shield.App.Infrastruktur;
using Onidev.Shield.App.Mvvm;
using Onidev.Shield.App.Services;
using Onidev.Shield.Core.Engine;

namespace Onidev.Shield.App.ViewModels;

public sealed class ScanViewModel : SeiteViewModel
{
    public const string Vollscan = "Vollscan";
    public const string Schnellscan = "Schnellscan";

    private static readonly string[] ModuleMitProjekten = ["Persistenz", "System", "Projekte"];
    private static readonly string[] ModuleOhneProjekte = ["Persistenz", "System"];

    public ScanViewModel(AppKontext kontext, FundAktionsAblauf ablauf, Dispatcher dispatcher)
        : base(kontext, "Scan", Glyphen.Scan, "Prüft Autostarts, Systemeinstellungen und Projektordner auf versteckte Schadprogramme.", "2")
    {
        Sitzung = new ScanSitzung(kontext, ablauf, dispatcher, "Noch keine Funde. Starte einen Scan.", FundFilter.NachSchwere(), komplett: false);
        Sitzung.PropertyChanged += SitzungGeaendert;
        StartCommand = new AsyncRelayCommand(StartenAsync, () => KannStarten);
        Kontext.Engine.PropertyChanged += (_, e) =>
        {
            if (e.PropertyName is nameof(EngineDienst.ScanLaeuft) or nameof(EngineDienst.Zustand))
            {
                StartCommand.Aktualisieren();
                Melden(nameof(KannStarten));
            }
        };
        Kontext.Einstellungen.Geaendert += (_, _) => MeldenAlle(nameof(Scanart), nameof(ProjekteEinbeziehen), nameof(ProjekteText));
    }

    public ScanSitzung Sitzung { get; }

    public IReadOnlyList<string> Scanarten { get; } = [Vollscan, Schnellscan];

    public AsyncRelayCommand StartCommand { get; }

    public bool KannStarten => Kontext.Engine.Verfuegbar && !Kontext.Engine.ScanLaeuft;

    public string StartText => Sitzung.HatLauf ? "Neuen Scan starten" : "Scan starten";

    public string Kopfzeile => Sitzung.Zusammenfassung ?? Untertitel;

    public string Scanart
    {
        get => Kontext.Einstellungen.Aktuell.ScanSchnell ? Schnellscan : Vollscan;
        set
        {
            var schnell = value == Schnellscan;
            if (value is not null && schnell != Kontext.Einstellungen.Aktuell.ScanSchnell)
            {
                Kontext.Einstellungen.Aendern(e => e.ScanSchnell = schnell);
            }
        }
    }

    public bool ProjekteEinbeziehen
    {
        get => Kontext.Einstellungen.Aktuell.ScanProjekteEinbeziehen;
        set
        {
            if (value != Kontext.Einstellungen.Aktuell.ScanProjekteEinbeziehen)
            {
                Kontext.Einstellungen.Aendern(e => e.ScanProjekteEinbeziehen = value);
            }
        }
    }

    public string ProjekteText
    {
        get
        {
            var n = Kontext.Einstellungen.Aktuell.ProjektOrdner.Count;
            return n == 0 ? "(Standardordner)" : "(" + Format.Anzahl(n, "Ordner", "Ordner") + ")";
        }
    }

    public async Task StartenAsync()
    {
        var e = Kontext.Einstellungen.Aktuell;
        var art = e.ScanSchnell ? Schnellscan : Vollscan;
        EngineAuftrag auftrag;
        string[] module;
        string? auswahlHinweis = null;
        if (e.ScanProjekteEinbeziehen)
        {
            var pfade = e.ProjektOrdner.ToArray();
            if (pfade.Length > 0)
            {
                var auswahl = await Task.Run(() => EngineArgumente.PfadeAuswaehlen(pfade));
                if (auswahl.KeinerVerwendbar)
                {
                    var grund = auswahl.Meldung ?? "Keiner der Projektordner lässt sich prüfen, der Scan startet deshalb nicht.";
                    Kontext.Log.Warnung(art + " nicht gestartet: " + grund);
                    Sitzung.StartVerweigert(grund + " Die Projektordner legst du in den Einstellungen fest. Oder schalte „Projektordner einbeziehen“ aus.");
                    Kontext.Toasts.Zeigen("Scan nicht gestartet",
                        "Keiner der Projektordner lässt sich prüfen. Was zu tun ist, steht auf der Seite Scan.", ToastArt.Warnung);
                    return;
                }
                pfade = [.. auswahl.Verwendbar];
                auswahlHinweis = auswahl.Meldung;
            }
            auftrag = EngineAuftrag.Scan(tage: e.ScanTage, schnell: e.ScanSchnell, projektPfade: pfade.Length > 0 ? pfade : null);
            module = ModuleMitProjekten;
        }
        else
        {
            auftrag = EngineAuftrag.ScanOhneProjekte(tage: e.ScanTage, schnell: e.ScanSchnell);
            module = ModuleOhneProjekte;
        }
        await Sitzung.AusfuehrenAsync(auftrag, art, $"Scan gestartet: {art}, {module.Length} Bereiche", module, auswahlHinweis);
    }

    protected override Task BeimErneutAnzeigenAsync()
    {
        Melden(nameof(ProjekteText));
        return Task.CompletedTask;
    }

    private void SitzungGeaendert(object? sender, PropertyChangedEventArgs e)
    {
        switch (e.PropertyName)
        {
            case nameof(ScanSitzung.Laeuft):
                StartCommand.Aktualisieren();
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
