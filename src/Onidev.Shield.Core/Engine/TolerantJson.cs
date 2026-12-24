using System.Globalization;
using System.Text;
using System.Text.Json;
using System.Text.Json.Serialization;
using Onidev.Shield.Core.Modelle;

namespace Onidev.Shield.Core.Engine;

public static class TolerantJson
{
    public static JsonSerializerOptions Optionen { get; } = Erzeugen();

    private static JsonSerializerOptions Erzeugen()
    {
        var o = new JsonSerializerOptions
        {
            PropertyNameCaseInsensitive = true,
            ReadCommentHandling = JsonCommentHandling.Skip,
            AllowTrailingCommas = true,
            NumberHandling = JsonNumberHandling.AllowReadingFromString,
            WriteIndented = false,
        };
        o.Converters.Add(new TextKonverter());
        o.Converters.Add(new GanzzahlKonverter());
        o.Converters.Add(new LangzahlKonverter());
        o.Converters.Add(new KommazahlKonverter());
        o.Converters.Add(new WahrheitswertKonverter());
        o.Converters.Add(new WahrheitswertOhneNullKonverter());
        o.Converters.Add(new DatumKonverter());
        o.Converters.Add(new TextListeKonverter());
        o.Converters.Add(new SchwereZaehlungKonverter());
        o.MakeReadOnly(populateMissingResolver: true);
        return o;
    }

    internal static string RohText(ref Utf8JsonReader reader)
    {
        using var dokument = JsonDocument.ParseValue(ref reader);
        return dokument.RootElement.GetRawText();
    }

    internal static string ZahlAlsText(ref Utf8JsonReader reader) =>
        reader.HasValueSequence
            ? Encoding.UTF8.GetString(reader.ValueSequence)
            : Encoding.UTF8.GetString(reader.ValueSpan);

    internal static bool TryDouble(string? text, out double wert) =>
        double.TryParse(text, NumberStyles.Float, CultureInfo.InvariantCulture, out wert) && double.IsFinite(wert);

    internal static double? AlsKommazahl(ref Utf8JsonReader reader)
    {
        switch (reader.TokenType)
        {
            case JsonTokenType.Number:
                return reader.TryGetDouble(out var d) && double.IsFinite(d) ? d : null;
            case JsonTokenType.String:
                return TryDouble(reader.GetString()?.Trim(), out var s) ? s : null;
            case JsonTokenType.True:
                return 1;
            case JsonTokenType.False:
                return 0;
            case JsonTokenType.StartObject:
            case JsonTokenType.StartArray:
                reader.Skip();
                return null;
            default:
                return null;
        }
    }

    private sealed class TextKonverter : JsonConverter<string>
    {
        public override string? Read(ref Utf8JsonReader reader, Type typeToConvert, JsonSerializerOptions options) =>
            reader.TokenType switch
            {
                JsonTokenType.String => reader.GetString(),
                JsonTokenType.Number => ZahlAlsText(ref reader),
                JsonTokenType.True => "true",
                JsonTokenType.False => "false",
                JsonTokenType.Null => null,
                JsonTokenType.StartObject or JsonTokenType.StartArray => RohText(ref reader),
                _ => null,
            };

        public override void Write(Utf8JsonWriter writer, string value, JsonSerializerOptions options) =>
            writer.WriteStringValue(value);
    }

    private sealed class GanzzahlKonverter : JsonConverter<int?>
    {
        public override bool HandleNull => true;

        public override int? Read(ref Utf8JsonReader reader, Type typeToConvert, JsonSerializerOptions options)
        {
            if (reader.TokenType == JsonTokenType.Number && reader.TryGetInt32(out var i))
            {
                return i;
            }
            var d = AlsKommazahl(ref reader);
            return d is { } wert ? (int)Math.Clamp(Math.Round(wert), int.MinValue, int.MaxValue) : null;
        }

        public override void Write(Utf8JsonWriter writer, int? value, JsonSerializerOptions options)
        {
            if (value is { } v)
            {
                writer.WriteNumberValue(v);
            }
            else
            {
                writer.WriteNullValue();
            }
        }
    }

    private sealed class LangzahlKonverter : JsonConverter<long?>
    {
        public override bool HandleNull => true;

        public override long? Read(ref Utf8JsonReader reader, Type typeToConvert, JsonSerializerOptions options)
        {
            if (reader.TokenType == JsonTokenType.Number && reader.TryGetInt64(out var l))
            {
                return l;
            }
            var d = AlsKommazahl(ref reader);
            return d is { } wert ? (long)Math.Clamp(Math.Round(wert), long.MinValue, long.MaxValue) : null;
        }

