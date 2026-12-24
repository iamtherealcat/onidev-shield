using System.Globalization;
using System.Text;

namespace Onidev.Shield.Core.Engine;

public static class IdPruefung
{
    public const int MaxFundIdLaenge = 80;

    public static bool IstGueltigeFundId(string? id)
    {
        if (string.IsNullOrEmpty(id) || id.Length > MaxFundIdLaenge || id[0] == '-')
        {
            return false;
        }
        foreach (var c in id)
        {
            if (!char.IsAsciiLetterOrDigit(c) && c != '-')
            {
                return false;
            }
        }
        return true;
    }

    public static bool IstGueltigeQuarantaeneId(string? id)
    {
        if (id is null || id.Length != 15 || id[0] != 'q' || id[1] != '-' || id[10] != '-')
        {
            return false;
        }
        for (var i = 2; i < 15; i++)
        {
            if (i != 10 && !char.IsAsciiDigit(id[i]))
            {
                return false;
            }
        }
        return true;
    }

    public static IReadOnlyList<string> Ungueltige(IEnumerable<string?> ids, bool quarantaeneIds)
    {
        ArgumentNullException.ThrowIfNull(ids);
        var ungueltig = new List<string>();
        foreach (var roh in ids)
        {
            var id = roh is null ? null : Infrastruktur.PfadPruefung.RandEntfernen(roh);
            if (string.IsNullOrEmpty(id))
            {
                continue;
            }
            var gueltig = quarantaeneIds ? IstGueltigeQuarantaeneId(id) : IstGueltigeFundId(id);
            if (!gueltig)
            {
                ungueltig.Add(roh!);
            }
        }
        return ungueltig;
    }

    internal static string Anzeigen(string id) => Anzeigen(id, 40);

    internal static string Anzeigen(string id, int max)
    {
        var sb = new StringBuilder(Math.Min(id.Length, max + 8));
        foreach (var c in id.Length > max ? id[..max] : id)
        {
            if (CharUnicodeInfo.GetUnicodeCategory(c) is UnicodeCategory.Control or UnicodeCategory.Format
                or UnicodeCategory.Surrogate or UnicodeCategory.LineSeparator or UnicodeCategory.ParagraphSeparator
                or UnicodeCategory.PrivateUse or UnicodeCategory.OtherNotAssigned)
            {
                sb.Append("\\u").Append(((int)c).ToString("X4", CultureInfo.InvariantCulture));
            }
            else
            {
                sb.Append(c);
            }
        }
        if (id.Length > max)
        {
            sb.Append("… (").Append(id.Length.ToString(CultureInfo.InvariantCulture)).Append(" Zeichen)");
        }
        return sb.ToString();
    }
}

public sealed class UngueltigeIdException : ArgumentException
{
    public UngueltigeIdException(IReadOnlyList<string> ids, bool quarantaeneIds)
        : base(Text(ids, quarantaeneIds))
    {
        Ids = ids;
        QuarantaeneIds = quarantaeneIds;
    }

    public UngueltigeIdException()
    {
        Ids = [];
    }

    public UngueltigeIdException(string message)
        : base(message)
    {
        Ids = [];
    }

    public UngueltigeIdException(string message, Exception innerException)
        : base(message, innerException)
    {
        Ids = [];
    }

    public IReadOnlyList<string> Ids { get; }

    public bool QuarantaeneIds { get; }

    private static string Text(IReadOnlyList<string> ids, bool quarantaeneIds)
    {
        ArgumentNullException.ThrowIfNull(ids);
        var art = quarantaeneIds ? "Quarantäne-Id" : "Fund-Id";
        var erwartet = quarantaeneIds ? "Format q-JJJJMMTT-NNNN" : "nur A-Z, a-z, 0-9 und '-', höchstens 80 Zeichen, nicht mit '-' beginnend";
        var liste = string.Join(", ", ids.Take(5).Select(i => "\"" + IdPruefung.Anzeigen(i) + "\""));
        if (ids.Count > 5)
        {
            liste += $" und {ids.Count - 5} weitere";
        }
        return $"Ungültige {art} ({erwartet}): {liste}. Der Auftrag wurde nicht an die Engine übergeben.";
    }
}
