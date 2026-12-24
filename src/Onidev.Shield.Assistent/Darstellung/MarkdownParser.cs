using System.Globalization;
using System.Text;
using System.Text.RegularExpressions;
using Onidev.Shield.Assistent.Werkzeuge;

namespace Onidev.Shield.Assistent.Darstellung;

internal abstract record MdBlock;

internal sealed record MdUeberschrift(int Ebene, IReadOnlyList<MdInline> Inhalt) : MdBlock;

internal sealed record MdAbsatz(IReadOnlyList<MdInline> Inhalt) : MdBlock;

internal sealed record MdListe(bool Nummeriert, int Start, IReadOnlyList<MdListenPunkt> Punkte) : MdBlock;

internal sealed record MdListenPunkt(IReadOnlyList<MdBlock> Bloecke);

internal sealed record MdCode(string Text) : MdBlock;

internal sealed record MdZitat(IReadOnlyList<MdBlock> Bloecke) : MdBlock;

internal sealed record MdTrennlinie : MdBlock;

internal sealed record MdTabelle(IReadOnlyList<IReadOnlyList<MdInline>> Kopf, IReadOnlyList<IReadOnlyList<IReadOnlyList<MdInline>>> Zeilen) : MdBlock;

internal abstract record MdInline;

internal sealed record MdText(string Text) : MdInline;

internal sealed record MdFett(IReadOnlyList<MdInline> Inhalt) : MdInline;

internal sealed record MdKursiv(IReadOnlyList<MdInline> Inhalt) : MdInline;

internal sealed record MdCodeInline(string Text) : MdInline;

internal sealed record MdWebLink(string Text, Uri Ziel) : MdInline;

internal sealed record MdFundLink(string Text, string FundId) : MdInline;

internal sealed record MdUmbruch : MdInline;

internal static partial class MarkdownParser
{
    public const int MaxZeichen = 200_000;
    private const int MaxBlockTiefe = 6;
    private const int MaxInlineTiefe = 8;
    private const int MaxTabellenSpalten = 12;
    private const int MaxTabellenZeilen = 300;
    private const int MaxLinkTextLaenge = 500;

    [GeneratedRegex(@"\G(?<![A-Za-z0-9_-])(?:PERS|SYS|PROJ|BIB|ENG)-[0-9A-Fa-f]{6,64}(?:-[0-9]{1,3})?(?![A-Za-z0-9_-])", RegexOptions.CultureInvariant)]
    private static partial Regex FundIdHier();

    [GeneratedRegex(@"(?<![A-Za-z0-9_-])(?:PERS|SYS|PROJ|BIB|ENG)-[0-9A-Fa-f]{6,64}(?:-[0-9]{1,3})?(?![A-Za-z0-9_-])", RegexOptions.CultureInvariant)]
    private static partial Regex FundIdSuche();

    [GeneratedRegex(@"^[ \t]*\|?[ \t]*:?-+:?[ \t]*(\|[ \t]*:?-+:?[ \t]*)*\|?[ \t]*$", RegexOptions.CultureInvariant)]
    private static partial Regex TabellenTrenner();

    public static MatchCollection FundIdsFinden(string text) => FundIdSuche().Matches(text ?? "");

    public static bool IstFundId(string? text)
    {
        if (string.IsNullOrEmpty(text))
        {
            return false;
        }
        var m = FundIdSuche().Match(text);
        return m.Success && m.Index == 0 && m.Length == text.Length;
    }

    public static string AnzeigeText(string? text)
    {
        if (string.IsNullOrEmpty(text))
        {
            return "";
        }
        var sb = new StringBuilder(text.Length);
        foreach (var c in text.Replace("\r\n", "\n", StringComparison.Ordinal))
        {
            sb.Append(c is '\u00A0' or '\u202F' or '\u205F' or '\u3000' or (>= '\u2000' and <= '\u200A') ? ' ' : c);
        }
        return UnsichtbareZeichen.SichtbarMachen(sb.ToString());
    }

