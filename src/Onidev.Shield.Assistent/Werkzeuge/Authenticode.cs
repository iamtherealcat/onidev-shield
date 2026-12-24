using System.Globalization;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;
using Onidev.Shield.Assistent.Sicherheit;

namespace Onidev.Shield.Assistent.Werkzeuge;

internal sealed record SignaturBefund(string Status, string? Grund, string? Signierer, string? Quelle);

internal static unsafe class Authenticode
{
    private const int KeineSignatur = unchecked((int)0x800B0100);
    private const int FormUnbekannt = unchecked((int)0x800B0003);
    private const int AnbieterUnbekannt = unchecked((int)0x800B0001);

    private static readonly Guid GenerischPruefen = new("00AAC56B-CD44-11D0-8CC2-00C04FC295EE");
    private static readonly Guid TreiberPruefen = new("F750E6C3-38EE-11D1-85E5-00C04FC295EE");

    public static SignaturBefund Pruefen(SafeFileHandle datei, string pfad)
    {
        var hinzugefuegt = false;
        datei.DangerousAddRef(ref hinzugefuegt);
        try
        {
            var roh = datei.DangerousGetHandle();
            var ergebnis = DateiPruefen(roh, pfad, out var signierer);
            if (ergebnis == 0)
            {
                return new SignaturBefund("Gueltig", null, signierer, "eingebettet");
            }
            if (ergebnis is KeineSignatur or FormUnbekannt or AnbieterUnbekannt)
            {
                foreach (var algorithmus in new[] { "SHA256", null })
                {
                    if (KatalogPruefen(datei, roh, pfad, algorithmus, out var katalogErgebnis, out var katalogSignierer))
                    {
                        return katalogErgebnis == 0
                            ? new SignaturBefund("Gueltig", null, katalogSignierer, "Katalog")
                            : new SignaturBefund("Ungueltig", Grund(katalogErgebnis), katalogSignierer, "Katalog");
                    }
                }
                return ergebnis == KeineSignatur
                    ? new SignaturBefund("Fehlt", null, null, null)
                    : new SignaturBefund("Unbekannt", "Dateiformat lässt sich nicht prüfen.", null, null);
            }
            return new SignaturBefund("Ungueltig", Grund(ergebnis), signierer, "eingebettet");
        }
        catch (Exception ex) when (ex is DllNotFoundException or EntryPointNotFoundException or SEHException)
        {
            return new SignaturBefund("Unbekannt", "Die Signaturprüfung ist nicht verfügbar.", null, null);
        }
        finally
        {
            if (hinzugefuegt)
            {
                datei.DangerousRelease();
            }
        }
    }

    private static int DateiPruefen(IntPtr datei, string pfad, out string? signierer)
    {
        signierer = null;
        fixed (char* p = pfad)
        {
            var info = new Nativ.WintrustDateiInfo
            {
                cbStruct = (uint)sizeof(Nativ.WintrustDateiInfo),
                pcwszFilePath = p,
                hFile = datei,
                pgKnownSubject = null,
            };
            return Ausfuehren(Nativ.WtdChoiceFile, &info, out signierer);
        }
    }

    private static bool KatalogPruefen(SafeFileHandle datei, IntPtr roh, string pfad, string? algorithmus, out int ergebnis,
        out string? signierer)
    {
        ergebnis = 0;
        signierer = null;
        IntPtr verwaltung;
        var subsystem = TreiberPruefen;
        bool erworben;
        fixed (char* alg = algorithmus)
        {
            erworben = Nativ.CryptCATAdminAcquireContext2(&verwaltung, &subsystem, alg, IntPtr.Zero, 0);
        }
        if (!erworben)
        {
            return false;
        }
        try
        {
            var hash = stackalloc byte[64];
            uint hashLaenge = 64;
            if (!Nativ.CryptCATAdminCalcHashFromFileHandle2(verwaltung, datei, &hashLaenge, hash, 0) || hashLaenge == 0 || hashLaenge > 64)
            {
                return false;
            }
            var katalog = Nativ.CryptCATAdminEnumCatalogFromHash(verwaltung, hash, hashLaenge, 0, null);
            if (katalog == IntPtr.Zero)
            {
                return false;
            }
            try
            {
                var katalogInfo = new Nativ.KatalogInfo { cbStruct = (uint)sizeof(Nativ.KatalogInfo) };
                if (!Nativ.CryptCATCatalogInfoFromContext(katalog, &katalogInfo, 0))
                {
                    return false;
                }
                var tag = Convert.ToHexString(new ReadOnlySpan<byte>(hash, (int)hashLaenge));
                fixed (char* tagZeiger = tag)
                fixed (char* pfadZeiger = pfad)
                {
                    var info = new Nativ.WintrustKatalogInfo
                    {
                        cbStruct = (uint)sizeof(Nativ.WintrustKatalogInfo),
                        dwCatalogVersion = 0,
                        pcwszCatalogFilePath = katalogInfo.wszCatalogFile,
                        pcwszMemberTag = tagZeiger,
                        pcwszMemberFilePath = pfadZeiger,
                        hMemberFile = roh,
                        pbCalculatedFileHash = hash,
                        cbCalculatedFileHash = hashLaenge,
                        pcCatalogContext = IntPtr.Zero,
                        hCatAdmin = verwaltung,
                    };
                    ergebnis = Ausfuehren(Nativ.WtdChoiceCatalog, &info, out signierer);
                }
                return true;
            }
            finally
            {
                Nativ.CryptCATAdminReleaseCatalogContext(verwaltung, katalog, 0);
            }
        }
        finally
        {
            Nativ.CryptCATAdminReleaseContext(verwaltung, 0);
        }
    }

