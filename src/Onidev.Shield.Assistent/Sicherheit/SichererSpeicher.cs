namespace Onidev.Shield.Assistent.Sicherheit;

internal sealed class SichererSpeicher
{
    private readonly string _basis;
    private readonly string[] _ebenen;

    public SichererSpeicher(string basis, params string[] ebenen)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(basis);
        ArgumentNullException.ThrowIfNull(ebenen);
        foreach (var ebene in ebenen)
        {
            NamePruefen(ebene);
        }
        _basis = Path.GetFullPath(basis);
        if (!IstLokalerLaufwerksPfad(_basis))
        {
            throw new IOException("Der Speicherort des Assistenten ist kein lokaler Pfad.");
        }
        _ebenen = ebenen;
        Ordner = _ebenen.Aggregate(_basis, Path.Combine);
    }

    public static SichererSpeicher Standard()
    {
        var basis = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData, Environment.SpecialFolderOption.DoNotVerify);
        if (string.IsNullOrWhiteSpace(basis))
        {
            throw new IOException("Der lokale Anwendungsdaten-Ordner ist nicht bekannt.");
        }
        return new SichererSpeicher(basis, "ONIDEV", "Shield", "assistent");
    }

    public string Ordner { get; }

    public SichererSpeicher Unterordner(string name)
    {
        NamePruefen(name);
        return new SichererSpeicher(_basis, [.. _ebenen, name]);
    }

    public IReadOnlyList<(string Name, DateTime GeaendertUtc)> Auflisten(string praefix, string endung)
    {
        ArgumentException.ThrowIfNullOrEmpty(praefix);
        ArgumentException.ThrowIfNullOrEmpty(endung);
        if (!VonObenPruefen(Ordner, out var attribute))
        {
            return [];
        }
        if ((attribute & FileAttributes.Directory) == 0)
        {
            throw new IOException($"„{Ordner}“ ist kein Ordner.");
        }
        var optionen = new EnumerationOptions
        {
            RecurseSubdirectories = false,
            AttributesToSkip = FileAttributes.ReparsePoint | FileAttributes.Directory,
            IgnoreInaccessible = true,
            MatchType = MatchType.Simple,
            MatchCasing = MatchCasing.CaseInsensitive,
        };
        var liste = new List<(string Name, DateTime GeaendertUtc)>();
        foreach (var datei in new DirectoryInfo(Ordner).EnumerateFiles("*", optionen))
        {
            var name = datei.Name;
            if (name.Length > praefix.Length + endung.Length
                && name.StartsWith(praefix, StringComparison.OrdinalIgnoreCase)
                && name.EndsWith(endung, StringComparison.OrdinalIgnoreCase)
                && IstGueltigerName(name))
            {
                liste.Add((name, datei.LastWriteTimeUtc));
            }
        }
        return liste;
    }

    public byte[]? Lesen(string name, int maxBytes)
    {
        NamePruefen(name);
        var ziel = Path.Combine(Ordner, name);
        if (!VonObenPruefen(ziel, out var attribute))
        {
            return null;
        }
        if ((attribute & FileAttributes.Directory) != 0)
        {
            throw new IOException($"„{ziel}“ ist ein Ordner, keine Datei.");
        }
        using var handle = File.OpenHandle(ziel, FileMode.Open, FileAccess.Read, FileShare.Read);
        EchterPfad.Pruefen(handle, ziel);
        var laenge = RandomAccess.GetLength(handle);
        if (laenge > maxBytes)
        {
            throw new InvalidDataException($"„{name}“ ist unerwartet groß.");
        }
        var daten = new byte[laenge];
        var gelesen = 0;
        while (gelesen < daten.Length)
        {
            var n = RandomAccess.Read(handle, daten.AsSpan(gelesen), gelesen);
            if (n <= 0)
            {
                throw new InvalidDataException($"„{name}“ ließ sich nicht vollständig lesen.");
            }
            gelesen += n;
        }
        return daten;
    }

    public void Schreiben(string name, ReadOnlySpan<byte> inhalt)
    {
        NamePruefen(name);
        OrdnerSicherstellen();
        var ziel = Path.Combine(Ordner, name);
        var neu = ziel + ".neu";
        NormaleDateiEntfernen(neu);

        var optionen = new FileStreamOptions
        {
            Mode = FileMode.CreateNew,
            Access = FileAccess.Write,
            Share = FileShare.None,
            Options = FileOptions.WriteThrough,
        };
        using (var strom = new FileStream(neu, optionen))
        {
            EchterPfad.Pruefen(strom.SafeFileHandle, neu);
            strom.Write(inhalt);
            strom.Flush(flushToDisk: true);
        }

        if (VonObenPruefen(ziel, out var attribute) && (attribute & FileAttributes.Directory) != 0)
        {
            throw new IOException($"„{ziel}“ ist ein Ordner, keine Datei.");
        }
        File.Move(neu, ziel, overwrite: true);
    }

    public bool Loeschen(string name)
    {
        NamePruefen(name);
        var ziel = Path.Combine(Ordner, name);
        if (!VonObenPruefen(ziel, out var attribute))
        {
            return false;
        }
        if ((attribute & FileAttributes.Directory) != 0)
        {
            throw new IOException($"„{ziel}“ ist ein Ordner, keine Datei.");
        }
        File.Delete(ziel);
        return true;
    }

    internal static bool VonObenPruefen(string pfad, out FileAttributes attribute)
    {
        attribute = default;
        var voll = Path.GetFullPath(pfad);
        if (!IstLokalerLaufwerksPfad(voll))
        {
            throw new IOException("Nur lokale Pfade sind erlaubt.");
        }
        var teile = voll[3..].Split('\\', StringSplitOptions.RemoveEmptyEntries);
        var aktuell = voll[..3];
        for (var i = 0; i < teile.Length; i++)
        {
            aktuell = Path.Combine(aktuell, teile[i]);
            var gelesen = WindowsDateisystem.Instanz.AttributeLesen(aktuell);
            if (gelesen is not { } a)
            {
                return false;
            }
            if ((a & FileAttributes.ReparsePoint) != 0)
            {
                throw new IOException($"„{aktuell}“ ist ein Verknüpfungspunkt (Junction oder symbolischer Link). Der Zugriff wird abgelehnt.");
            }
            if (i < teile.Length - 1 && (a & FileAttributes.Directory) == 0)
            {
                throw new IOException($"„{aktuell}“ ist kein Ordner.");
            }
            attribute = a;
        }
        return true;
    }

    internal static bool IstLokalerLaufwerksPfad(string pfad) =>
        pfad.Length >= 3 && char.IsAsciiLetter(pfad[0]) && pfad[1] == ':' && pfad[2] == '\\';

    private void OrdnerSicherstellen()
    {
        if (!VonObenPruefen(_basis, out var basisAttribute) || (basisAttribute & FileAttributes.Directory) == 0)
        {
            throw new IOException("Der lokale Anwendungsdaten-Ordner fehlt.");
        }
        var pfad = _basis;
        foreach (var ebene in _ebenen)
        {
            pfad = Path.Combine(pfad, ebene);
            var attribute = WindowsDateisystem.Instanz.AttributeLesen(pfad);
            if (attribute is null)
            {
                Directory.CreateDirectory(pfad);
                attribute = WindowsDateisystem.Instanz.AttributeLesen(pfad);
            }
            if (attribute is not { } a || (a & FileAttributes.ReparsePoint) != 0)
            {
                throw new IOException($"„{pfad}“ ist ein Verknüpfungspunkt (Junction oder symbolischer Link). Der Zugriff wird abgelehnt.");
            }
            if ((a & FileAttributes.Directory) == 0)
            {
                throw new IOException($"„{pfad}“ ist kein Ordner.");
            }
        }
        if (!VonObenPruefen(Ordner, out _))
        {
            throw new IOException("Der Ordner des Assistenten ließ sich nicht anlegen.");
        }
    }

    private static void NormaleDateiEntfernen(string pfad)
    {
        if (!VonObenPruefen(pfad, out var attribute))
        {
            return;
        }
        if ((attribute & FileAttributes.Directory) != 0)
        {
            throw new IOException($"„{pfad}“ ist ein Ordner, keine Datei.");
        }
        File.Delete(pfad);
    }

    private static void NamePruefen(string name)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(name);
        if (!IstGueltigerName(name))
        {
            throw new ArgumentException("Ungültiger Dateiname.", nameof(name));
        }
    }

    private static bool IstGueltigerName(string name)
    {
        foreach (var c in name)
        {
            if (!(char.IsAsciiLetterOrDigit(c) || c is '.' or '_' or '-'))
            {
                return false;
            }
        }
        return name.Length > 0 && name is not ("." or "..") && !name.EndsWith('.');
    }
}