    public static IReadOnlyList<MdBlock> Parsen(string? markdown)
    {
        if (string.IsNullOrEmpty(markdown))
        {
            return [];
        }
        var text = markdown;
        if (text.Length > MaxZeichen)
        {
            var schnitt = char.IsHighSurrogate(text[MaxZeichen - 1]) ? MaxZeichen - 1 : MaxZeichen;
            text = text[..schnitt] + "\n\n…";
        }
        var zeilen = AnzeigeText(text).Split('\n');
        for (var i = 0; i < zeilen.Length; i++)
        {
            zeilen[i] = TabsAmAnfangErsetzen(zeilen[i]);
        }
        return Bloecke(zeilen, 0);
    }

    internal static List<MdInline> Inlines(string text, int tiefe = 0) => new InlineLeser(text ?? "", tiefe).Lesen();

    internal static string Flach(IEnumerable<MdInline> inlines)
    {
        var sb = new StringBuilder();
        foreach (var x in inlines)
        {
            switch (x)
            {
                case MdText t:
                    sb.Append(t.Text);
                    break;
                case MdFett f:
                    sb.Append(Flach(f.Inhalt));
                    break;
                case MdKursiv k:
                    sb.Append(Flach(k.Inhalt));
                    break;
                case MdCodeInline c:
                    sb.Append(c.Text);
                    break;
                case MdWebLink w:
                    sb.Append(w.Text);
                    break;
                case MdFundLink l:
                    sb.Append(l.Text);
                    break;
                case MdUmbruch:
                    sb.Append(' ');
                    break;
            }
        }
        return sb.ToString();
    }

    private static List<MdBlock> Bloecke(IReadOnlyList<string> zeilen, int tiefe)
    {
        var bloecke = new List<MdBlock>();
        var i = 0;
        while (i < zeilen.Count)
        {
            var zeile = zeilen[i];
            if (IstLeer(zeile))
            {
                i++;
                continue;
            }

            if (ZaunBeginn(zeile, out var zaunZeichen, out var zaunLaenge, out var zaunEinzug))
            {
                var code = new StringBuilder();
                i++;
                var erste = true;
                while (i < zeilen.Count && !ZaunEnde(zeilen[i], zaunZeichen, zaunLaenge))
                {
                    if (!erste)
                    {
                        code.Append('\n');
                    }
                    code.Append(EinzugEntfernen(zeilen[i], zaunEinzug));
                    erste = false;
                    i++;
                }
                i++;
                bloecke.Add(new MdCode(code.ToString()));
                continue;
            }

            if (Ueberschrift(zeile, out var ebene, out var titel))
            {
                bloecke.Add(new MdUeberschrift(ebene, Inlines(titel)));
                i++;
                continue;
            }

            if (IstTrennlinie(zeile))
            {
                bloecke.Add(new MdTrennlinie());
                i++;
                continue;
            }

            if (ZitatZeile(zeile, out _))
            {
                var innen = new List<string>();
                while (i < zeilen.Count && ZitatZeile(zeilen[i], out var rest))
                {
                    innen.Add(rest);
                    i++;
                }
                if (tiefe < MaxBlockTiefe)
                {
                    bloecke.Add(new MdZitat(Bloecke(innen, tiefe + 1)));
                }
                else
                {
                    bloecke.Add(new MdAbsatz(Inlines(string.Join('\n', innen))));
                }
                continue;
            }

            if (ListenPunkt(zeile, out _, out _, out _, out _))
            {
                var (liste, weiter) = ListeLesen(zeilen, i, tiefe);
                bloecke.Add(liste);
                i = weiter;
                continue;
            }

            if (i + 1 < zeilen.Count && TabellenBeginn(zeile, zeilen[i + 1], out var kopfZellen))
            {
                var spalten = Math.Min(kopfZellen.Count, MaxTabellenSpalten);
                var kopf = new List<IReadOnlyList<MdInline>>(spalten);
                for (var s = 0; s < spalten; s++)
                {
                    kopf.Add(Inlines(kopfZellen[s]));
                }
                var reihen = new List<IReadOnlyList<IReadOnlyList<MdInline>>>();
                i += 2;
                while (i < zeilen.Count && !IstLeer(zeilen[i]) && zeilen[i].Contains('|') && !UnterbrichtAbsatz(zeilen[i]))
                {
                    if (reihen.Count < MaxTabellenZeilen)
                    {
                        var zellen = Zellen(zeilen[i]);
                        var reihe = new List<IReadOnlyList<MdInline>>(spalten);
                        for (var s = 0; s < spalten; s++)
                        {
                            reihe.Add(s < zellen.Count ? Inlines(zellen[s]) : new List<MdInline>());
                        }
                        reihen.Add(reihe);
                    }
                    i++;
                }
                bloecke.Add(new MdTabelle(kopf, reihen));
                continue;
            }

            var absatz = new StringBuilder(zeile.Trim());
            i++;
            while (i < zeilen.Count && !IstLeer(zeilen[i]) && !UnterbrichtAbsatz(zeilen[i]))
            {
                absatz.Append('\n').Append(zeilen[i].Trim());
                i++;
            }
            bloecke.Add(new MdAbsatz(Inlines(absatz.ToString())));
        }
        return bloecke;
    }

