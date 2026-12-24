using System.Collections;
using System.Windows.Data;
using System.Windows.Input;
using System.Windows.Threading;
using Onidev.Shield.App.Infrastruktur;
using Onidev.Shield.App.Mvvm;
using Onidev.Shield.App.Services;
using Onidev.Shield.Core.Modelle;

namespace Onidev.Shield.App.ViewModels;

public sealed class FilterChip : ObservableObject
{
    private int _anzahl;

    public FilterChip(string text, Func<FundViewModel, bool>? passt)
    {
        Text = text;
        Passt = passt;
    }

    public string Text { get; }

    public Func<FundViewModel, bool>? Passt { get; }

    public int Anzahl
    {
        get => _anzahl;
        set
        {
            if (Setzen(ref _anzahl, value))
            {
                Melden(nameof(Beschriftung));
            }
        }
    }

    public string Beschriftung => Text + " " + _anzahl.ToString("N0", Format.De);

    public override string ToString() => Beschriftung;
}

public static class FundFilter
{
    public static IReadOnlyList<FilterChip> NachSchwere() =>
    [
        new("Alle", null),
        new("Kritisch", f => f.Schwere == Schweregrad.Kritisch),
        new("Hoch", f => f.Schwere == Schweregrad.Hoch),
        new("Mittel", f => f.Schwere == Schweregrad.Mittel),
        new("Niedrig", f => f.Schwere == Schweregrad.Niedrig),
        new("Info", f => f.Schwere == Schweregrad.Info),
    ];

    public static IReadOnlyList<FilterChip> KomplettScan() =>
    [
        new("Alle", null),
        new("Bibliotheken", f => !f.IstDefenderTreffer && IstModul(f, "Bibliotheken")),
        new("Projektdateien", f => !f.IstDefenderTreffer && IstModul(f, "Projekte")),
        new("Defender", f => f.IstDefenderTreffer),
    ];

    private static bool IstModul(FundViewModel f, string modul) => string.Equals(f.Modul?.Trim(), modul, StringComparison.OrdinalIgnoreCase);
}

public sealed class FundListeViewModel : ObservableObject
{
    private readonly SammelListe<FundViewModel> _alle = new() { EinzelnBis = 24 };
    private readonly HashSet<string> _ids = new(StringComparer.Ordinal);
    private readonly SystemDienst _system;
    private readonly DispatcherTimer _suchTakt;
    private readonly int[] _schwereAnzahl = new int[5];
    private readonly Func<string?, string> _modulAnzeige;
    private string _suchtext = string.Empty;
    private string _suchBegriff = string.Empty;
    private FundViewModel? _ausgewaehlt;
    private FilterChip _aktiverFilter;
    private string _leerText;
    private int _sichtbar;

