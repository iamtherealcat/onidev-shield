using System.Collections.ObjectModel;
using System.IO;
using System.Windows;
using Microsoft.Win32;
using Onidev.Shield.App.Controls;
using Onidev.Shield.App.Infrastruktur;
using Onidev.Shield.App.Mvvm;
using Onidev.Shield.App.Services;
using Onidev.Shield.Core.Engine;

namespace Onidev.Shield.App.ViewModels;

public sealed record ZeitraumOption(int Tage, string Text)
{
    public override string ToString() => Text;
}

public sealed class ProjektOrdnerViewModel(string pfad)
{
    public string Pfad { get; } = pfad;

    public override string ToString() => Pfad;
}

public sealed class EinstellungenViewModel : SeiteViewModel
{
    public const string Produkt = "ONIDEV Shield";
    public const string Autor = "Oni";
    public const string GithubName = "iamtherealcat";
    public const string GithubUrl = "https://github.com/iamtherealcat";
    public const string Mail = "iamtherealcat@web.de";

    public const string Hell = "Hell";
    public const string Dunkel = "Dunkel";
    public const string WieWindows = "Wie Windows";

    private static readonly ZeitraumOption[] StandardZeitraeume =
    [
        new(7, "Letzte 7 Tage"),
        new(14, "Letzte 14 Tage"),
        new(30, "Letzte 30 Tage"),
        new(90, "Letzte 90 Tage"),
        new(365, "Letztes Jahr"),
    ];

    private (string Engine, string Daten, string Logs)? _beispielPfade;

    public EinstellungenViewModel(AppKontext kontext, Action schluesselVerwalten)
        : base(kontext, "Einstellungen", Glyphen.Einstellungen, "Darstellung, Scan, Claude und Angaben zur App.", "6")
    {
        ArgumentNullException.ThrowIfNull(schluesselVerwalten);
        SchluesselVerwaltenCommand = new RelayCommand(schluesselVerwalten);
        HinzufuegenCommand = new RelayCommand(OrdnerWaehlen);
        EntfernenCommand = new RelayCommand(p =>
        {
            if (p is ProjektOrdnerViewModel o)
            {
                ProjektOrdner.Remove(o);
                OrdnerSpeichern();
            }
        });
        DatenOrdnerCommand = new RelayCommand(() => Kontext.SystemZugriff.OrdnerOeffnen(Kontext.Engine.Datenordner.Aktuell ?? Kontext.Pfade.DatenOrdner));
        LogsCommand = new RelayCommand(() => Kontext.SystemZugriff.OrdnerOeffnen(Kontext.Pfade.LogsOrdner));
        EnginePfadKopierenCommand = new RelayCommand(() => Kontext.SystemZugriff.Kopieren(EnginePfad, "Der Pfad der Engine"));
        GithubCommand = new RelayCommand(() => Kontext.SystemZugriff.LinkOeffnen(GithubUrl));
        MailCommand = new RelayCommand(() => Kontext.SystemZugriff.LinkOeffnen("mailto:" + Mail));

        Kontext.Einstellungen.Geladen += (_, _) => OrdnerLaden();
        Kontext.Einstellungen.Geaendert += (_, _) => Melden(nameof(Zeitraum));
        Kontext.Darstellung.Geaendert += (_, _) => Melden(nameof(Darstellung));
        Kontext.Engine.PropertyChanged += (_, e) =>
        {
            if (e.PropertyName is nameof(EngineDienst.EngineVersion))
            {
                Melden(nameof(EngineText));
            }
        };
        Kontext.Engine.DatenordnerGeaendert += (_, _) => Melden(nameof(DatenOrdner));
        OrdnerLaden();
    }

    public IReadOnlyList<string> Darstellungen { get; } = [Hell, Dunkel, WieWindows];

    public string Darstellung
    {
        get => Kontext.GuiEinstellungen.Aktuell.Darstellung switch
        {
            Services.Darstellung.Hell => Hell,
            Services.Darstellung.Dunkel => Dunkel,
            _ => WieWindows,
        };
        set
        {
            var neu = value switch
            {
                Hell => Services.Darstellung.Hell,
                Dunkel => Services.Darstellung.Dunkel,
                WieWindows => Services.Darstellung.System,
                _ => (Services.Darstellung?)null,
            };
            if (neu is not { } wahl || wahl == Kontext.GuiEinstellungen.Aktuell.Darstellung)
            {
                return;
            }
            Kontext.GuiEinstellungen.Aendern(g => g.Darstellung = wahl);
            Kontext.Darstellung.Anwenden(wahl);
            Melden();
        }
    }

    public IReadOnlyList<ZeitraumOption> Zeitraeume
    {
        get
        {
            var tage = Kontext.Einstellungen.Aktuell.ScanTage;
            return StandardZeitraeume.Any(z => z.Tage == tage)
                ? StandardZeitraeume
                : [.. StandardZeitraeume, new ZeitraumOption(tage, tage == 1 ? "Letzter Tag" : $"Letzte {tage.ToString(Format.De)} Tage")];
        }
    }