        public override void Write(Utf8JsonWriter writer, long? value, JsonSerializerOptions options)
        {
            if (value is { } v)
            {
                writer.WriteNumberValue(v);
            }
            else
            {
                writer.WriteNullValue();
            }
        }
    }

    private sealed class KommazahlKonverter : JsonConverter<double?>
    {
        public override bool HandleNull => true;

        public override double? Read(ref Utf8JsonReader reader, Type typeToConvert, JsonSerializerOptions options) =>
            AlsKommazahl(ref reader);

        public override void Write(Utf8JsonWriter writer, double? value, JsonSerializerOptions options)
        {
            if (value is { } v)
            {
                writer.WriteNumberValue(v);
            }
            else
            {
                writer.WriteNullValue();
            }
        }
    }

    private sealed class WahrheitswertKonverter : JsonConverter<bool?>
    {
        public override bool HandleNull => true;

        public override bool? Read(ref Utf8JsonReader reader, Type typeToConvert, JsonSerializerOptions options) =>
            AlsWahrheitswert(ref reader);

        public override void Write(Utf8JsonWriter writer, bool? value, JsonSerializerOptions options)
        {
            if (value is { } v)
            {
                writer.WriteBooleanValue(v);
            }
            else
            {
                writer.WriteNullValue();
            }
        }
    }

    private sealed class WahrheitswertOhneNullKonverter : JsonConverter<bool>
    {
        public override bool HandleNull => true;

        public override bool Read(ref Utf8JsonReader reader, Type typeToConvert, JsonSerializerOptions options) =>
            AlsWahrheitswert(ref reader) ?? false;

        public override void Write(Utf8JsonWriter writer, bool value, JsonSerializerOptions options) =>
            writer.WriteBooleanValue(value);
    }

    internal static bool? AlsWahrheitswert(ref Utf8JsonReader reader)
    {
        switch (reader.TokenType)
        {
            case JsonTokenType.True:
                return true;
            case JsonTokenType.False:
                return false;
            case JsonTokenType.Number:
                return reader.TryGetDouble(out var d) ? d != 0 : null;
            case JsonTokenType.String:
                var s = reader.GetString()?.Trim();
                if (string.IsNullOrEmpty(s))
                {
                    return null;
                }
                if (s.Equals("true", StringComparison.OrdinalIgnoreCase) || s.Equals("ja", StringComparison.OrdinalIgnoreCase)
                    || s == "1" || s.Equals("an", StringComparison.OrdinalIgnoreCase))
                {
                    return true;
                }
                if (s.Equals("false", StringComparison.OrdinalIgnoreCase) || s.Equals("nein", StringComparison.OrdinalIgnoreCase)
                    || s == "0" || s.Equals("aus", StringComparison.OrdinalIgnoreCase))
                {
                    return false;
                }
                return null;
            case JsonTokenType.StartObject:
            case JsonTokenType.StartArray:
                reader.Skip();
                return null;
            default:
                return null;
        }
    }

    private sealed class DatumKonverter : JsonConverter<DateTime?>
    {
        public override bool HandleNull => true;

        public override DateTime? Read(ref Utf8JsonReader reader, Type typeToConvert, JsonSerializerOptions options)
        {
            switch (reader.TokenType)
            {
                case JsonTokenType.String:
                    return DatumLesen(reader.GetString());
                case JsonTokenType.Number:
                    return reader.TryGetInt64(out var ms) ? AusUnixMs(ms) : null;
                case JsonTokenType.StartObject:
                case JsonTokenType.StartArray:
                    reader.Skip();
                    return null;
                default:
                    return null;
            }
        }

        public override void Write(Utf8JsonWriter writer, DateTime? value, JsonSerializerOptions options)
        {
            if (value is { } v)
            {
                writer.WriteStringValue(v.ToString("yyyy-MM-ddTHH:mm:ss", CultureInfo.InvariantCulture));
            }
            else
            {
                writer.WriteNullValue();
            }
        }
    }