    public FundListeViewModel(FundAktionsAblauf ablauf, SystemDienst system, Dispatcher dispatcher, string leerText,
        IReadOnlyList<FilterChip> filter, Func<string?, string> modulAnzeige)
    {
        Ablauf = ablauf;
        _system = system;
        _leerText = leerText;
        _modulAnzeige = modulAnzeige;
        Filter = filter.Count > 0 ? filter : FundFilter.NachSchwere();
        _aktiverFilter = Filter[0];
        Ansicht = new ListCollectionView(_alle)
        {
            CustomSort = new Vergleicher(),
            Filter = Passt,
        };

        _suchTakt = new DispatcherTimer(DispatcherPriority.Background, dispatcher) { Interval = TimeSpan.FromMilliseconds(150) };
        _suchTakt.Tick += (_, _) =>
        {
            _suchTakt.Stop();
            var begriff = _suchtext.Trim().ToLower(Format.De);
            if (begriff != _suchBegriff)
            {
                _suchBegriff = begriff;
                Anwenden();
            }
        };

        AktionCommand = new AsyncRelayCommand(p => (p as FundViewModel ?? Ausgewaehlt) is { } f ? Ablauf.AusfuehrenAsync(f) : Task.CompletedTask)
        {
            ErlaubtParallel = true,
        };
        OrtKopierenCommand = new RelayCommand(p => _system.Kopieren((p as FundViewModel ?? Ausgewaehlt)?.Ort, "Der Ort"));
        WertKopierenCommand = new RelayCommand(p => _system.Kopieren((p as FundViewModel ?? Ausgewaehlt)?.Wert, "Der Wert"));
        IdKopierenCommand = new RelayCommand(p => _system.Kopieren((p as FundViewModel ?? Ausgewaehlt)?.Id, "Die Fund-Id"));
        Sha256KopierenCommand = new RelayCommand(p => _system.Kopieren((p as FundViewModel ?? Ausgewaehlt)?.Sha256, "Der SHA-256-Wert"));
        InExplorerZeigenCommand = new RelayCommand(p =>
        {
            if ((p as FundViewModel ?? Ausgewaehlt) is { DateiName: not null, Ort: { } ort })
            {
                _system.InExplorerZeigen(ort);
            }
        });
        FilterZuruecksetzenCommand = new RelayCommand(FilterZuruecksetzen);
    }

    public FundAktionsAblauf Ablauf { get; }

    public ListCollectionView Ansicht { get; }

    public IReadOnlyList<FundViewModel> Alle => _alle;

    public IReadOnlyList<FilterChip> Filter { get; }

    public FilterChip? AktiverFilter
    {
        get => _aktiverFilter;
        set
        {
            if (Setzen(ref _aktiverFilter, value ?? Filter[0]))
            {
                Melden(nameof(FilterAktiv));
                Anwenden();
            }
        }
    }

    public string Suchtext
    {
        get => _suchtext;
        set
        {
            if (Setzen(ref _suchtext, value ?? string.Empty))
            {
                Melden(nameof(FilterAktiv));
                _suchTakt.Stop();
                _suchTakt.Start();
            }
        }
    }

    public FundViewModel? Ausgewaehlt
    {
        get => _ausgewaehlt;
        set
        {
            if (Setzen(ref _ausgewaehlt, value))
            {
                Melden(nameof(HatAuswahl));
            }
        }
    }

    public bool HatAuswahl => _ausgewaehlt is not null;

    public int Anzahl => _alle.Count;

    public int Sichtbar => _sichtbar;

    public bool IstLeer => _alle.Count == 0;

    public bool KeineTreffer => _alle.Count > 0 && _sichtbar == 0;

    public string LeerText
    {
        get => _leerText;
        set => Setzen(ref _leerText, value);
    }

    public bool FilterAktiv => _aktiverFilter.Passt is not null || !string.IsNullOrWhiteSpace(_suchtext);

    public ICommand? BerichtOeffnenCommand { get; set; }

    public ICommand? ClaudeFragenCommand { get; set; }

    public AsyncRelayCommand AktionCommand { get; }

    public RelayCommand OrtKopierenCommand { get; }

    public RelayCommand WertKopierenCommand { get; }

    public RelayCommand IdKopierenCommand { get; }

    public RelayCommand Sha256KopierenCommand { get; }

    public RelayCommand InExplorerZeigenCommand { get; }

    public RelayCommand FilterZuruecksetzenCommand { get; }

    public event EventHandler? Geaendert;

    public SchwereZaehlung Zaehlung()
    {
        var z = new SchwereZaehlung();
        for (var i = 0; i < _schwereAnzahl.Length; i++)
        {
            z[(Schweregrad)i] = _schwereAnzahl[i];
        }
        return z;
    }

    public IReadOnlyList<FundViewModel> OffeneWichtige(int hoechstens)
    {
        var liste = _alle.Where(f => f.IstOffen && f.Schwere <= Schweregrad.Hoch).ToList();
        liste.Sort((a, b) => FundVergleicher.Instanz.Compare(a.Fund, b.Fund));
        return liste.Count > hoechstens ? liste.GetRange(0, hoechstens) : liste;
    }

