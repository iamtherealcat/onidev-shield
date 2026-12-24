using Onidev.Shield.App.Controls;
using Onidev.Shield.App.Mvvm;

namespace Onidev.Shield.App.ViewModels;

public enum DialogArt
{
    Frage,
    Warnung,
    Info,
    Fehler,
}

public sealed class DialogViewModel : ObservableObject
{
    private readonly TaskCompletionSource<bool> _ergebnis = new(TaskCreationOptions.RunContinuationsAsynchronously);
    private bool _geprueft;

    public DialogViewModel()
    {
        BestaetigenCommand = new RelayCommand(() => Schliessen(true), () => !PruefungNoetig || Geprueft);
        AbbrechenCommand = new RelayCommand(() => Schliessen(false));
    }

    public DialogArt Art { get; init; } = DialogArt.Frage;

    public string Titel { get; init; } = string.Empty;

    public string? Untertitel { get; init; }

    public string Text { get; init; } = string.Empty;

    public string OrtTitel { get; init; } = "Ort";

    public string? Ort { get; init; }

    public string VorschauTitel { get; init; } = "Vorschau";

    public string? Vorschau { get; init; }

    public string BestaetigenText { get; init; } = "Schließen";

    public string AbbrechenText { get; init; } = "Abbrechen";

    public bool NurOk { get; init; }

    public bool PruefungNoetig { get; init; }

    public string PruefungText { get; init; } = "Ich habe die Vorschau geprüft.";

    public bool Geprueft
    {
        get => _geprueft;
        set
        {
            if (Setzen(ref _geprueft, value))
            {
                BestaetigenCommand.Aktualisieren();
            }
        }
    }

    public string Glyph => Art switch
    {
        DialogArt.Warnung => Glyphen.Warnung,
        DialogArt.Fehler => Glyphen.KreisX,
        DialogArt.Info => Glyphen.Info,
        _ => Glyphen.Unbekannt,
    };

    public Ton Ton => Art switch
    {
        DialogArt.Warnung => Ton.Hoch,
        DialogArt.Fehler => Ton.Kritisch,
        DialogArt.Info => Ton.Niedrig,
        _ => Ton.Brand,
    };

    public bool HatOrt => !string.IsNullOrWhiteSpace(Ort);

    public bool HatVorschau => Vorschau is not null;

    public bool HatUntertitel => !string.IsNullOrWhiteSpace(Untertitel);

    public bool ZeigtAbbrechen => !NurOk;

    public RelayCommand BestaetigenCommand { get; }

    public RelayCommand AbbrechenCommand { get; }

    public Task<bool> Ergebnis => _ergebnis.Task;

    public bool IstGeschlossen => _ergebnis.Task.IsCompleted;

    public void Schliessen(bool bestaetigt) => _ergebnis.TrySetResult(bestaetigt);
}
