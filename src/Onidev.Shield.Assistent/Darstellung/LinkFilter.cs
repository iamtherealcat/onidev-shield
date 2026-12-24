namespace Onidev.Shield.Assistent.Darstellung;

internal static class LinkFilter
{
    public const int MaxLaenge = 2000;

    public static bool Pruefen(string? text, out Uri? uri)
    {
        uri = null;
        var t = text?.Trim();
        if (string.IsNullOrEmpty(t) || t.Length > MaxLaenge)
        {
            return false;
        }
        foreach (var c in t)
        {
            if (char.IsControl(c) || char.IsWhiteSpace(c))
            {
                return false;
            }
        }
        if (!Uri.TryCreate(t, UriKind.Absolute, out var u) || !IstErlaubt(u))
        {
            return false;
        }
        uri = u;
        return true;
    }

    public static bool IstErlaubt(Uri? uri) =>
        uri is { IsAbsoluteUri: true }
        && (string.Equals(uri.Scheme, Uri.UriSchemeHttps, StringComparison.Ordinal)
            || string.Equals(uri.Scheme, Uri.UriSchemeHttp, StringComparison.Ordinal))
        && !uri.IsUnc
        && !uri.IsFile
        && string.IsNullOrEmpty(uri.UserInfo)
        && !string.IsNullOrEmpty(uri.Host)
        && uri.OriginalString.Length <= MaxLaenge;

    public static string HostAnzeige(Uri uri)
    {
        ArgumentNullException.ThrowIfNull(uri);
        try
        {
            return uri.IdnHost;
        }
        catch (InvalidOperationException)
        {
            return uri.Host;
        }
    }
}
