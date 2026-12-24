using Onidev.Shield.App.Controls;
using Onidev.Shield.App.Infrastruktur;
using Onidev.Shield.App.Mvvm;
using Onidev.Shield.Core.Engine;
using Onidev.Shield.Core.Modelle;

namespace Onidev.Shield.App.ViewModels;

public sealed class ModulZeileViewModel : ObservableObject
{
    private ModulStatus _status = ModulStatus.Wartet;
    private long? _dauerMs;
    private int? _anzahl;
    private string? _fortschrittText;
    private double _prozent;
    private bool _unbestimmt = true;
    private string? _fehler;

    public ModulZeileViewModel(string name, string anzeige)
    {
        Name = name;
        Anzeige = anzeige;
    }

    public string Name { get; }

    public string Anzeige { get; }

    public ModulStatus Status
    {
        get => _status;
        private set
        {
            if (Setzen(ref _status, value))
            {
                MeldenAlle(nameof(Laeuft), nameof(Wartet), nameof(IstFertig), nameof(StatusText), nameof(Glyph), nameof(Ton), nameof(ErgebnisText));
            }
        }
    }

    public bool Laeuft => _status == ModulStatus.Laeuft;

    public bool Wartet => _status == ModulStatus.Wartet;

    public bool IstFertig => _status is ModulStatus.Fertig or ModulStatus.Fehler;

    public string StatusText => _status switch
    {
        ModulStatus.Laeuft => "Läuft",
        ModulStatus.Fertig => "Fertig",
        ModulStatus.Fehler => "Fehler",
        _ => "Wartet",
    };

    public string Glyph => _status switch
    {
        ModulStatus.Fertig => Glyphen.Haken,
        ModulStatus.Fehler => Glyphen.KreisX,
        ModulStatus.Laeuft => Glyphen.Uhr,
        _ => Glyphen.Uhr,
    };

    public Ton Ton => _status switch
    {
        ModulStatus.Fertig => Ton.Ok,
        ModulStatus.Fehler => Ton.Kritisch,
        ModulStatus.Laeuft => Ton.Brand,
        _ => Ton.Neutral,
    };

    public string ErgebnisText => _status switch
    {
        ModulStatus.Fertig => Format.Anzahl(_anzahl ?? 0, "Fund", "Funde"),
        ModulStatus.Fehler => _fehler == "Abgebrochen" ? "Abgebrochen" : "Fehler",
        ModulStatus.Laeuft => _unbestimmt ? "Läuft" : _prozent.ToString("0", Format.De) + " %",
        _ => "Wartet",
    };

    public string DauerText => Format.Dauer(_dauerMs);

    public override string ToString() => Anzeige + ": " + ErgebnisText;

    public string? FortschrittText
    {
        get => _fortschrittText;
        private set => Setzen(ref _fortschrittText, value);
    }

    public double Prozent
    {
        get => _prozent;
        private set => Setzen(ref _prozent, value);
    }

    public bool Unbestimmt
    {
        get => _unbestimmt;
        private set => Setzen(ref _unbestimmt, value);
    }

    public string? Fehler
    {
        get => _fehler;
        private set => Setzen(ref _fehler, value);
    }

    public int? Anzahl => _anzahl;

    public void Uebernehmen(ModulEreignis e)
    {
        ArgumentNullException.ThrowIfNull(e);
        _dauerMs = e.DauerMs ?? _dauerMs;
        _anzahl = e.Anzahl ?? _anzahl;
        if (e.Fehler is { Length: > 0 } f)
        {
            Fehler = f;
        }
        Status = e.Status;
        if (e.Status == ModulStatus.Fertig)
        {
            Prozent = 100;
            Unbestimmt = false;
            FortschrittText = null;
        }
        else if (e.Status == ModulStatus.Fehler)
        {
            FortschrittText = e.Fehler;
        }
        MeldenAlle(nameof(ErgebnisText), nameof(DauerText), nameof(Anzahl));
    }

    public void Uebernehmen(FortschrittEreignis e)
    {
        ArgumentNullException.ThrowIfNull(e);
        if (_status == ModulStatus.Wartet)
        {
            Status = ModulStatus.Laeuft;
        }
        FortschrittText = e.Text;
        if (e.Prozent is { } p && !double.IsNaN(p))
        {
            Prozent = Math.Clamp(p, 0, 100);
            Unbestimmt = false;
        }
        else
        {
            Unbestimmt = true;
        }
        Melden(nameof(ErgebnisText));
    }

    public void AlsFertigSetzen(int anzahl)
    {
        _anzahl = anzahl;
        Prozent = 100;
        Unbestimmt = false;
        FortschrittText = null;
        Status = ModulStatus.Fertig;
        MeldenAlle(nameof(ErgebnisText), nameof(Anzahl));
    }

    public void Abbrechen()
    {
        if (_status is ModulStatus.Laeuft or ModulStatus.Wartet)
        {
            FortschrittText = null;
            Fehler = "Abgebrochen";
            Status = ModulStatus.Fehler;
            Melden(nameof(ErgebnisText));
        }
    }
}
