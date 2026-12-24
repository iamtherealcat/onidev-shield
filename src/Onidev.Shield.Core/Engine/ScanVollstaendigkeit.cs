using System.Globalization;
using Onidev.Shield.Core.Modelle;

namespace Onidev.Shield.Core.Engine;

public sealed record FehlendePruefung(string Modul, string? Grund, bool Fehlgeschlagen = true);

public sealed class ScanVollstaendigkeit
{
    private const int MaxGrundZeichen = 300;
    private const int MaxNamenZeichen = 60;

    public ScanVollstaendigkeit(IEnumerable<FehlendePruefung> fehlend)
    {
        ArgumentNullException.ThrowIfNull(fehlend);
        var liste = new List<FehlendePruefung>();
        foreach (var f in fehlend)
        {
            if (f is null)
            {
                continue;
            }
            var name = string.IsNullOrWhiteSpace(f.Modul) ? "Engine" : f.Modul.Trim();
            var grund = string.IsNullOrWhiteSpace(f.Grund) ? null : f.Grund.Trim();
            var neu = new FehlendePruefung(name, grund, f.Fehlgeschlagen);
            var i = liste.FindIndex(x => string.Equals(x.Modul, name, StringComparison.OrdinalIgnoreCase));
            if (i < 0)
            {
                liste.Add(neu);
            }
            else if (!liste[i].Fehlgeschlagen && neu.Fehlgeschlagen)
            {
                liste[i] = neu with { Grund = neu.Grund ?? liste[i].Grund };
            }
            else if (liste[i].Grund is null && grund is not null)
            {
                liste[i] = liste[i] with { Grund = grund };
            }
        }
        Fehlend = liste;
    }

    public static ScanVollstaendigkeit Vollstaendig { get; } = new([]);

    public IReadOnlyList<FehlendePruefung> Fehlend { get; }

    public bool IstVollstaendig => Fehlend.Count == 0;

    public static ScanVollstaendigkeit AusEreignissen(IEnumerable<EngineEreignis> ereignisse)
    {
        ArgumentNullException.ThrowIfNull(ereignisse);
        var erfassung = new Erfassung();
        foreach (var e in ereignisse)
        {
            erfassung.Aufnehmen(e);
        }
        return erfassung.Ergebnis();
    }

    public static ScanVollstaendigkeit Vereinigen(ScanVollstaendigkeit a, ScanVollstaendigkeit b)
    {
        ArgumentNullException.ThrowIfNull(a);
        ArgumentNullException.ThrowIfNull(b);
        return a.IstVollstaendig ? b : b.IstVollstaendig ? a : new ScanVollstaendigkeit(a.Fehlend.Concat(b.Fehlend));
    }

    public string PruefungenText(bool komplett = false)
    {
        var namen = Namen(komplett);
        return namen.Count switch
        {
            0 => string.Empty,
            1 => namen[0],
            _ => string.Join(", ", namen.Take(namen.Count - 1)) + " und " + namen[^1],
        };
    }

    public string? Kurzmeldung(bool komplett = false)
    {
        if (IstVollstaendig)
        {
            return null;
        }
        return Namen(komplett).Count == 1
            ? $"Die Prüfung {PruefungenText(komplett)} ist fehlgeschlagen, ihr Ergebnis fehlt."
            : $"Die Prüfungen {PruefungenText(komplett)} sind fehlgeschlagen, ihre Ergebnisse fehlen.";
    }

    public string? Meldung(string? subjekt = null, bool komplett = false)
    {
        if (IstVollstaendig)
        {
            return null;
        }
        var s = string.IsNullOrWhiteSpace(subjekt) ? "Der Scan" : subjekt.Trim();
        return $"{s} ist unvollständig: {Kurzmeldung(komplett)} Dein PC ist damit nicht vollständig geprüft. "
               + "Starte den Scan erneut. Bleibt der Fehler, installier die App neu.";
    }

    public string? Details(bool komplett = false)
    {
        if (IstVollstaendig)
        {
            return null;
        }
        return string.Join(Environment.NewLine, Fehlend.Select(f =>
            Name(f.Modul, komplett) + ": " + (f.Grund is { } g ? IdPruefung.Anzeigen(g, MaxGrundZeichen) : "ohne Angabe der Engine")));
    }

    public string? GrundSatz(bool komplett = false)
    {
        var gescheitert = Fehlend.Where(f => f.Fehlgeschlagen && f.Grund is not null).ToList();
        if (gescheitert.Count == 0)
        {
            return null;
        }
        var grund = IdPruefung.Anzeigen(gescheitert[0].Grund!, MaxGrundZeichen).TrimEnd();
        if (!(grund.EndsWith('.') || grund.EndsWith('!') || grund.EndsWith('?') || grund.EndsWith('…')))
        {
            grund += ".";
        }
        return gescheitert.Count == 1
            ? "Grund: " + grund
            : $"Grund bei „{Name(gescheitert[0].Modul, komplett)}“: {grund} Die Gründe aller Prüfungen stehen in den Details.";
    }

