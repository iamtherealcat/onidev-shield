using Onidev.Shield.App.Mvvm;
using Onidev.Shield.App.Services;

namespace Onidev.Shield.App.ViewModels;

public abstract class SeiteViewModel : ObservableObject
{
    private bool _istAktiv;
    private bool _gezeigt;
    private object? _anzeige;

    protected SeiteViewModel(AppKontext kontext, string titel, string glyph, string untertitel, string taste)
    {
        Kontext = kontext;
        Titel = titel;
        Glyph = glyph;
        Untertitel = untertitel;
        Taste = taste;
    }

    protected AppKontext Kontext { get; }

    public string Titel { get; }

    public string Glyph { get; }

    public string Untertitel { get; }

    public string Taste { get; }

    public string Tooltip => $"{Titel} (Strg+{Taste})";

    public bool IstAktiv
    {
        get => _istAktiv;
        set
        {
            if (!Setzen(ref _istAktiv, value) || !value)
            {
                return;
            }
            Anzeige ??= this;
            if (!_gezeigt)
            {
                _gezeigt = true;
                _ = SicherAusfuehren(BeimErstenAnzeigenAsync);
            }
            else
            {
                _ = SicherAusfuehren(BeimErneutAnzeigenAsync);
            }
        }
    }

    public object? Anzeige
    {
        get => _anzeige;
        private set => Setzen(ref _anzeige, value);
    }

    protected virtual Task BeimErstenAnzeigenAsync() => Task.CompletedTask;

    protected virtual Task BeimErneutAnzeigenAsync() => Task.CompletedTask;

    internal void AnzeigeVorbereiten() => Anzeige ??= this;

    public override string ToString() => Titel;

    protected async Task SicherAusfuehren(Func<Task> aktion)
    {
        try
        {
            await aktion();
        }
        catch (OperationCanceledException)
        {
        }
        catch (Exception ex) when (AsyncRelayCommand.Fehlerbehandlung is not null && ex is not OutOfMemoryException)
        {
            AsyncRelayCommand.Fehlerbehandlung(ex);
        }
    }
}
