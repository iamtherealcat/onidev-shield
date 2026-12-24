using System.Windows;
using System.Windows.Controls;
using System.Windows.Documents;
using System.Windows.Shapes;
using Onidev.Shield.Core.Modelle;

namespace Onidev.Shield.App.Controls;

public enum Ton
{
    Neutral,
    Tinte,
    Brand,
    Ok,
    Kritisch,
    Hoch,
    Mittel,
    Niedrig,
    Info,
}

public static class TonFarbe
{
    public static readonly DependencyProperty VordergrundProperty = DependencyProperty.RegisterAttached(
        "Vordergrund", typeof(object), typeof(TonFarbe), new PropertyMetadata(null, (d, e) => Anwenden(d, e.NewValue, Ziel.Vordergrund)));

    public static readonly DependencyProperty HintergrundProperty = DependencyProperty.RegisterAttached(
        "Hintergrund", typeof(object), typeof(TonFarbe), new PropertyMetadata(null, (d, e) => Anwenden(d, e.NewValue, Ziel.Hintergrund)));

    public static readonly DependencyProperty FuellungProperty = DependencyProperty.RegisterAttached(
        "Fuellung", typeof(object), typeof(TonFarbe), new PropertyMetadata(null, (d, e) => Anwenden(d, e.NewValue, Ziel.Fuellung)));

    private enum Ziel
    {
        Vordergrund,
        Hintergrund,
        Fuellung,
    }

    public static object? GetVordergrund(DependencyObject d) => d.GetValue(VordergrundProperty);

    public static void SetVordergrund(DependencyObject d, object? v) => d.SetValue(VordergrundProperty, v);

    public static object? GetHintergrund(DependencyObject d) => d.GetValue(HintergrundProperty);

    public static void SetHintergrund(DependencyObject d, object? v) => d.SetValue(HintergrundProperty, v);

    public static object? GetFuellung(DependencyObject d) => d.GetValue(FuellungProperty);

    public static void SetFuellung(DependencyObject d, object? v) => d.SetValue(FuellungProperty, v);

    public static string Farbe(Ton ton) => ton switch
    {
        Ton.Neutral => "AF.Ink2",
        Ton.Tinte => "AF.Ink",
        _ => "AF." + ton,
    };

    public static string Tint(Ton ton) => ton switch
    {
        Ton.Neutral or Ton.Tinte => "AF.Surface2",
        _ => "AF." + ton + "Tint",
    };

    public static Ton AusSchwere(Schweregrad schwere) => schwere switch
    {
        Schweregrad.Kritisch => Ton.Kritisch,
        Schweregrad.Hoch => Ton.Hoch,
        Schweregrad.Mittel => Ton.Mittel,
        Schweregrad.Niedrig => Ton.Niedrig,
        _ => Ton.Info,
    };

    private static void Anwenden(DependencyObject d, object? wert, Ziel ziel)
    {
        if (wert is not Ton ton)
        {
            return;
        }
        var schluessel = ziel == Ziel.Hintergrund ? Tint(ton) : Farbe(ton);
        var eigenschaft = (d, ziel) switch
        {
            (LogoSchild, Ziel.Fuellung) => LogoSchild.FuellungProperty,
            (LogoSchild, Ziel.Hintergrund) => LogoSchild.ZeichenfarbeProperty,
            (LogoSchild, _) => null,
            (Shape, Ziel.Fuellung) => Shape.FillProperty,
            (Shape, _) => Shape.StrokeProperty,
            (Border, Ziel.Vordergrund) => null,
            (Border, _) => Border.BackgroundProperty,
            (Panel, Ziel.Vordergrund) => null,
            (Panel, _) => Panel.BackgroundProperty,
            (Control, Ziel.Vordergrund) => Control.ForegroundProperty,
            (Control, _) => Control.BackgroundProperty,
            (TextBlock, Ziel.Vordergrund) => TextBlock.ForegroundProperty,
            (TextBlock, _) => TextBlock.BackgroundProperty,
            (TextElement, Ziel.Vordergrund) => TextElement.ForegroundProperty,
            (TextElement, _) => TextElement.BackgroundProperty,
            _ => null,
        };
        if (eigenschaft is null)
        {
            return;
        }
        switch (d)
        {
            case FrameworkElement fe:
                fe.SetResourceReference(eigenschaft, schluessel);
                break;
            case FrameworkContentElement fce:
                fce.SetResourceReference(eigenschaft, schluessel);
                break;
        }
    }
}
