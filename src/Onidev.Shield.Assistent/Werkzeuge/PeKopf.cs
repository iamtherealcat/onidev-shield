using System.Buffers.Binary;
using System.Globalization;
using System.Text;
using System.Text.Json.Nodes;
using Microsoft.Win32.SafeHandles;

namespace Onidev.Shield.Assistent.Werkzeuge;

internal static class PeKopf
{
    private const int MaxAbschnitte = 96;
    private const int AnzeigeAbschnitte = 16;

    public static JsonObject? Lesen(SafeFileHandle datei, long laenge)
    {
        if (laenge < 64)
        {
            return null;
        }
        Span<byte> dos = stackalloc byte[64];
        if (!GenauLesen(datei, dos, 0) || dos[0] != (byte)'M' || dos[1] != (byte)'Z')
        {
            return null;
        }
        var peOffset = BinaryPrimitives.ReadInt32LittleEndian(dos[0x3C..]);
        if (peOffset < 64 || peOffset > 0x10000000 || peOffset + 24L > laenge)
        {
            return new JsonObject { ["mz"] = true, ["gueltig"] = false, ["hinweis"] = "MZ-Kopf ohne gültigen PE-Kopf." };
        }
        Span<byte> coff = stackalloc byte[24];
        if (!GenauLesen(datei, coff, peOffset) || coff[0] != (byte)'P' || coff[1] != (byte)'E' || coff[2] != 0 || coff[3] != 0)
        {
            return new JsonObject { ["mz"] = true, ["gueltig"] = false, ["hinweis"] = "MZ-Kopf ohne PE-Signatur." };
        }
        var maschine = BinaryPrimitives.ReadUInt16LittleEndian(coff[4..]);
        var abschnittAnzahl = BinaryPrimitives.ReadUInt16LittleEndian(coff[6..]);
        var zeitstempel = BinaryPrimitives.ReadUInt32LittleEndian(coff[8..]);
        var optionalGroesse = BinaryPrimitives.ReadUInt16LittleEndian(coff[20..]);
        var merkmale = BinaryPrimitives.ReadUInt16LittleEndian(coff[22..]);

        var ergebnis = new JsonObject
        {
            ["gueltig"] = true,
            ["maschine"] = MaschinenName(maschine),
        };

        var optional = new byte[Math.Min((int)optionalGroesse, 4096)];
        var optionalOk = optional.Length >= 2 && GenauLesen(datei, optional, peOffset + 24L);
        var magic = optionalOk ? BinaryPrimitives.ReadUInt16LittleEndian(optional) : (ushort)0;
        var istPe32Plus = magic == 0x20B;
        ergebnis["format"] = magic switch
        {
            0x10B => "PE32",
            0x20B => "PE32+",
            _ => "unbekannt",
        };

        ushort subsystem = 0;
        if (optionalOk && optional.Length >= 70)
        {
            subsystem = BinaryPrimitives.ReadUInt16LittleEndian(optional.AsSpan(68));
        }
        var istDll = (merkmale & 0x2000) != 0;
        ergebnis["typ"] = istDll ? "DLL" : subsystem == 1 ? "nativ (Treiber oder Systemprogramm)" : (merkmale & 0x0002) != 0 ? "EXE" : "nicht ausführbar";
        ergebnis["subsystem"] = SubsystemName(subsystem);

        var zeit = DateTimeOffset.FromUnixTimeSeconds(zeitstempel);
        if (zeit.Year >= 1995 && zeit <= DateTimeOffset.UtcNow.AddDays(1))
        {
            ergebnis["zeitstempel"] = zeit.ToString("yyyy-MM-dd'T'HH:mm:ss'Z'", CultureInfo.InvariantCulture);
        }
        else
        {
            ergebnis["zeitstempelRoh"] = "0x" + zeitstempel.ToString("X8", CultureInfo.InvariantCulture);
            ergebnis["zeitstempelHinweis"] = "Nicht plausibel (reproduzierbarer Build oder verändert).";
        }

        var verzeichnisStart = istPe32Plus ? 112 : 96;
        var anzahlOffset = istPe32Plus ? 108 : 92;
        long zertOffset = 0, zertGroesse = 0;
        var istDotNet = false;
        if (optionalOk && optional.Length >= anzahlOffset + 4)
        {
            var anzahl = BinaryPrimitives.ReadUInt32LittleEndian(optional.AsSpan(anzahlOffset));
            if (anzahl > 4 && optional.Length >= verzeichnisStart + 5 * 8)
            {
                zertOffset = BinaryPrimitives.ReadUInt32LittleEndian(optional.AsSpan(verzeichnisStart + 4 * 8));
                zertGroesse = BinaryPrimitives.ReadUInt32LittleEndian(optional.AsSpan(verzeichnisStart + 4 * 8 + 4));
            }
            if (anzahl > 14 && optional.Length >= verzeichnisStart + 15 * 8)
            {
                istDotNet = BinaryPrimitives.ReadUInt32LittleEndian(optional.AsSpan(verzeichnisStart + 14 * 8 + 4)) > 0;
            }
        }
        ergebnis["dotnet"] = istDotNet;
        ergebnis["eingebetteteSignatur"] = zertGroesse > 0;

        var anzahlAbschnitte = Math.Min((int)abschnittAnzahl, MaxAbschnitte);
        var tabelle = new byte[anzahlAbschnitte * 40];
        long datenEnde = 0;
        if (anzahlAbschnitte > 0 && GenauLesen(datei, tabelle, peOffset + 24L + optionalGroesse))
        {
            var liste = new JsonArray();
            for (var i = 0; i < anzahlAbschnitte; i++)
            {
                var a = tabelle.AsSpan(i * 40, 40);
                var rohGroesse = BinaryPrimitives.ReadUInt32LittleEndian(a[16..]);
                var rohStart = BinaryPrimitives.ReadUInt32LittleEndian(a[20..]);
                var abschnittMerkmale = BinaryPrimitives.ReadUInt32LittleEndian(a[36..]);
                if (rohGroesse > 0)
                {
                    datenEnde = Math.Max(datenEnde, (long)rohStart + rohGroesse);
                }
                if (i < AnzeigeAbschnitte)
                {
                    liste.Add(new JsonObject
                    {
                        ["name"] = AbschnittName(a[..8]),
                        ["rohGroesse"] = rohGroesse,
                        ["ausfuehrbar"] = (abschnittMerkmale & 0x20000000) != 0,
                        ["schreibbar"] = (abschnittMerkmale & 0x80000000) != 0,
                    });
                }
            }
            ergebnis["abschnitte"] = liste;
            if (abschnittAnzahl > AnzeigeAbschnitte)
            {
                ergebnis["abschnitteGesamt"] = abschnittAnzahl;
            }
        }

        if (datenEnde > 0)
        {
            var ende = datenEnde;
            if (zertGroesse > 0 && zertOffset >= datenEnde)
            {
                ende = Math.Max(ende, zertOffset + zertGroesse);
            }
            if (laenge > ende)
            {
                ergebnis["overlayBytes"] = laenge - ende;
            }
        }
        return ergebnis;
    }

