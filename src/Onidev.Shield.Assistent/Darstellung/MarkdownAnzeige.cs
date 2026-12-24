using System.Text.RegularExpressions;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Documents;
using System.Windows.Input;
using System.Windows.Media;

namespace Onidev.Shield.Assistent.Darstellung;

public sealed class FundLinkEventArgs : RoutedEventArgs
{
    public FundLinkEventArgs(RoutedEvent routedEvent, string fundId)
        : base(routedEvent)
    {
        FundId = fundId;
    }

    public string FundId { get; }

    protected override void InvokeEventHandler(Delegate genericHandler, object genericTarget)
    {
        if (genericHandler is EventHandler<FundLinkEventArgs> h)
        {
            h(genericTarget, this);
        }
        else
        {
            base.InvokeEventHandler(genericHandler, genericTarget);
        }
    }
}

public sealed class WebLinkEventArgs : RoutedEventArgs
{
    public WebLinkEventArgs(RoutedEvent routedEvent, Uri ziel)
        : base(routedEvent)
    {
        Ziel = ziel;
    }

    public Uri Ziel { get; }

    protected override void InvokeEventHandler(Delegate genericHandler, object genericTarget)
    {
        if (genericHandler is EventHandler<WebLinkEventArgs> h)
        {
            h(genericTarget, this);
        }
        else
        {
            base.InvokeEventHandler(genericHandler, genericTarget);
        }
    }
}

internal sealed record FundVerweis(string Id);

public sealed class MarkdownAnzeige : RichTextBox
{
    public static readonly DependencyProperty MarkdownProperty = DependencyProperty.Register(
        nameof(Markdown), typeof(string), typeof(MarkdownAnzeige),
        new FrameworkPropertyMetadata("", (d, _) => ((MarkdownAnzeige)d).Aufbauen()));

    public static readonly RoutedEvent FundLinkGeklicktEvent = EventManager.RegisterRoutedEvent(
        "FundLinkGeklickt", RoutingStrategy.Bubble, typeof(EventHandler<FundLinkEventArgs>), typeof(MarkdownAnzeige));

    public static readonly RoutedEvent WebLinkGeklicktEvent = EventManager.RegisterRoutedEvent(
        "WebLinkGeklickt", RoutingStrategy.Bubble, typeof(EventHandler<WebLinkEventArgs>), typeof(MarkdownAnzeige));

    public MarkdownAnzeige()
    {
        IsReadOnly = true;
        IsDocumentEnabled = true;
        IsUndoEnabled = false;
        IsReadOnlyCaretVisible = false;
        AutoWordSelection = false;
        BorderThickness = new Thickness(0);
        Padding = new Thickness(0);
        Background = Brushes.Transparent;
        FocusVisualStyle = null;
        VerticalScrollBarVisibility = ScrollBarVisibility.Disabled;
        HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled;
        SetResourceReference(ForegroundProperty, "AF.Ink");
        SetResourceReference(SelectionBrushProperty, "AF.Selection");
        Document = MarkdownDokument.Erzeugen([]);
        AddHandler(Hyperlink.ClickEvent, new RoutedEventHandler(HyperlinkGeklickt));
    }

    public string Markdown
    {
        get => (string)GetValue(MarkdownProperty);
        set => SetValue(MarkdownProperty, value);
    }

    internal static void LinkAusloesen(UIElement quelle, Hyperlink link)
    {
        switch (link.Tag)
        {
            case FundVerweis f:
                quelle.RaiseEvent(new FundLinkEventArgs(FundLinkGeklicktEvent, f.Id));
                break;
            case Uri u when LinkFilter.IstErlaubt(u):
                quelle.RaiseEvent(new WebLinkEventArgs(WebLinkGeklicktEvent, u));
                break;
        }
    }

    protected override void OnKeyDown(KeyEventArgs e)
    {
        ArgumentNullException.ThrowIfNull(e);
        if (e.Key == Key.Enter && LinkAmCaret() is { } link)
        {
            e.Handled = true;
            LinkAusloesen(this, link);
            return;
        }
        base.OnKeyDown(e);
    }