    public void Hinzufuegen(IReadOnlyList<Fund> funde, string? berichtPfad, bool ausLaufendemScan)
    {
        ArgumentNullException.ThrowIfNull(funde);
        if (funde.Count == 0)
        {
            return;
        }
        var neu = new List<FundViewModel>(funde.Count);
        foreach (var f in funde)
        {
            if (f is null || !_ids.Add(f.Id.Length > 0 ? f.Id : "#" + _ids.Count.ToString(Format.De)))
            {
                continue;
            }
            var vm = new FundViewModel(f, berichtPfad, ausLaufendemScan, _modulAnzeige(f.Modul));
            neu.Add(vm);
            _schwereAnzahl[(int)f.Schwere]++;
            foreach (var chip in Filter)
            {
                if (chip.Passt is null || chip.Passt(vm))
                {
                    chip.Anzahl++;
                }
            }
        }
        if (neu.Count == 0)
        {
            return;
        }
        _alle.HinzufuegenAlle(neu);
        ZaehlerMelden();
        Geaendert?.Invoke(this, EventArgs.Empty);
    }

    public void Ersetzen(IReadOnlyList<Fund> funde, string? berichtPfad)
    {
        Leeren();
        Hinzufuegen(funde, berichtPfad, ausLaufendemScan: false);
    }

    public void Leeren()
    {
        Ausgewaehlt = null;
        _ids.Clear();
        Array.Clear(_schwereAnzahl);
        foreach (var chip in Filter)
        {
            chip.Anzahl = 0;
        }
        _alle.Leeren();
        ZaehlerMelden();
        Geaendert?.Invoke(this, EventArgs.Empty);
    }

    public void BerichtZuordnen(string? berichtJson)
    {
        foreach (var f in _alle)
        {
            f.BerichtPfad = berichtJson;
            f.AusLaufendemScan = false;
        }
    }

    public void ErstenAuswaehlen()
    {
        if (Ausgewaehlt is null && Ansicht.Count > 0)
        {
            Ausgewaehlt = Ansicht.GetItemAt(0) as FundViewModel;
        }
    }

    public bool Auswaehlen(Func<FundViewModel, bool> bedingung)
    {
        ArgumentNullException.ThrowIfNull(bedingung);
        foreach (var f in _alle)
        {
            if (bedingung(f))
            {
                if (!Passt(f))
                {
                    FilterZuruecksetzen();
                }
                Ausgewaehlt = f;
                return true;
            }
        }
        return false;
    }

    private void FilterZuruecksetzen()
    {
        _aktiverFilter = Filter[0];
        _suchtext = string.Empty;
        _suchBegriff = string.Empty;
        MeldenAlle(nameof(AktiverFilter), nameof(Suchtext), nameof(FilterAktiv));
        Anwenden();
    }

    private void Anwenden()
    {
        Ansicht.Refresh();
        ZaehlerMelden();
        if (_ausgewaehlt is not null && !Passt(_ausgewaehlt))
        {
            Ausgewaehlt = null;
        }
    }

    private void ZaehlerMelden()
    {
        _sichtbar = Ansicht.Count;
        MeldenAlle(nameof(Anzahl), nameof(Sichtbar), nameof(IstLeer), nameof(KeineTreffer));
    }

    private bool Passt(object element)
    {
        var f = (FundViewModel)element;
        if (_aktiverFilter.Passt is { } passt && !passt(f))
        {
            return false;
        }
        return _suchBegriff.Length == 0 || f.Suchtext.Contains(_suchBegriff, StringComparison.Ordinal);
    }

    private sealed class Vergleicher : IComparer
    {
        public int Compare(object? x, object? y) =>
            FundVergleicher.Instanz.Compare((x as FundViewModel)?.Fund, (y as FundViewModel)?.Fund);
    }
}
