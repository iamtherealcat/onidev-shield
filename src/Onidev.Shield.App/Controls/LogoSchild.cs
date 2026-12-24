using System.Windows;
using System.Windows.Media;

namespace Onidev.Shield.App.Controls;

public enum LogoZeichen
{
    Haken,
    Ausrufezeichen,
    Keins,
}

public sealed class LogoSchild : FrameworkElement
{
    private static readonly Geometry Schild = Einfrieren(Geometry.Parse(
        "M5 3l5.5 4.2C12.2 6.4 14 6 16 6s3.8.4 5.5 1.2L27 3l-1 7v5.5c0 7-4.4 11.5-10 13.5C10.4 27 6 22.5 6 15.5V10z"));

    private static readonly Geometry Haken = Einfrieren(Geometry.Parse("M11.2 16.6l3.3 3.3 6.4-6.8"));

    private static readonly Geometry Strich = Einfrieren(Geometry.Parse("M16 11.6v6.8"));

    public static readonly DependencyProperty FuellungProperty = DependencyProperty.Register(
        nameof(Fuellung), typeof(Brush), typeof(LogoSchild),
        new FrameworkPropertyMetadata(null, FrameworkPropertyMetadataOptions.AffectsRender));

    public static readonly DependencyProperty ZeichenfarbeProperty = DependencyProperty.Register(
        nameof(Zeichenfarbe), typeof(Brush), typeof(LogoSchild),
        new FrameworkPropertyMetadata(null, FrameworkPropertyMetadataOptions.AffectsRender));

    public static readonly DependencyProperty ZeichenProperty = DependencyProperty.Register(
        nameof(Zeichen), typeof(LogoZeichen), typeof(LogoSchild),
        new FrameworkPropertyMetadata(LogoZeichen.Haken, FrameworkPropertyMetadataOptions.AffectsRender));

    public LogoSchild()
    {
        SetResourceReference(FuellungProperty, "AF.Brand");
        SetResourceReference(ZeichenfarbeProperty, "AF.Surface");
        SnapsToDevicePixels = true;
    }

    public Brush? Fuellung
    {
        get => (Brush?)GetValue(FuellungProperty);
        set => SetValue(FuellungProperty, value);
    }

    public Brush? Zeichenfarbe
    {
        get => (Brush?)GetValue(ZeichenfarbeProperty);
        set => SetValue(ZeichenfarbeProperty, value);
    }

    public LogoZeichen Zeichen
    {
        get => (LogoZeichen)GetValue(ZeichenProperty);
        set => SetValue(ZeichenProperty, value);
    }

    private static Geometry Einfrieren(Geometry g)
    {
        g.Freeze();
        return g;
    }

    protected override Size MeasureOverride(Size availableSize)
    {
        var w = double.IsInfinity(availableSize.Width) ? 32 : Math.Min(32, availableSize.Width);
        var h = double.IsInfinity(availableSize.Height) ? 32 : Math.Min(32, availableSize.Height);
        var s = Math.Min(w, h);
        return new Size(s, s);
    }

    protected override void OnRender(DrawingContext dc)
    {
        var seite = Math.Min(RenderSize.Width, RenderSize.Height);
        if (seite <= 0)
        {
            return;
        }
        var skala = seite / 32.0;
        dc.PushTransform(new TranslateTransform((RenderSize.Width - seite) / 2, (RenderSize.Height - seite) / 2));
        dc.PushTransform(new ScaleTransform(skala, skala));
        dc.DrawGeometry(Fuellung, null, Schild);
        var farbe = Zeichenfarbe;
        if (farbe is not null)
        {
            switch (Zeichen)
            {
                case LogoZeichen.Haken:
                    dc.DrawGeometry(null, Stift(farbe, 2.6), Haken);
                    break;
                case LogoZeichen.Ausrufezeichen:
                    dc.DrawGeometry(null, Stift(farbe, 2.8), Strich);
                    dc.DrawEllipse(farbe, null, new Point(16, 22.6), 1.6, 1.6);
                    break;
            }
        }
        dc.Pop();
        dc.Pop();
    }

    private static Pen Stift(Brush farbe, double breite)
    {
        var stift = new Pen(farbe, breite)
        {
            StartLineCap = PenLineCap.Round,
            EndLineCap = PenLineCap.Round,
            LineJoin = PenLineJoin.Round,
        };
        stift.Freeze();
        return stift;
    }
}
