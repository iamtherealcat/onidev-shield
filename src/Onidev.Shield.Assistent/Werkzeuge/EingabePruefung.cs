using System.Globalization;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace Onidev.Shield.Assistent.Werkzeuge;

internal enum FeldTyp
{
    Text,
    Ganzzahl,
    TextListe,
}

internal sealed record EingabeFeld(string Name, FeldTyp Typ, string Beschreibung, bool Pflicht = false)
{
    public IReadOnlyList<string>? Erlaubt { get; init; }

    public long? Minimum { get; init; }

    public long? Maximum { get; init; }

    public int MaxLaenge { get; init; } = 500;

    public int MaxAnzahl { get; init; } = 10;
}

internal sealed record WerkzeugDefinition(string Name, string Beschreibung, IReadOnlyList<EingabeFeld> Felder)
{
    public bool Strikt => true;

    public JsonObject Schema() => EingabePruefung.Schema(Felder);
}

internal sealed class GepruefteEingabe
{
    private readonly Dictionary<string, object> _werte = new(StringComparer.Ordinal);

    internal void Setzen(string name, object wert) => _werte[name] = wert;

    public string? Text(string name) => _werte.TryGetValue(name, out var w) ? w as string : null;

    public long? Zahl(string name) => _werte.TryGetValue(name, out var w) && w is long l ? l : null;

    public IReadOnlyList<string>? Liste(string name) => _werte.TryGetValue(name, out var w) ? w as IReadOnlyList<string> : null;
}

internal static class EingabePruefung
{
    public const int MaxEingabeZeichen = 8192;

    public static JsonObject Schema(IReadOnlyList<EingabeFeld> felder)
    {
        ArgumentNullException.ThrowIfNull(felder);
        var eigenschaften = new JsonObject();
        var pflicht = new JsonArray();
        foreach (var f in felder)
        {
            var feld = new JsonObject();
            switch (f.Typ)
            {
                case FeldTyp.Text:
                    feld["type"] = "string";
                    if (f.Erlaubt is { } erlaubt)
                    {
                        feld["enum"] = ListeAus(erlaubt);
                    }
                    break;
                case FeldTyp.Ganzzahl:
                    feld["type"] = "integer";
                    break;
                case FeldTyp.TextListe:
                    feld["type"] = "array";
                    var eintrag = new JsonObject { ["type"] = "string" };
                    if (f.Erlaubt is { } erlaubteEintraege)
                    {
                        eintrag["enum"] = ListeAus(erlaubteEintraege);
                    }
                    feld["items"] = eintrag;
                    break;
            }
            feld["description"] = f.Beschreibung;
            eigenschaften[f.Name] = feld;
            if (f.Pflicht)
            {
                pflicht.Add(f.Name);
            }
        }
        return new JsonObject
        {
            ["type"] = "object",
            ["properties"] = eigenschaften,
            ["required"] = pflicht,
            ["additionalProperties"] = false,
        };
    }

    public static bool Pruefen(string? json, IReadOnlyList<EingabeFeld> felder, out GepruefteEingabe eingabe, out string? fehler)
    {
        ArgumentNullException.ThrowIfNull(felder);
        eingabe = new GepruefteEingabe();
        fehler = null;
        var text = string.IsNullOrWhiteSpace(json) ? "{}" : json;
        if (text.Length > MaxEingabeZeichen)
        {
            fehler = "Die Eingabe ist zu groß.";
            return false;
        }
        JsonDocument dokument;
        try
        {
            dokument = JsonDocument.Parse(text, new JsonDocumentOptions
            {
                MaxDepth = 4,
                AllowTrailingCommas = false,
                CommentHandling = JsonCommentHandling.Disallow,
            });
        }
        catch (JsonException)
        {
            fehler = "Die Eingabe ist kein gültiges JSON.";
            return false;
        }
        using (dokument)
        {
            var wurzel = dokument.RootElement;
            if (wurzel.ValueKind != JsonValueKind.Object)
            {
                fehler = "Die Eingabe muss ein JSON-Objekt sein.";
                return false;
            }
            var gesehen = new HashSet<string>(StringComparer.Ordinal);
            foreach (var p in wurzel.EnumerateObject())
            {
                var feld = Finden(felder, p.Name);
                if (feld is null)
                {
                    fehler = $"Unbekanntes Feld „{Anzeige(p.Name)}“. Erlaubt: {Erlaubte(felder)}.";
                    return false;
                }
                if (!gesehen.Add(p.Name))
                {
                    fehler = $"Das Feld „{feld.Name}“ kommt doppelt vor.";
                    return false;
                }
                if (!WertPruefen(feld, p.Value, eingabe, out fehler))
                {
                    return false;
                }
            }
            foreach (var f in felder)
            {
                if (f.Pflicht && !gesehen.Contains(f.Name))
                {
                    fehler = $"Das Pflichtfeld „{f.Name}“ fehlt.";
                    return false;
                }
            }
        }
        return true;
    }