    protected override void OnPreviewMouseWheel(MouseWheelEventArgs e)
    {
        ArgumentNullException.ThrowIfNull(e);
        base.OnPreviewMouseWheel(e);
        if (e.Handled)
        {
            return;
        }
        e.Handled = true;
        var weiter = new MouseWheelEventArgs(e.MouseDevice, e.Timestamp, e.Delta) { RoutedEvent = MouseWheelEvent, Source = this };
        (VisualTreeHelper.GetParent(this) as UIElement)?.RaiseEvent(weiter);
    }

    private void Aufbauen()
    {
        try
        {
            Document = MarkdownDokument.Erzeugen(MarkdownParser.Parsen(Markdown));
        }
        catch (Exception ex) when (ex is not OutOfMemoryException)
        {
            Document = MarkdownDokument.Erzeugen([new MdAbsatz([new MdText(MarkdownParser.AnzeigeText(Markdown))])]);
        }
    }

    private void HyperlinkGeklickt(object sender, RoutedEventArgs e)
    {
        if (e.OriginalSource is Hyperlink link)
        {
            e.Handled = true;
            LinkAusloesen(this, link);
        }
    }

    private Hyperlink? LinkAmCaret()
    {
        DependencyObject? o = CaretPosition?.Parent;
        while (o is TextElement te)
        {
            if (te is Hyperlink h)
            {
                return h;
            }
            o = te.Parent;
        }
        return null;
    }
}

public sealed class VerweisZeile : TextBlock
{
    public static readonly DependencyProperty VerweisTextProperty = DependencyProperty.Register(
        nameof(VerweisText), typeof(string), typeof(VerweisZeile),
        new PropertyMetadata("", (d, _) => ((VerweisZeile)d).Aufbauen()));

    public VerweisZeile()
    {
        TextWrapping = TextWrapping.Wrap;
    }

    public string VerweisText
    {
        get => (string)GetValue(VerweisTextProperty);
        set => SetValue(VerweisTextProperty, value);
    }

    private void Aufbauen()
    {
        Inlines.Clear();
        var text = MarkdownParser.AnzeigeText(VerweisText);
        var pos = 0;
        foreach (Match m in MarkdownParser.FundIdsFinden(text))
        {
            if (m.Index > pos)
            {
                Inlines.Add(new Run(text[pos..m.Index]));
            }
            var link = MarkdownDokument.FundLink(m.Value);
            link.Click += LinkGeklickt;
            Inlines.Add(link);
            pos = m.Index + m.Length;
        }
        if (pos < text.Length)
        {
            Inlines.Add(new Run(text[pos..]));
        }
    }

    private void LinkGeklickt(object sender, RoutedEventArgs e)
    {
        if (sender is Hyperlink link)
        {
            e.Handled = true;
            MarkdownAnzeige.LinkAusloesen(this, link);
        }
    }
}

internal static class MarkdownDokument
{
    public static FlowDocument Erzeugen(IReadOnlyList<MdBlock> bloecke)
    {
        var dok = new FlowDocument
        {
            PagePadding = new Thickness(0),
            FontSize = 14,
            LineHeight = 20,
            TextAlignment = TextAlignment.Left,
        };
        dok.SetResourceReference(FlowDocument.FontFamilyProperty, "AF.Font.Text");
        dok.SetResourceReference(FlowDocument.ForegroundProperty, "AF.Ink");
        foreach (var b in bloecke)
        {
            if (BlockErzeugen(b) is { } block)
            {
                dok.Blocks.Add(block);
            }
        }
        if (dok.Blocks.FirstBlock is { } erster)
        {
            erster.Margin = new Thickness(erster.Margin.Left, 0, erster.Margin.Right, erster.Margin.Bottom);
        }
        if (dok.Blocks.LastBlock is { } letzter)
        {
            letzter.Margin = new Thickness(letzter.Margin.Left, letzter.Margin.Top, letzter.Margin.Right, 0);
        }
        return dok;
    }

