namespace Onidev.Shield.Core.Modelle;

public sealed class FundVergleicher : IComparer<Fund>
{
    public static FundVergleicher Instanz { get; } = new();

    public int Compare(Fund? x, Fund? y)
    {
        if (ReferenceEquals(x, y))
        {
            return 0;
        }
        if (x is null)
        {
            return 1;
        }
        if (y is null)
        {
            return -1;
        }
        var c = x.Schwere.CompareTo(y.Schwere);
        if (c != 0)
        {
            return c;
        }
        c = (y.SchwereRang ?? int.MinValue).CompareTo(x.SchwereRang ?? int.MinValue);
        if (c != 0)
        {
            return c;
        }
        c = ModulRang(x.Modul).CompareTo(ModulRang(y.Modul));
        if (c != 0)
        {
            return c;
        }
        c = string.Compare(x.Titel, y.Titel, StringComparison.CurrentCultureIgnoreCase);
        if (c != 0)
        {
            return c;
        }
        c = string.Compare(x.Ort, y.Ort, StringComparison.OrdinalIgnoreCase);
        return c != 0 ? c : string.CompareOrdinal(x.Id, y.Id);
    }

    public static int ModulRang(string? modul)
    {
        var m = modul.AsSpan().Trim();
        if (m.Equals("Persistenz", StringComparison.OrdinalIgnoreCase))
        {
            return 0;
        }
        if (m.Equals("System", StringComparison.OrdinalIgnoreCase))
        {
            return 1;
        }
        if (m.Equals("Projekte", StringComparison.OrdinalIgnoreCase))
        {
            return 2;
        }
        if (m.Equals("Engine", StringComparison.OrdinalIgnoreCase))
        {
            return 3;
        }
        return 4;
    }

    public static List<Fund> Sortiert(IEnumerable<Fund> funde)
    {
        ArgumentNullException.ThrowIfNull(funde);
        var liste = funde.ToList();
        liste.Sort(Instanz);
        return liste;
    }
}