    private static bool WertPruefen(EingabeFeld feld, JsonElement wert, GepruefteEingabe eingabe, out string? fehler)
    {
        fehler = null;
        switch (feld.Typ)
        {
            case FeldTyp.Text:
                if (wert.ValueKind != JsonValueKind.String)
                {
                    fehler = $"Das Feld „{feld.Name}“ muss ein Text sein.";
                    return false;
                }
                var text = wert.GetString() ?? "";
                if (!TextPruefen(feld, text, out fehler))
                {
                    return false;
                }
                eingabe.Setzen(feld.Name, text);
                return true;

            case FeldTyp.Ganzzahl:
                if (wert.ValueKind != JsonValueKind.Number || !wert.TryGetInt64(out var zahl))
                {
                    fehler = $"Das Feld „{feld.Name}“ muss eine ganze Zahl sein.";
                    return false;
                }
                if ((feld.Minimum is { } min && zahl < min) || (feld.Maximum is { } max && zahl > max))
                {
                    fehler = $"Das Feld „{feld.Name}“ muss {Bereich(feld)} sein.";
                    return false;
                }
                eingabe.Setzen(feld.Name, zahl);
                return true;

            case FeldTyp.TextListe:
                if (wert.ValueKind != JsonValueKind.Array)
                {
                    fehler = $"Das Feld „{feld.Name}“ muss eine Liste von Texten sein.";
                    return false;
                }
                if (wert.GetArrayLength() > feld.MaxAnzahl)
                {
                    fehler = $"Das Feld „{feld.Name}“ hat zu viele Einträge (höchstens {feld.MaxAnzahl.ToString(CultureInfo.InvariantCulture)}).";
                    return false;
                }
                var liste = new List<string>();
                foreach (var e in wert.EnumerateArray())
                {
                    if (e.ValueKind != JsonValueKind.String)
                    {
                        fehler = $"Das Feld „{feld.Name}“ darf nur Texte enthalten.";
                        return false;
                    }
                    var eintrag = e.GetString() ?? "";
                    if (!TextPruefen(feld, eintrag, out fehler))
                    {
                        return false;
                    }
                    if (!liste.Contains(eintrag, StringComparer.Ordinal))
                    {
                        liste.Add(eintrag);
                    }
                }
                eingabe.Setzen(feld.Name, (IReadOnlyList<string>)liste);
                return true;

            default:
                fehler = "Unbekannter Feldtyp.";
                return false;
        }
    }

    private static bool TextPruefen(EingabeFeld feld, string text, out string? fehler)
    {
        fehler = null;
        if (text.Length > feld.MaxLaenge)
        {
            fehler = $"Das Feld „{feld.Name}“ ist zu lang (höchstens {feld.MaxLaenge.ToString(CultureInfo.InvariantCulture)} Zeichen).";
            return false;
        }
        foreach (var c in text)
        {
            if (c < 0x20 || c == 0x7F)
            {
                fehler = $"Das Feld „{feld.Name}“ enthält Steuerzeichen.";
                return false;
            }
        }
        if (feld.Erlaubt is { } erlaubt && !erlaubt.Contains(text, StringComparer.Ordinal))
        {
            fehler = $"Ungültiger Wert für „{feld.Name}“. Erlaubt: {string.Join(", ", erlaubt)}.";
            return false;
        }
        return true;
    }

    private static EingabeFeld? Finden(IReadOnlyList<EingabeFeld> felder, string name)
    {
        foreach (var f in felder)
        {
            if (string.Equals(f.Name, name, StringComparison.Ordinal))
            {
                return f;
            }
        }
        return null;
    }

    private static string Erlaubte(IReadOnlyList<EingabeFeld> felder) =>
        felder.Count == 0 ? "keine Felder" : string.Join(", ", felder.Select(f => f.Name));

    private static string Bereich(EingabeFeld feld) => (feld.Minimum, feld.Maximum) switch
    {
        ({ } min, { } max) => $"zwischen {min.ToString(CultureInfo.InvariantCulture)} und {max.ToString(CultureInfo.InvariantCulture)}",
        ({ } min, null) => $"mindestens {min.ToString(CultureInfo.InvariantCulture)}",
        (null, { } max) => $"höchstens {max.ToString(CultureInfo.InvariantCulture)}",
        _ => "eine ganze Zahl",
    };

    private static string Anzeige(string text)
    {
        var s = UnsichtbareZeichen.SichtbarMachen(text);
        return s.Length > 40 ? string.Concat(s.AsSpan(0, 40), "…") : s;
    }

    private static JsonArray ListeAus(IReadOnlyList<string> werte)
    {
        var liste = new JsonArray();
        foreach (var w in werte)
        {
            liste.Add(w);
        }
        return liste;
    }
}
