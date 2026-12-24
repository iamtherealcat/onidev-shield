using System.Buffers.Binary;
using System.Runtime.InteropServices;
using System.Text;
using Microsoft.Win32.SafeHandles;
using Onidev.Shield.Core.Engine;

namespace Onidev.Shield.Core.Infrastruktur;

public static partial class PfadPruefung
{
    public const int MaxLinkEbenen = 8;

    internal const uint TagJunction = 0xA0000003;
    internal const uint TagSymlink = 0xA000000C;

    private static readonly string[] NtPraefixe = [@"\??\", @"\DosDevices\", @"\GLOBAL??\"];

    private static readonly char[] Rand = ['\t', '\n', '\v', '\f', '\r', ' ', '"'];

    internal static string RandEntfernen(string text) => text.Trim(Rand);

    public static bool IstNetzwerkpfad(string? pfad) => NetzwerkGrund(pfad) is not null;

    public static string? NetzwerkGrund(string? pfad) => Grund(pfad, WindowsPfadSystem.Instanz, linksPruefen: true);

    public static bool IstNetzwerkForm(string? pfad) => NetzwerkFormGrund(pfad) is not null;

    public static string? NetzwerkFormGrund(string? pfad) => Grund(pfad, WindowsPfadSystem.Instanz, linksPruefen: false);

    public const FileAttributes NurOnlineAttribute = (FileAttributes)0x1000 | (FileAttributes)0x40000 | (FileAttributes)0x400000;

    public static bool IstNurOnline(string? pfad)
    {
        if (string.IsNullOrWhiteSpace(pfad))
        {
            return false;
        }
        if (IstNetzwerkpfad(pfad))
        {
            return true;
        }
        try
        {
            return (File.GetAttributes(RandEntfernen(pfad)) & NurOnlineAttribute) != 0;
        }
        catch (Exception ex) when (ex is FileNotFoundException or DirectoryNotFoundException)
        {
            return false;
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or ArgumentException or NotSupportedException)
        {
            return true;
        }
    }

    internal static string? Grund(string? pfad, IPfadSystem system, bool linksPruefen)
    {
        ArgumentNullException.ThrowIfNull(system);
        if (string.IsNullOrWhiteSpace(pfad))
        {
            return null;
        }
        var p = RandEntfernen(pfad);
        if (p.Length == 0)
        {
            return null;
        }
        if (p.Contains('\0', StringComparison.Ordinal))
        {
            return "Der Pfad enthält ein NUL-Zeichen und ist nicht auswertbar";
        }
        var grund = Analysieren(p, system, 0, out var lokal);
        if (grund is not null || !linksPruefen || lokal is not { } start)
        {
            return grund;
        }
        return LinksPruefen(start, system);
    }

    private static string? Analysieren(string p, IPfadSystem sys, int tiefe, out LokalerPfad? lokal)
    {
        lokal = null;
        if (tiefe > 2)
        {
            return "Der Pfad ist nicht auswertbar";
        }
        if (p.Length >= 2 && IstTrenner(p[0]) && IstTrenner(p[1]))
        {
            if (p.StartsWith(@"\\?\", StringComparison.Ordinal))
            {
                return Geraet(p[4..], sys, woertlich: true, tiefe, out lokal);
            }
            if (p.StartsWith(@"\\.\", StringComparison.Ordinal))
            {
                if (sys.VollerPfad(p) is not { } n)
                {
                    return "Der Pfad ist nicht auswertbar";
                }
                return n.StartsWith(@"\\.\", StringComparison.Ordinal)
                    ? Geraet(n[4..], sys, woertlich: false, tiefe, out lokal)
                    : Analysieren(n, sys, tiefe + 1, out lokal);
            }
            return "UNC-Netzwerkpfad (\\\\Server\\Freigabe, //Server, \\\\localhost, WebDAV \\\\Host@SSL)";
        }
        if (p.StartsWith(@"\??\", StringComparison.Ordinal))
        {
            return Geraet(p[4..], sys, woertlich: true, tiefe, out lokal);
        }
        if (p.Length >= 8 && IstTrenner(p[0]) && p.AsSpan(1, 6).Equals("Device", StringComparison.OrdinalIgnoreCase) && IstTrenner(p[7]))
        {
            return "NT-Gerätepfad (\\Device\\…, z. B. \\Device\\Mup), nicht prüfbar";
        }
        if (UrlSchema(p) is { } schema)
        {
            return $"URL-Pfad ({schema}:) statt eines lokalen Ordners";
        }
        if (p.Length >= 2 && char.IsAsciiLetter(p[0]) && p[1] == ':' && DosGrund(p[..2], sys, tiefe) is { } netz)
        {
            return netz;
        }

        if (sys.VollerPfad(p) is not { } voll)
        {
            return "Der Pfad ist nicht auswertbar";
        }
        if (voll.Length >= 3 && char.IsAsciiLetter(voll[0]) && voll[1] == ':' && voll[2] == '\\')
        {
            if (DosGrund(voll[..2], sys, tiefe) is { } g)
            {
                return g;
            }
            lokal = new LokalerPfad(Laufwerkswurzel(voll[0]), Teile(voll.AsSpan(3)));
            return null;
        }
        if (string.Equals(voll, p, StringComparison.Ordinal))
        {
            return "Der Pfad ist nicht auswertbar";
        }
        return Analysieren(voll, sys, tiefe + 1, out lokal) is { } r ? $"\"{Anzeige(voll)}\": {r}" : null;
    }

    private static string? Geraet(string rest, IPfadSystem sys, bool woertlich, int tiefe, out LokalerPfad? lokal)
    {
        lokal = null;
        if (rest.Length >= 2 && char.IsAsciiLetter(rest[0]) && rest[1] == ':' && (rest.Length == 2 || rest[2] == '\\'))
        {
            if (DosGrund(rest[..2], sys, tiefe) is { } g)
            {
                return g;
            }
            lokal = new LokalerPfad(Laufwerkswurzel(rest[0]), Teile(rest.AsSpan(Math.Min(3, rest.Length))));
            return null;
        }
        var n = woertlich ? VolumeLaenge(rest) : 0;
        if (n > 0)
        {
            if (DosGrund(rest[..n], sys, tiefe) is { } g)
            {
                return g;
            }
            lokal = new LokalerPfad(@"\\?\" + rest[..n] + @"\", Teile(rest.AsSpan(Math.Min(n + 1, rest.Length))));
            return null;
        }
        if (rest.StartsWith("UNC", StringComparison.OrdinalIgnoreCase) && (rest.Length == 3 || IstTrenner(rest[3])))
        {
            return "Netzwerkpfad (\\\\?\\UNC\\…, \\??\\UNC\\…)";
        }
        return "Gerätepfad ohne lokales Laufwerk (z. B. \\\\?\\GLOBALROOT\\Device\\Mup\\…), nicht prüfbar";
    }

    private static string? LinksPruefen(LokalerPfad start, IPfadSystem sys)
    {
        var pfad = start;
        var ebenen = 0;
        while (true)
        {
            var dosName = pfad.Wurzel[4..^1];
            if (sys.DosZiel(dosName) is { } dosZiel && ErsatzZiel(dosZiel) is { } ersatz)
            {
                if (++ebenen > MaxLinkEbenen)
                {
                    return $"Mehr als {MaxLinkEbenen} Link-Ebenen (bei \"{Anzeige(dosName)}\"), nicht prüfbar";
                }
                var umgeleitet = pfad.Teile.Length == 0 ? ersatz : ersatz.TrimEnd('\\') + "\\" + string.Join('\\', pfad.Teile);
                var g = Analysieren(umgeleitet, sys, 0, out var ziel);
                if (g is not null)
                {
                    return $"Link ins Netz: Laufwerk \"{Anzeige(dosName)}\" zeigt auf \"{Anzeige(ersatz)}\" ({g})";
                }
                if (ziel is null)
                {
                    return $"Das Ziel des Laufwerks \"{Anzeige(dosName)}\" ist nicht auswertbar";
                }
                pfad = ziel.Value;
                continue;
            }

            var bisher = new List<string>(pfad.Teile.Length);
            LokalerPfad? weiter = null;
            for (var i = 0; i < pfad.Teile.Length && weiter is null; i++)
            {
                var kandidat = bisher.Count == 0
                    ? pfad.Wurzel + pfad.Teile[i]
                    : pfad.Wurzel + string.Join('\\', bisher) + "\\" + pfad.Teile[i];
                var eintrag = sys.Eintrag(kandidat);
                if (eintrag.Zustand == EintragZustand.Fehlt)
                {
                    return null;
                }
                if (eintrag.Zustand == EintragZustand.Unlesbar)
                {
                    return $"\"{Anzeige(kandidat)}\" ist nicht prüfbar ({eintrag.Fehler})";
                }
                if ((eintrag.Attribute & FileAttributes.ReparsePoint) == 0)
                {
                    bisher.Add(pfad.Teile[i]);
                    continue;
                }
                if (sys.Link(kandidat) is not { } link)
                {
                    return $"Die Link-Daten von \"{Anzeige(kandidat)}\" sind nicht lesbar, nicht prüfbar";
                }
                if (!link.IstNamensverweis)
                {
                    bisher.Add(pfad.Teile[i]);
                    continue;
                }
                if (link.Tag is not (TagSymlink or TagJunction))
                {
                    return $"\"{Anzeige(kandidat)}\" ist ein Link unbekannter Art (0x{link.Tag:X8}), nicht prüfbar";
                }
                if (++ebenen > MaxLinkEbenen)
                {
                    return $"Mehr als {MaxLinkEbenen} Link-Ebenen (bei \"{Anzeige(kandidat)}\"), nicht prüfbar";
                }
                var ziel = link.Relativ ? RelativesZiel(pfad.Wurzel, bisher, link.Ziel) : NtZiel(link.Ziel);
                if (ziel is null)
                {
                    return $"Das Ziel des Links \"{Anzeige(kandidat)}\" ist nicht auswertbar (\"{Anzeige(link.Ziel)}\")";
                }
                var rest = pfad.Teile[(i + 1)..];
                var neu = rest.Length == 0 ? ziel : ziel.TrimEnd('\\') + "\\" + string.Join('\\', rest);
                var grund = Analysieren(neu, sys, 0, out var lokal);
                if (grund is not null)
                {
                    return $"Link ins Netz: \"{Anzeige(kandidat)}\" zeigt auf \"{Anzeige(ziel)}\" ({grund})";
                }
                if (lokal is null)
                {
                    return $"Das Ziel des Links \"{Anzeige(kandidat)}\" ist nicht auswertbar";
                }
                weiter = lokal;
            }
            if (weiter is null)
            {
                return null;
            }
            pfad = weiter.Value;
        }
    }

    private static string? NtZiel(string ziel)
    {
        if (ErsatzZiel(ziel) is { } win32)
        {
            return win32;
        }
        return ziel.StartsWith(@"\Device\", StringComparison.OrdinalIgnoreCase) ? ziel : null;
    }

    private static string? ErsatzZiel(string ziel)
    {
        foreach (var praefix in NtPraefixe)
        {
            if (ziel.StartsWith(praefix, StringComparison.OrdinalIgnoreCase))
            {
                return @"\\?\" + ziel[praefix.Length..];
            }
        }
        return null;
    }

    private static string? RelativesZiel(string wurzel, List<string> ordner, string relativ)
    {
        var teile = relativ.StartsWith('\\') ? new List<string>() : new List<string>(ordner);
        foreach (var t in relativ.Split('\\'))
        {
            if (t.Length == 0 || t == ".")
            {
                continue;
            }
            if (t == "..")
            {
                if (teile.Count == 0)
                {
                    return null;
                }
                teile.RemoveAt(teile.Count - 1);
                continue;
            }
            teile.Add(t);
        }
        return wurzel + string.Join('\\', teile);
    }

    private static bool IstTrenner(char c) => c is '\\' or '/';

    private static string Laufwerkswurzel(char buchstabe) => @"\\?\" + char.ToUpperInvariant(buchstabe) + @":\";

    private static string[] Teile(ReadOnlySpan<char> rest) => rest.ToString().Split('\\', StringSplitOptions.RemoveEmptyEntries);

    private static int VolumeLaenge(string rest)
    {
        const string Praefix = "Volume{";
        const int Laenge = 7 + 36 + 1;
        return rest.Length >= Laenge
            && rest.StartsWith(Praefix, StringComparison.OrdinalIgnoreCase)
            && rest[Laenge - 1] == '}'
            && (rest.Length == Laenge || rest[Laenge] == '\\')
            && Guid.TryParseExact(rest.AsSpan(Praefix.Length, 36), "D", out _)
            ? Laenge
            : 0;
    }

    private static string? UrlSchema(string p)
    {
        var doppelpunkt = p.IndexOf(':', StringComparison.Ordinal);
        if (doppelpunkt < 2 || !char.IsAsciiLetter(p[0]))
        {
            return null;
        }
        for (var i = 1; i < doppelpunkt; i++)
        {
            var c = p[i];
            if (!char.IsAsciiLetterOrDigit(c) && c is not ('+' or '-' or '.'))
            {
                return null;
            }
        }
        return p[..doppelpunkt];
    }

    private static string? DosGrund(string name, IPfadSystem sys, int tiefe)
    {
        var anzeige = name.Length == 2 ? char.ToUpperInvariant(name[0]) + ":" : name;
        if (sys.DosZiel(anzeige) is { } ziel)
        {
            if (ErsatzZiel(ziel) is { } ersatz)
            {
                return Analysieren(ersatz, sys, tiefe + 1, out _) is { } g
                    ? $"Laufwerk {anzeige} zeigt auf \"{Anzeige(ersatz)}\" ({g})"
                    : null;
            }
            if (IstRedirector(ziel))
            {
                return $"Netzlaufwerk {anzeige} ({IdPruefung.Anzeigen(ziel, 120)})";
            }
        }
        if (name.Length != 2)
        {
            return null;
        }
        return sys.LaufwerkTyp(anzeige[0]) switch
        {
            DriveType.Network => $"Netzlaufwerk {anzeige}",
            DriveType.Unknown => $"Laufwerk {anzeige} hat einen unbekannten Typ, nicht prüfbar",
            _ => null,
        };
    }

    private static bool IstRedirector(string ziel) =>
        ziel.StartsWith(@"\Device\Mup", StringComparison.OrdinalIgnoreCase)
        || ziel.StartsWith(@"\Device\LanmanRedirector", StringComparison.OrdinalIgnoreCase)
        || ziel.StartsWith(@"\Device\WebDavRedirector", StringComparison.OrdinalIgnoreCase)
        || ziel.Contains(@"\;", StringComparison.Ordinal);

    private static string Anzeige(string pfad)
    {
        var p = pfad.Length >= 7 && pfad.StartsWith(@"\\?\", StringComparison.Ordinal) && char.IsAsciiLetter(pfad[4]) && pfad[5] == ':'
            ? pfad[4..]
            : pfad;
        return IdPruefung.Anzeigen(p, 200);
    }
}

internal readonly record struct LokalerPfad(string Wurzel, string[] Teile);

internal enum EintragZustand
{
    Vorhanden,
    Fehlt,
    Unlesbar,
}

internal readonly record struct EintragInfo(EintragZustand Zustand, FileAttributes Attribute, string? Fehler = null);

internal sealed record LinkDaten(uint Tag, string Ziel, bool Relativ)
{
    public bool IstNamensverweis => (Tag & 0x20000000) != 0;
}

internal interface IPfadSystem
{
    DriveType LaufwerkTyp(char laufwerk);

    string? DosZiel(string name);

    string? VollerPfad(string pfad);

    EintragInfo Eintrag(string pfad);

    LinkDaten? Link(string pfad);
}

internal sealed partial class WindowsPfadSystem : IPfadSystem
{
    private const uint FsctlGetReparsePoint = 0x000900A8;
    private const uint DateiTeilenAlle = 0x7;
    private const uint OeffnenVorhanden = 3;
    private const uint FlagBackupSemantik = 0x02000000;
    private const uint FlagReparsePunktOeffnen = 0x00200000;

    public static readonly WindowsPfadSystem Instanz = new();

    public DriveType LaufwerkTyp(char laufwerk)
    {
        try
        {
            return new DriveInfo(laufwerk.ToString()).DriveType;
        }
        catch (ArgumentException)
        {
            return DriveType.Unknown;
        }
    }

    public string? DosZiel(string name)
    {
        foreach (var groesse in (int[])[1024, 16 * 1024])
        {
            var puffer = new char[groesse];
            var laenge = QueryDosDeviceW(name, puffer, (uint)puffer.Length);
            if (laenge > 0)
            {
                var ende = Array.IndexOf(puffer, '\0', 0, (int)Math.Min(laenge, (uint)puffer.Length));
                return new string(puffer, 0, ende < 0 ? (int)Math.Min(laenge, (uint)puffer.Length) : ende);
            }
            if (Marshal.GetLastPInvokeError() != 122)
            {
                return null;
            }
        }
        return null;
    }

    public string? VollerPfad(string pfad)
    {
        var puffer = new char[520];
        for (var versuch = 0; versuch < 4; versuch++)
        {
            var laenge = GetFullPathNameW(pfad, (uint)puffer.Length, puffer, IntPtr.Zero);
            if (laenge == 0)
            {
                return null;
            }
            if (laenge < puffer.Length)
            {
                return new string(puffer, 0, (int)laenge);
            }
            if (laenge > 40_000)
            {
                return null;
            }
            puffer = new char[laenge + 1];
        }
        return null;
    }

    public EintragInfo Eintrag(string pfad)
    {
        try
        {
            return new EintragInfo(EintragZustand.Vorhanden, File.GetAttributes(pfad));
        }
        catch (Exception ex) when (ex is FileNotFoundException or DirectoryNotFoundException or ArgumentException)
        {
            return new EintragInfo(EintragZustand.Fehlt, 0);
        }
        catch (UnauthorizedAccessException)
        {
            return new EintragInfo(EintragZustand.Unlesbar, 0, "Zugriff verweigert");
        }
        catch (IOException ex) when (ex.HResult is unchecked((int)0x8007007B) or unchecked((int)0x800700A1) or unchecked((int)0x80070015)
                                         or unchecked((int)0x80070002) or unchecked((int)0x80070003))
        {
            return new EintragInfo(EintragZustand.Fehlt, 0);
        }
        catch (IOException ex)
        {
            return new EintragInfo(EintragZustand.Unlesbar, 0, ex.Message);
        }
    }

    public LinkDaten? Link(string pfad)
    {
        using var handle = CreateFileW(pfad, 0, DateiTeilenAlle, IntPtr.Zero, OeffnenVorhanden,
            FlagBackupSemantik | FlagReparsePunktOeffnen, IntPtr.Zero);
        if (handle.IsInvalid)
        {
            return null;
        }
        var puffer = new byte[16 * 1024];
        if (!DeviceIoControl(handle, FsctlGetReparsePoint, IntPtr.Zero, 0, puffer, (uint)puffer.Length, out var gelesen, IntPtr.Zero))
        {
            return null;
        }
        return Lesen(puffer.AsSpan(0, (int)Math.Min(gelesen, (uint)puffer.Length)));
    }

    internal static LinkDaten? Lesen(ReadOnlySpan<byte> daten)
    {
        if (daten.Length < 8)
        {
            return null;
        }
        var tag = BinaryPrimitives.ReadUInt32LittleEndian(daten);
        int basis;
        var relativ = false;
        if (tag == PfadPruefung.TagSymlink)
        {
            if (daten.Length < 20)
            {
                return null;
            }
            relativ = (BinaryPrimitives.ReadUInt32LittleEndian(daten[16..]) & 1) != 0;
            basis = 20;
        }
        else if (tag == PfadPruefung.TagJunction)
        {
            if (daten.Length < 16)
            {
                return null;
            }
            basis = 16;
        }
        else
        {
            return new LinkDaten(tag, string.Empty, false);
        }
        int versatz = BinaryPrimitives.ReadUInt16LittleEndian(daten[8..]);
        int laenge = BinaryPrimitives.ReadUInt16LittleEndian(daten[10..]);
        if (laenge % 2 != 0 || basis + versatz + laenge > daten.Length)
        {
            return null;
        }
        return new LinkDaten(tag, Encoding.Unicode.GetString(daten.Slice(basis + versatz, laenge)), relativ);
    }

    [LibraryImport("kernel32.dll", EntryPoint = "GetFullPathNameW", SetLastError = true, StringMarshalling = StringMarshalling.Utf16)]
    private static partial uint GetFullPathNameW(string lpFileName, uint nBufferLength, [Out] char[] lpBuffer, IntPtr lpFilePart);

    [LibraryImport("kernel32.dll", EntryPoint = "QueryDosDeviceW", SetLastError = true, StringMarshalling = StringMarshalling.Utf16)]
    private static partial uint QueryDosDeviceW(string lpDeviceName, [Out] char[] lpTargetPath, uint ucchMax);

    [LibraryImport("kernel32.dll", EntryPoint = "CreateFileW", SetLastError = true, StringMarshalling = StringMarshalling.Utf16)]
    private static partial SafeFileHandle CreateFileW(string lpFileName, uint dwDesiredAccess, uint dwShareMode, IntPtr lpSecurityAttributes,
        uint dwCreationDisposition, uint dwFlagsAndAttributes, IntPtr hTemplateFile);

    [LibraryImport("kernel32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static partial bool DeviceIoControl(SafeFileHandle hDevice, uint dwIoControlCode, IntPtr lpInBuffer, uint nInBufferSize,
        [Out] byte[] lpOutBuffer, uint nOutBufferSize, out uint lpBytesReturned, IntPtr lpOverlapped);
}
