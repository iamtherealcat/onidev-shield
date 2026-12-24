using System.Buffers.Binary;
using System.ComponentModel;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using Microsoft.Win32.SafeHandles;
using Onidev.Shield.Core.Engine;

namespace Onidev.Shield.Core.Infrastruktur;

public static partial class SichereDatei
{
    private const int Versuche = 10;

    private const uint DateiTraverse = 0x0020;
    private const uint DateiAttributeLesen = 0x0080;
    private const uint Loeschen = 0x00010000;
    private const uint Synchronisieren = 0x00100000;
    private const uint GenerischLesen = 0x80000000;
    private const uint GenerischSchreiben = 0x40000000;

    private const uint TeilenLesen = 0x1;
    private const uint TeilenSchreiben = 0x2;

    private const uint Oeffnen = 1;
    private const uint Anlegen = 2;
    private const uint OeffnenOderAnlegen = 3;

    private const uint OptionOrdner = 0x00000001;
    private const uint OptionSynchronNichtAlarmierbar = 0x00000020;
    private const uint OptionKeinOrdner = 0x00000040;
    private const uint OptionReparsePunktOeffnen = 0x00200000;

    private const uint ObjGrossKleinEgal = 0x00000040;
    private const uint AttributNormal = 0x00000080;
    private const uint AttributOrdner = 0x00000010;
    private const uint AttributReparsePunkt = 0x00000400;

    private const int KlasseUmbenennen = 10;
    private const int KlasseLoeschen = 13;

    private const int StatusNameNichtGefunden = unchecked((int)0xC0000034);
    private const int StatusNameVorhanden = unchecked((int)0xC0000035);
    private const int StatusPfadNichtGefunden = unchecked((int)0xC000003A);
    private const int StatusFreigabeverletzung = unchecked((int)0xC0000043);

    public static void OrdnerAnlegen(string ordner)
    {
        var (laufwerk, teile) = Zerlegen(ordner);
        using var kette = OrdnerOeffnen(ordner, laufwerk, teile, teile.Length, anlegen: true)!;
    }

    public static void Anhaengen(string datei, ReadOnlySpan<byte> daten, ReadOnlySpan<byte> kopf = default)
    {
        var (laufwerk, teile) = Zerlegen(datei);
        using var kette = OrdnerOeffnen(datei, laufwerk, teile, teile.Length - 1, anlegen: true)!;
        using var handle = MitWiederholung(() => DateiOeffnen(kette.Letzter, teile[^1], datei,
                GenerischSchreiben | DateiAttributeLesen | Synchronisieren, TeilenLesen, OeffnenOderAnlegen))
            ?? throw new FileNotFoundException($"Die Datei \"{Anzeige(datei)}\" konnte nicht angelegt werden.", datei);
        DateiPruefen(handle, datei);
        var laenge = RandomAccess.GetLength(handle);
        if (laenge == 0 && !kopf.IsEmpty)
        {
            RandomAccess.Write(handle, kopf, 0);
            laenge = kopf.Length;
        }
        RandomAccess.Write(handle, daten, laenge);
    }

    public static void Ersetzen(string datei, ReadOnlySpan<byte> daten)
    {
        var (laufwerk, teile) = Zerlegen(datei);
        var name = teile[^1];
        using var kette = OrdnerOeffnen(datei, laufwerk, teile, teile.Length - 1, anlegen: true)!;
        using var temp = TempAnlegen(kette.Letzter, name, datei);
        var umbenannt = false;
        try
        {
            DateiPruefen(temp, datei);
            RandomAccess.Write(temp, daten, 0);
            if (!FlushFileBuffers(temp))
            {
                throw Fehler(Marshal.GetLastPInvokeError(), datei, istNtStatus: false);
            }
            var ordner = kette.Letzter;
            MitWiederholung(() => Umbenennen(temp, ordner, name, datei));
            umbenannt = true;
        }
        finally
        {
            if (!umbenannt)
            {
                NtSetInformationFile(temp, out _, [1, 0, 0, 0, 0, 0, 0, 0], 8, KlasseLoeschen);
            }
        }
    }

    private static SafeFileHandle TempAnlegen(SafeFileHandle ordner, string name, string datei)
    {
        for (var versuch = 0; ; versuch++)
        {
            var tempName = $"{name}.{Convert.ToHexStringLower(RandomNumberGenerator.GetBytes(4))}.tmp";
            var status = NtOeffnen(ordner, tempName, GenerischSchreiben | Loeschen | DateiAttributeLesen | Synchronisieren, 0,
                Anlegen, OptionKeinOrdner | OptionSynchronNichtAlarmierbar | OptionReparsePunktOeffnen, AttributNormal, out var handle);
            if (status == 0)
            {
                return handle;
            }
            handle.Dispose();
            if (status != StatusNameVorhanden || versuch >= 5)
            {
                throw Fehler(status, datei + " (" + tempName + ")");
            }
        }
    }

