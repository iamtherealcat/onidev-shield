using System.Diagnostics;
using Onidev.Shield.Assistent.Darstellung;
using Onidev.Shield.Assistent.Tests.MiniTest;

namespace Onidev.Shield.Assistent.Tests;

public sealed class MarkdownTests
{
    private static readonly char Rlo = (char)0x202E;
    private static readonly char Zwsp = (char)0x200B;
    private static readonly char Nbsp = (char)0x00A0;

    private static IReadOnlyList<MdBlock> Bloecke(string? md) => MarkdownParser.Parsen(md);

    private static IReadOnlyList<MdInline> Inlines(string md) => Pruefe.IstTyp<MdAbsatz>(Bloecke(md).Single(), md).Inhalt;

    private static string Typen(IEnumerable<object> teile) => string.Join(" ", teile.Select(t => t.GetType().Name));

    private static string Flach(IEnumerable<MdInline> inlines) => MarkdownParser.Flach(inlines);

    private static void Schnell(string name, Action aktion)
    {
        var uhr = Stopwatch.StartNew();
        aktion();
        Pruefe.Kleiner(uhr.Elapsed.TotalSeconds, 3, name);
    }

    [Test]
    public void UeberschriftenAbsaetzeUndTrennlinien()
    {
        var b = Bloecke("# Titel\n\nText eins\nText zwei\n\n## Unter ##\n\n---\n#Kein Titel\n####### sieben");
        Pruefe.Gleich("MdUeberschrift MdAbsatz MdUeberschrift MdTrennlinie MdAbsatz", Typen(b));
        var h1 = (MdUeberschrift)b[0];
        Pruefe.Gleich(1, h1.Ebene);
        Pruefe.Gleich("Titel", Flach(h1.Inhalt));
        Pruefe.Gleich("MdText MdUmbruch MdText", Typen(((MdAbsatz)b[1]).Inhalt));
        Pruefe.Gleich("Text eins Text zwei", Flach(((MdAbsatz)b[1]).Inhalt));
        Pruefe.Gleich(2, ((MdUeberschrift)b[2]).Ebene);
        Pruefe.Gleich("Unter", Flach(((MdUeberschrift)b[2]).Inhalt));
        Pruefe.Gleich("#Kein Titel ####### sieben", Flach(((MdAbsatz)b[4]).Inhalt));

        Pruefe.Gleich("MdTrennlinie MdTrennlinie MdTrennlinie", Typen(Bloecke("***\n\n- - -\n\n___")));
        Pruefe.Gleich(0, Bloecke("").Count);
        Pruefe.Gleich(0, Bloecke(null).Count);
        Pruefe.Gleich(0, Bloecke(" \n\t\n").Count);
    }

    [Test]
    public void Listen()
    {
        var einfach = Pruefe.IstTyp<MdListe>(Bloecke("- a\n- b\n* c").Single());
        Pruefe.Falsch(einfach.Nummeriert);
        Pruefe.Gleich(3, einfach.Punkte.Count);
        Pruefe.Gleich("a", Flach(((MdAbsatz)einfach.Punkte[0].Bloecke.Single()).Inhalt));

        var nummeriert = Pruefe.IstTyp<MdListe>(Bloecke("3. drei\n4. vier").Single());
        Pruefe.Wahr(nummeriert.Nummeriert);
        Pruefe.Gleich(3, nummeriert.Start);
        Pruefe.Gleich(2, nummeriert.Punkte.Count);
        Pruefe.Wahr(Pruefe.IstTyp<MdListe>(Bloecke("1) eins").Single()).Nummeriert);

        var verschachtelt = Pruefe.IstTyp<MdListe>(Bloecke("- a\n  - a1\n  - a2\n- b").Single());
        Pruefe.Gleich(2, verschachtelt.Punkte.Count);
        Pruefe.Gleich("MdAbsatz MdListe", Typen(verschachtelt.Punkte[0].Bloecke));
        Pruefe.Gleich(2, ((MdListe)verschachtelt.Punkte[0].Bloecke[1]).Punkte.Count);

        Pruefe.Gleich("MdAbsatz", Typen(Bloecke("1234. keine Liste")));
        Pruefe.Gleich("MdAbsatz", Typen(Bloecke("-keine Liste")));
    }