    internal static Hyperlink FundLink(string fundId)
    {
        var link = new Hyperlink(new Run(fundId))
        {
            Tag = new FundVerweis(fundId),
            ToolTip = "Fund " + fundId + " öffnen",
        };
        link.SetResourceReference(TextElement.ForegroundProperty, "AF.Brand");
        return link;
    }

    private static Block? BlockErzeugen(MdBlock b) => b switch
    {
        MdUeberschrift u => Ueberschrift(u),
        MdAbsatz a => Absatz(a.Inhalt),
        MdListe l => Liste(l),
        MdCode c => Code(c),
        MdZitat z => Zitat(z),
        MdTrennlinie => Trennlinie(),
        MdTabelle t => Tabelle(t),
        _ => null,
    };

    private static Paragraph Ueberschrift(MdUeberschrift u)
    {
        var p = new Paragraph
        {
            FontWeight = FontWeights.SemiBold,
            FontSize = u.Ebene <= 2 ? 17 : 15,
            LineHeight = u.Ebene <= 2 ? 24 : 22,
            Margin = new Thickness(0, 12, 0, 4),
            KeepWithNext = true,
        };
        InlinesHinzufuegen(p.Inlines, u.Inhalt);
        return p;
    }

    private static Paragraph Absatz(IReadOnlyList<MdInline> inhalt)
    {
        var p = new Paragraph { Margin = new Thickness(0, 0, 0, 8) };
        InlinesHinzufuegen(p.Inlines, inhalt);
        return p;
    }

    private static List Liste(MdListe l)
    {
        var liste = new List
        {
            MarkerStyle = l.Nummeriert ? TextMarkerStyle.Decimal : TextMarkerStyle.Disc,
            Margin = new Thickness(0, 0, 0, 8),
            Padding = new Thickness(24, 0, 0, 0),
        };
        if (l.Nummeriert)
        {
            liste.StartIndex = Math.Max(1, l.Start);
        }
        foreach (var punkt in l.Punkte)
        {
            var item = new ListItem();
            foreach (var b in punkt.Bloecke)
            {
                if (BlockErzeugen(b) is { } block)
                {
                    block.Margin = new Thickness(block.Margin.Left, 0, block.Margin.Right, 2);
                    item.Blocks.Add(block);
                }
            }
            if (item.Blocks.Count == 0)
            {
                item.Blocks.Add(new Paragraph { Margin = new Thickness(0, 0, 0, 2) });
            }
            liste.ListItems.Add(item);
        }
        return liste;
    }

    private static Paragraph Code(MdCode c)
    {
        var p = new Paragraph
        {
            Margin = new Thickness(0, 0, 0, 8),
            Padding = new Thickness(12, 8, 12, 8),
            FontSize = 12.5,
            LineHeight = 18,
            BorderThickness = new Thickness(1),
        };
        p.SetResourceReference(TextElement.FontFamilyProperty, "AF.Font.Mono");
        p.SetResourceReference(TextElement.BackgroundProperty, "AF.Surface2");
        p.SetResourceReference(Block.BorderBrushProperty, "AF.Line");
        var zeilen = c.Text.Split('\n');
        for (var i = 0; i < zeilen.Length; i++)
        {
            if (i > 0)
            {
                p.Inlines.Add(new LineBreak());
            }
            p.Inlines.Add(new Run(zeilen[i]));
        }
        return p;
    }

    private static Section Zitat(MdZitat z)
    {
        var sec = new Section
        {
            Margin = new Thickness(0, 0, 0, 8),
            Padding = new Thickness(12, 0, 0, 0),
            BorderThickness = new Thickness(3, 0, 0, 0),
        };
        sec.SetResourceReference(Block.BorderBrushProperty, "AF.Line");
        sec.SetResourceReference(TextElement.ForegroundProperty, "AF.Ink2");
        foreach (var b in z.Bloecke)
        {
            if (BlockErzeugen(b) is { } block)
            {
                sec.Blocks.Add(block);
            }
        }
        if (sec.Blocks.LastBlock is { } letzter)
        {
            letzter.Margin = new Thickness(letzter.Margin.Left, letzter.Margin.Top, letzter.Margin.Right, 0);
        }
        return sec;
    }