    private static bool GenauLesen(SafeFileHandle datei, Span<byte> puffer, long position)
    {
        var gelesen = 0;
        while (gelesen < puffer.Length)
        {
            var n = RandomAccess.Read(datei, puffer[gelesen..], position + gelesen);
            if (n <= 0)
            {
                return false;
            }
            gelesen += n;
        }
        return true;
    }

    private static string AbschnittName(ReadOnlySpan<byte> roh)
    {
        var ende = roh.IndexOf((byte)0);
        var name = Encoding.Latin1.GetString(ende >= 0 ? roh[..ende] : roh);
        return name;
    }

    private static string MaschinenName(ushort m) => m switch
    {
        0x014C => "x86",
        0x8664 => "x64",
        0xAA64 => "ARM64",
        0x01C4 => "ARM",
        0x0200 => "IA64",
        0xA641 => "ARM64EC",
        _ => "0x" + m.ToString("X4", CultureInfo.InvariantCulture),
    };

    private static string SubsystemName(ushort s) => s switch
    {
        1 => "nativ",
        2 => "Windows-Oberfläche",
        3 => "Konsole",
        9 => "Windows CE",
        10 => "EFI-Anwendung",
        11 => "EFI-Boottreiber",
        12 => "EFI-Laufzeittreiber",
        16 => "Boot-Anwendung",
        _ => s.ToString(CultureInfo.InvariantCulture),
    };
}
