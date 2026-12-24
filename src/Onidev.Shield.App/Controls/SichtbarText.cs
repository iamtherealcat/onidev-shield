using System.Globalization;
using System.Text;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Documents;
using System.Windows.Media;

namespace Onidev.Shield.App.Controls;

public enum SegmentArt
{
    Text,
    Leerzeichen,
    Tabs,
    Unsichtbar,
    Umbruch,
}

public readonly record struct TextSegment(SegmentArt Art, string Text, int Anzahl, bool Verdaechtig);

public static class SichtbarText
{
    public const int LaufSchwelle = 8;

    public const int VerdachtSchwelle = 20;

    public static readonly DependencyProperty TextProperty = DependencyProperty.RegisterAttached(
        "Text", typeof(string), typeof(SichtbarText), new PropertyMetadata(null, (d, _) =>
        {
            if (d is TextBlock tb)
            {
                Fuellen(tb);
            }
        }));

    public static string? GetText(DependencyObject d) => (string?)d.GetValue(TextProperty);

    public static void SetText(DependencyObject d, string? v) => d.SetValue(TextProperty, v);

    public static IReadOnlyList<TextSegment> Zerlegen(string? text)
    {
        var segmente = new List<TextSegment>();
        if (string.IsNullOrEmpty(text))
        {
            return segmente;
        }
        var sb = new StringBuilder();
        var verdaechtig = false;
        var i = 0;
        while (i < text.Length)
        {
            var c = text[i];
            if (c is '\r' or '\n')
            {
                Leeren(segmente, sb, verdaechtig);
                if (c == '\r' && i + 1 < text.Length && text[i + 1] == '\n')
                {
                    i++;
                }
                segmente.Add(new TextSegment(SegmentArt.Umbruch, "\n", 1, false));
                verdaechtig = false;
                i++;
                continue;
            }
            if (c == ' ')
            {
                var n = Lauf(text, i, ' ');
                if (n >= LaufSchwelle)
                {
                    Leeren(segmente, sb, verdaechtig);
                    var auffaellig = n >= VerdachtSchwelle;
                    segmente.Add(new TextSegment(SegmentArt.Leerzeichen, "␣×" + n.ToString(CultureInfo.InvariantCulture), n, auffaellig));
                    verdaechtig |= auffaellig;
                }
                else
                {
                    sb.Append(' ', n);
                }
                i += n;
                continue;
            }
            if (c == '\t')
            {
                var n = Lauf(text, i, '\t');
                Leeren(segmente, sb, verdaechtig);
                var auffaellig = n >= 4;
                segmente.Add(new TextSegment(SegmentArt.Tabs, n == 1 ? "→" : "→×" + n.ToString(CultureInfo.InvariantCulture), n, auffaellig));
                verdaechtig |= auffaellig;
                i += n;
                continue;
            }
            if (Unsichtbar(c, out var name, out var gefaehrlich))
            {
                var n = Lauf(text, i, c);
                Leeren(segmente, sb, verdaechtig);
                segmente.Add(new TextSegment(SegmentArt.Unsichtbar, n == 1 ? name : name + "×" + n.ToString(CultureInfo.InvariantCulture), n, gefaehrlich));
                verdaechtig |= gefaehrlich;
                i += n;
                continue;
            }
            sb.Append(c);
            i++;
        }
        Leeren(segmente, sb, verdaechtig);
        return segmente;
    }

    private static int Lauf(string text, int start, char zeichen)
    {
        var n = 0;
        while (start + n < text.Length && text[start + n] == zeichen)
        {
            n++;
        }
        return n;
    }

    private static void Leeren(List<TextSegment> segmente, StringBuilder sb, bool verdaechtig)
    {
        if (sb.Length > 0)
        {
            segmente.Add(new TextSegment(SegmentArt.Text, sb.ToString(), sb.Length, verdaechtig));
            sb.Clear();
        }
    }

