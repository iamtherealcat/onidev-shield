using System.Windows;
using System.Windows.Controls;

namespace Onidev.Shield.App.Controls;

public sealed class Seitenkopf : ContentControl
{
    public static readonly DependencyProperty TitelProperty = DependencyProperty.Register(
        nameof(Titel), typeof(string), typeof(Seitenkopf), new FrameworkPropertyMetadata(string.Empty));

    public static readonly DependencyProperty UntertitelProperty = DependencyProperty.Register(
        nameof(Untertitel), typeof(string), typeof(Seitenkopf), new FrameworkPropertyMetadata(string.Empty));

    static Seitenkopf()
    {
        FocusableProperty.OverrideMetadata(typeof(Seitenkopf), new FrameworkPropertyMetadata(false));
        IsTabStopProperty.OverrideMetadata(typeof(Seitenkopf), new FrameworkPropertyMetadata(false));
    }

    public string Titel
    {
        get => (string)GetValue(TitelProperty);
        set => SetValue(TitelProperty, value);
    }

    public string Untertitel
    {
        get => (string)GetValue(UntertitelProperty);
        set => SetValue(UntertitelProperty, value);
    }
}