    private static Paragraph Trennlinie()
    {
        var p = new Paragraph
        {
            Margin = new Thickness(0, 4, 0, 12),
            BorderThickness = new Thickness(0, 0, 0, 1),
            FontSize = 1,
            LineHeight = 1,
        };
        p.SetResourceReference(Block.BorderBrushProperty, "AF.Line");
        return p;
    }

    private static Table Tabelle(MdTabelle t)
    {
        var tabelle = new Table { CellSpacing = 0, Margin = new Thickness(0, 0, 0, 8) };
        for (var s = 0; s < t.Kopf.Count; s++)
        {
            tabelle.Columns.Add(new TableColumn());
        }
        var gruppe = new TableRowGroup();
        tabelle.RowGroups.Add(gruppe);
        gruppe.Rows.Add(Zeile(t.Kopf, kopf: true));
        foreach (var r in t.Zeilen)
        {
            gruppe.Rows.Add(Zeile(r, kopf: false));
        }
        return tabelle;
    }

    private static TableRow Zeile(IReadOnlyList<IReadOnlyList<MdInline>> zellen, bool kopf)
    {
        var zeile = new TableRow();
        foreach (var z in zellen)
        {
            var p = new Paragraph { Margin = new Thickness(0) };
            InlinesHinzufuegen(p.Inlines, z);
            var zelle = new TableCell(p)
            {
                Padding = new Thickness(6, 4, 6, 4),
                BorderThickness = new Thickness(0, 0, 0, 1),
            };
            zelle.SetResourceReference(TableCell.BorderBrushProperty, "AF.Line");
            if (kopf)
            {
                zelle.FontWeight = FontWeights.SemiBold;
            }
            zeile.Cells.Add(zelle);
        }
        return zeile;
    }

    private static void InlinesHinzufuegen(InlineCollection ziel, IReadOnlyList<MdInline> inlines)
    {
        foreach (var x in inlines)
        {
            if (InlineErzeugen(x) is { } inline)
            {
                ziel.Add(inline);
            }
        }
    }

    private static Inline? InlineErzeugen(MdInline x)
    {
        switch (x)
        {
            case MdText t:
                return new Run(t.Text);
            case MdFett f:
            {
                var b = new Bold { FontWeight = FontWeights.SemiBold };
                InlinesHinzufuegen(b.Inlines, f.Inhalt);
                return b;
            }
            case MdKursiv k:
            {
                var it = new Italic();
                InlinesHinzufuegen(it.Inlines, k.Inhalt);
                return it;
            }
            case MdCodeInline c:
            {
                var r = new Run(c.Text) { FontSize = 12.5 };
                r.SetResourceReference(TextElement.FontFamilyProperty, "AF.Font.Mono");
                r.SetResourceReference(TextElement.BackgroundProperty, "AF.Surface2");
                return r;
            }
            case MdWebLink w:
                return WebLink(w);
            case MdFundLink l:
                return FundLink(l.FundId);
            case MdUmbruch:
                return new LineBreak();
            default:
                return null;
        }
    }

    private static Inline WebLink(MdWebLink w)
    {
        var link = new Hyperlink(new Run(w.Text)) { Tag = w.Ziel, ToolTip = w.Ziel.AbsoluteUri };
        link.SetResourceReference(TextElement.ForegroundProperty, "AF.Brand");
        var host = LinkFilter.HostAnzeige(w.Ziel);
        if (w.Text.Contains(host, StringComparison.OrdinalIgnoreCase))
        {
            return link;
        }
        var span = new Span();
        span.Inlines.Add(link);
        var hinweis = new Run(" (" + host + ")");
        hinweis.SetResourceReference(TextElement.ForegroundProperty, "AF.Ink2");
        span.Inlines.Add(hinweis);
        return span;
    }
}