    [Test]
    public void CodeBloecke()
    {
        var code = Pruefe.IstTyp<MdCode>(Bloecke("```powershell\nGet-Process **x** PERS-1a2b3c4d\n  eingerückt\n```").Single());
        Pruefe.Gleich("Get-Process **x** PERS-1a2b3c4d\n  eingerückt", code.Text);
        Pruefe.Gleich("x", Pruefe.IstTyp<MdCode>(Bloecke("~~~\nx\n~~~").Single()).Text);

        var offen = Bloecke("Vorher\n\n```\nzeile1\nzeile2");
        Pruefe.Gleich("MdAbsatz MdCode", Typen(offen));
        Pruefe.Gleich("zeile1\nzeile2", ((MdCode)offen[1]).Text);

        Pruefe.Gleich("x" + "⟦U+202E⟧" + "y", Pruefe.IstTyp<MdCode>(Bloecke("```\nx" + Rlo + "y\n```").Single()).Text,
            "Auch im Code werden Steuerzeichen sichtbar.");
    }

    [Test]
    public void Tabellen()
    {
        var t = Pruefe.IstTyp<MdTabelle>(Bloecke("| A | B |\n|---|:-:|\n| 1 | **2** |\n| 3 |").Single());
        Pruefe.Gleich(2, t.Kopf.Count);
        Pruefe.Gleich("A", Flach(t.Kopf[0]));
        Pruefe.Gleich(2, t.Zeilen.Count);
        Pruefe.Gleich("1", Flach(t.Zeilen[0][0]));
        Pruefe.Gleich("MdFett", Typen(t.Zeilen[0][1]));
        Pruefe.Gleich(0, t.Zeilen[1][1].Count);

        var breit = string.Join("|", Enumerable.Range(1, 30)) + "\n" + string.Join("|", Enumerable.Repeat("-", 30));
        Pruefe.Gleich(12, Pruefe.IstTyp<MdTabelle>(Bloecke(breit).Single()).Kopf.Count);
        var lang = "a|b\n-|-\n" + string.Concat(Enumerable.Repeat("1|2\n", 1000));
        Pruefe.Gleich(300, Pruefe.IstTyp<MdTabelle>(Bloecke(lang).Single()).Zeilen.Count);
    }

    [Test]
    public void Zitate()
    {
        var z = Pruefe.IstTyp<MdZitat>(Bloecke("> Zitat\n> weiter\n>\n> - Punkt").Single());
        Pruefe.Gleich("MdAbsatz MdListe", Typen(z.Bloecke));
    }

    [Test]
    public void FettKursivUndCode()
    {
        var i = Inlines("**fett** und *kursiv* und `code`");
        Pruefe.Gleich("MdFett MdText MdKursiv MdText MdCodeInline", Typen(i));
        Pruefe.Gleich("fett und kursiv und code", Flach(i));
        Pruefe.Gleich("MdText", Typen(Inlines("**nicht geschlossen")));
        Pruefe.Gleich("a * b * c", Flach(Inlines("a * b * c")));
        Pruefe.Gleich("MdText", Typen(Inlines("a * b * c")));
        Pruefe.Gleich("*kein kursiv*", Flach(Inlines("\\*kein kursiv\\*")));
        Pruefe.Gleich("MdText", Typen(Inlines("\\*kein kursiv\\*")));
        Pruefe.Gleich("MdText MdUmbruch MdText", Typen(Inlines("a\\\nb")));
        Pruefe.Gleich("MdFett", Typen(Inlines("***beides***")));
    }