    public static bool Unsichtbar(char c, out string name, out bool gefaehrlich)
    {
        gefaehrlich = true;
        switch (c)
        {
            case '\u200B': name = "ZWSP"; return true;
            case '\u200C': name = "ZWNJ"; return true;
            case '\u200D': name = "ZWJ"; return true;
            case '\u2060': name = "WJ"; return true;
            case '\uFEFF': name = "BOM"; return true;
            case '\u00AD': name = "SHY"; return true;
            case '͏': name = "CGJ"; return true;
            case '\u180E': name = "MVS"; return true;
            case '\u202A': name = "LRE"; return true;
            case '\u202B': name = "RLE"; return true;
            case '\u202C': name = "PDF"; return true;
            case '\u202D': name = "LRO"; return true;
            case '\u202E': name = "RLO"; return true;
            case '\u2066': name = "LRI"; return true;
            case '\u2067': name = "RLI"; return true;
            case '\u2068': name = "FSI"; return true;
            case '\u2069': name = "PDI"; return true;
            case '\u200E': name = "LRM"; return true;
            case '\u200F': name = "RLM"; return true;
            case 'ㅤ':
            case 'ᅟ':
            case 'ᅠ':
            case 'ﾠ':
                name = "HANGUL-FILLER";
                return true;
        }
        if (c < 0x20 || c == 0x7F)
        {
            name = "U+" + ((int)c).ToString("X4", CultureInfo.InvariantCulture);
            return true;
        }
        gefaehrlich = false;
        switch (c)
        {
            case ' ': name = "NBSP"; return true;
            case ' ': name = "NNBSP"; return true;
            case '　': name = "IDSP"; return true;
        }
        if (c is >= ' ' and <= ' ' or ' ')
        {
            name = "U+" + ((int)c).ToString("X4", CultureInfo.InvariantCulture);
            return true;
        }
        name = string.Empty;
        return false;
    }

    private static void Fuellen(TextBlock tb)
    {
        tb.Inlines.Clear();
        foreach (var s in Zerlegen(GetText(tb)))
        {
            switch (s.Art)
            {
                case SegmentArt.Umbruch:
                    tb.Inlines.Add(new LineBreak());
                    break;
                case SegmentArt.Text:
                    var run = new Run(s.Text);
                    if (s.Verdaechtig)
                    {
                        run.SetResourceReference(TextElement.ForegroundProperty, "AF.Hoch");
                        run.FontWeight = FontWeights.SemiBold;
                    }
                    tb.Inlines.Add(run);
                    break;
                default:
                    tb.Inlines.Add(Marke(s));
                    break;
            }
        }
    }

    public static string MarkenText(TextSegment s) => s.Art switch
    {
        SegmentArt.Leerzeichen => s.Anzahl.ToString(CultureInfo.CurrentCulture) + " Leerzeichen",
        SegmentArt.Tabs => s.Anzahl == 1 ? "Tabulator" : s.Anzahl.ToString(CultureInfo.CurrentCulture) + " Tabulatoren",
        _ => s.Text,
    };

    private static InlineUIContainer Marke(TextSegment s)
    {
        var laut = s.Verdaechtig;
        var tipp = s.Art switch
        {
            SegmentArt.Leerzeichen => $"{s.Anzahl} Leerzeichen am Stück. So viel Abstand schiebt Text aus dem sichtbaren Bereich.",
            SegmentArt.Tabs => s.Anzahl == 1 ? "Tabulator" : $"{s.Anzahl} Tabulatoren am Stück",
            _ => "Unsichtbares Zeichen: " + s.Text,
        };
        var text = new TextBlock
        {
            Text = MarkenText(s),
            FontSize = 12,
            LineHeight = 18,
            FontWeight = FontWeights.SemiBold,
        };
        text.SetResourceReference(TextBlock.FontFamilyProperty, "AF.Font.Text");
        text.SetResourceReference(TextBlock.ForegroundProperty, laut ? "AF.Hoch" : "AF.Ink2");
        var chip = new Border
        {
            Child = text,
            CornerRadius = new CornerRadius(4),
            Padding = new Thickness(6, 0, 6, 0),
            Margin = new Thickness(4, 0, 4, 0),
            ToolTip = tipp,
            Focusable = false,
        };
        chip.SetResourceReference(Border.BackgroundProperty, laut ? "AF.HochTint" : "AF.Surface");
        if (!laut)
        {
            chip.BorderThickness = new Thickness(1);
            chip.SetResourceReference(Border.BorderBrushProperty, "AF.Line");
        }
        System.Windows.Automation.AutomationProperties.SetName(chip, MarkenText(s));
        return new InlineUIContainer(chip) { BaselineAlignment = BaselineAlignment.Center };
    }
}
