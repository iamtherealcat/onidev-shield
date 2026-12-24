using System.Text;
using System.Text.Json;

namespace Onidev.Shield.Core.Engine;

public static class EreignisParser
{
    public const string Praefix = "@@AF@@";

    public const int MaxZeichen = EngineKonfiguration.StandardMaxZeilenBytes;

    public const int VorschauZeichen = 256;

    private static readonly JsonReaderOptions LeseOptionen = new()
    {
        CommentHandling = JsonCommentHandling.Skip,
        AllowTrailingCommas = true,
    };

    public static EngineEreignis Parse(string? zeile)
    {
        zeile ??= string.Empty;
        if (zeile.Length > MaxZeichen)
        {
            var vorschau = char.IsHighSurrogate(zeile[VorschauZeichen - 1]) ? VorschauZeichen - 1 : VorschauZeichen;
            return ZuLang(zeile[..vorschau], zeile.Length, "Zeichen", MaxZeichen);
        }
        var text = zeile.AsSpan().TrimStart('\uFEFF').TrimEnd('\r');
        var inhalt = text.TrimStart();
        if (!inhalt.StartsWith(Praefix, StringComparison.Ordinal))
        {
            return new TextAusgabe { Text = text.ToString(), Zeile = zeile };
        }

        var json = inhalt[Praefix.Length..].Trim();
        if (json.IsEmpty)
        {
            return Defekt(zeile, "Leeres Ereignis nach dem Präfix.");
        }

        try
        {
            var utf8 = Encoding.UTF8.GetBytes(json.ToString());
            var typ = TypLesen(utf8);
            if (string.IsNullOrWhiteSpace(typ))
            {
                return Defekt(zeile, "Feld \"typ\" fehlt.");
            }

            EngineEreignis? ereignis = Normalisiert(typ) switch
            {
                "start" => JsonSerializer.Deserialize<StartEreignis>(utf8, TolerantJson.Optionen),
                "modul" => JsonSerializer.Deserialize<ModulEreignis>(utf8, TolerantJson.Optionen),
                "fortschritt" => JsonSerializer.Deserialize<FortschrittEreignis>(utf8, TolerantJson.Optionen),
                "log" => JsonSerializer.Deserialize<LogEreignis>(utf8, TolerantJson.Optionen),
                "fund" => JsonSerializer.Deserialize<FundEreignis>(utf8, TolerantJson.Optionen),
                "status" => JsonSerializer.Deserialize<StatusEreignis>(utf8, TolerantJson.Optionen),
                "vorschau" => JsonSerializer.Deserialize<VorschauEreignis>(utf8, TolerantJson.Optionen),
                "aktion" => JsonSerializer.Deserialize<AktionEreignis>(utf8, TolerantJson.Optionen),
                "quarantaeneeintrag" => JsonSerializer.Deserialize<QuarantaeneEintragEreignis>(utf8, TolerantJson.Optionen),
                "ende" => JsonSerializer.Deserialize<EndeEreignis>(utf8, TolerantJson.Optionen),
                _ => new UnbekanntesEreignis(),
            };

            if (ereignis is null)
            {
                return Defekt(zeile, "Ereignis ist leer.");
            }
            if (ereignis is FundEreignis fe)
            {
                if (fe.Fund is null)
                {
                    return Defekt(zeile, "Fund-Ereignis ohne Feld \"fund\".");
                }
                if (string.IsNullOrEmpty(fe.Fund.Id))
                {
                    fe.Fund.Id = string.Empty;
                }
                if (fe.Gekuerzt)
                {
                    fe.Fund.Gekuerzt = true;
                }
            }

            ereignis.Typ = typ;
            ereignis.Zeile = zeile;
            return ereignis;
        }
        catch (JsonException ex)
        {
            return Defekt(zeile, "Ungültiges JSON: " + ex.Message);
        }
        catch (Exception ex) when (ex is InvalidOperationException or FormatException or NotSupportedException or ArgumentException)
        {
            return Defekt(zeile, ex.Message);
        }
    }

    public static TextAusgabe FehlerZeile(string? zeile)
    {
        zeile ??= string.Empty;
        return new TextAusgabe
        {
            Text = zeile.AsSpan().TrimStart('\uFEFF').TrimEnd('\r').ToString(),
            IstFehlerAusgabe = true,
            Zeile = zeile,
        };
    }

    private static DefekteZeile Defekt(string zeile, string grund) => new() { Grund = grund, Zeile = zeile };

    internal static DefekteZeile ZuLang(string anfang, long laenge, string einheit, long grenze)
    {
        var de = System.Globalization.CultureInfo.GetCultureInfo("de-DE");
        return new DefekteZeile
        {
            Grund = $"Zeile zu lang ({laenge.ToString("N0", de)} {einheit}, erlaubt {grenze.ToString("N0", de)}) – verworfen.",
            Zeile = anfang,
            ZuLang = true,
            Laenge = laenge,
        };
    }

    private static string? TypLesen(ReadOnlySpan<byte> utf8)
    {
        var reader = new Utf8JsonReader(utf8, LeseOptionen);
        if (!reader.Read() || reader.TokenType != JsonTokenType.StartObject)
        {
            throw new JsonException("Ereignis ist kein JSON-Objekt.");
        }
        while (reader.Read())
        {
            if (reader.TokenType == JsonTokenType.EndObject)
            {
                break;
            }
            if (reader.TokenType != JsonTokenType.PropertyName)
            {
                continue;
            }
            var istTyp = IstTypName(ref reader);
            if (!reader.Read())
            {
                break;
            }
            if (istTyp)
            {
                return reader.TokenType == JsonTokenType.String ? reader.GetString() : null;
            }
            reader.Skip();
        }
        return null;
    }

    private static bool IstTypName(ref Utf8JsonReader reader)
    {
        if (reader.ValueIsEscaped)
        {
            return string.Equals(reader.GetString(), "typ", StringComparison.OrdinalIgnoreCase);
        }
        var name = reader.ValueSpan;
        return name.Length == 3
            && (name[0] | 0x20) == 't'
            && (name[1] | 0x20) == 'y'
            && (name[2] | 0x20) == 'p';
    }

    private static string Normalisiert(string typ)
    {
        Span<char> puffer = stackalloc char[32];
        var t = typ.AsSpan().Trim(" \t");
        if (t.Length > puffer.Length)
        {
            return string.Empty;
        }
        for (var i = 0; i < t.Length; i++)
        {
            if (!char.IsAscii(t[i]))
            {
                return string.Empty;
            }
            puffer[i] = char.ToLowerInvariant(t[i]);
        }
        var klein = puffer[..t.Length];
        return klein switch
        {
            "start" => "start",
            "modul" => "modul",
            "fortschritt" => "fortschritt",
            "log" => "log",
            "fund" => "fund",
            "status" => "status",
            "vorschau" => "vorschau",
            "aktion" => "aktion",
            "quarantaeneeintrag" => "quarantaeneeintrag",
            "ende" => "ende",
            _ => string.Empty,
        };
    }
}
