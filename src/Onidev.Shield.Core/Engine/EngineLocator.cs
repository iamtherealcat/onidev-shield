namespace Onidev.Shield.Core.Engine;

public sealed record EngineFundort(string? SkriptPfad, bool IstMock, string ErwarteterPfad)
{
    public bool Vorhanden => SkriptPfad is not null;
}

public static class EngineLocator
{
    public const string EngineOrdner = "engine";
    public const string EngineDatei = "Waechter.ps1";
    public const string MockOrdner = "tools";
    public const string MockDatei = "MockEngine.ps1";

    public static EngineFundort Finden(string appVerzeichnis, bool mockErlaubt)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(appVerzeichnis);
        var erwartet = Path.Combine(appVerzeichnis, EngineOrdner, EngineDatei);
        if (File.Exists(erwartet))
        {
            return new EngineFundort(erwartet, IstMock: false, erwartet);
        }
        if (mockErlaubt && MockSuchen(appVerzeichnis) is { } mock)
        {
            return new EngineFundort(mock, IstMock: true, erwartet);
        }
        return new EngineFundort(null, IstMock: false, erwartet);
    }

    public static string? MockSuchen(string startVerzeichnis, int maxEbenen = 8)
    {
        DirectoryInfo? ordner;
        try
        {
            ordner = new DirectoryInfo(startVerzeichnis);
        }
        catch (Exception ex) when (ex is ArgumentException or PathTooLongException or System.Security.SecurityException)
        {
            return null;
        }
        for (var i = 0; ordner is not null && i <= maxEbenen; i++, ordner = ordner.Parent)
        {
            var kandidat = Path.Combine(ordner.FullName, MockOrdner, MockDatei);
            if (File.Exists(kandidat))
            {
                return kandidat;
            }
        }
        return null;
    }
}
