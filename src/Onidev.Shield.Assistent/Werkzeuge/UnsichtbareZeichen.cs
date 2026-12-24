using System.Globalization;
using System.Text;

namespace Onidev.Shield.Assistent.Werkzeuge;

internal static class UnsichtbareZeichen
{
    public static string SichtbarMachen(string? text)
    {
        if (string.IsNullOrEmpty(text))
        {
            return text ?? "";
        }
        if (!BrauchtArbeit(text))
        {
            return text;
        }
        var sb = new StringBuilder(text.Length + 32);
        for (var i = 0; i < text.Length; i++)
        {
            var c = text[i];
            if (c == '\r' && i + 1 < text.Length && text[i + 1] == '\n')
            {
                continue;
            }
            if (char.IsHighSurrogate(c) && i + 1 < text.Length && char.IsLowSurrogate(text[i + 1]))
            {
                var cp = char.ConvertToUtf32(c, text[i + 1]);
                if (IstUnsichtbar(cp))
                {
                    Markieren(sb, cp);
                }
                else
                {
                    sb.Append(c).Append(text[i + 1]);
                }
                i++;
                continue;
            }
            if (char.IsSurrogate(c) || IstUnsichtbar(c))
            {
                Markieren(sb, c);
            }
            else
            {
                sb.Append(c);
            }
        }
        return sb.ToString();
    }

    public static int Zaehlen(string? text)
    {
        if (string.IsNullOrEmpty(text))
        {
            return 0;
        }
        var anzahl = 0;
        for (var i = 0; i < text.Length; i++)
        {
            var c = text[i];
            if (c == '\r' && i + 1 < text.Length && text[i + 1] == '\n')
            {
                continue;
            }
            if (char.IsHighSurrogate(c) && i + 1 < text.Length && char.IsLowSurrogate(text[i + 1]))
            {
                if (IstUnsichtbar(char.ConvertToUtf32(c, text[i + 1])))
                {
                    anzahl++;
                }
                i++;
                continue;
            }
            if (char.IsSurrogate(c) || IstUnsichtbar(c))
            {
                anzahl++;
            }
        }
        return anzahl;
    }

    internal static bool IstUnsichtbar(int cp)
    {
        if (cp is '\n' or '\t')
        {
            return false;
        }
        if (cp < 0x20 || cp == 0x7F || cp is >= 0x80 and <= 0x9F)
        {
            return true;
        }
        if (cp < 0xA0)
        {
            return false;
        }
        if (cp is 0x00A0 or 0x00AD or 0x034F or 0x061C or 0x115F or 0x1160 or 0x17B4 or 0x17B5 or 0x180E or 0x2800
            or 0x3000 or 0x3164 or 0xFEFF or 0xFFA0
            or >= 0x2000 and <= 0x200F
            or >= 0x2028 and <= 0x202F
            or >= 0x205F and <= 0x206F
            or >= 0xFE00 and <= 0xFE0F
            or >= 0xFFF0 and <= 0xFFFB
            or >= 0xE0000 and <= 0xE007F
            or >= 0xE0100 and <= 0xE01EF)
        {
            return true;
        }
        if (cp is >= 0xD800 and <= 0xDFFF)
        {
            return true;
        }
        return CharUnicodeInfo.GetUnicodeCategory(cp) is UnicodeCategory.Format or UnicodeCategory.LineSeparator
            or UnicodeCategory.ParagraphSeparator or UnicodeCategory.SpaceSeparator;
    }

    private static bool BrauchtArbeit(string text)
    {
        foreach (var c in text)
        {
            if (c == '\r' || char.IsSurrogate(c) || IstUnsichtbar(c))
            {
                return true;
            }
        }
        return false;
    }

    private static void Markieren(StringBuilder sb, int cp) =>
        sb.Append("⟦U+").Append(cp.ToString("X4", CultureInfo.InvariantCulture)).Append('⟧');
}
