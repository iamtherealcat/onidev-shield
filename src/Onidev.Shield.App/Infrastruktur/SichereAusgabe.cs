using System.Globalization;
using System.IO;
using System.Runtime.InteropServices;
using System.Security.Cryptography;

namespace Onidev.Shield.App.Infrastruktur;

public static partial class SichereAusgabe
{
    private const int FehlerExistiert = 183;

    public static string PfadPruefen(string ordner)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(ordner);
        if (ordner.StartsWith(@"\\", StringComparison.Ordinal) || ordner.StartsWith("//", StringComparison.Ordinal))
        {
            throw new IOException($"Netzwerk- und Gerätepfade sind für Entwicklungsausgaben nicht erlaubt: {ordner}");
        }
        var voll = Path.TrimEndingDirectorySeparator(Path.GetFullPath(ordner));
        if (voll.StartsWith(@"\\", StringComparison.Ordinal))
        {
            throw new IOException($"Netzwerk- und Gerätepfade sind für Entwicklungsausgaben nicht erlaubt: {voll}");
        }
        for (var pfad = voll; !string.IsNullOrEmpty(pfad); pfad = Path.GetDirectoryName(pfad))
        {
            if (Attribute(pfad) is not { } attribute)
            {
                continue;
            }
            if ((attribute & FileAttributes.ReparsePoint) != 0)
            {
                throw new IOException($"„{pfad}“ ist ein Verknüpfungspunkt (Junction oder symbolischer Link). Ausgaben dorthin werden abgelehnt.");
            }
            if ((attribute & FileAttributes.Directory) == 0)
            {
                throw new IOException($"„{pfad}“ ist eine Datei, kein Ordner.");
            }
        }
        return voll;
    }

    public static string OrdnerSicherstellen(string ordner)
    {
        var voll = PfadPruefen(ordner);
        Directory.CreateDirectory(voll);
        return PfadPruefen(voll);
    }

    public static string NeuenOrdnerAnlegen(string basis, string praefix)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(praefix);
        var voll = OrdnerSicherstellen(basis);
        var zufall = Convert.ToHexStringLower(RandomNumberGenerator.GetBytes(6));
        var ziel = Path.Combine(voll, $"{praefix}-{DateTime.Now.ToString("yyyyMMdd-HHmmss", CultureInfo.InvariantCulture)}-{zufall}");
        if (!CreateDirectoryW(@"\\?\" + ziel, IntPtr.Zero))
        {
            var fehler = Marshal.GetLastPInvokeError();
            throw new IOException(fehler == FehlerExistiert
                ? $"Das Ziel „{ziel}“ existiert bereits und wird nicht verwendet."
                : $"Der Ordner „{ziel}“ konnte nicht angelegt werden (Win32-Fehler {fehler}).");
        }
        return PfadPruefen(ziel);
    }

    public static FileStream NeueDatei(string ordner, string name) =>
        new(ZielPfad(ordner, name), FileMode.CreateNew, FileAccess.Write, FileShare.None);

    public static FileStream DateiErsetzen(string ordner, string name)
    {
        var pfad = ZielPfad(ordner, name);
        if (Attribute(pfad) is { } attribute)
        {
            if ((attribute & (FileAttributes.ReparsePoint | FileAttributes.Directory)) != 0)
            {
                throw new IOException($"„{pfad}“ ist keine normale Datei (Verknüpfung oder Ordner) und wird nicht überschrieben.");
            }
            File.Delete(pfad);
        }
        return new FileStream(pfad, FileMode.CreateNew, FileAccess.Write, FileShare.None);
    }

    private static string ZielPfad(string ordner, string name)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(name);
        if (name.IndexOfAny(Path.GetInvalidFileNameChars()) >= 0 || name is "." or "..")
        {
            throw new ArgumentException("Ungültiger Dateiname: " + name, nameof(name));
        }
        return Path.Combine(PfadPruefen(ordner), name);
    }

    private static FileAttributes? Attribute(string pfad)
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

    [LibraryImport("kernel32.dll", EntryPoint = "CreateDirectoryW", SetLastError = true, StringMarshalling = StringMarshalling.Utf16)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static partial bool CreateDirectoryW(string pfad, IntPtr sicherheitsattribute);
}
