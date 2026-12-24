using System.Security.Cryptography;
using System.Text;

namespace Onidev.Shield.Assistent.Sicherheit;

public sealed class SchluesselSpeicher
{
    public const string Praefix = "sk-ant-";

    internal const string DateiName = "schluessel.dat";
    internal const int MinLaenge = 16;
    internal const int MaxLaenge = 512;
    private const int MaxDateiBytes = 16 * 1024;

    private readonly SichererSpeicher _speicher;

    internal SchluesselSpeicher(SichererSpeicher speicher)
    {
        _speicher = speicher ?? throw new ArgumentNullException(nameof(speicher));
    }

    private static ReadOnlySpan<byte> Kennung => "AFS1"u8;

    private static ReadOnlySpan<byte> Entropie => "ONIDEV.Antifucker.Assistent.Schluessel.v1"u8;

    public static SchluesselSpeicher Standard() => new(SichererSpeicher.Standard());

    public static string? FormatFehler(string? schluessel)
    {
        var s = schluessel?.Trim();
        if (string.IsNullOrEmpty(s))
        {
            return "Bitte trag einen Schlüssel ein.";
        }
        if (!s.StartsWith(Praefix, StringComparison.Ordinal))
        {
            return "Der Schlüssel muss mit „sk-ant-“ beginnen.";
        }
        foreach (var c in s)
        {
            if (!char.IsAsciiLetterOrDigit(c) && c is not ('-' or '_'))
            {
                return "Der Schlüssel enthält unerlaubte Zeichen. Erlaubt sind A bis Z, a bis z, 0 bis 9, „-“ und „_“.";
            }
        }
        if (s.Length < MinLaenge)
        {
            return "Der Schlüssel ist zu kurz.";
        }
        if (s.Length > MaxLaenge)
        {
            return "Der Schlüssel ist zu lang.";
        }
        return null;
    }

    public void Speichern(string schluessel)
    {
        var fehler = FormatFehler(schluessel);
        if (fehler is not null)
        {
            throw new ArgumentException(fehler, nameof(schluessel));
        }
        var klar = Encoding.UTF8.GetBytes(schluessel.Trim());
        byte[]? datei = null;
        try
        {
            var blob = Dpapi.Schuetzen(klar, Entropie);
            datei = new byte[Kennung.Length + blob.Length];
            Kennung.CopyTo(datei);
            blob.CopyTo(datei.AsSpan(Kennung.Length));
            _speicher.Schreiben(DateiName, datei);
        }
        finally
        {
            CryptographicOperations.ZeroMemory(klar);
        }
    }

    public bool Loeschen() => _speicher.Loeschen(DateiName);

    public string? Endung()
    {
        var s = Laden();
        return s is null ? null : "…" + s[^4..];
    }

    internal string? Laden()
    {
        var datei = _speicher.Lesen(DateiName, MaxDateiBytes);
        if (datei is null)
        {
            return null;
        }
        if (datei.Length <= Kennung.Length || !datei.AsSpan(0, Kennung.Length).SequenceEqual(Kennung))
        {
            throw new InvalidDataException("Die Schlüsseldatei ist beschädigt. Bitte trag den Schlüssel neu ein.");
        }
        byte[] klar;
        try
        {
            klar = Dpapi.Entschluesseln(datei.AsSpan(Kennung.Length), Entropie);
        }
        catch (CryptographicException ex)
        {
            throw new InvalidDataException("Der gespeicherte Schlüssel ist nicht lesbar (anderer Benutzer oder beschädigt). Bitte trag ihn neu ein.", ex);
        }
        try
        {
            var s = Encoding.UTF8.GetString(klar);
            if (FormatFehler(s) is not null)
            {
                throw new InvalidDataException("Der gespeicherte Schlüssel hat ein unerwartetes Format. Bitte trag ihn neu ein.");
            }
            return s;
        }
        finally
        {
            CryptographicOperations.ZeroMemory(klar);
        }
    }
}
