using System.Collections.ObjectModel;
using System.Windows.Threading;
using Onidev.Shield.App.Mvvm;
using Onidev.Shield.App.ViewModels;
using Onidev.Shield.Core.Infrastruktur;

namespace Onidev.Shield.App.Services;

public sealed class ToastDienst
{
    private const int Maximum = 4;
    private readonly Dispatcher _dispatcher;
    private readonly GuiLog? _log;

    public ToastDienst(Dispatcher dispatcher, GuiLog? log)
    {
        _dispatcher = dispatcher;
        _log = log;
    }

    public ObservableCollection<ToastViewModel> Liste { get; } = [];

    public bool AutomatischSchliessen { get; set; } = true;

    public void Zeigen(string titel, string text, ToastArt art = ToastArt.Info, TimeSpan? dauer = null)
    {
        if (!_dispatcher.CheckAccess())
        {
            _dispatcher.InvokeAsync(() => Zeigen(titel, text, art, dauer));
            return;
        }
        _log?.Info($"Rückmeldung ({art}): {titel}. {text}");
        var toast = new ToastViewModel(titel, text, art);
        toast.SchliessenCommand = new RelayCommand(() => Schliessen(toast));
        Liste.Add(toast);
        while (Liste.Count > Maximum)
        {
            Entfernen(Liste[0]);
        }
        if (AutomatischSchliessen)
        {
            var takt = new DispatcherTimer(DispatcherPriority.Background, _dispatcher)
            {
                Interval = dauer ?? (art is ToastArt.Fehler or ToastArt.Warnung ? TimeSpan.FromSeconds(9) : TimeSpan.FromSeconds(5.5)),
            };
            takt.Tick += (_, _) => Schliessen(toast);
            toast.Takt = takt;
            takt.Start();
        }
    }

    public void Schliessen(ToastViewModel toast)
    {
        ArgumentNullException.ThrowIfNull(toast);
        if (toast.Schliesst)
        {
            return;
        }
        toast.Takt?.Stop();
        toast.Schliesst = true;
        var weg = new DispatcherTimer(DispatcherPriority.Background, _dispatcher) { Interval = TimeSpan.FromMilliseconds(160) };
        weg.Tick += (_, _) =>
        {
            weg.Stop();
            Entfernen(toast);
        };
        weg.Start();
    }

    private void Entfernen(ToastViewModel toast)
    {
        toast.Takt?.Stop();
        toast.Takt = null;
        Liste.Remove(toast);
    }
}