    private static (MdListe Liste, int Weiter) ListeLesen(IReadOnlyList<string> zeilen, int i, int tiefe)
    {
        ListenPunkt(zeilen[i], out var nummeriert, out var start, out _, out _);
        var punkte = new List<MdListenPunkt>();
        while (i < zeilen.Count && !IstTrennlinie(zeilen[i])
            && ListenPunkt(zeilen[i], out var art, out _, out var einzug, out var inhalt) && art == nummeriert)
        {
            var markeEinzug = Einzug(zeilen[i]);
            var teile = new List<string> { inhalt };
            i++;
            var leerDavor = false;
            while (i < zeilen.Count)
            {
                var z = zeilen[i];
                if (IstLeer(z))
                {
                    teile.Add("");
                    leerDavor = true;
                    i++;
                    continue;
                }
                var e = Einzug(z);
                if (e >= einzug || (e > markeEinzug && ListenPunkt(z, out _, out _, out _, out _)))
                {
                    teile.Add(z[Math.Min(e, einzug)..]);
                    leerDavor = false;
                    i++;
                    continue;
                }
                if (leerDavor || UnterbrichtAbsatz(z))
                {
                    break;
                }
                teile.Add(z.TrimStart());
                i++;
            }
            while (teile.Count > 0 && IstLeer(teile[^1]))
            {
                teile.RemoveAt(teile.Count - 1);
            }
            List<MdBlock> bloecke;
            if (tiefe < MaxBlockTiefe)
            {
                bloecke = Bloecke(teile, tiefe + 1);
            }
            else
            {
                bloecke = [new MdAbsatz(Inlines(string.Join('\n', teile)))];
            }
            punkte.Add(new MdListenPunkt(bloecke));
        }
        return (new MdListe(nummeriert, start, punkte), i);
    }

    private static bool IstLeer(string z) => string.IsNullOrWhiteSpace(z);

    private static int Einzug(string z)
    {
        var i = 0;
        while (i < z.Length && z[i] == ' ')
        {
            i++;
        }
        return i;
    }

    private static string TabsAmAnfangErsetzen(string zeile)
    {
        var ende = 0;
        while (ende < zeile.Length && zeile[ende] is ' ' or '\t')
        {
            ende++;
        }
        if (zeile.AsSpan(0, ende).IndexOf('\t') < 0)
        {
            return zeile;
        }
        var sb = new StringBuilder(zeile.Length + 8);
        var spalte = 0;
        for (var j = 0; j < ende; j++)
        {
            if (zeile[j] == '\t')
            {
                var n = 4 - (spalte % 4);
                sb.Append(' ', n);
                spalte += n;
            }
            else
            {
                sb.Append(' ');
                spalte++;
            }
        }
        sb.Append(zeile, ende, zeile.Length - ende);
        return sb.ToString();
    }

    private static string EinzugEntfernen(string z, int einzug)
    {
        var n = 0;
        while (n < einzug && n < z.Length && z[n] == ' ')
        {
            n++;
        }
        return z[n..];
    }

    private static bool ZaunBeginn(string z, out char zeichen, out int laenge, out int einzug)
    {
        zeichen = '\0';
        laenge = 0;
        einzug = Einzug(z);
        if (einzug > 3 || einzug >= z.Length)
        {
            return false;
        }
        var c = z[einzug];
        if (c is not ('`' or '~'))
        {
            return false;
        }
        var n = 0;
        while (einzug + n < z.Length && z[einzug + n] == c)
        {
            n++;
        }
        if (n < 3 || (c == '`' && z.AsSpan(einzug + n).IndexOf('`') >= 0))
        {
            return false;
        }
        zeichen = c;
        laenge = n;
        return true;
    }

