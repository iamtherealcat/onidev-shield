namespace Onidev.Shield.Core.Modelle;

public enum Schweregrad
{
    Kritisch = 0,
    Hoch = 1,
    Mittel = 2,
    Niedrig = 3,
    Info = 4,
}

public static class SchweregradHelfer
{
    public static IReadOnlyList<Schweregrad> Alle { get; } =
        [Schweregrad.Kritisch, Schweregrad.Hoch, Schweregrad.Mittel, Schweregrad.Niedrig, Schweregrad.Info];

    public static Schweregrad Parse(string? text) => TryParse(text, out var s) ? s : Schweregrad.Info;

    public static bool TryParse(string? text, out Schweregrad schwere)
    {
        var t = text.AsSpan().Trim();
        if (t.Equals("Kritisch", StringComparison.OrdinalIgnoreCase) || t.Equals("Critical", StringComparison.OrdinalIgnoreCase))
        {
            schwere = Schweregrad.Kritisch;
            return true;
        }
        if (t.Equals("Hoch", StringComparison.OrdinalIgnoreCase) || t.Equals("High", StringComparison.OrdinalIgnoreCase))
        {
            schwere = Schweregrad.Hoch;
            return true;
        }
        if (t.Equals("Mittel", StringComparison.OrdinalIgnoreCase) || t.Equals("Medium", StringComparison.OrdinalIgnoreCase))
        {
            schwere = Schweregrad.Mittel;
            return true;
        }
        if (t.Equals("Niedrig", StringComparison.OrdinalIgnoreCase) || t.Equals("Low", StringComparison.OrdinalIgnoreCase))
        {
            schwere = Schweregrad.Niedrig;
            return true;
        }
        if (t.Equals("Info", StringComparison.OrdinalIgnoreCase) || t.Equals("Information", StringComparison.OrdinalIgnoreCase))
        {
            schwere = Schweregrad.Info;
            return true;
        }
        schwere = Schweregrad.Info;
        return false;
    }

    public static string Name(Schweregrad s) => s switch
    {
        Schweregrad.Kritisch => "Kritisch",
        Schweregrad.Hoch => "Hoch",
        Schweregrad.Mittel => "Mittel",
        Schweregrad.Niedrig => "Niedrig",
        _ => "Info",
    };

    public static string Anzeige(Schweregrad s) => s switch
    {
        Schweregrad.Kritisch => "kritisch",
        Schweregrad.Hoch => "hoch",
        Schweregrad.Mittel => "mittel",
        Schweregrad.Niedrig => "niedrig",
        _ => "info",
    };
}
