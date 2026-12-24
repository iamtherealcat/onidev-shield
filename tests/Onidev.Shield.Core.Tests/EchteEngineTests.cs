using System.Diagnostics;
using Onidev.Shield.Core.Berichte;
using Onidev.Shield.Core.Engine;
using Onidev.Shield.Core.Infrastruktur;
using Onidev.Shield.Core.Tests.MiniTest;

namespace Onidev.Shield.Core.Tests;

public sealed class EchteEngineTests : IDisposable
{
    private readonly TestOrdner _daten = new("Waechter");

    public void Dispose() => _daten.Dispose();

    public static string? Suchen()
    {
        var env = Environment.GetEnvironmentVariable("AF_WAECHTER");
        if (!string.IsNullOrWhiteSpace(env) && File.Exists(env))
        {
            return LangerPfad.Normalform(Path.GetFullPath(env));
        }
        for (var d = new DirectoryInfo(AppContext.BaseDirectory); d is not null; d = d.Parent)
        {
            foreach (var kandidat in new[]
                     {
                         Path.Combine(d.FullName, "engine", "Waechter.ps1"),
                         Path.Combine(d.FullName, "Waechter", "Waechter.ps1"),
                     })
            {
                if (File.Exists(kandidat))
                {
                    return LangerPfad.Normalform(kandidat);
                }
            }
        }
        return null;
    }

    private static EngineKonfiguration Konfiguration(string daten) =>
        new(AppPfade.PowerShellPfad(), Suchen() ?? throw new TestUebersprungen("Waechter.ps1 nicht gefunden (AF_WAECHTER setzen)."), daten)
        {
            NachlaufZeit = TimeSpan.FromSeconds(10),
        };

    private static async Task<(EngineErgebnis Ergebnis, List<EngineEreignis> Ereignisse)> AusfuehrenAsync(
        EngineKonfiguration konfiguration, EngineAuftrag auftrag, TimeSpan limit)
    {
        var liste = new List<EngineEreignis>();
        using var abbruch = new CancellationTokenSource(limit);
        var ergebnis = await new EngineClient(konfiguration).AusfuehrenAsync(auftrag, e =>
        {
            lock (liste)
            {
                liste.Add(e);
            }
        }, abbruch.Token);
        lock (liste)
        {
            return (ergebnis, liste.ToList());
        }
    }

    private static string Details(EngineErgebnis e, IEnumerable<EngineEreignis> ereignisse)
    {
        var fehlerLogs = ereignisse.OfType<LogEreignis>().Where(l => l.Stufe == Modelle.LogStufe.Fehler).Select(l => l.Text);
        return $"{e.Beschreibung} Exit={e.ExitCode} stderr=[{string.Join(" | ", e.FehlerAusgabe.Take(8))}] log-fehler=[{string.Join(" | ", fehlerLogs.Take(5))}]";
    }

    private static void Uebersicht(string titel, EngineErgebnis e, List<EngineEreignis> ereignisse)
    {
        var typen = ereignisse.GroupBy(x => x.GetType().Name).Select(g => $"{g.Key}={g.Count()}");
        Console.WriteLine($"          {titel}: Exit {e.ExitCode}, {e.Dauer.TotalMilliseconds:F0} ms, Engine {e.Start?.Version ?? "?"}; {string.Join(", ", typen)}");
    }

    [Test(Kategorie = "waechter", ZeitlimitMs = 120_000)]
    public async Task StatusNachProtokoll()
    {
        var (e, ev) = await AusfuehrenAsync(Konfiguration(_daten.Pfad), EngineAuftrag.Status(), TimeSpan.FromSeconds(100));
        Uebersicht("Status", e, ev);
        Pruefe.Wahr(e.Erfolgreich, Details(e, ev));
        var start = Pruefe.NichtNull(e.Start);
        Pruefe.Gleich("Status", start.Modus);
        Pruefe.Gleich(0, start.Module?.Count ?? 0, "Modi ohne Scan haben start.module = [].");
        Pruefe.Gleich(1, ev.OfType<StatusEreignis>().Count());
        Pruefe.Gleich(0, e.AnzahlDefekteZeilen, "Keine defekten Protokollzeilen.");
        var ende = Pruefe.NichtNull(e.Ende);
        Pruefe.Null(ende.BerichtJson);
        Pruefe.Null(ende.AnzahlFunde);
    }

