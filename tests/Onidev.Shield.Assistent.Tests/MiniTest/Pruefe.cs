using System.Runtime.CompilerServices;

namespace Onidev.Shield.Assistent.Tests.MiniTest;

public static class Pruefe
{
    public static void Gleich<T>(T erwartet, T tatsaechlich, string? nachricht = null,
        [CallerArgumentExpression(nameof(tatsaechlich))] string? ausdruck = null)
    {
        if (!EqualityComparer<T>.Default.Equals(erwartet, tatsaechlich))
        {
            throw new PruefFehler($"{ausdruck}: erwartet <{Zeigen(erwartet)}>, aber war <{Zeigen(tatsaechlich)}>. {nachricht}".TrimEnd());
        }
    }

    public static void Ungleich<T>(T nichtErwartet, T tatsaechlich, string? nachricht = null,
        [CallerArgumentExpression(nameof(tatsaechlich))] string? ausdruck = null)
    {
        if (EqualityComparer<T>.Default.Equals(nichtErwartet, tatsaechlich))
        {
            throw new PruefFehler($"{ausdruck}: durfte nicht <{Zeigen(nichtErwartet)}> sein. {nachricht}".TrimEnd());
        }
    }

    public static void Wahr(bool bedingung, string? nachricht = null,
        [CallerArgumentExpression(nameof(bedingung))] string? ausdruck = null)
    {
        if (!bedingung)
        {
            throw new PruefFehler($"Erwartet wahr: {ausdruck}. {nachricht}".TrimEnd());
        }
    }

    public static void Falsch(bool bedingung, string? nachricht = null,
        [CallerArgumentExpression(nameof(bedingung))] string? ausdruck = null)
    {
        if (bedingung)
        {
            throw new PruefFehler($"Erwartet falsch: {ausdruck}. {nachricht}".TrimEnd());
        }
    }

    public static void Null(object? wert, string? nachricht = null,
        [CallerArgumentExpression(nameof(wert))] string? ausdruck = null)
    {
        if (wert is not null)
        {
            throw new PruefFehler($"{ausdruck}: erwartet null, war <{Zeigen(wert)}>. {nachricht}".TrimEnd());
        }
    }

    public static T NichtNull<T>(T? wert, string? nachricht = null,
        [CallerArgumentExpression(nameof(wert))] string? ausdruck = null)
        where T : class
    {
        return wert ?? throw new PruefFehler($"{ausdruck}: war null. {nachricht}".TrimEnd());
    }

    public static T NichtNull<T>(T? wert, string? nachricht = null,
        [CallerArgumentExpression(nameof(wert))] string? ausdruck = null)
        where T : struct
    {
        return wert ?? throw new PruefFehler($"{ausdruck}: war null. {nachricht}".TrimEnd());
    }

    public static T IstTyp<T>(object? wert, string? nachricht = null,
        [CallerArgumentExpression(nameof(wert))] string? ausdruck = null)
    {
        if (wert is T t)
        {
            return t;
        }
        throw new PruefFehler($"{ausdruck}: erwartet Typ {typeof(T).Name}, war {wert?.GetType().Name ?? "null"}. {nachricht}".TrimEnd());
    }

    public static TAusnahme Wirft<TAusnahme>(Action aktion, string? nachricht = null)
        where TAusnahme : Exception
    {
        ArgumentNullException.ThrowIfNull(aktion);
        try
        {
            aktion();
        }
        catch (TAusnahme ex)
        {
            return ex;
        }
        catch (Exception ex)
        {
            throw new PruefFehler($"Erwartet {typeof(TAusnahme).Name}, geworfen wurde {ex.GetType().Name}: {ex.Message}. {nachricht}".TrimEnd(), ex);
        }
        throw new PruefFehler($"Erwartet {typeof(TAusnahme).Name}, es wurde nichts geworfen. {nachricht}".TrimEnd());
    }

    public static void Enthaelt(string teil, string? text, string? nachricht = null)
    {
        if (text is null || !text.Contains(teil, StringComparison.Ordinal))
        {
            throw new PruefFehler($"Text enthält nicht \"{teil}\": \"{Kuerzen(text)}\". {nachricht}".TrimEnd());
        }
    }

    public static void EnthaeltNicht(string teil, string? text, string? nachricht = null)
    {
        if (text is not null && text.Contains(teil, StringComparison.Ordinal))
        {
            throw new PruefFehler($"Text enthält \"{teil}\", das durfte nicht sein: \"{Kuerzen(text)}\". {nachricht}".TrimEnd());
        }
    }

    public static void BeginntMit(string anfang, string? text, string? nachricht = null)
    {
        if (text is null || !text.StartsWith(anfang, StringComparison.Ordinal))
        {
            throw new PruefFehler($"Text beginnt nicht mit \"{Kuerzen(anfang)}\": \"{Kuerzen(text)}\". {nachricht}".TrimEnd());
        }
    }

    public static void Folge<T>(IEnumerable<T> erwartet, IEnumerable<T> tatsaechlich, string? nachricht = null)
    {
        ArgumentNullException.ThrowIfNull(erwartet);
        ArgumentNullException.ThrowIfNull(tatsaechlich);
        var a = erwartet.ToList();
        var b = tatsaechlich.ToList();
        if (!a.SequenceEqual(b))
        {
            throw new PruefFehler($"Folgen unterscheiden sich.{Environment.NewLine}  erwartet: [{string.Join(", ", a.Select(x => Zeigen(x)))}]{Environment.NewLine}  war:      [{string.Join(", ", b.Select(x => Zeigen(x)))}] {nachricht}".TrimEnd());
        }
    }

    public static void Kleiner(double wert, double grenze, string? nachricht = null,
        [CallerArgumentExpression(nameof(wert))] string? ausdruck = null)
    {
        if (!(wert < grenze))
        {
            throw new PruefFehler($"{ausdruck} = {wert} ist nicht kleiner als {grenze}. {nachricht}".TrimEnd());
        }
    }

    public static void HoechstensGleich(double wert, double grenze, string? nachricht = null,
        [CallerArgumentExpression(nameof(wert))] string? ausdruck = null)
    {
        if (!(wert <= grenze))
        {
            throw new PruefFehler($"{ausdruck} = {wert} ist größer als {grenze}. {nachricht}".TrimEnd());
        }
    }

    private static string Zeigen(object? wert) => wert switch
    {
        null => "null",
        string s => "\"" + Kuerzen(s) + "\"",
        _ => wert.ToString() ?? string.Empty,
    };

    private static string Kuerzen(string? s) => s is null ? "null" : s.Length <= 300 ? s : s[..300] + "...";
}
