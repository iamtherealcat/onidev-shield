using System.Windows;
using System.Windows.Input;
using Onidev.Shield.App.Mvvm;
using Onidev.Shield.App.ViewModels;

namespace Onidev.Shield.App.Services;

public sealed class DialogDienst : ObservableObject
{
    private readonly SemaphoreSlim _warteschlange = new(1, 1);
    private DialogViewModel? _aktuell;

    public DialogViewModel? Aktuell
    {
        get => _aktuell;
        private set
        {
            if (Setzen(ref _aktuell, value))
            {
                Melden(nameof(Offen));
            }
        }
    }

    public bool Offen => _aktuell is not null;

    public event EventHandler<DialogViewModel>? Geoeffnet;

    public async Task<bool> ZeigenAsync(DialogViewModel dialog)
    {
        ArgumentNullException.ThrowIfNull(dialog);
        await _warteschlange.WaitAsync();
        var vorherFokus = Keyboard.FocusedElement;
        try
        {
            Aktuell = dialog;
            Geoeffnet?.Invoke(this, dialog);
            return await dialog.Ergebnis;
        }
        finally
        {
            Aktuell = null;
            if (vorherFokus is UIElement { IsVisible: true } element)
            {
                element.Focus();
            }
            _warteschlange.Release();
        }
    }

    public Task<bool> BestaetigenAsync(string titel, string text, string bestaetigen, DialogArt art = DialogArt.Frage) =>
        ZeigenAsync(new DialogViewModel { Titel = titel, Text = text, BestaetigenText = bestaetigen, Art = art });

    public Task MeldenAsync(string titel, string text, DialogArt art = DialogArt.Info, string? details = null) =>
        ZeigenAsync(new DialogViewModel
        {
            Titel = titel,
            Text = text,
            Art = art,
            NurOk = true,
            BestaetigenText = "Schließen",
            Vorschau = details,
            VorschauTitel = "Details",
        });

    public void AktuellenSchliessen(bool bestaetigt = false) => _aktuell?.Schliessen(bestaetigt);
}