    [Test(Kategorie = "waechter", ZeitlimitMs = 120_000)]
    public async Task StatusMitLangpfadPraefix()
    {
        var normal = Konfiguration(_daten.Pfad);
        Pruefe.Falsch(normal.SkriptPfad.StartsWith(@"\\?\", StringComparison.Ordinal), "Suchen() liefert die normale Form.");
        var lang = normal with { SkriptPfad = @"\\?\" + normal.SkriptPfad, DatenOrdner = @"\\?\" + _daten.Pfad };
        var psi = EngineArgumente.StartInfoErzeugen(lang, EngineAuftrag.Status());
        Pruefe.Falsch(psi.ArgumentList.Any(a => a.Contains(@"\\?\", StringComparison.Ordinal)), string.Join(" ", psi.ArgumentList));
        Pruefe.Falsch(psi.WorkingDirectory.StartsWith(@"\\?\", StringComparison.Ordinal), psi.WorkingDirectory);
        var (e, ev) = await AusfuehrenAsync(lang, EngineAuftrag.Status(), TimeSpan.FromSeconds(100));
        Uebersicht("Status (\\\\?\\-Pfade)", e, ev);
        Pruefe.Wahr(e.Erfolgreich, Details(e, ev));
        Pruefe.Gleich(1, ev.OfType<StatusEreignis>().Count());
    }

    [Test(Kategorie = "waechter", ZeitlimitMs = 120_000)]
    public async Task QuarantaeneListeLeererDatenordner()
    {
        var (e, ev) = await AusfuehrenAsync(Konfiguration(_daten.Pfad), EngineAuftrag.QuarantaeneListe(), TimeSpan.FromSeconds(100));
        Uebersicht("QuarantaeneListe", e, ev);
        Pruefe.Wahr(e.Erfolgreich, Details(e, ev));
        Pruefe.Gleich(0, ev.OfType<QuarantaeneEintragEreignis>().Count(), "Frischer Datenordner: keine Eintraege.");
        Pruefe.Gleich(0, e.AnzahlDefekteZeilen);
    }

    [Test(Kategorie = "waechter", ZeitlimitMs = 300_000)]
    public async Task FehlendeProjektpfadeMeldetDieEngineDirektNachStart()
    {
        using var projekte = new TestOrdner("Waechter Projekte");
        var konfiguration = Konfiguration(_daten.Pfad);
        var leer = Directory.CreateDirectory(Path.Join(projekte.Pfad, "Projekt leer")).FullName;
        var fehlt = Path.Join(projekte.Pfad, "fehlt");
        var hinweis = "Projektpfad nicht gefunden und uebersprungen: " + fehlt;

        var (e, ev) = await AusfuehrenAsync(konfiguration, EngineAuftrag.ProjektScan([leer, fehlt]), TimeSpan.FromMinutes(4));
        Uebersicht("ProjektScan (ein Pfad fehlt)", e, ev);
        Pruefe.Wahr(e.Erfolgreich, Details(e, ev));
        Pruefe.Gleich(hinweis, e.StartWarnungen.FirstOrDefault(), string.Join(" | ", e.StartWarnungen));
        var log = ev.OfType<LogEreignis>().First(l => l.Text == hinweis);
        Pruefe.Gleich(Modelle.LogStufe.Warnung, log.Stufe);
        Pruefe.Wahr(log.DirektNachStart, "Der Hinweis gehoert zum Vorlauf direkt nach start.");
        Pruefe.Falsch(ev.OfType<LogEreignis>().Any(l => l.DirektNachStart && ev.IndexOf(l) > ev.FindIndex(x => x is ModulEreignis)),
            "Nach dem ersten modul-Ereignis ist der Vorlauf vorbei.");

        var (keiner, kEv) = await AusfuehrenAsync(konfiguration, EngineAuftrag.ProjektScan([fehlt]), TimeSpan.FromSeconds(100));
        Uebersicht("ProjektScan (kein Pfad verwendbar)", keiner, kEv);
        Pruefe.Gleich(2, keiner.ExitCode, Details(keiner, kEv));
        Pruefe.Null(keiner.Start);
        Pruefe.Gleich("Keiner der angegebenen Projektpfade ist verwendbar: " + hinweis, keiner.Fehlermeldung);
        Pruefe.Gleich("Die Engine hat den Vorgang abgelehnt: Keiner der angegebenen Projektpfade ist verwendbar: " + hinweis
                      + ". Prüf die ausgewählten Ordner und starte den Scan erneut.", keiner.Beschreibung);
        Pruefe.Falsch(keiner.FehlerDetails().Contains("Log: ", StringComparison.Ordinal), keiner.FehlerDetails());
    }

    [Test(Kategorie = "waechter", ZeitlimitMs = 600_000)]
    public async Task ScanDannVorschauMitUnbekannterId()
    {
        if (!string.Equals(Environment.GetEnvironmentVariable("AF_ECHTER_SCAN"), "1", StringComparison.Ordinal))
        {
            throw new TestUebersprungen("Echter System-Scan nur mit AF_ECHTER_SCAN=1 (prüft den ganzen PC).");
        }
        var konfiguration = Konfiguration(_daten.Pfad);
        var uhr = Stopwatch.StartNew();
        var (scan, sEv) = await AusfuehrenAsync(konfiguration, EngineAuftrag.Scan(tage: 1, schnell: true), TimeSpan.FromMinutes(9));
        Uebersicht("Scan", scan, sEv);
        Pruefe.Wahr(scan.Erfolgreich, Details(scan, sEv));
        Pruefe.Gleich(0, scan.AnzahlDefekteZeilen, "Keine defekten Protokollzeilen.");
        var start = Pruefe.NichtNull(scan.Start);
        Pruefe.Gleich("Scan", start.Modus);

        var funde = sEv.OfType<FundEreignis>().Select(f => Pruefe.NichtNull(f.Fund)).ToList();
        foreach (var f in funde)
        {
            Pruefe.Wahr(f.Id.Length > 0, "Jeder Fund hat eine Id.");
        }
        Pruefe.Gleich(funde.Count, funde.Select(f => f.Id).Distinct(StringComparer.Ordinal).Count(), "Ids je Lauf eindeutig.");

        var ende = Pruefe.NichtNull(scan.Ende);
        Pruefe.Gleich(funde.Count, ende.AnzahlFunde ?? -1, "ende.anzahlFunde = Anzahl fund-Ereignisse.");
        var berichtJson = Pruefe.NichtNull(ende.BerichtJson);
        Pruefe.Wahr(File.Exists(berichtJson), "Bericht-JSON existiert.");
        var bericht = BerichtVerwaltung.Laden(berichtJson);
        Pruefe.Gleich(funde.Count, bericht.Funde.Count, "Bericht enthaelt alle Funde.");
        Console.WriteLine($"          Scan: {funde.Count} Funde, Bericht {Path.GetFileName(berichtJson)}, {uhr.ElapsedMilliseconds} ms");

        var (v, vEv) = await AusfuehrenAsync(konfiguration, EngineAuftrag.Vorschau(["PERS-0000000000000000"], berichtJson), TimeSpan.FromSeconds(100));
        Uebersicht("Vorschau (unbekannte Id)", v, vEv);
        Pruefe.Wahr(v.Erfolgreich, Details(v, vEv));
        var vorschau = vEv.OfType<VorschauEreignis>().Single();
        Pruefe.Gleich("PERS-0000000000000000", vorschau.Id);
        Pruefe.Null(vorschau.Text);
        Pruefe.NichtNull(vorschau.Fehler);

        var (fehlt, fEv) = await AusfuehrenAsync(konfiguration,
            EngineAuftrag.Vorschau(["PERS-0000000000000000"], Path.Combine(_daten.Pfad, "gibt-es-nicht.json")), TimeSpan.FromSeconds(100));
        Uebersicht("Vorschau (Bericht fehlt)", fehlt, fEv);
        Pruefe.Gleich(2, fehlt.ExitCode, Details(fehlt, fEv));
        Pruefe.Falsch(fehlt.Erfolgreich);
    }
}
