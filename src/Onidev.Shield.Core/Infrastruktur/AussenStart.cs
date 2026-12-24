using System.ComponentModel;

namespace Onidev.Shield.Core.Infrastruktur;

public interface IAussenStarter
{
    void ShellOeffnen(string ziel);

    void ProgrammStarten(string programm, IReadOnlyList<string> argumente);

    bool UeberDesktopShell(string ziel, string? argumente, out string? fehler);
}

public enum AussenWeg
{
    Direkt,
    DesktopShell,
}

public sealed record AussenErgebnis(bool Geoeffnet, AussenWeg Weg, string? Fehler);

public sealed class AussenStart
{
    public static readonly IReadOnlySet<string> ErlaubteSchemata =
        new HashSet<string>(StringComparer.OrdinalIgnoreCase) { "https", "mailto", "windowsdefender" };

    public static readonly IReadOnlySet<string> ErlaubteEndungen =
        new HashSet<string>(StringComparer.OrdinalIgnoreCase) { ".html", ".htm", ".json", ".txt", ".log" };

    public const string ShellAbgelehntText = "Die Windows-Shell hat die Anfrage nicht angenommen.";

    private readonly IAussenStarter _starter;

    public AussenStart(IAussenStarter starter, bool istAdmin)
    {
        _starter = starter ?? throw new ArgumentNullException(nameof(starter));
        IstAdmin = istAdmin;
    }

    public bool IstAdmin { get; }

    public AussenErgebnis Oeffnen(string ziel)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(ziel);
        if (IstAdmin)
        {
            return MitShell(ziel, null);
        }
        try
        {
            _starter.ShellOeffnen(ziel);
            return new AussenErgebnis(true, AussenWeg.Direkt, null);
        }
        catch (Exception ex) when (ex is Win32Exception or InvalidOperationException or FileNotFoundException or PlatformNotSupportedException)
        {
            return new AussenErgebnis(false, AussenWeg.Direkt, ex.Message);
        }
    }

    public AussenErgebnis ImExplorerZeigen(string explorer, string vollerPfad)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(explorer);
        ArgumentException.ThrowIfNullOrWhiteSpace(vollerPfad);
        if (IstAdmin)
        {
            return MitShell(explorer, "/select,\"" + vollerPfad + "\"");
        }
        try
        {
            _starter.ProgrammStarten(explorer, ["/select," + vollerPfad]);
            return new AussenErgebnis(true, AussenWeg.Direkt, null);
        }
        catch (Exception ex) when (ex is Win32Exception or InvalidOperationException or FileNotFoundException or PlatformNotSupportedException)
        {
            return new AussenErgebnis(false, AussenWeg.Direkt, ex.Message);
        }
    }

    private AussenErgebnis MitShell(string ziel, string? argumente) =>
        _starter.UeberDesktopShell(ziel, argumente, out var fehler)
            ? new AussenErgebnis(true, AussenWeg.DesktopShell, null)
            : new AussenErgebnis(false, AussenWeg.DesktopShell, string.IsNullOrWhiteSpace(fehler) ? ShellAbgelehntText : fehler);

    public static string? AdresseAblehnen(string? adresse, out Uri? uri)
    {
        uri = null;
        if (string.IsNullOrWhiteSpace(adresse) || !Uri.TryCreate(adresse.Trim(), UriKind.Absolute, out var u))
        {
            return "Die Adresse ist ungültig.";
        }
        if (!ErlaubteSchemata.Contains(u.Scheme))
        {
            return "Diese Art von Adresse öffnet die App nicht.";
        }
        uri = u;
        return null;
    }

    public static string? DateiAblehnen(string? datei)
    {
        if (string.IsNullOrWhiteSpace(datei))
        {
            return "Es ist keine Datei angegeben.";
        }
        if (!ErlaubteEndungen.Contains(Path.GetExtension(datei)))
        {
            return "Diese Dateiart öffnet die App nicht.";
        }
        return PfadPruefung.IstNetzwerkpfad(datei) ? "Die Datei liegt im Netzwerk. Netzwerkpfade öffnet die App nicht." : null;
    }

    public static string? OrtAblehnen(string? ort)
    {
        if (string.IsNullOrWhiteSpace(ort))
        {
            return "Es ist kein Ort angegeben.";
        }
        return PfadPruefung.IstNetzwerkpfad(ort) ? "Der Ort liegt im Netzwerk. Netzwerkpfade öffnet die App nicht." : null;
    }
}