    public override string ToString() => IstVollstaendig ? "vollständig" : "unvollständig: " + PruefungenText();

    private List<string> Namen(bool komplett) =>
        Fehlend.Select(f => "„" + Name(f.Modul, komplett) + "“").Distinct(StringComparer.Ordinal).ToList();

    private static string Name(string modul, bool komplett) => IdPruefung.Anzeigen(ModulNamen.Anzeige(modul, komplett), MaxNamenZeichen);

    public sealed class Erfassung
    {
        private readonly List<string> _reihenfolge = [];
        private readonly Dictionary<string, (ModulStatus Status, string? Grund)> _stand = new(StringComparer.OrdinalIgnoreCase);
        private bool _startGesehen;

        public void Aufnehmen(EngineEreignis ereignis)
        {
            switch (ereignis)
            {
                case StartEreignis s when !_startGesehen:
                    _startGesehen = true;
                    foreach (var m in s.Module ?? [])
                    {
                        Merken(m, ModulStatus.Wartet, null, nurNeu: true);
                    }
                    break;
                case ModulEreignis m:
                    Merken(m.Name, m.Status, m.Fehler, nurNeu: false);
                    break;
            }
        }

        public ScanVollstaendigkeit Ergebnis()
        {
            var fehlend = new List<FehlendePruefung>();
            foreach (var name in _reihenfolge)
            {
                var (status, grund) = _stand[name];
                if (status != ModulStatus.Fertig)
                {
                    var fehler = status == ModulStatus.Fehler;
                    fehlend.Add(new FehlendePruefung(name,
                        fehler ? grund ?? "Fehler ohne Beschreibung." : "Die Engine hat kein Ergebnis gemeldet.", fehler));
                }
            }
            return fehlend.Count == 0 ? Vollstaendig : new ScanVollstaendigkeit(fehlend);
        }

        private void Merken(string? name, ModulStatus status, string? grund, bool nurNeu)
        {
            var schluessel = string.IsNullOrWhiteSpace(name) ? "Engine" : name.Trim();
            var g = string.IsNullOrWhiteSpace(grund) ? null : grund;
            if (_stand.TryGetValue(schluessel, out var alt))
            {
                if (!nurNeu)
                {
                    _stand[schluessel] = (status, g ?? alt.Grund);
                }
                return;
            }
            _reihenfolge.Add(schluessel);
            _stand[schluessel] = (status, g);
        }
    }
}

public sealed record ScanRueckmeldung(string Titel, string Text, bool Warnung);

public sealed record ScanFehlschlag(string Titel, string Text, string? Details);

public static class ScanBewertung
{
    private static readonly CultureInfo De = CultureInfo.GetCultureInfo("de-DE");

    public static ScanRueckmeldung Abschluss(string bezeichnung, SchwereZaehlung zaehlung, ScanVollstaendigkeit vollstaendigkeit,
        bool komplett = false)
    {
        ArgumentNullException.ThrowIfNull(zaehlung);
        ArgumentNullException.ThrowIfNull(vollstaendigkeit);
        var b = string.IsNullOrWhiteSpace(bezeichnung) ? "Scan" : bezeichnung.Trim();
        var funde = zaehlung.Summe == 0
            ? null
            : $"{zaehlung.Summe.ToString("N0", De)} {(zaehlung.Summe == 1 ? "Fund" : "Funde")}, davon {zaehlung.Kritisch.ToString("N0", De)} kritisch und {zaehlung.Hoch.ToString("N0", De)} hoch.";
        if (!vollstaendigkeit.IstVollstaendig)
        {
            return new ScanRueckmeldung(b + " unvollständig",
                vollstaendigkeit.Kurzmeldung(komplett) + " " + (funde ?? "Starte den Scan erneut."), Warnung: true);
        }
        return new ScanRueckmeldung(b + " abgeschlossen", funde ?? "Keine Funde.", zaehlung.HatHandlungsbedarf);
    }

    public static ScanFehlschlag Fehlschlag(string bezeichnung, EngineErgebnis ergebnis, bool komplett = false)
    {
        ArgumentNullException.ThrowIfNull(ergebnis);
        var b = string.IsNullOrWhiteSpace(bezeichnung) ? "Scan" : bezeichnung.Trim();
        var v = ergebnis.Vollstaendigkeit;
        var engine = ergebnis.FehlerDetails() is { Length: > 0 } d ? d : null;
        if (v.IstVollstaendig)
        {
            return new ScanFehlschlag(b + " fehlgeschlagen", ergebnis.Beschreibung, engine);
        }
        var grund = v.GrundSatz(komplett);
        return new ScanFehlschlag(b + " fehlgeschlagen",
            v.Kurzmeldung(komplett) + (grund is null ? string.Empty : " " + grund) + " " + ergebnis.Beschreibung,
            v.Details(komplett) + (engine is null ? string.Empty : Environment.NewLine + engine));
    }
}
