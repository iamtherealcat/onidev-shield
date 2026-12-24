using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;

namespace Onidev.Shield.Assistent.Sicherheit;

internal enum LaufwerksArt
{
    Lokal,
    Netz,
    Fehlt,
    Unbekannt,
}

internal interface IDateisystemZugriff
{
    string? NetzwerkGrund(string pfad);

    FileAttributes? AttributeLesen(string pfad);

    uint ReparseTagLesen(string pfad);

    LaufwerksArt LaufwerkPruefen(char laufwerk);

    string? SubstZiel(char laufwerk);

    SafeFileHandle OhneLinkOeffnen(string pfad);

    SafeFileHandle NormalOeffnen(string pfad);

    (FileAttributes Attribute, uint ReparseTag) HandleInfo(SafeFileHandle handle);
}

internal sealed class WindowsDateisystem : IDateisystemZugriff
{
    public static WindowsDateisystem Instanz { get; } = new();

    public string? NetzwerkGrund(string pfad) => NetzwerkPfade.NetzwerkGrund(pfad);

    public FileAttributes? AttributeLesen(string pfad)
    {
        try
        {
            return File.GetAttributes(pfad);
        }
        catch (FileNotFoundException)
        {
            return null;
        }
        catch (DirectoryNotFoundException)
        {
            return null;
        }
    }

    public uint ReparseTagLesen(string pfad)
    {
        using var handle = Oeffnen(pfad, Nativ.AttributeLesenZugriff, Nativ.FlagReparsePunktSelbst | Nativ.FlagSicherungsSemantik);
        var (attribute, tag) = HandleInfo(handle);
        return (attribute & FileAttributes.ReparsePoint) != 0 ? tag : 0;
    }

    public LaufwerksArt LaufwerkPruefen(char laufwerk)
    {
        if (!char.IsAsciiLetter(laufwerk))
        {
            return LaufwerksArt.Unbekannt;
        }
        var name = char.ToUpperInvariant(laufwerk) + ":";
        var ziel = DosGeraet(name);
        if (ziel is null)
        {
            return LaufwerksArt.Fehlt;
        }
        if (NetzwerkPfade.IstNetzGeraet(ziel))
        {
            return LaufwerksArt.Netz;
        }
        return Nativ.GetDriveTypeW(name + "\\") switch
        {
            Nativ.LaufwerkNetz => LaufwerksArt.Netz,
            Nativ.LaufwerkOhneWurzel => LaufwerksArt.Fehlt,
            Nativ.LaufwerkUnbekannt => LaufwerksArt.Unbekannt,
            _ => LaufwerksArt.Lokal,
        };
    }

    public string? SubstZiel(char laufwerk)
    {
        if (!char.IsAsciiLetter(laufwerk))
        {
            return null;
        }
        var ziel = DosGeraet(char.ToUpperInvariant(laufwerk) + ":");
        if (ziel is { Length: >= 6 } && ziel.StartsWith(@"\??\", StringComparison.Ordinal)
            && char.IsAsciiLetter(ziel[4]) && ziel[5] == ':')
        {
            var pfad = ziel[4..];
            return pfad.Length == 2 ? pfad + "\\" : pfad;
        }
        return null;
    }

    public SafeFileHandle OhneLinkOeffnen(string pfad) =>
        Oeffnen(pfad, Nativ.GenerischLesen, Nativ.FlagReparsePunktSelbst | Nativ.FlagSequentiell);

    public SafeFileHandle NormalOeffnen(string pfad) =>
        File.OpenHandle(pfad, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete);

    public unsafe (FileAttributes Attribute, uint ReparseTag) HandleInfo(SafeFileHandle handle)
    {
        Nativ.AttributTagInfo info;
        if (!Nativ.GetFileInformationByHandleEx(handle, Nativ.KlasseAttributTag, &info, (uint)sizeof(Nativ.AttributTagInfo)))
        {
            throw new IOException("Die Dateiattribute ließen sich nicht lesen (Fehler " + Marshal.GetLastPInvokeError() + ").");
        }
        return ((FileAttributes)info.Attribute, info.ReparseTag);
    }

    private static SafeFileHandle Oeffnen(string pfad, uint zugriff, uint flags)
    {
        var roh = Nativ.CreateFileW(@"\\?\" + pfad, zugriff, Nativ.TeilenAlles, IntPtr.Zero, Nativ.VorhandeneOeffnen, flags, IntPtr.Zero);
        if (roh == Nativ.UngueltigesHandle)
        {
            var fehler = Marshal.GetLastPInvokeError();
            throw fehler switch
            {
                2 => new FileNotFoundException("Die Datei gibt es nicht."),
                3 => new DirectoryNotFoundException("Der Ordner gibt es nicht."),
                5 => new UnauthorizedAccessException("Zugriff verweigert."),
                32 => new IOException("Die Datei ist von einem anderen Programm gesperrt."),
                _ => new IOException("Die Datei ließ sich nicht öffnen (Fehler " + fehler + ")."),
            };
        }
        return new SafeFileHandle(roh, ownsHandle: true);
    }

    private static unsafe string? DosGeraet(string name)
    {
        const int Laenge = 1024;
        var puffer = stackalloc char[Laenge];
        var n = Nativ.QueryDosDeviceW(name, puffer, Laenge);
        if (n == 0)
        {
            return null;
        }
        return new string(puffer);
    }
}

internal static class EchterPfad
{
    public static unsafe string Lesen(SafeFileHandle handle)
    {
        var laenge = 512u;
        for (var versuch = 0; versuch < 3; versuch++)
        {
            var puffer = new char[laenge];
            uint n;
            fixed (char* p = puffer)
            {
                n = Nativ.GetFinalPathNameByHandleW(handle, p, laenge, 0);
            }
            if (n == 0)
            {
                throw new IOException("Der echte Pfad der Datei ließ sich nicht ermitteln (Fehler " + Marshal.GetLastPInvokeError() + ").");
            }
            if (n < laenge)
            {
                return new string(puffer, 0, (int)n);
            }
            laenge = n + 1;
        }
        throw new IOException("Der echte Pfad der Datei ist zu lang.");
    }

    public static void Pruefen(SafeFileHandle handle, string erwartet)
    {
        var echt = Lesen(handle);
        if (echt.StartsWith(@"\\?\UNC\", StringComparison.OrdinalIgnoreCase))
        {
            throw new IOException(NetzwerkPfade.Meldung);
        }
        if (echt.StartsWith(@"\\?\", StringComparison.Ordinal))
        {
            echt = echt[4..];
        }
        var soll = LangerPfad(erwartet);
        if (!string.Equals(echt, soll, StringComparison.OrdinalIgnoreCase))
        {
            throw new IOException("Der echte Pfad weicht vom geprüften Pfad ab (Verknüpfungspunkt). Zugriff abgelehnt.");
        }
    }

    public static unsafe string LangerPfad(string pfad)
    {
        var laenge = 512u;
        for (var versuch = 0; versuch < 3; versuch++)
        {
            var puffer = new char[laenge];
            uint n;
            fixed (char* p = puffer)
            {
                n = Nativ.GetLongPathNameW(pfad, p, laenge);
            }
            if (n == 0)
            {
                return pfad;
            }
            if (n < laenge)
            {
                return new string(puffer, 0, (int)n);
            }
            laenge = n + 1;
        }
        return pfad;
    }
}