    private static bool ZaunEnde(string z, char zeichen, int laenge)
    {
        var e = Einzug(z);
        if (e > 3)
        {
            return false;
        }
        var n = 0;
        while (e + n < z.Length && z[e + n] == zeichen)
        {
            n++;
        }
        return n >= laenge && string.IsNullOrWhiteSpace(z[(e + n)..]);
    }

    private static bool Ueberschrift(string z, out int ebene, out string titel)
    {
        ebene = 0;
        titel = "";
        var e = Einzug(z);
        if (e > 3)
        {
            return false;
        }
        var n = 0;
        while (e + n < z.Length && z[e + n] == '#')
        {
            n++;
        }
        if (n is < 1 or > 6)
        {
            return false;
        }
        var rest = z[(e + n)..];
        if (rest.Length > 0 && rest[0] is not (' ' or '\t'))
        {
            return false;
        }
        rest = rest.Trim();
        var ende = rest.Length;
        while (ende > 0 && rest[ende - 1] == '#')
        {
            ende--;
        }
        if (ende < rest.Length && (ende == 0 || rest[ende - 1] == ' '))
        {
            rest = rest[..ende].TrimEnd();
        }
        ebene = n;
        titel = rest;
        return true;
    }

    private static bool IstTrennlinie(string z)
    {
        var e = Einzug(z);
        if (e > 3 || e >= z.Length)
        {
            return false;
        }
        var c = z[e];
        if (c is not ('-' or '*' or '_'))
        {
            return false;
        }
        var n = 0;
        for (var i = e; i < z.Length; i++)
        {
            if (z[i] == c)
            {
                n++;
            }
            else if (z[i] is not (' ' or '\t'))
            {
                return false;
            }
        }
        return n >= 3;
    }

    private static bool ZitatZeile(string z, out string rest)
    {
        rest = "";
        var e = Einzug(z);
        if (e > 3 || e >= z.Length || z[e] != '>')
        {
            return false;
        }
        var p = e + 1;
        if (p < z.Length && z[p] == ' ')
        {
            p++;
        }
        rest = z[p..];
        return true;
    }

    private static bool ListenPunkt(string z, out bool nummeriert, out int start, out int inhaltEinzug, out string inhalt)
    {
        nummeriert = false;
        start = 1;
        inhaltEinzug = 0;
        inhalt = "";
        var e = Einzug(z);
        if (e > 3 || e >= z.Length)
        {
            return false;
        }
        int p;
        if (z[e] is '-' or '*' or '+')
        {
            p = e + 1;
        }
        else
        {
            var d = e;
            while (d < z.Length && d - e < 3 && char.IsAsciiDigit(z[d]))
            {
                d++;
            }
            if (d == e || d >= z.Length || z[d] is not ('.' or ')')
                || !int.TryParse(z.AsSpan(e, d - e), NumberStyles.None, CultureInfo.InvariantCulture, out start))
            {
                return false;
            }
            nummeriert = true;
            p = d + 1;
        }
        if (p < z.Length && z[p] is not (' ' or '\t'))
        {
            return false;
        }
        var leer = 0;
        while (p + leer < z.Length && z[p + leer] is ' ' or '\t')
        {
            leer++;
        }
        if (p + leer >= z.Length)
        {
            inhaltEinzug = p + 1;
            return true;
        }
        if (leer > 4)
        {
            leer = 1;
        }
        inhaltEinzug = p + leer;
        inhalt = z[inhaltEinzug..];
        return true;
    }

    private static bool UnterbrichtAbsatz(string z) =>
        ZaunBeginn(z, out _, out _, out _)
        || Ueberschrift(z, out _, out _)
        || IstTrennlinie(z)
        || ZitatZeile(z, out _)
        || (ListenPunkt(z, out _, out _, out _, out var inhalt) && inhalt.Length > 0);

    private static bool TabellenBeginn(string kopf, string trenner, out List<string> kopfZellen)
    {
        kopfZellen = [];
        if (!kopf.Contains('|') || !trenner.Contains('-') || !TabellenTrenner().IsMatch(trenner))
        {
            return false;
        }
        kopfZellen = Zellen(kopf);
        return kopfZellen.Count > 0 && kopfZellen.Count == Zellen(trenner).Count;
    }

