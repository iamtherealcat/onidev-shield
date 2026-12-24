using System.Windows;
using System.Windows.Media.Animation;

namespace Onidev.Shield.App.Controls;

public static class Einblenden
{
    private static readonly Duration Dauer = new(TimeSpan.FromMilliseconds(150));

    public static readonly DependencyProperty AusloeserProperty = DependencyProperty.RegisterAttached(
        "Ausloeser", typeof(object), typeof(Einblenden), new PropertyMetadata(null, (d, e) =>
        {
            if (d is UIElement element && e.NewValue is not null)
            {
                Abspielen(element);
            }
        }));

    public static readonly DependencyProperty WennWahrProperty = DependencyProperty.RegisterAttached(
        "WennWahr", typeof(bool), typeof(Einblenden), new PropertyMetadata(false, (d, e) =>
        {
            if (d is UIElement element && e.NewValue is true)
            {
                Abspielen(element);
            }
        }));

    public static readonly DependencyProperty BeimLadenProperty = DependencyProperty.RegisterAttached(
        "BeimLaden", typeof(bool), typeof(Einblenden), new PropertyMetadata(false, (d, e) =>
        {
            if (d is FrameworkElement fe && e.NewValue is true)
            {
                fe.Loaded += BeimLadenAbspielen;
            }
        }));

    public static object? GetAusloeser(DependencyObject d) => d.GetValue(AusloeserProperty);

    public static void SetAusloeser(DependencyObject d, object? v) => d.SetValue(AusloeserProperty, v);

    public static bool GetWennWahr(DependencyObject d) => (bool)d.GetValue(WennWahrProperty);

    public static void SetWennWahr(DependencyObject d, bool v) => d.SetValue(WennWahrProperty, v);

    public static bool GetBeimLaden(DependencyObject d) => (bool)d.GetValue(BeimLadenProperty);

    public static void SetBeimLaden(DependencyObject d, bool v) => d.SetValue(BeimLadenProperty, v);

    private static void BeimLadenAbspielen(object sender, RoutedEventArgs e)
    {
        if (sender is FrameworkElement fe)
        {
            fe.Loaded -= BeimLadenAbspielen;
            Abspielen(fe);
        }
    }

    public static void Abspielen(UIElement element)
    {
        ArgumentNullException.ThrowIfNull(element);
        if (!Animationen.Aktiv)
        {
            element.BeginAnimation(UIElement.OpacityProperty, null);
            return;
        }
        element.BeginAnimation(UIElement.OpacityProperty, new DoubleAnimation(0, 1, Dauer)
        {
            EasingFunction = new QuadraticEase { EasingMode = EasingMode.EaseOut },
            FillBehavior = FillBehavior.Stop,
        });
    }
}
