using System.Globalization;
using Onidev.Shield.Core.Modelle;

namespace Onidev.Shield.Core.Engine;

public sealed record EngineKonfiguration(string PowerShellPfad, string SkriptPfad, string DatenOrdner)
{
    public IReadOnlyDictionary<string, string>? Umgebung { get; init; }

    public TimeSpan NachlaufZeit { get; init; } = TimeSpan.FromSeconds(5);

    public EngineZeitlimits Zeitlimits { get; init; } = EngineZeitlimits.Standard;

    public int MaxZeilenBytes { get; init; } = StandardMaxZeilenBytes;

    public int MaxFehlerZeilen { get; init; } = 2000;

    public int MaxFehlerZeichen { get; init; } = 1024 * 1024;

    public EngineManifest? Manifest { get; init; }

    public string? EngineOrdner { get; init; }

    internal bool OhneJobObjekt { get; init; }

    internal IReadOnlyList<string>? VorArgumente { get; init; }

    public const int StandardMaxZeilenBytes = 1024 * 1024;
}

public sealed record EngineZeitlimits
{
    public static EngineZeitlimits Standard { get; } = new();

    public static EngineZeitlimits Keine { get; } = new()
    {
        Status = null,
        QuarantaeneListe = null,
        Vorschau = null,
        Quarantaene = null,
        Wiederherstellen = null,
        Scan = null,
        ProjektScan = null,
        KomplettScan = null,
        StillstandNach = null,
    };

    public TimeSpan? Status { get; init; } = TimeSpan.FromSeconds(90);

    public TimeSpan? QuarantaeneListe { get; init; } = TimeSpan.FromSeconds(90);

    public TimeSpan? Vorschau { get; init; } = TimeSpan.FromSeconds(90);

    public TimeSpan? Quarantaene { get; init; } = TimeSpan.FromMinutes(10);

    public TimeSpan? Wiederherstellen { get; init; } = TimeSpan.FromMinutes(10);

    public TimeSpan? Scan { get; init; }

    public TimeSpan? ProjektScan { get; init; }

    public TimeSpan? KomplettScan { get; init; }

    public TimeSpan? StillstandNach { get; init; } = TimeSpan.FromMinutes(2);

    public TimeSpan? Fuer(EngineModus modus)
    {
        var limit = modus switch
        {
            EngineModus.Scan => Scan,
            EngineModus.ProjektScan => ProjektScan,
            EngineModus.KomplettScan => KomplettScan,
            EngineModus.Status => Status,
            EngineModus.Vorschau => Vorschau,
            EngineModus.Quarantaene => Quarantaene,
            EngineModus.QuarantaeneListe => QuarantaeneListe,
            EngineModus.Wiederherstellen => Wiederherstellen,
            _ => null,
        };
        return Gueltig(limit);
    }

    internal TimeSpan? StillstandGrenze => Gueltig(StillstandNach);

    private static TimeSpan? Gueltig(TimeSpan? wert) =>
        wert is { } w && w > TimeSpan.Zero && w <= TimeSpan.FromDays(24) ? w : null;
}

public sealed class EngineErgebnis
{
    public EngineModus Modus { get; init; }

    public int? ProzessId { get; init; }

    public int? ExitCode { get; init; }

    public bool Abgebrochen { get; init; }

    public bool ZeitlimitUeberschritten { get; init; }

    public TimeSpan? Zeitlimit { get; init; }

    public StartEreignis? Start { get; init; }

    public EndeEreignis? Ende { get; init; }

    public IReadOnlyList<string> FehlerAusgabe { get; init; } = [];

    public int FehlerZeilenGesamt { get; init; }

    public int FehlerAusgabeAusgelassen { get; init; }

    public string? LetzterFehlerLog { get; init; }

    public string? StartFehler { get; init; }

    public IReadOnlyList<string> UngueltigeIds { get; init; } = [];

    public IReadOnlyList<string> Hinweise { get; init; } = [];

    public IReadOnlyList<string> StartWarnungen { get; init; } = [];

    public ScanVollstaendigkeit Vollstaendigkeit { get; init; } = ScanVollstaendigkeit.Vollstaendig;

    public string? ErsatzDatenOrdner { get; init; }

    public bool ErsatzOrdnerGemeldet { get; init; }

    public const int MaxStartWarnungen = 100;

    public const int MaxStartWarnungZeichen = 1000;

    internal const string FehlerPraefix = "FEHLER:";

    private const int MaxMeldungZeichen = 1000;
    private const int MaxDetailZeichen = 2000;

    public TimeSpan Dauer { get; init; }

    public int AnzahlEreignisse { get; init; }

    public int AnzahlDefekteZeilen { get; init; }

    public int AnzahlZuLangeZeilen { get; init; }

    public int VerworfenNachEnde { get; init; }

    public int AnzahlStillstaende { get; init; }

    public TimeSpan LaengstePause { get; init; }

    public bool ProzessbaumImJob { get; init; }

    public bool LeserZwangsweiseBeendet { get; init; }

    public bool Erfolgreich =>
        StartFehler is null && !Abgebrochen && !ZeitlimitUeberschritten && ExitCode == 0 && Ende is not null;