    [Test]
    public void HtmlUndBilderBleibenText()
    {
        var html = Inlines(Muster.HtmlMitSkript);
        Pruefe.Gleich("MdText", Typen(html));
        Pruefe.Gleich(Muster.HtmlMitSkript, Flach(html));

        var bild = Inlines("![Bild **mit** Text](https://example.com/a.png)");
        Pruefe.Gleich("MdText", Typen(bild));
        Pruefe.Gleich("Bild mit Text", Flach(bild));
    }

    [Test]
    public void NurHttpUndHttpsWerdenLinks()
    {
        var gut = Pruefe.IstTyp<MdWebLink>(Inlines("[Doku](https://learn.microsoft.com/de-de/windows)").Single());
        Pruefe.Gleich("Doku", gut.Text);
        Pruefe.Gleich("https://learn.microsoft.com/de-de/windows", gut.Ziel.OriginalString);
        Pruefe.Gleich("fett", Pruefe.IstTyp<MdWebLink>(Inlines("[**fett**](https://example.com)").Single()).Text);
        Pruefe.Gleich("a", Pruefe.IstTyp<MdWebLink>(Inlines("[a](https://example.com \"Titel\")").Single()).Text);
        Pruefe.Gleich("http://example.com/", Pruefe.IstTyp<MdWebLink>(Inlines("[](http://example.com/)").Single()).Text);

        foreach (var (md, flach) in new[]
        {
            ("[x](" + Muster.SkriptLink + ")", "x (" + Muster.SkriptLink + ")"),
            ("[Datei](file:///C:/Windows/System32/cmd.exe)", "Datei (file:///C:/Windows/System32/cmd.exe)"),
            ("[a](https://user:pass@example.com/)", "a (https://user:pass@example.com/)"),
            (@"[a](\\server\share\x.exe)", @"a (\\server\share\x.exe)"),
            ("[a](ftp://example.com/x)", "a (ftp://example.com/x)"),
            ("[a](data:text/html,hallo)", "a (data:text/html,hallo)"),
            ("[a](/relativ)", "a (/relativ)"),
            ("[a](#anker)", "a"),
        })
        {
            var inl = Inlines(md);
            Pruefe.Falsch(inl.OfType<MdWebLink>().Any(), md);
            Pruefe.Gleich(flach, Flach(inl), md);
        }

        Pruefe.Gleich("https://example.com/pfad", Pruefe.IstTyp<MdWebLink>(Inlines("<https://example.com/pfad>").Single()).Text);
        Pruefe.Gleich("MdText", Typen(Inlines("<" + Muster.SkriptLink + ">")));
    }

    [Test]
    public void NackteUrlsMitSatzzeichen()
    {
        var a = Inlines("Siehe https://example.com/a.");
        Pruefe.Gleich("MdText MdWebLink MdText", Typen(a));
        Pruefe.Gleich("https://example.com/a", ((MdWebLink)a[1]).Text);
        Pruefe.Gleich(".", ((MdText)a[2]).Text);

        var klammer = Inlines("(https://de.wikipedia.org/wiki/Test_(Begriff))");
        Pruefe.Gleich("https://de.wikipedia.org/wiki/Test_(Begriff)", klammer.OfType<MdWebLink>().Single().Text);
        Pruefe.Gleich("(https://de.wikipedia.org/wiki/Test_(Begriff))", Flach(klammer));

        var steuer = Inlines("https://example.com/x" + Rlo + "y");
        Pruefe.Gleich("https://example.com/x", steuer.OfType<MdWebLink>().Single().Text);
        Pruefe.Gleich("https://example.com/x⟦U+202E⟧y", Flach(steuer));

        Pruefe.Gleich("MdText", Typen(Inlines("xhttps://example.com")));
        Pruefe.Gleich("MdText", Typen(Inlines("ftp://example.com")));
        Pruefe.Gleich("MdFett", Typen(Inlines("**https://example.com**")));
        Pruefe.Gleich("MdWebLink", Typen(((MdFett)Inlines("**https://example.com**")[0]).Inhalt));
        Pruefe.Gleich("MdText", Typen(Inlines("https://" + new string('a', 2100) + ".com")), "zu lang");
    }

