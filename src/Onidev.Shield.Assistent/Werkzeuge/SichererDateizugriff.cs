using Microsoft.Win32.SafeHandles;
using Onidev.Shield.Assistent.Sicherheit;

namespace Onidev.Shield.Assistent.Werkzeuge;

internal enum ZugriffStatus
{
    Ok,
    Fehlt,
    NurOnline,
    Abgelehnt,
}

internal sealed record ZugriffPruefung(ZugriffStatus Status, string Pfad, string? Meldung)
{
    public FileAttributes Attribute { get; init; }

    public uint ReparseTag { get; init; }
}

internal static class ReparseArten
{
    public const uint Wof = 0x80000017;
    public const uint Deduplizierung = 0x80000013;
    public const uint Hsm = 0xC0000004;
    public const uint Hsm2 = 0x80000006;
    public const uint AzureDateiSync = 0x8000001E;
    public const uint OneDriveAlt = 0x80000021;
    private const uint HoheLatenz = 0x40000000;

    public static bool IstCloud(uint tag) => (tag & 0xFFFF0FFFu) == 0x9000001Au;

    public static bool IstNurOnline(uint tag) => tag is Hsm or Hsm2 or AzureDateiSync or OneDriveAlt || (tag & HoheLatenz) != 0;

    public static bool IstErlaubt(uint tag) => tag is Wof or Deduplizierung || IstCloud(tag);
}

internal sealed class SichererDateizugriff
{
    public const string NurOnlineMeldung = "Datei liegt nur online, nicht gelesen.";
    public const string FehltMeldung = "Die Datei gibt es nicht (mehr).";
    public const string LinkMeldung =
        "Der Pfad enthält einen Verknüpfungspunkt (Junction, symbolischer Link oder Bereitstellungspunkt), nicht geprüft.";

    internal const FileAttributes NurOnlineAttribute =
        FileAttributes.Offline | (FileAttributes)0x40000 | (FileAttributes)0x400000;

    private const int MaxSubstEbenen = 4;

    private readonly IDateisystemZugriff _fs;

    public SichererDateizugriff(IDateisystemZugriff fs)
    {
        _fs = fs ?? throw new ArgumentNullException(nameof(fs));
    }