    public string? Fehlermeldung
    {
        get
        {
            string? text = null;
            for (var i = FehlerAusgabe.Count - 1; i >= 0 && text is null; i--)
            {
                text = OhneFehlerPraefix(FehlerAusgabe[i]);
            }
            if (text is null && !string.IsNullOrWhiteSpace(LetzterFehlerLog))
            {
                text = LetzterFehlerLog.Trim();
            }
            text ??= FehlerAusgabe
                .Select(z => z.Trim())
                .FirstOrDefault(z => z.Length > 0 && !z.Equals(FehlerPraefix, StringComparison.OrdinalIgnoreCase));
            return text is null ? null : IdPruefung.Anzeigen(text, MaxMeldungZeichen);
        }
    }

    public string Beschreibung
    {
        get
        {
            if (StartFehler is not null)
            {
                return "Die Engine konnte nicht gestartet werden: " + StartFehler;
            }
            if (Abgebrochen)
            {
                return "Vorgang abgebrochen.";
            }
            if (ZeitlimitUeberschritten)
            {
                return $"Die Engine hat das Zeitlimit ({DauerText(Zeitlimit)}) überschritten und wurde beendet. Starte den Vorgang erneut.";
            }
            var meldung = Fehlermeldung;
            return ExitCode switch
            {
                0 when Ende is not null => "Erfolgreich abgeschlossen.",
                0 => "Die Engine hat sich ohne Abschluss-Ereignis beendet, das Ergebnis ist unvollständig. "
                     + (meldung is null ? string.Empty : "Letzte Meldung: " + Satz(meldung) + " ")
                     + "Starte den Vorgang erneut.",
                2 => (meldung is null
                         ? "Die Engine hat den Vorgang wegen ungültiger Angaben abgelehnt (Exitcode 2). "
                         : "Die Engine hat den Vorgang abgelehnt: " + Satz(meldung) + " ")
                     + RatBeiAblehnung(meldung),
                null => "Die Engine reagiert nicht mehr. Starte die App neu und versuch es noch einmal.",
                _ => $"Die Engine wurde mit einem Fehler beendet (Exitcode {ExitCode})"
                     + (meldung is null ? ". " : ": " + Satz(meldung) + " ")
                     + RatBeiFehler(meldung),
            };
        }
    }

    public string FehlerDetails(int maxZeilen = 12)
    {
        var zeilen = new List<string>();
        if (StartFehler is not null)
        {
            zeilen.Add(StartFehler);
        }
        var gezeigt = FehlerAusgabe.Take(Math.Max(0, maxZeilen)).ToList();
        zeilen.AddRange(gezeigt.Select(z => IdPruefung.Anzeigen(z, MaxDetailZeichen)));
        var weitere = FehlerAusgabe.Count - gezeigt.Count + FehlerAusgabeAusgelassen;
        if (weitere > 0)
        {
            zeilen.Add($"… {weitere} weitere Zeilen");
        }
        if (!string.IsNullOrWhiteSpace(LetzterFehlerLog))
        {
            var log = LetzterFehlerLog.Trim();
            if (!gezeigt.Any(z => string.Equals(OhneFehlerPraefix(z) ?? z.Trim(), log, StringComparison.Ordinal)))
            {
                zeilen.Add("Log: " + IdPruefung.Anzeigen(log, MaxDetailZeichen));
            }
        }
        return string.Join(Environment.NewLine, zeilen);
    }

    private static string? OhneFehlerPraefix(string zeile)
    {
        var z = zeile.TrimStart();
        if (!z.StartsWith(FehlerPraefix, StringComparison.OrdinalIgnoreCase))
        {
            return null;
        }
        var rest = z[FehlerPraefix.Length..].Trim();
        return rest.Length > 0 ? rest : null;
    }

    private static string Satz(string text)
    {
        var t = text.TrimEnd();
        return t.EndsWith('.') || t.EndsWith('?') || t.EndsWith('!') || t.EndsWith('…') ? t : t + ".";
    }

    private static bool BetrifftDatenordner(string? meldung)
    {
        if (meldung is null)
        {
            return false;
        }
        const string Admin = "Admin-Lauf:";
        var t = meldung.StartsWith(Admin, StringComparison.OrdinalIgnoreCase) ? meldung[Admin.Length..] : meldung;
        var doppelpunkt = t.IndexOf(':', StringComparison.Ordinal);
        return (doppelpunkt < 0 ? t : t[..doppelpunkt]).Contains("Datenordner", StringComparison.OrdinalIgnoreCase);
    }

    private string RatBeiAblehnung(string? meldung)
    {
        if (BetrifftDatenordner(meldung))
        {
            return "Prüf den Datenordner der App und starte den Vorgang erneut.";
        }
        return Modus switch
        {
            EngineModus.Scan or EngineModus.ProjektScan or EngineModus.KomplettScan =>
                "Prüf die ausgewählten Ordner und starte den Scan erneut.",
            EngineModus.Vorschau or EngineModus.Quarantaene => "Starte einen neuen Scan und wiederhole die Aktion danach.",
            EngineModus.Wiederherstellen => "Lade die Quarantäne-Liste neu und versuch es noch einmal.",
            _ => "Starte die App neu und versuch es noch einmal.",
        };
    }

    private static string RatBeiFehler(string? meldung) =>
        BetrifftDatenordner(meldung)
            ? "Prüf den Datenordner der App und starte den Vorgang erneut."
            : "Starte den Vorgang erneut. Bleibt der Fehler, findest du mehr in den Details.";

    internal static string DauerText(TimeSpan? dauer)
    {
        if (dauer is not { } d)
        {
            return "–";
        }
        var de = CultureInfo.GetCultureInfo("de-DE");
        return d.TotalSeconds < 120
            ? d.TotalSeconds.ToString("0.#", de) + " s"
            : d.TotalMinutes.ToString("0.#", de) + " min";
    }
}