    private static List<string> Zellen(string zeile)
    {
        var t = zeile.Trim();
        if (t.StartsWith('|'))
        {
            t = t[1..];
        }
        if (t.EndsWith('|') && !t.EndsWith("\\|", StringComparison.Ordinal))
        {
            t = t[..^1];
        }
        var zellen = new List<string>();
        var sb = new StringBuilder();
        for (var i = 0; i < t.Length; i++)
        {
            if (t[i] == '\\' && i + 1 < t.Length && t[i + 1] == '|')
            {
                sb.Append("\\|");
                i++;
                continue;
            }
            if (t[i] == '|')
            {
                zellen.Add(sb.ToString().Trim());
                sb.Clear();
                continue;
            }
            sb.Append(t[i]);
        }
        zellen.Add(sb.ToString().Trim());
        return zellen;
    }

    private static bool IstAsciiSatzzeichen(char c) =>
        c is (>= '!' and <= '/') or (>= ':' and <= '@') or (>= '[' and <= '`') or (>= '{' and <= '~');

    private sealed class InlineLeser(string s, int tiefe)
    {
        private readonly List<MdInline> _ergebnis = [];
        private readonly StringBuilder _text = new();
        private int _keinFettAb = int.MaxValue;
        private int _keinKursivAb = int.MaxValue;
        private Dictionary<int, int>? _keinCodeAb;

        public List<MdInline> Lesen()
        {
            var i = 0;
            while (i < s.Length)
            {
                var c = s[i];
                switch (c)
                {
                    case '\\' when i + 1 < s.Length && s[i + 1] == '\n':
                        Abschliessen();
                        _ergebnis.Add(new MdUmbruch());
                        i += 2;
                        continue;
                    case '\\' when i + 1 < s.Length && IstAsciiSatzzeichen(s[i + 1]):
                        _text.Append(s[i + 1]);
                        i += 2;
                        continue;
                    case '`':
                    {
                        if (CodeSpan(i, out var code, out var ende))
                        {
                            Abschliessen();
                            _ergebnis.Add(IstFundId(code) ? new MdFundLink(code, code) : new MdCodeInline(code));
                            i = ende;
                            continue;
                        }
                        var n = Lauf(i, '`');
                        _text.Append('`', n);
                        i += n;
                        continue;
                    }
                    case '!' when i + 1 < s.Length && s[i + 1] == '[':
                    {
                        if (Link(i + 1, out var alt, out _, out var ende))
                        {
                            _text.Append(tiefe < MaxInlineTiefe ? Flach(Inlines(alt, tiefe + 1)) : alt);
                            i = ende;
                            continue;
                        }
                        break;
                    }
                    case '[':
                    {
                        if (Link(i, out var linkText, out var ziel, out var ende))
                        {
                            Abschliessen();
                            LinkHinzufuegen(linkText, ziel);
                            i = ende;
                            continue;
                        }
                        break;
                    }
                    case '<':
                    {
                        if (AutoLink(i, out var uri, out var ende))
                        {
                            Abschliessen();
                            _ergebnis.Add(new MdWebLink(uri.OriginalString, uri));
                            i = ende;
                            continue;
                        }
                        break;
                    }
                    case '*':
                    {
                        if (Betonung(ref i))
                        {
                            continue;
                        }
                        var n = Lauf(i, '*');
                        _text.Append('*', n);
                        i += n;
                        continue;
                    }
                    case '\n':
                        Abschliessen();
                        _ergebnis.Add(new MdUmbruch());
                        i++;
                        continue;
                    case 'h' or 'H':
                    {
                        if (NackteUrl(i, out var uri, out var ende))
                        {
                            Abschliessen();
                            _ergebnis.Add(new MdWebLink(s[i..ende], uri));
                            i = ende;
                            continue;
                        }
                        break;
                    }
                    case 'P' or 'S' or 'B' or 'E':
                    {
                        var m = FundIdHier().Match(s, i);
                        if (m.Success)
                        {
                            Abschliessen();
                            _ergebnis.Add(new MdFundLink(m.Value, m.Value));
                            i += m.Length;
                            continue;
                        }
                        break;
                    }
                }
                _text.Append(c);
                i++;
            }
            Abschliessen();
            return _ergebnis;
        }

