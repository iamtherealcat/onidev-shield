using System.Buffers;
using System.Globalization;
using System.Security.Cryptography;
using System.Text.Json.Nodes;
using Microsoft.Win32.SafeHandles;

namespace Onidev.Shield.Assistent.Werkzeuge;

internal static class DateiAnalyse
{
    internal const long MaxHashBytes = 512L * 1024 * 1024;

    public static JsonObject Analysieren(SafeFileHandle datei, string pfad, CancellationToken abbruch)
    {
        var laenge = RandomAccess.GetLength(datei);
        var ergebnis = new JsonObject
        {
            ["pfad"] = pfad,
            ["existiert"] = true,
            ["groesseBytes"] = laenge,
            ["erstellt"] = Zeit(File.GetCreationTimeUtc(datei)),
            ["geaendert"] = Zeit(File.GetLastWriteTimeUtc(datei)),
            ["attribute"] = AttributListe(File.GetAttributes(datei)),
        };

        if (laenge <= MaxHashBytes)
        {
            ergebnis["sha256"] = Sha256(datei, laenge, abbruch);
        }
        else
        {
            ergebnis["sha256"] = null;
            ergebnis["sha256Hinweis"] = "Datei größer als 512 MB, kein Hash berechnet.";
        }
        abbruch.ThrowIfCancellationRequested();

        var pe = PeKopf.Lesen(datei, laenge);
        ergebnis["pe"] = pe;
        abbruch.ThrowIfCancellationRequested();

        var signatur = Authenticode.Pruefen(datei, pfad);
        var signaturObjekt = new JsonObject { ["status"] = signatur.Status };
        if (signatur.Grund is not null)
        {
            signaturObjekt["grund"] = signatur.Grund;
        }
        if (signatur.Signierer is not null)
        {
            signaturObjekt["signierer"] = signatur.Signierer;
        }
        if (signatur.Quelle is not null)
        {
            signaturObjekt["quelle"] = signatur.Quelle;
        }
        ergebnis["signatur"] = signaturObjekt;
        return ergebnis;
    }

    internal static JsonArray AttributListe(FileAttributes attribute)
    {
        var liste = new JsonArray();
        void Wenn(FileAttributes bit, string name)
        {
            if ((attribute & bit) != 0)
            {
                liste.Add(name);
            }
        }
        Wenn(FileAttributes.ReadOnly, "schreibgeschützt");
        Wenn(FileAttributes.Hidden, "versteckt");
        Wenn(FileAttributes.System, "System");
        Wenn(FileAttributes.Directory, "Ordner");
        Wenn(FileAttributes.Archive, "Archiv");
        Wenn(FileAttributes.Temporary, "temporär");
        Wenn(FileAttributes.SparseFile, "sparse");
        Wenn(FileAttributes.ReparsePoint, "Reparse-Punkt");
        Wenn(FileAttributes.Compressed, "komprimiert");
        Wenn(FileAttributes.Offline, "offline");
        Wenn(FileAttributes.NotContentIndexed, "nicht indiziert");
        Wenn(FileAttributes.Encrypted, "verschlüsselt");
        Wenn((FileAttributes)0x40000, "erst beim Öffnen abrufen");
        Wenn((FileAttributes)0x400000, "erst beim Lesen abrufen");
        return liste;
    }

    private static string Sha256(SafeFileHandle datei, long laenge, CancellationToken abbruch)
    {
        using var hash = IncrementalHash.CreateHash(HashAlgorithmName.SHA256);
        var puffer = ArrayPool<byte>.Shared.Rent(1024 * 1024);
        try
        {
            long position = 0;
            while (position < laenge)
            {
                abbruch.ThrowIfCancellationRequested();
                var n = RandomAccess.Read(datei, puffer.AsSpan(0, (int)Math.Min(puffer.Length, laenge - position)), position);
                if (n <= 0)
                {
                    break;
                }
                hash.AppendData(puffer, 0, n);
                position += n;
            }
            return Convert.ToHexStringLower(hash.GetHashAndReset());
        }
        finally
        {
            ArrayPool<byte>.Shared.Return(puffer);
        }
    }

    private static string? Zeit(DateTime utc) =>
        utc.Year < 1980 ? null : new DateTimeOffset(utc, TimeSpan.Zero).ToLocalTime().ToString("yyyy-MM-dd'T'HH:mm:sszzz", CultureInfo.InvariantCulture);
}