    [Test]
    public void LinkFilterRegeln()
    {
        Pruefe.Wahr(LinkFilter.Pruefen("https://example.com", out var u) && u is not null);
        Pruefe.Falsch(LinkFilter.Pruefen("https://exa mple.com", out _));
        Pruefe.Falsch(LinkFilter.Pruefen("https://example.com/\u0007", out _));
        Pruefe.Falsch(LinkFilter.Pruefen("file://server/share", out _));
        Pruefe.Falsch(LinkFilter.Pruefen("https://a:b@example.com", out _));
        Pruefe.Falsch(LinkFilter.Pruefen(null, out _));
        Pruefe.Falsch(LinkFilter.IstErlaubt(new Uri("file:///C:/x")));
        Pruefe.Falsch(LinkFilter.IstErlaubt(new Uri(@"\\server\share")));
        Pruefe.Falsch(LinkFilter.IstErlaubt(null));
        Pruefe.Gleich("xn--bcher-kva.example", LinkFilter.HostAnzeige(new Uri("https://bücher.example/")));
    }

    [Test]
    public void FundIdsWerdenLinks()
    {
        var a = Inlines("Fund PERS-1a2b3c4d ist kritisch, SYS-00FF00FF-2 auch. ENG-abcdef.");
        Pruefe.Folge(["PERS-1a2b3c4d", "SYS-00FF00FF-2", "ENG-abcdef"], a.OfType<MdFundLink>().Select(l => l.FundId));
        Pruefe.Gleich("Fund PERS-1a2b3c4d ist kritisch, SYS-00FF00FF-2 auch. ENG-abcdef.", Flach(a));

        Pruefe.Gleich("PROJ-1a2b3c4d", Pruefe.IstTyp<MdFundLink>(Inlines("`PROJ-1a2b3c4d`").Single()).FundId);
        Pruefe.Gleich("MdCodeInline", Typen(Inlines("`PROJ-1a2b3c4d mehr`")));

        foreach (var falsch in new[] { "XPERS-1a2b3c4d", "PERS-1a2b3c4dz", "PERS-12345", "pers-1a2b3c4d", "PERS_1a2b3c4d", "PERS-1a2b3c4d_x", "ABC-1a2b3c4d" })
        {
            Pruefe.Falsch(Inlines(falsch).OfType<MdFundLink>().Any(), falsch);
        }

        Pruefe.Wahr(MarkdownParser.IstFundId("PERS-1a2b3c4d"));
        Pruefe.Falsch(MarkdownParser.IstFundId(" PERS-1a2b3c4d"));
        Pruefe.Falsch(MarkdownParser.IstFundId("PERS-1a2b3c4d x"));
        Pruefe.Falsch(MarkdownParser.IstFundId(null));
        Pruefe.Gleich(2, MarkdownParser.FundIdsFinden("a PERS-1a2b3c4d b SYS-abcdef01").Count);
    }

    [Test]
    public void UnsichtbareZeichenWerdenSichtbar()
    {
        Pruefe.Gleich("a⟦U+202E⟧b⟦U+200B⟧c", Flach(Inlines("a" + Rlo + "b" + Zwsp + "c")));
        Pruefe.Gleich("1 000", Flach(Inlines("1" + Nbsp + "000")), "NBSP wird ein normales Leerzeichen");
        Pruefe.Gleich("a b c", Flach(Inlines("a" + (char)0x2003 + "b" + (char)0x3000 + "c")));
        Pruefe.Gleich("a⟦U+000D⟧b", Flach(Inlines("a\rb")));
        Pruefe.Gleich("MdText MdUmbruch MdText", Typen(Inlines("a\r\nb")));
        Pruefe.Gleich("Titel⟦U+202E⟧", Flach(((MdUeberschrift)Bloecke("# Titel" + Rlo).Single()).Inhalt));
        Pruefe.Gleich("", MarkdownParser.AnzeigeText(null));
        Pruefe.Gleich("Grüße", MarkdownParser.AnzeigeText("Grüße"));
    }