        private void Abschliessen()
        {
            if (_text.Length > 0)
            {
                _ergebnis.Add(new MdText(_text.ToString()));
                _text.Clear();
            }
        }

        private int Lauf(int i, char c)
        {
            var n = 0;
            while (i + n < s.Length && s[i + n] == c)
            {
                n++;
            }
            return n;
        }

        private bool CodeSpan(int i, out string inhalt, out int ende)
        {
            inhalt = "";
            ende = i;
            var n = Lauf(i, '`');
            if (_keinCodeAb is not null && _keinCodeAb.TryGetValue(n, out var ab) && i >= ab)
            {
                return false;
            }
            var j = i + n;
            while (j < s.Length)
            {
                if (s[j] != '`')
                {
                    j++;
                    continue;
                }
                var m = Lauf(j, '`');
                if (m == n)
                {
                    var roh = s[(i + n)..j].Replace('\n', ' ');
                    if (roh.Length >= 2 && roh[0] == ' ' && roh[^1] == ' ' && !string.IsNullOrWhiteSpace(roh))
                    {
                        roh = roh[1..^1];
                    }
                    inhalt = roh;
                    ende = j + m;
                    return true;
                }
                j += m;
            }
            _keinCodeAb ??= new Dictionary<int, int>();
            _keinCodeAb.TryAdd(n, i);
            return false;
        }

        private bool Link(int i, out string linkText, out string ziel, out int ende)
        {
            linkText = "";
            ziel = "";
            ende = i;
            var klammern = 0;
            var j = i;
            for (; j < s.Length && j - i <= MaxLinkTextLaenge; j++)
            {
                var c = s[j];
                if (c == '\\')
                {
                    j++;
                    continue;
                }
                if (c == '[')
                {
                    klammern++;
                }
                else if (c == ']' && --klammern == 0)
                {
                    break;
                }
            }
            if (j >= s.Length || s[j] != ']' || klammern != 0)
            {
                return false;
            }
            var k = j + 1;
            if (k >= s.Length || s[k] != '(')
            {
                return false;
            }
            k++;
            while (k < s.Length && s[k] == ' ')
            {
                k++;
            }
            var zielStart = k;
            if (k < s.Length && s[k] == '<')
            {
                var zu = s.IndexOf('>', k + 1, Math.Min(s.Length - k - 1, LinkFilter.MaxLaenge + 2));
                if (zu < 0)
                {
                    return false;
                }
                ziel = s[(k + 1)..zu];
                k = zu + 1;
            }
            else
            {
                var runde = 0;
                while (k < s.Length && k - zielStart <= LinkFilter.MaxLaenge + 1)
                {
                    var c = s[k];
                    if (c is ' ' or '\n' or '\t')
                    {
                        break;
                    }
                    if (c == '(')
                    {
                        runde++;
                    }
                    else if (c == ')')
                    {
                        if (runde == 0)
                        {
                            break;
                        }
                        runde--;
                    }
                    k++;
                }
                ziel = s[zielStart..k];
            }
            while (k < s.Length && s[k] == ' ')
            {
                k++;
            }
            if (k < s.Length && s[k] is '"' or '\'')
            {
                var zu = s.IndexOf(s[k], k + 1);
                if (zu < 0)
                {
                    return false;
                }
                k = zu + 1;
                while (k < s.Length && s[k] == ' ')
                {
                    k++;
                }
            }
            if (k >= s.Length || s[k] != ')')
            {
                return false;
            }
            linkText = s[(i + 1)..j];
            ende = k + 1;
            return true;
        }

        private void LinkHinzufuegen(string linkText, string ziel)
        {
            var innen = tiefe < MaxInlineTiefe ? Inlines(linkText, tiefe + 1) : new List<MdInline> { new MdText(linkText) };
            if (LinkFilter.Pruefen(ziel, out var uri) && uri is not null)
            {
                var text = Flach(innen).Trim();
                _ergebnis.Add(new MdWebLink(text.Length > 0 ? text : uri.OriginalString, uri));
                return;
            }
            _ergebnis.AddRange(innen);
            var z = ziel.Trim();
            if (z.Length > 0 && !z.StartsWith('#'))
            {
                _ergebnis.Add(new MdText(" (" + z + ")"));
            }
        }

