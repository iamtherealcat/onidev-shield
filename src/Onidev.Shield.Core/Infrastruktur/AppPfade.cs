namespace Onidev.Shield.Core.Infrastruktur;

public sealed class AppPfade
{
    public AppPfade(string datenOrdner, string? benutzerOrdner = null)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(datenOrdner);
        DatenOrdner = Path.GetFullPath(datenOrdner);
        BenutzerOrdner = Path.GetFullPath(string.IsNullOrWhiteSpace(benutzerOrdner) ? datenOrdner : benutzerOrdner);
    }

    public static string BenutzerDatenOrdner =>
        Path.Combine(BekannterOrdner(Environment.SpecialFolder.LocalApplicationData), "ONIDEV", "Shield");

    public static string AdminDatenOrdner =>
        Path.Combine(BekannterOrdner(Environment.SpecialFolder.CommonApplicationData), "ONIDEV", "Shield");

    public static string StandardDatenOrdner => BenutzerDatenOrdner;

    public static AppPfade Standard(bool istAdmin) =>
        new(istAdmin ? AdminDatenOrdner : BenutzerDatenOrdner, BenutzerDatenOrdner);

    public static AppPfade Standard() => Standard(AdminInfo.IstAdmin());

    public string DatenOrdner { get; }

    public string BenutzerOrdner { get; }

    public string BerichteOrdner => Path.Combine(DatenOrdner, "Berichte");

    public string QuarantaeneOrdner => Path.Combine(DatenOrdner, "Quarantaene");

    public string LogsOrdner => Path.Combine(BenutzerOrdner, "Logs");

    public string EinstellungenDatei => Path.Combine(BenutzerOrdner, "einstellungen.json");

    public string? Warnung { get; private set; }

    public void Anlegen()
    {
        Warnung = null;
        try
        {
            SichereDatei.OrdnerAnlegen(BenutzerOrdner);
            SichereDatei.OrdnerAnlegen(LogsOrdner);
        }
        catch (UnsichererPfadException ex)
        {
            Warnung = "Logs und Einstellungen werden aus Sicherheitsgründen nicht gespeichert. " + ex.Message;
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or ArgumentException)
        {
            Warnung = "Der Ordner für Logs und Einstellungen konnte nicht angelegt werden: " + ex.Message;
        }
    }

    internal static string BekannterOrdner(Environment.SpecialFolder ordner)
    {
        var pfad = Environment.GetFolderPath(ordner, Environment.SpecialFolderOption.DoNotVerify);
        return Gesichert(pfad, ordner.ToString());
    }

    internal static string Gesichert(string? pfad, string bezeichnung)
    {
        if (string.IsNullOrWhiteSpace(pfad) || !Path.IsPathFullyQualified(pfad))
        {
            throw new InvalidOperationException(
                $"Der Windows-Ordner \"{bezeichnung}\" konnte nicht ermittelt werden (Benutzerprofil nicht geladen?). Ohne ihn gibt es keinen sicheren Datenordner.");
        }
        return pfad;
    }

    public static string WindowsOrdner()
    {
        var system = Environment.SystemDirectory;
        return Path.GetDirectoryName(Path.TrimEndingDirectorySeparator(system)) ?? system;
    }

    public static string PowerShellPfad() =>
        Path.Combine(Environment.SystemDirectory, "WindowsPowerShell", "v1.0", "powershell.exe");
}
