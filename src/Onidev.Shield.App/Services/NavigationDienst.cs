using System.Collections.ObjectModel;
using Onidev.Shield.App.Mvvm;
using Onidev.Shield.App.ViewModels;

namespace Onidev.Shield.App.Services;

public sealed class NavigationDienst : ObservableObject
{
    private SeiteViewModel? _aktuell;

    public ObservableCollection<SeiteViewModel> Seiten { get; } = [];

    public SeiteViewModel? Aktuell
    {
        get => _aktuell;
        private set => Setzen(ref _aktuell, value);
    }

    public event EventHandler<SeiteViewModel>? Gewechselt;

    public void Zeigen(SeiteViewModel seite)
    {
        ArgumentNullException.ThrowIfNull(seite);
        if (ReferenceEquals(_aktuell, seite))
        {
            return;
        }
        var alt = _aktuell;
        Aktuell = seite;
        if (alt is not null)
        {
            alt.IstAktiv = false;
        }
        seite.IstAktiv = true;
        Gewechselt?.Invoke(this, seite);
    }

    public T Zeigen<T>() where T : SeiteViewModel
    {
        var seite = Seiten.OfType<T>().First();
        Zeigen(seite);
        return seite;
    }
}