    internal static DateTime? DatumLesen(string? text)
    {
        var s = text?.Trim();
        if (string.IsNullOrEmpty(s))
        {
            return null;
        }
        if (s.StartsWith("/Date(", StringComparison.Ordinal) || s.StartsWith("\\/Date(", StringComparison.Ordinal))
        {
            var start = s.IndexOf('(', StringComparison.Ordinal) + 1;
            var ende = start;
            if (ende < s.Length && (s[ende] == '-' || s[ende] == '+'))
            {
                ende++;
            }
            while (ende < s.Length && char.IsAsciiDigit(s[ende]))
            {
                ende++;
            }
            return long.TryParse(s.AsSpan(start, ende - start), NumberStyles.AllowLeadingSign, CultureInfo.InvariantCulture, out var ms)
                ? AusUnixMs(ms)
                : null;
        }
        if (DateTime.TryParse(s, CultureInfo.InvariantCulture, DateTimeStyles.AllowWhiteSpaces, out var dt))
        {
            return dt.Kind == DateTimeKind.Utc ? dt.ToLocalTime() : dt;
        }
        return DateTime.TryParse(s, CultureInfo.GetCultureInfo("de-DE"), DateTimeStyles.AllowWhiteSpaces, out dt) ? dt : null;
    }

    private static DateTime? AusUnixMs(long ms)
    {
        try
        {
            return DateTimeOffset.FromUnixTimeMilliseconds(ms).LocalDateTime;
        }
        catch (ArgumentOutOfRangeException)
        {
            return null;
        }
    }

    private sealed class TextListeKonverter : JsonConverter<List<string>>
    {
        public override List<string>? Read(ref Utf8JsonReader reader, Type typeToConvert, JsonSerializerOptions options)
        {
            switch (reader.TokenType)
            {
                case JsonTokenType.Null:
                    return null;
                case JsonTokenType.String:
                    var einzeln = reader.GetString();
                    return string.IsNullOrEmpty(einzeln) ? [] : [einzeln];
                case JsonTokenType.StartArray:
                    var liste = new List<string>();
                    while (reader.Read() && reader.TokenType != JsonTokenType.EndArray)
                    {
                        switch (reader.TokenType)
                        {
                            case JsonTokenType.String:
                                var s = reader.GetString();
                                if (!string.IsNullOrEmpty(s))
                                {
                                    liste.Add(s);
                                }
                                break;
                            case JsonTokenType.Number:
                                liste.Add(ZahlAlsText(ref reader));
                                break;
                            case JsonTokenType.True:
                                liste.Add("true");
                                break;
                            case JsonTokenType.False:
                                liste.Add("false");
                                break;
                            case JsonTokenType.StartObject:
                            case JsonTokenType.StartArray:
                                liste.Add(RohText(ref reader));
                                break;
                        }
                    }
                    return liste;
                case JsonTokenType.Number:
                    return [ZahlAlsText(ref reader)];
                case JsonTokenType.True:
                    return ["true"];
                case JsonTokenType.False:
                    return ["false"];
                case JsonTokenType.StartObject:
                    return [RohText(ref reader)];
                default:
                    return null;
            }
        }

        public override void Write(Utf8JsonWriter writer, List<string> value, JsonSerializerOptions options)
        {
            writer.WriteStartArray();
            foreach (var s in value)
            {
                writer.WriteStringValue(s);
            }
            writer.WriteEndArray();
        }
    }

    private sealed class SchwereZaehlungKonverter : JsonConverter<SchwereZaehlung>
    {
        public override SchwereZaehlung? Read(ref Utf8JsonReader reader, Type typeToConvert, JsonSerializerOptions options)
        {
            if (reader.TokenType == JsonTokenType.Null)
            {
                return null;
            }
            if (reader.TokenType != JsonTokenType.StartObject)
            {
                if (reader.TokenType == JsonTokenType.StartArray)
                {
                    reader.Skip();
                }
                return null;
            }
            var zaehlung = new SchwereZaehlung();
            while (reader.Read() && reader.TokenType != JsonTokenType.EndObject)
            {
                if (reader.TokenType != JsonTokenType.PropertyName)
                {
                    continue;
                }
                var name = reader.GetString();
                reader.Read();
                var wert = AlsKommazahl(ref reader);
                if (wert is { } w && SchweregradHelfer.TryParse(name, out var schwere))
                {
                    zaehlung[schwere] = (int)Math.Clamp(Math.Round(w), 0, int.MaxValue);
                }
            }
            return zaehlung;
        }

        public override void Write(Utf8JsonWriter writer, SchwereZaehlung value, JsonSerializerOptions options)
        {
            writer.WriteStartObject();
            foreach (var s in SchweregradHelfer.Alle)
            {
                writer.WriteNumber(SchweregradHelfer.Name(s), value[s]);
            }
            writer.WriteEndObject();
        }
    }
}