        private bool AutoLink(int i, out Uri uri, out int ende)
        {
            uri = null!;
            ende = i;
            if (i + 5 >= s.Length || !s.AsSpan(i + 1).StartsWith("http", StringComparison.OrdinalIgnoreCase))
            {
                return false;
            }
            var zu = s.IndexOf('>', i + 1, Math.Min(s.Length - i - 1, LinkFilter.MaxLaenge + 2));
            if (zu < 0 || !LinkFilter.Pruefen(s[(i + 1)..zu], out var u) || u is null)
            {
                return false;
            }
            uri = u;
            ende = zu + 1;
            return true;
        }

        private bool NackteUrl(int i, out Uri uri, out int ende)
        {
            uri = null!;
            ende = i;
            if (i > 0 && (char.IsLetterOrDigit(s[i - 1]) || s[i - 1] is '/' or '@' or '.'))
            {
                return false;
            }
            var rest = s.AsSpan(i);
            if (!rest.StartsWith("https://", StringComparison.OrdinalIgnoreCase)
                && !rest.StartsWith("http://", StringComparison.OrdinalIgnoreCase))
            {
                return false;
            }
            var j = i;
            while (j < s.Length && j - i <= LinkFilter.MaxLaenge && !char.IsWhiteSpace(s[j])
                && s[j] is not ('<' or '>' or '"' or '`' or '⟦'))
            {
                j++;
            }
            while (j > i)
            {
                var c = s[j - 1];
                if (c is '.' or ',' or ':' or ';' or '!' or '?' or '\'' or '*' or '_' or '~')
                {
                    j--;
                    continue;
                }
                if (c is ')' or ']' or '}')
                {
                    var auf = c == ')' ? '(' : c == ']' ? '[' : '{';
                    var teil = s.AsSpan(i, j - i);
                    if (teil.Count(c) > teil.Count(auf))
                    {
                        j--;
                        continue;
                    }
                }
                break;
            }
            if (!LinkFilter.Pruefen(s[i..j], out var u) || u is null)
            {
                return false;
            }
            uri = u;
            ende = j;
            return true;
        }

        private bool Betonung(ref int i)
        {
            if (tiefe >= MaxInlineTiefe)
            {
                return false;
            }
            var n = Lauf(i, '*');
            if (i + n >= s.Length || char.IsWhiteSpace(s[i + n]))
            {
                return false;
            }
            if (n >= 2 && i < _keinFettAb)
            {
                var k = SchliesserSuchen(i + 2, zwei: true);
                if (k >= 0)
                {
                    var m = Lauf(k, '*');
                    var zu = n >= 3 && m >= 3 ? k + m - 2 : k;
                    Abschliessen();
                    _ergebnis.Add(new MdFett(Inlines(s[(i + 2)..zu], tiefe + 1)));
                    i = zu + 2;
                    return true;
                }
                _keinFettAb = i;
            }
            if (n == 1 && i < _keinKursivAb)
            {
                var k = SchliesserSuchen(i + 1, zwei: false);
                if (k >= 0)
                {
                    Abschliessen();
                    _ergebnis.Add(new MdKursiv(Inlines(s[(i + 1)..k], tiefe + 1)));
                    i = k + 1;
                    return true;
                }
                _keinKursivAb = i;
            }
            return false;
        }

        private int SchliesserSuchen(int start, bool zwei)
        {
            var j = start;
            while (j < s.Length)
            {
                var c = s[j];
                if (c == '\\')
                {
                    j += 2;
                    continue;
                }
                if (c == '`')
                {
                    if (CodeSpan(j, out _, out var ende))
                    {
                        j = ende;
                        continue;
                    }
                    j += Lauf(j, '`');
                    continue;
                }
                if (c == '*')
                {
                    var m = Lauf(j, '*');
                    var passt = zwei ? m >= 2 : m == 1;
                    if (passt && j > start && !char.IsWhiteSpace(s[j - 1]))
                    {
                        return j;
                    }
                    j += m;
                    continue;
                }
                j++;
            }
            return -1;
        }
    }
}
