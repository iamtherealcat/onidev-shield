using Onidev.Shield.Core.Infrastruktur;

namespace Onidev.Shield.Assistent.Sicherheit;

internal static class NetzwerkPfade
{
    public const string Meldung = "Netzwerkpfad, nicht geprüft";

    public const string GeraeteMeldung = "Gerätepfad, nicht geprüft";

    public static bool IstNetzwerkForm(string pfad)
    {
        ArgumentNullException.ThrowIfNull(pfad);
        return IstNetzwerkText(pfad) || PfadPruefung.IstNetzwerkForm(pfad);
    }

    public static bool IstNetzwerkpfad(string pfad) => NetzwerkGrund(pfad) is not null;

    public static string? NetzwerkGrund(string pfad)
    {
        ArgumentNullException.ThrowIfNull(pfad);
        return IstNetzwerkText(pfad) ? Meldung : PfadPruefung.NetzwerkGrund(pfad);
    }

    private static readonly string[] UrlSchemata =
    [
        "file:", "http:", "https:", "ftp:", "ftps:", "sftp:", "smb:", "cifs:", "nfs:", "dav:", "davs:", "webdav:", "afp:",
        "ws:", "wss:", "ldap:",
    ];

    private static readonly string[] NetzGeraete =
    [
        @"\Device\LanmanRedirector", @"\Device\Mup", @"\Device\WebDavRedirector", @"\Device\RdpDr", @"\Device\WinDfs",
        @"\Device\VBoxMiniRdr", @"\Device\P9Rdr", @"\??\UNC\", @"\GLOBAL??\UNC\", @"\DosDevices\UNC\",
    ];

    private static readonly string[] NetzGeraeteRest =
    [
        @"GLOBALROOT\Device\Mup", @"GLOBALROOT\Device\LanmanRedirector", @"GLOBALROOT\Device\WebDavRedirector",
        @"GLOBALROOT\Device\RdpDr", @"GLOBALROOT\??\UNC", @"GLOBALROOT\GLOBAL??\UNC", "Mup",
    ];

    public static bool IstNetzwerkText(string pfad)
    {
        ArgumentNullException.ThrowIfNull(pfad);
        var s = pfad.TrimStart();
        foreach (var schema in UrlSchemata)
        {
            if (s.StartsWith(schema, StringComparison.OrdinalIgnoreCase))
            {
                return true;
            }
        }
        if (s.Length >= 2 && IstTrenner(s[0]) && IstTrenner(s[1]))
        {
            if (s.Length >= 4 && (s[2] == '?' || s[2] == '.') && IstTrenner(s[3]))
            {
                return GeraeteRestIstNetz(s[4..]);
            }
            return true;
        }
        if (s.Length >= 4 && IstTrenner(s[0]) && s[1] == '?' && s[2] == '?' && IstTrenner(s[3]))
        {
            return GeraeteRestIstNetz(s[4..]);
        }
        return false;
    }

    public static bool IstGeraetePfad(string pfad)
    {
        ArgumentNullException.ThrowIfNull(pfad);
        var s = pfad.TrimStart();
        if (s.Length < 4)
        {
            return false;
        }
        var doppelt = IstTrenner(s[0]) && IstTrenner(s[1]) && (s[2] == '?' || s[2] == '.') && IstTrenner(s[3]);
        var ntPraefix = IstTrenner(s[0]) && s[1] == '?' && s[2] == '?' && IstTrenner(s[3]);
        return doppelt || ntPraefix;
    }

    public static bool IstNetzGeraet(string? dosZiel)
    {
        if (string.IsNullOrEmpty(dosZiel))
        {
            return false;
        }
        foreach (var praefix in NetzGeraete)
        {
            if (dosZiel.StartsWith(praefix, StringComparison.OrdinalIgnoreCase))
            {
                return true;
            }
        }
        return dosZiel.Contains(@"\;", StringComparison.Ordinal);
    }

    private static bool GeraeteRestIstNetz(string rest)
    {
        var unc = rest.StartsWith("UNC", StringComparison.OrdinalIgnoreCase) && (rest.Length == 3 || IstTrenner(rest[3]));
        if (unc)
        {
            return true;
        }
        var einheitlich = rest.Replace('/', '\\');
        foreach (var praefix in NetzGeraeteRest)
        {
            if (einheitlich.StartsWith(praefix, StringComparison.OrdinalIgnoreCase))
            {
                return true;
            }
        }
        return false;
    }

    private static bool IstTrenner(char c) => c is '\\' or '/';
}