    public ZugriffPruefung Pruefen(string kanonisch)
    {
        ArgumentNullException.ThrowIfNull(kanonisch);
        string? netz;
        try
        {
            netz = _fs.NetzwerkGrund(kanonisch);
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or ArgumentException)
        {
            netz = ex.Message;
        }
        if (netz is not null)
        {
            return new ZugriffPruefung(ZugriffStatus.Abgelehnt, kanonisch, NetzwerkPfade.Meldung);
        }
        var pfad = kanonisch;
        for (var ebene = 0; ; ebene++)
        {
            switch (_fs.LaufwerkPruefen(pfad[0]))
            {
                case LaufwerksArt.Netz:
                    return new ZugriffPruefung(ZugriffStatus.Abgelehnt, pfad, NetzwerkPfade.Meldung);
                case LaufwerksArt.Fehlt:
                    return new ZugriffPruefung(ZugriffStatus.Fehlt, pfad, $"Das Laufwerk {pfad[0]}: gibt es nicht.");
                case LaufwerksArt.Unbekannt:
                    return new ZugriffPruefung(ZugriffStatus.Abgelehnt, pfad, $"Das Laufwerk {pfad[0]}: lässt sich nicht prüfen.");
            }
            var ziel = _fs.SubstZiel(pfad[0]);
            if (ziel is null)
            {
                break;
            }
            if (ebene >= MaxSubstEbenen)
            {
                return new ZugriffPruefung(ZugriffStatus.Abgelehnt, pfad, "Zu viele verschachtelte SUBST-Laufwerke, nicht geprüft.");
            }
            var neu = ziel.TrimEnd('\\') + pfad[2..];
            if (NetzwerkPfade.IstNetzwerkText(neu))
            {
                return new ZugriffPruefung(ZugriffStatus.Abgelehnt, pfad, NetzwerkPfade.Meldung);
            }
            if (!PfadText.Kanonisch(neu, out var kanonischNeu, out var fehler))
            {
                return new ZugriffPruefung(ZugriffStatus.Abgelehnt, pfad, fehler);
            }
            pfad = kanonischNeu;
        }

        var teile = PfadText.Teile(pfad);
        if (teile.Length == 0)
        {
            return new ZugriffPruefung(ZugriffStatus.Abgelehnt, pfad, "Das ist ein Ordner, keine Datei.");
        }
        var aktuell = pfad[..3];
        FileAttributes attribute = default;
        uint tag = 0;
        for (var i = 0; i < teile.Length; i++)
        {
            aktuell = i == 0 ? aktuell + teile[i] : aktuell + "\\" + teile[i];
            var letzte = i == teile.Length - 1;
            FileAttributes? gelesen;
            try
            {
                gelesen = _fs.AttributeLesen(aktuell);
            }
            catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
            {
                return new ZugriffPruefung(ZugriffStatus.Abgelehnt, pfad, "Der Pfad lässt sich nicht prüfen: " + ex.Message);
            }
            if (gelesen is not { } a)
            {
                return new ZugriffPruefung(ZugriffStatus.Fehlt, pfad, FehltMeldung);
            }
            attribute = a;
            if ((a & NurOnlineAttribute) != 0)
            {
                return new ZugriffPruefung(ZugriffStatus.NurOnline, pfad, NurOnlineMeldung) { Attribute = a };
            }
            tag = 0;
            if ((a & FileAttributes.ReparsePoint) != 0)
            {
                try
                {
                    tag = _fs.ReparseTagLesen(aktuell);
                }
                catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
                {
                    return new ZugriffPruefung(ZugriffStatus.Abgelehnt, pfad, LinkMeldung) { Attribute = a };
                }
                if (ReparseArten.IstNurOnline(tag))
                {
                    return new ZugriffPruefung(ZugriffStatus.NurOnline, pfad, NurOnlineMeldung) { Attribute = a, ReparseTag = tag };
                }
                if (!ReparseArten.IstErlaubt(tag))
                {
                    return new ZugriffPruefung(ZugriffStatus.Abgelehnt, pfad, LinkMeldung) { Attribute = a, ReparseTag = tag };
                }
            }
            if (!letzte && (a & FileAttributes.Directory) == 0)
            {
                return new ZugriffPruefung(ZugriffStatus.Fehlt, pfad, FehltMeldung) { Attribute = a };
            }
        }
        if ((attribute & FileAttributes.Directory) != 0)
        {
            return new ZugriffPruefung(ZugriffStatus.Abgelehnt, pfad, "Das ist ein Ordner, keine Datei.") { Attribute = attribute };
        }
        return new ZugriffPruefung(ZugriffStatus.Ok, pfad, null) { Attribute = attribute, ReparseTag = tag };
    }

    public SafeFileHandle Oeffnen(ZugriffPruefung pruefung)
    {
        ArgumentNullException.ThrowIfNull(pruefung);
        if (pruefung.Status != ZugriffStatus.Ok)
        {
            throw new InvalidOperationException("Nur geprüfte Dateien dürfen geöffnet werden.");
        }
        var handle = pruefung.ReparseTag == 0 ? _fs.OhneLinkOeffnen(pruefung.Pfad) : _fs.NormalOeffnen(pruefung.Pfad);
        try
        {
            var (attribute, tag) = _fs.HandleInfo(handle);
            var istReparse = (attribute & FileAttributes.ReparsePoint) != 0;
            var unveraendert = (attribute & (FileAttributes.Directory | NurOnlineAttribute)) == 0
                && (pruefung.ReparseTag == 0 ? !istReparse : istReparse && tag == pruefung.ReparseTag);
            if (!unveraendert)
            {
                throw new IOException("Die Datei hat sich während der Prüfung verändert. Zugriff abgelehnt.");
            }
            EchterPfad.Pruefen(handle, pruefung.Pfad);
            return handle;
        }
        catch
        {
            handle.Dispose();
            throw;
        }
    }
}
