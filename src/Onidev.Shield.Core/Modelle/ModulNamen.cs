using System.Globalization;

namespace Onidev.Shield.Core.Modelle;

public static class ModulNamen
{
    private static readonly CultureInfo De = CultureInfo.GetCultureInfo("de-DE");

    public static string Anzeige(string? modul, bool komplett = false)
    {
        var m = modul?.Trim();
        if (string.IsNullOrEmpty(m))
        {
            return "Engine";
        }
        return m.ToLowerInvariant() switch
        {
            "persistenz" => "Autostarts",
            "system" => "System",
            "projekte" => komplett ? "Projektdateien" : "Projekte",
            "bibliotheken" => "Bibliotheken",
            "engine" => "Engine",
            _ => char.ToUpper(m[0], De) + m[1..],
        };
    }
}