    [Test]
    public void TiefeVerschachtelungOhneAbsturz()
    {
        Schnell("1000 >", () =>
        {
            var b = Bloecke(new string('>', 1000) + " tief");
            Pruefe.Gleich(1, b.Count);
            Pruefe.IstTyp<MdZitat>(b[0]);
        });
        Schnell("1000 > mit Leerzeichen", () => Bloecke(string.Concat(Enumerable.Repeat("> ", 1000)) + "tief"));
        Schnell("1000 Zeilen >", () => Bloecke(string.Join("\n", Enumerable.Range(1, 1000).Select(i => new string('>', i)))));
        Schnell("verschachtelte Listen", () => Bloecke(string.Join("\n", Enumerable.Range(0, 1000).Select(i => new string(' ', 2 * (i % 50)) + "- x"))));
        Schnell("verschachtelte Betonung", () => Bloecke(string.Concat(Enumerable.Repeat("**a *b ", 2000))));
        Schnell("verschachtelte Links", () => Bloecke(string.Concat(Enumerable.Repeat("[", 5000)) + "x" + string.Concat(Enumerable.Repeat("](https://example.com)", 5000))));
    }

    [Test]
    public void GrosseEingabenSindSchnell()
    {
        const int N = 200_000;
        foreach (var (name, text) in new (string, string)[]
        {
            ("Sterne", new string('*', N)),
            ("Stern-Buchstabe", string.Concat(Enumerable.Repeat("*a", N / 2))),
            ("Doppelstern", string.Concat(Enumerable.Repeat("**a", N / 3))),
            ("Backticks", new string('`', N)),
            ("Backtick-Buchstabe", string.Concat(Enumerable.Repeat("`a", N / 2))),
            ("ungleiche Backticks", string.Concat(Enumerable.Repeat("`` a `", N / 6))),
            ("Klammern", new string('[', N)),
            ("offene Links", string.Concat(Enumerable.Repeat("[a](", N / 4))),
            ("Bilder", string.Concat(Enumerable.Repeat("![", N / 2))),
            ("Spitzklammern", string.Concat(Enumerable.Repeat("<http", N / 5))),
            ("URLs", string.Concat(Enumerable.Repeat("https://a.b/", N / 12))),
            ("Fund-Ids", string.Concat(Enumerable.Repeat("PERS-", N / 5))),
            ("Tabellen", string.Concat(Enumerable.Repeat("|", N))),
            ("Zeilen", string.Concat(Enumerable.Repeat("a\n", N / 2))),
            ("Listen", string.Concat(Enumerable.Repeat("- ", N / 2))),
            ("Zaeune", string.Concat(Enumerable.Repeat("```\n", N / 4))),
            ("Steuerzeichen", string.Concat(Enumerable.Repeat(Rlo.ToString(), N))),
        })
        {
            Schnell(name, () => Bloecke(text));
        }
    }

    [Test]
    public void ZuLangeAntwortWirdGekuerzt()
    {
        var text = new string('a', MarkdownParser.MaxZeichen + 50_000);
        var b = Bloecke(text);
        var letzter = Pruefe.IstTyp<MdAbsatz>(b[^1]);
        Pruefe.Gleich("…", Flach(letzter.Inhalt));
        Pruefe.Gleich(MarkdownParser.MaxZeichen, Flach(((MdAbsatz)b[0]).Inhalt).Length);
    }
}
