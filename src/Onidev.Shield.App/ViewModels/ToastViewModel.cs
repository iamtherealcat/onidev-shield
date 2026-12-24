using System.Windows.Threading;
using Onidev.Shield.App.Controls;
using Onidev.Shield.App.Mvvm;

namespace Onidev.Shield.App.ViewModels;

public enum ToastArt
{
    Erfolg,
    Info,
    Warnung,
    Fehler,
}

public sealed class ToastViewModel : ObservableObject
{
    private bool _schliesst;

    public ToastViewModel(string titel, string text, ToastArt art)
    {
        Titel = titel;
        Text = text;
        Art = art;
    }

    public string Titel { get; }

    public string Text { get; }

    public ToastArt Art { get; }

    public bool HatText => !string.IsNullOrWhiteSpace(Text);

    public string Glyph => Art switch
    {
        ToastArt.Erfolg => Glyphen.KreisHaken,
        ToastArt.Warnung => Glyphen.Warnung,
        ToastArt.Fehler => Glyphen.KreisX,
        _ => Glyphen.Info,
    };

    public Ton Ton => Art switch
    {
        ToastArt.Erfolg => Ton.Ok,
        ToastArt.Warnung => Ton.Hoch,
        ToastArt.Fehler => Ton.Kritisch,
        _ => Ton.Niedrig,
    };

    public bool Schliesst
    {
        get => _schliesst;
        set => Setzen(ref _schliesst, value);
    }

    public RelayCommand? SchliessenCommand { get; internal set; }

    internal DispatcherTimer? Takt { get; set; }

    public override string ToString() => HatText ? Titel + ". " + Text : Titel;
}
