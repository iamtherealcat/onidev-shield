using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;

namespace Onidev.Shield.Assistent.Sicherheit;

internal static unsafe partial class Nativ
{
    internal const int CryptprotectUiForbidden = 0x1;

    [StructLayout(LayoutKind.Sequential)]
    internal struct DatenBlob
    {
        public int Groesse;
        public byte* Daten;
    }

    [LibraryImport("crypt32.dll", EntryPoint = "CryptProtectData", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    internal static partial bool CryptProtectData(DatenBlob* eingabe, char* beschreibung, DatenBlob* entropie,
        IntPtr reserviert, IntPtr eingabeaufforderung, int flags, DatenBlob* ausgabe);

    [LibraryImport("crypt32.dll", EntryPoint = "CryptUnprotectData", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    internal static partial bool CryptUnprotectData(DatenBlob* eingabe, char** beschreibung, DatenBlob* entropie,
        IntPtr reserviert, IntPtr eingabeaufforderung, int flags, DatenBlob* ausgabe);

    [LibraryImport("kernel32.dll", EntryPoint = "LocalFree")]
    internal static partial IntPtr LocalFree(IntPtr speicher);

    internal const uint LaufwerkUnbekannt = 0;
    internal const uint LaufwerkOhneWurzel = 1;
    internal const uint LaufwerkNetz = 4;

    [LibraryImport("kernel32.dll", EntryPoint = "GetFinalPathNameByHandleW", SetLastError = true)]
    internal static partial uint GetFinalPathNameByHandleW(SafeFileHandle datei, char* puffer, uint laenge, uint flags);

    [LibraryImport("kernel32.dll", EntryPoint = "GetLongPathNameW", SetLastError = true, StringMarshalling = StringMarshalling.Utf16)]
    internal static partial uint GetLongPathNameW(string kurz, char* puffer, uint laenge);

    [LibraryImport("kernel32.dll", EntryPoint = "QueryDosDeviceW", SetLastError = true, StringMarshalling = StringMarshalling.Utf16)]
    internal static partial uint QueryDosDeviceW(string geraet, char* puffer, uint laenge);

    [LibraryImport("kernel32.dll", EntryPoint = "GetDriveTypeW", StringMarshalling = StringMarshalling.Utf16)]
    internal static partial uint GetDriveTypeW(string wurzel);

    internal const uint GenerischLesen = 0x80000000;
    internal const uint AttributeLesenZugriff = 0x80;
    internal const uint TeilenAlles = 0x7;
    internal const uint VorhandeneOeffnen = 3;
    internal const uint FlagReparsePunktSelbst = 0x00200000;
    internal const uint FlagSicherungsSemantik = 0x02000000;
    internal const uint FlagSequentiell = 0x08000000;
    internal const int KlasseAttributTag = 9;
    internal static readonly IntPtr UngueltigesHandle = new(-1);

    [StructLayout(LayoutKind.Sequential)]
    internal struct AttributTagInfo
    {
        public uint Attribute;
        public uint ReparseTag;
    }

    [LibraryImport("kernel32.dll", EntryPoint = "CreateFileW", SetLastError = true, StringMarshalling = StringMarshalling.Utf16)]
    internal static partial IntPtr CreateFileW(string name, uint zugriff, uint teilen, IntPtr sicherheit, uint erstellung,
        uint flags, IntPtr vorlage);

    [LibraryImport("kernel32.dll", EntryPoint = "GetFileInformationByHandleEx", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    internal static partial bool GetFileInformationByHandleEx(SafeFileHandle datei, int klasse, void* puffer, uint groesse);

    internal const uint WtdUiNone = 2;
    internal const uint WtdRevokeNone = 0;
    internal const uint WtdChoiceFile = 1;
    internal const uint WtdChoiceCatalog = 2;
    internal const uint WtdStateActionVerify = 1;
    internal const uint WtdStateActionClose = 2;
    internal const uint WtdRevocationCheckNone = 0x10;
    internal const uint WtdCacheOnlyUrlRetrieval = 0x1000;
    internal const uint WtdDisableMd2Md4 = 0x2000;
    internal const uint CertNameSimpleDisplayType = 4;

    [StructLayout(LayoutKind.Sequential)]
    internal struct WintrustDateiInfo
    {
        public uint cbStruct;
        public char* pcwszFilePath;
        public IntPtr hFile;
        public Guid* pgKnownSubject;
    }

    [StructLayout(LayoutKind.Sequential)]
    internal struct WintrustKatalogInfo
    {
        public uint cbStruct;
        public uint dwCatalogVersion;
        public char* pcwszCatalogFilePath;
        public char* pcwszMemberTag;
        public char* pcwszMemberFilePath;
        public IntPtr hMemberFile;
        public byte* pbCalculatedFileHash;
        public uint cbCalculatedFileHash;
        public IntPtr pcCatalogContext;
        public IntPtr hCatAdmin;
    }

    [StructLayout(LayoutKind.Sequential)]
    internal struct WintrustDaten
    {
        public uint cbStruct;
        public IntPtr pPolicyCallbackData;
        public IntPtr pSIPClientData;
        public uint dwUIChoice;
        public uint fdwRevocationChecks;
        public uint dwUnionChoice;
        public void* pInfo;
        public uint dwStateAction;
        public IntPtr hWVTStateData;
        public char* pwszURLReference;
        public uint dwProvFlags;
        public uint dwUIContext;
        public IntPtr pSignatureSettings;
    }

    [StructLayout(LayoutKind.Sequential)]
    internal struct KatalogInfo
    {
        public uint cbStruct;
        public fixed char wszCatalogFile[260];
    }

    [LibraryImport("wintrust.dll", EntryPoint = "WinVerifyTrust")]
    internal static partial int WinVerifyTrust(IntPtr fenster, Guid* aktion, WintrustDaten* daten);

    [LibraryImport("wintrust.dll", EntryPoint = "WTHelperProvDataFromStateData")]
    internal static partial IntPtr WTHelperProvDataFromStateData(IntPtr zustand);

    [LibraryImport("wintrust.dll", EntryPoint = "WTHelperGetProvSignerFromChain")]
    internal static partial IntPtr WTHelperGetProvSignerFromChain(IntPtr provDaten, uint signierer,
        [MarshalAs(UnmanagedType.Bool)] bool gegenSignierer, uint gegenSigniererIndex);

    [LibraryImport("wintrust.dll", EntryPoint = "WTHelperGetProvCertFromChain")]
    internal static partial IntPtr WTHelperGetProvCertFromChain(IntPtr signierer, uint zertifikat);

    [LibraryImport("wintrust.dll", EntryPoint = "CryptCATAdminAcquireContext2", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    internal static partial bool CryptCATAdminAcquireContext2(IntPtr* katalogVerwaltung, Guid* subsystem,
        char* hashAlgorithmus, IntPtr strengeRichtlinie, uint flags);

    [LibraryImport("wintrust.dll", EntryPoint = "CryptCATAdminCalcHashFromFileHandle2", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    internal static partial bool CryptCATAdminCalcHashFromFileHandle2(IntPtr katalogVerwaltung, SafeFileHandle datei,
        uint* hashLaenge, byte* hash, uint flags);

    [LibraryImport("wintrust.dll", EntryPoint = "CryptCATAdminEnumCatalogFromHash", SetLastError = true)]
    internal static partial IntPtr CryptCATAdminEnumCatalogFromHash(IntPtr katalogVerwaltung, byte* hash, uint hashLaenge,
        uint flags, IntPtr* vorherigerKatalog);

    [LibraryImport("wintrust.dll", EntryPoint = "CryptCATCatalogInfoFromContext", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    internal static partial bool CryptCATCatalogInfoFromContext(IntPtr katalog, KatalogInfo* info, uint flags);

    [LibraryImport("wintrust.dll", EntryPoint = "CryptCATAdminReleaseCatalogContext", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    internal static partial bool CryptCATAdminReleaseCatalogContext(IntPtr katalogVerwaltung, IntPtr katalog, uint flags);

    [LibraryImport("wintrust.dll", EntryPoint = "CryptCATAdminReleaseContext", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    internal static partial bool CryptCATAdminReleaseContext(IntPtr katalogVerwaltung, uint flags);

    [LibraryImport("crypt32.dll", EntryPoint = "CertGetNameStringW")]
    internal static partial uint CertGetNameStringW(IntPtr zertifikat, uint typ, uint flags, IntPtr typParameter,
        char* puffer, uint laenge);
}