    public static byte[]? Lesen(string datei, long maxBytes)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(maxBytes);
        var (laufwerk, teile) = Zerlegen(datei);
        using var kette = OrdnerOeffnen(datei, laufwerk, teile, teile.Length - 1, anlegen: false);
        if (kette is null)
        {
            return null;
        }
        using var handle = MitWiederholung(() => DateiOeffnen(kette.Letzter, teile[^1], datei,
            GenerischLesen | Synchronisieren, TeilenLesen | TeilenSchreiben, Oeffnen));
        if (handle is null)
        {
            return null;
        }
        DateiPruefen(handle, datei);
        var laenge = RandomAccess.GetLength(handle);
        if (laenge > maxBytes)
        {
            throw new IOException($"Die Datei \"{Anzeige(datei)}\" ist zu groß ({laenge} Bytes, erlaubt {maxBytes}).");
        }
        var puffer = new byte[laenge];
        var gelesen = 0;
        while (gelesen < puffer.Length)
        {
            var n = RandomAccess.Read(handle, puffer.AsSpan(gelesen), gelesen);
            if (n == 0)
            {
                break;
            }
            gelesen += n;
        }
        return gelesen == puffer.Length ? puffer : puffer[..gelesen];
    }

    private static (char Laufwerk, string[] Teile) Zerlegen(string pfad)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(pfad);
        if (PfadPruefung.NetzwerkFormGrund(pfad) is { } netz)
        {
            throw new UnsichererPfadException(pfad, netz);
        }
        if (pfad.Length < 3 || !char.IsAsciiLetter(pfad[0]) || pfad[1] != ':' || pfad[2] is not ('\\' or '/'))
        {
            throw new UnsichererPfadException(pfad, "nur vollständige lokale Pfade mit Laufwerksbuchstaben (X:\\...) sind erlaubt");
        }
        var teile = pfad[3..].Split(['\\', '/'], StringSplitOptions.RemoveEmptyEntries);
        if (teile.Length == 0)
        {
            throw new UnsichererPfadException(pfad, "der Pfad nennt keinen Ordner und keine Datei");
        }
        var ungueltig = Path.GetInvalidFileNameChars();
        foreach (var t in teile)
        {
            if (t is "." or ".." || t.EndsWith('.') || t.EndsWith(' ') || t.AsSpan().IndexOfAny(ungueltig) >= 0)
            {
                throw new UnsichererPfadException(pfad, $"ungültiger Bestandteil \"{IdPruefung.Anzeigen(t, 80)}\"");
            }
        }
        return (char.ToUpperInvariant(pfad[0]), teile);
    }

    private static Kette? OrdnerOeffnen(string pfad, char laufwerk, string[] teile, int anzahl, bool anlegen)
    {
        var kette = new Kette();
        try
        {
            var status = NtOeffnen(null, $@"\??\{laufwerk}:\", DateiTraverse | DateiAttributeLesen | Synchronisieren,
                TeilenLesen | TeilenSchreiben, Oeffnen, OptionOrdner | OptionSynchronNichtAlarmierbar, 0, out var wurzel);
            if (status != 0)
            {
                wurzel.Dispose();
                throw Fehler(status, $@"{laufwerk}:\");
            }
            kette.Hinzufuegen(wurzel);
            for (var i = 0; i < anzahl; i++)
            {
                var bisHier = $@"{laufwerk}:\" + string.Join('\\', teile, 0, i + 1);
                var h = MitWiederholung(() =>
                {
                    var s = NtOeffnen(kette.Letzter, teile[i], DateiTraverse | DateiAttributeLesen | Synchronisieren,
                        TeilenLesen | TeilenSchreiben, anlegen ? OeffnenOderAnlegen : Oeffnen,
                        OptionOrdner | OptionSynchronNichtAlarmierbar | OptionReparsePunktOeffnen, 0, out var handle);
                    if (s == 0)
                    {
                        return handle;
                    }
                    handle.Dispose();
                    if (!anlegen && s is StatusNameNichtGefunden or StatusPfadNichtGefunden)
                    {
                        return null;
                    }
                    throw Fehler(s, bisHier);
                });
                if (h is null)
                {
                    kette.Dispose();
                    return null;
                }
                kette.Hinzufuegen(h);
                var info = Info(h, bisHier);
                if ((info.Attribute & AttributReparsePunkt) != 0)
                {
                    throw new UnsichererPfadException(pfad, $"\"{Anzeige(bisHier)}\" ist eine Junction, ein Symlink oder ein Bereitstellungspunkt");
                }
                if ((info.Attribute & AttributOrdner) == 0)
                {
                    throw new IOException($"\"{Anzeige(bisHier)}\" ist kein Ordner.");
                }
            }
            return kette;
        }
        catch
        {
            kette.Dispose();
            throw;
        }
    }

    private static SafeFileHandle? DateiOeffnen(SafeFileHandle ordner, string name, string pfad, uint zugriff, uint teilen, uint anlage)
    {
        var status = NtOeffnen(ordner, name, zugriff, teilen, anlage,
            OptionKeinOrdner | OptionSynchronNichtAlarmierbar | OptionReparsePunktOeffnen, AttributNormal, out var handle);
        if (status == 0)
        {
            return handle;
        }
        handle.Dispose();
        if (anlage == Oeffnen && status is StatusNameNichtGefunden or StatusPfadNichtGefunden)
        {
            return null;
        }
        throw Fehler(status, pfad);
    }

    private static void DateiPruefen(SafeFileHandle handle, string pfad)
    {
        var info = Info(handle, pfad);
        if ((info.Attribute & AttributReparsePunkt) != 0)
        {
            throw new UnsichererPfadException(pfad, "die Datei ist ein Symlink oder ein anderer Reparse-Point");
        }
        if ((info.Attribute & AttributOrdner) != 0)
        {
            throw new IOException($"\"{Anzeige(pfad)}\" ist ein Ordner.");
        }
        if (info.Links != 1)
        {
            throw new UnsichererPfadException(pfad, $"die Datei hat {info.Links} Namen (Hardlink)");
        }
    }

    private static void Umbenennen(SafeFileHandle datei, SafeFileHandle ordner, string name, string pfad)
    {
        var zeiger = IntPtr.Size;
        var laengeVersatz = zeiger * 2;
        var nameVersatz = laengeVersatz + 4;
        var nameBytes = name.Length * 2;
        var puffer = new byte[nameVersatz + nameBytes + 8];
        puffer[0] = 1;
        var addRef = false;
        try
        {
            ordner.DangerousAddRef(ref addRef);
            var wert = ordner.DangerousGetHandle();
            if (zeiger == 8)
            {
                BinaryPrimitives.WriteInt64LittleEndian(puffer.AsSpan(zeiger), wert.ToInt64());
            }
            else
            {
                BinaryPrimitives.WriteInt32LittleEndian(puffer.AsSpan(zeiger), wert.ToInt32());
            }
            BinaryPrimitives.WriteUInt32LittleEndian(puffer.AsSpan(laengeVersatz), (uint)nameBytes);
            for (var i = 0; i < name.Length; i++)
            {
                BinaryPrimitives.WriteUInt16LittleEndian(puffer.AsSpan(nameVersatz + i * 2), name[i]);
            }
            var status = NtSetInformationFile(datei, out _, puffer, (uint)puffer.Length, KlasseUmbenennen);
            if (status != 0)
            {
                throw Fehler(status, pfad);
            }
        }
        finally
        {
            if (addRef)
            {
                ordner.DangerousRelease();
            }
        }
    }

    private static T MitWiederholung<T>(Func<T> aktion)
    {
        for (var versuch = 1; ; versuch++)
        {
            try
            {
                return aktion();
            }
            catch (IOException ex) when (versuch < Versuche && ex.HResult == unchecked((int)0x80070020))
            {
                Thread.Sleep(25 * versuch);
            }
        }
    }

    private static void MitWiederholung(Action aktion) => MitWiederholung(() =>
    {
        aktion();
        return true;
    });

    private static DateiInfo Info(SafeFileHandle handle, string pfad)
    {
        if (!GetFileInformationByHandle(handle, out var info))
        {
            throw Fehler(Marshal.GetLastPInvokeError(), pfad, istNtStatus: false);
        }
        return info;
    }

    private static Exception Fehler(int status, string pfad, bool istNtStatus = true)
    {
        var code = istNtStatus ? (int)RtlNtStatusToDosError(status) : status;
        var text = $"{new Win32Exception(code).Message} (\"{Anzeige(pfad)}\")";
        return code switch
        {
            2 => new FileNotFoundException(text, pfad),
            3 => new DirectoryNotFoundException(text),
            5 => new UnauthorizedAccessException(text),
            _ => new IOException(text, unchecked((int)0x80070000) | (code & 0xFFFF)),
        };
    }

    private static string Anzeige(string pfad) => IdPruefung.Anzeigen(pfad, 200);

    private static int NtOeffnen(SafeFileHandle? basis, string name, uint zugriff, uint teilen, uint anlage, uint optionen,
        uint attribute, out SafeFileHandle handle)
    {
        var nameZeiger = Marshal.StringToHGlobalUni(name);
        var textZeiger = Marshal.AllocHGlobal(Marshal.SizeOf<UnicodeText>());
        var addRef = false;
        try
        {
            Marshal.StructureToPtr(new UnicodeText
            {
                Length = checked((ushort)(name.Length * 2)),
                MaximumLength = checked((ushort)(name.Length * 2 + 2)),
                Buffer = nameZeiger,
            }, textZeiger, false);
            var wurzel = IntPtr.Zero;
            if (basis is not null)
            {
                basis.DangerousAddRef(ref addRef);
                wurzel = basis.DangerousGetHandle();
            }
            var oa = new ObjektAttribute
            {
                Length = (uint)Marshal.SizeOf<ObjektAttribute>(),
                RootDirectory = wurzel,
                ObjectName = textZeiger,
                Attributes = ObjGrossKleinEgal,
            };
            return NtCreateFile(out handle, zugriff, ref oa, out _, IntPtr.Zero, attribute, teilen, anlage, optionen, IntPtr.Zero, 0);
        }
        finally
        {
            if (addRef)
            {
                basis!.DangerousRelease();
            }
            Marshal.FreeHGlobal(textZeiger);
            Marshal.FreeHGlobal(nameZeiger);
        }
    }

    private sealed class Kette : IDisposable
    {
        private readonly List<SafeFileHandle> _handles = [];

        public SafeFileHandle Letzter => _handles[^1];

        public void Hinzufuegen(SafeFileHandle handle) => _handles.Add(handle);

        public void Dispose()
        {
            for (var i = _handles.Count - 1; i >= 0; i--)
            {
                _handles[i].Dispose();
            }
            _handles.Clear();
        }
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct UnicodeText
    {
        public ushort Length;
        public ushort MaximumLength;
        public IntPtr Buffer;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct ObjektAttribute
    {
        public uint Length;
        public IntPtr RootDirectory;
        public IntPtr ObjectName;
        public uint Attributes;
        public IntPtr SecurityDescriptor;
        public IntPtr SecurityQualityOfService;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct IoStatus
    {
        public IntPtr Status;
        public UIntPtr Information;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct DateiInfo
    {
        public uint Attribute;
        public uint ErstelltNieder;
        public uint ErstelltHoch;
        public uint ZugriffNieder;
        public uint ZugriffHoch;
        public uint GeschriebenNieder;
        public uint GeschriebenHoch;
        public uint Seriennummer;
        public uint GroesseHoch;
        public uint GroesseNieder;
        public uint Links;
        public uint IndexHoch;
        public uint IndexNieder;
    }

    [LibraryImport("ntdll.dll")]
    private static partial int NtCreateFile(out SafeFileHandle fileHandle, uint desiredAccess, ref ObjektAttribute objectAttributes,
        out IoStatus ioStatusBlock, IntPtr allocationSize, uint fileAttributes, uint shareAccess, uint createDisposition,
        uint createOptions, IntPtr eaBuffer, uint eaLength);

    [LibraryImport("ntdll.dll")]
    private static partial int NtSetInformationFile(SafeFileHandle fileHandle, out IoStatus ioStatusBlock, byte[] fileInformation,
        uint length, int fileInformationClass);

    [LibraryImport("ntdll.dll")]
    private static partial uint RtlNtStatusToDosError(int status);

    [LibraryImport("kernel32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static partial bool GetFileInformationByHandle(SafeFileHandle hFile, out DateiInfo lpFileInformation);

    [LibraryImport("kernel32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static partial bool FlushFileBuffers(SafeFileHandle hFile);
}

public sealed class UnsichererPfadException : IOException
{
    public UnsichererPfadException(string pfad, string grund)
        : base($"Aus Sicherheitsgründen nicht verwendet: \"{IdPruefung.Anzeigen(pfad ?? string.Empty, 200)}\" – {grund}.")
    {
        Pfad = pfad ?? string.Empty;
        Grund = grund ?? string.Empty;
    }

    public UnsichererPfadException()
    {
        Pfad = string.Empty;
        Grund = string.Empty;
    }

    public UnsichererPfadException(string message)
        : base(message)
    {
        Pfad = string.Empty;
        Grund = string.Empty;
    }

    public UnsichererPfadException(string message, Exception innerException)
        : base(message, innerException)
    {
        Pfad = string.Empty;
        Grund = string.Empty;
    }

    public string Pfad { get; }

    public string Grund { get; }
}
