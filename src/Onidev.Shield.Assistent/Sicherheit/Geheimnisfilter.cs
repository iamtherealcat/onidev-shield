using System.Text.RegularExpressions;

namespace Onidev.Shield.Assistent.Sicherheit;

internal static partial class Geheimnisfilter
{
    public static string Schwaerzen(string? text)
    {
        if (string.IsNullOrEmpty(text))
        {
            return text ?? "";
        }
        var ohneSchluessel = SchluesselMuster().Replace(text, "sk-ant-…");
        return KopfMuster().Replace(ohneSchluessel, m => m.Groups[1].Value + "…");
    }

    [GeneratedRegex(@"sk-ant-[A-Za-z0-9_\-]+", RegexOptions.CultureInvariant)]
    private static partial Regex SchluesselMuster();

    [GeneratedRegex(@"((?:x-api-key|authorization)\s*[:=]\s*)(?:bearer\s+)?\S+", RegexOptions.CultureInvariant | RegexOptions.IgnoreCase)]
    private static partial Regex KopfMuster();
}
