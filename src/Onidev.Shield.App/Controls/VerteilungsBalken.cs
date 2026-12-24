using System.Globalization;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Automation.Peers;
using System.Windows.Media;

namespace Onidev.Shield.App.Controls;

public sealed class VerteilungsBalken : FrameworkElement
{
    private const double Luecke = 3;
    private const double Radius = 3;

    private static readonly string[] Schluessel = ["AF.Kritisch", "AF.Hoch", "AF.Mittel", "AF.Niedrig", "AF.Info"];
    private static readonly string[] Namen = ["kritisch", "hoch", "mittel", "niedrig", "Info"];

    public static readonly DependencyProperty KritischProperty = Zahl(nameof(Kritisch));
    public static readonly DependencyProperty HochProperty = Zahl(nameof(Hoch));
    public static readonly DependencyProperty MittelProperty = Zahl(nameof(Mittel));
    public static readonly DependencyProperty NiedrigProperty = Zahl(nameof(Niedrig));
    public static readonly DependencyProperty InfoProperty = Zahl(nameof(Info));

    private static readonly DependencyProperty[] Farben =
    [
        Farbe("KritischFarbe"), Farbe("HochFarbe"), Farbe("MittelFarbe"), Farbe("NiedrigFarbe"), Farbe("InfoFarbe"),
    ];

    private static readonly DependencyProperty LeerFarbeProperty = Farbe("LeerFarbe");

    public VerteilungsBalken()
    {
        for (var i = 0; i < Farben.Length; i++)
        {
            SetResourceReference(Farben[i], Schluessel[i]);
        }
        SetResourceReference(LeerFarbeProperty, "AF.Line");
        Height = 10;
        SnapsToDevicePixels = true;
        NameAktualisieren();
    }

    public int Kritisch
    {
        get => (int)GetValue(KritischProperty);
        set => SetValue(KritischProperty, value);
    }

    public int Hoch
    {
        get => (int)GetValue(HochProperty);
        set => SetValue(HochProperty, value);
    }

    public int Mittel
    {
        get => (int)GetValue(MittelProperty);
        set => SetValue(MittelProperty, value);
    }

    public int Niedrig
    {
        get => (int)GetValue(NiedrigProperty);
        set => SetValue(NiedrigProperty, value);
    }

    public int Info
    {
        get => (int)GetValue(InfoProperty);
        set => SetValue(InfoProperty, value);
    }

    private static DependencyProperty Zahl(string name) => DependencyProperty.Register(
        name, typeof(int), typeof(VerteilungsBalken),
        new FrameworkPropertyMetadata(0, FrameworkPropertyMetadataOptions.AffectsRender, (d, _) => ((VerteilungsBalken)d).NameAktualisieren()));

    private static DependencyProperty Farbe(string name) => DependencyProperty.Register(
        name, typeof(Brush), typeof(VerteilungsBalken),
        new FrameworkPropertyMetadata(null, FrameworkPropertyMetadataOptions.AffectsRender));

    private int[] Werte() => [Math.Max(0, Kritisch), Math.Max(0, Hoch), Math.Max(0, Mittel), Math.Max(0, Niedrig), Math.Max(0, Info)];

    private void NameAktualisieren()
    {
        var werte = Werte();
        var teile = new List<string>();
        for (var i = 0; i < werte.Length; i++)
        {
            if (werte[i] > 0)
            {
                teile.Add(werte[i].ToString(CultureInfo.CurrentCulture) + " " + Namen[i]);
            }
        }
        AutomationProperties.SetName(this, teile.Count == 0 ? "Verteilung: keine Funde" : "Verteilung: " + string.Join(", ", teile));
    }

    protected override Size MeasureOverride(Size availableSize) => new(0, 10);

    protected override void OnRender(DrawingContext dc)
    {
        var breite = RenderSize.Width;
        var hoehe = RenderSize.Height;
        if (breite <= 0 || hoehe <= 0)
        {
            return;
        }
        var werte = Werte();
        var summe = werte.Sum();
        if (summe == 0)
        {
            dc.DrawRoundedRectangle((Brush?)GetValue(LeerFarbeProperty), null, new Rect(0, 0, breite, hoehe), Radius, Radius);
            return;
        }
        var belegt = werte.Count(w => w > 0);
        var verfuegbar = Math.Max(0, breite - Luecke * (belegt - 1));
        var x = 0.0;
        for (var i = 0; i < werte.Length; i++)
        {
            if (werte[i] == 0)
            {
                continue;
            }
            var w = Math.Max(4, verfuegbar * werte[i] / summe);
            w = Math.Min(w, Math.Max(0, breite - x));
            var r = Math.Min(Radius, w / 2);
            dc.DrawRoundedRectangle((Brush?)GetValue(Farben[i]), null, new Rect(x, 0, w, hoehe), r, r);
            x += w + Luecke;
        }
    }

    protected override AutomationPeer OnCreateAutomationPeer() => new BalkenPeer(this);

    private sealed class BalkenPeer(VerteilungsBalken besitzer) : FrameworkElementAutomationPeer(besitzer)
    {
        protected override AutomationControlType GetAutomationControlTypeCore() => AutomationControlType.Image;

        protected override string GetClassNameCore() => nameof(VerteilungsBalken);
    }
}