    private static int Ausfuehren(uint auswahl, void* info, out string? signierer)
    {
        signierer = null;
        var aktion = GenerischPruefen;
        var daten = new Nativ.WintrustDaten
        {
            cbStruct = (uint)sizeof(Nativ.WintrustDaten),
            dwUIChoice = Nativ.WtdUiNone,
            fdwRevocationChecks = Nativ.WtdRevokeNone,
            dwUnionChoice = auswahl,
            pInfo = info,
            dwStateAction = Nativ.WtdStateActionVerify,
            dwProvFlags = Nativ.WtdCacheOnlyUrlRetrieval | Nativ.WtdRevocationCheckNone | Nativ.WtdDisableMd2Md4,
        };
        var ohneFenster = new IntPtr(-1);
        var ergebnis = Nativ.WinVerifyTrust(ohneFenster, &aktion, &daten);
        try
        {
            signierer = SigniererLesen(daten.hWVTStateData);
        }
        finally
        {
            daten.dwStateAction = Nativ.WtdStateActionClose;
            Nativ.WinVerifyTrust(ohneFenster, &aktion, &daten);
        }
        return ergebnis;
    }

    private static string? SigniererLesen(IntPtr zustand)
    {
        if (zustand == IntPtr.Zero)
        {
            return null;
        }
        var provDaten = Nativ.WTHelperProvDataFromStateData(zustand);
        if (provDaten == IntPtr.Zero)
        {
            return null;
        }
        var signer = Nativ.WTHelperGetProvSignerFromChain(provDaten, 0, false, 0);
        if (signer == IntPtr.Zero)
        {
            return null;
        }
        var provZertifikat = Nativ.WTHelperGetProvCertFromChain(signer, 0);
        if (provZertifikat == IntPtr.Zero)
        {
            return null;
        }
        var zertifikat = Marshal.ReadIntPtr(provZertifikat, IntPtr.Size);
        if (zertifikat == IntPtr.Zero)
        {
            return null;
        }
        const int Laenge = 256;
        var puffer = stackalloc char[Laenge];
        var n = Nativ.CertGetNameStringW(zertifikat, Nativ.CertNameSimpleDisplayType, 0, IntPtr.Zero, puffer, Laenge);
        return n > 1 ? new string(puffer, 0, (int)n - 1) : null;
    }

    private static string Grund(int ergebnis) => unchecked((uint)ergebnis) switch
    {
        0x800B0100 => "keine Signatur",
        0x80096010 => "Die Datei wurde nach dem Signieren verändert (Hash stimmt nicht).",
        0x800B0109 => "Das Stammzertifikat ist nicht vertrauenswürdig.",
        0x800B0101 => "Das Zertifikat ist abgelaufen.",
        0x800B010C => "Das Zertifikat wurde widerrufen.",
        0x800B0111 => "Das Zertifikat ist ausdrücklich gesperrt.",
        0x800B010A => "Die Zertifikatskette ist unvollständig.",
        0x80092026 => "Durch Sicherheitseinstellungen blockiert.",
        0x800B0004 => "Der Herausgeber ist nicht vertrauenswürdig.",
        0x80096019 => "Ungültige Zertifikatseinschränkungen.",
        0x80096004 => "Die Signatur des Zertifikats ist ungültig.",
        0x800B0003 => "Dateiformat lässt sich nicht prüfen.",
        _ => "Fehlercode 0x" + unchecked((uint)ergebnis).ToString("X8", CultureInfo.InvariantCulture),
    };
}