    public ZeitraumOption? Zeitraum
    {
        get
        {
            var tage = Kontext.Einstellungen.Aktuell.ScanTage;
            return Zeitraeume.FirstOrDefault(z => z.Tage == tage);
        }
        set
        {
            if (value is not null && value.Tage != Kontext.Einstellungen.Aktuell.ScanTage)
            {
                Kontext.Einstellungen.Aendern(e => e.ScanTage = value.Tage);
            }
        }
    }

    public ObservableCollection<ProjektOrdnerViewModel> ProjektOrdner { get; } = [];

    public bool HatProjektOrdner => ProjektOrdner.Count > 0;

    public string ProjektOrdnerText => ProjektOrdner.Count == 0
        ? "Keine eigenen Ordner. Der Scan prüft dann die Standard-Projektordner der Engine."
        : "Der Scan prüft diese Ordner, wenn auf der Seite Scan „Projektordner einbeziehen“ eingeschaltet ist.";

    public RelayCommand HinzufuegenCommand { get; }

    public RelayCommand EntfernenCommand { get; }

    public string EngineText => !Kontext.Engine.Verfuegbar ? "Fehlt"
        : Kontext.Engine.IstDemo ? "MockEngine mit Demo-Daten"
        : Kontext.Engine.EngineVersion is { Length: > 0 } v ? "Wächter, Version " + v
        : "Wächter, Version noch unbekannt";

    public string EnginePfad => _beispielPfade?.Engine ?? Kontext.Engine.Fundort.SkriptPfad ?? Kontext.Engine.Fundort.ErwarteterPfad;

    public string DatenOrdner => _beispielPfade?.Daten ?? Kontext.Engine.Datenordner.Aktuell ?? Kontext.Pfade.DatenOrdner;

    public string LogsOrdner => _beispielPfade?.Logs ?? Kontext.Pfade.LogsOrdner;

    internal void BeispielPfadeSetzen(string engine, string daten, string logs)
    {
        _beispielPfade = (engine, daten, logs);
        MeldenAlle(nameof(EnginePfad), nameof(DatenOrdner), nameof(LogsOrdner));
    }

    public RelayCommand DatenOrdnerCommand { get; }

    public RelayCommand LogsCommand { get; }

    public RelayCommand EnginePfadKopierenCommand { get; }

    public string ClaudeText =>
        "Claude fragen nutzt deinen eigenen Schlüssel von Anthropic. Er wird verschlüsselt nur für dein Windows-Konto gespeichert.";

    public RelayCommand SchluesselVerwaltenCommand { get; }

    public string ProduktZeile => $"{Produkt}, Version {Kontext.Version}";

    public string AutorZeile => "Entwickelt von " + Autor;

    public string GithubText => GithubName;

    public string MailText => Mail;

    public RelayCommand GithubCommand { get; }

    public RelayCommand MailCommand { get; }

    protected override Task BeimErneutAnzeigenAsync()
    {
        MeldenAlle(nameof(Darstellung), nameof(Zeitraeume), nameof(Zeitraum), nameof(EngineText));
        return Task.CompletedTask;
    }

    private void OrdnerLaden()
    {
        ProjektOrdner.Clear();
        foreach (var p in Kontext.Einstellungen.Aktuell.ProjektOrdner)
        {
            ProjektOrdner.Add(new ProjektOrdnerViewModel(p));
        }
        MeldenAlle(nameof(HatProjektOrdner), nameof(ProjektOrdnerText), nameof(Zeitraeume), nameof(Zeitraum));
    }

    private void OrdnerSpeichern()
    {
        var liste = ProjektOrdner.Select(o => o.Pfad).ToList();
        Kontext.Einstellungen.Aendern(e => e.ProjektOrdner = liste);
        MeldenAlle(nameof(HatProjektOrdner), nameof(ProjektOrdnerText));
    }

    private void OrdnerWaehlen()
    {
        if (Kontext.SystemZugriff.Gesperrt)
        {
            Kontext.Log.Info("Entwicklungslauf: Ordnerauswahl gesperrt.");
            return;
        }
        var dialog = new OpenFolderDialog { Title = "Projektordner für den Scan wählen", Multiselect = true };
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
            var pfad = EngineArgumente.PfadNormalisieren(roh);
            if (!ProjektOrdner.Any(o => string.Equals(o.Pfad, pfad, StringComparison.OrdinalIgnoreCase)))
            {
                ProjektOrdner.Add(new ProjektOrdnerViewModel(pfad));
            }
        }
        OrdnerSpeichern();
        if (abgelehnt.Count > 0)
        {
            Kontext.Toasts.Zeigen("Ordner nicht übernommen", string.Join(" ", abgelehnt.Distinct()), ToastArt.Warnung);
        }
    }
}
