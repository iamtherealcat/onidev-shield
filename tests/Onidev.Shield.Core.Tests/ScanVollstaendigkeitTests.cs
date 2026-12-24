using System.Collections.Concurrent;
using Onidev.Shield.Core.Berichte;
using Onidev.Shield.Core.Engine;
using Onidev.Shield.Core.Modelle;
using Onidev.Shield.Core.Tests.MiniTest;

namespace Onidev.Shield.Core.Tests;

public sealed class ScanVollstaendigkeitTests : IDisposable
{
    private readonly TestOrdner _ordner = new("Vollstaendigkeit");

    public void Dispose() => _ordner.Dispose();

    private static async Task<(EngineErgebnis Ergebnis, List<EngineEreignis> Ereignisse)> LaufAsync(string rolle, string daten)
    {
        var queue = new ConcurrentQueue<EngineEreignis>();
        var ergebnis = await new EngineClient(FalscheEngine.Konfiguration(rolle, daten)).AusfuehrenAsync(EngineAuftrag.Scan(tage: 1), queue.Enqueue);
        return (ergebnis, queue.ToList());
    }

    private static string Details(EngineErgebnis e) =>
        $"{e.Beschreibung} Exit={e.ExitCode} stderr=[{string.Join(" | ", e.FehlerAusgabe)}]";

    private static readonly string[] SauberWoerter = ["Keine Funde", "0 Funde", "abgeschlossen", "sauber", "in Ordnung", "Keine Bedrohungen"];

    private static void NieSauber(string text)
    {
        foreach (var wort in SauberWoerter)
        {
            Pruefe.Falsch(text.Contains(wort, StringComparison.OrdinalIgnoreCase), wort + ": " + text);
        }
    }

    private static void NurEinFehlerOhneLaeuft(List<EngineEreignis> ereignisse, string modul)
    {
        var zum = ereignisse.OfType<ModulEreignis>().Where(m => string.Equals(m.Name, modul, StringComparison.Ordinal)).ToList();
        Pruefe.Gleich(1, zum.Count, modul + ": genau ein modul-Ereignis");
        Pruefe.Gleich(ModulStatus.Fehler, zum[0].Status);
        Pruefe.Gleich(0L, zum[0].DauerMs);
        Pruefe.Gleich(0, zum[0].Anzahl);
        Pruefe.Gleich($@"Moduldatei nicht geladen: modules\{modul}.ps1 - Datei fehlt.", zum[0].Fehler);
    }

    [Test(Kategorie = "robust")]
    public async Task ScanMitModulFehlerUndOhneFundeIstUnvollstaendig()
    {
        var (e, ereignisse) = await LaufAsync("scan-modul-fehler-ohne-fund", _ordner.Pfad);
        Pruefe.Wahr(e.Erfolgreich, "Exitcode 0 mit ende: " + Details(e));
        Pruefe.Gleich(0, e.Ende?.AnzahlFunde);
        Pruefe.Gleich(0, ereignisse.OfType<FundEreignis>().Count());
        NurEinFehlerOhneLaeuft(ereignisse, "System");

        var v = e.Vollstaendigkeit;
        Pruefe.Falsch(v.IstVollstaendig, "Modul System mit status fehler");
        Pruefe.Folge(["System"], v.Fehlend.Select(f => f.Modul));
        Pruefe.Wahr(v.Fehlend[0].Fehlgeschlagen, "status fehler, nicht nur ohne Ergebnis");
        Pruefe.Enthaelt(@"Moduldatei nicht geladen: modules\System.ps1", v.Fehlend[0].Grund);

        var meldung = Pruefe.NichtNull(v.Meldung("Der Vollscan heute um 04:14"));
        Pruefe.Enthaelt("Der Vollscan heute um 04:14 ist unvollständig: Die Prüfung „System“ ist fehlgeschlagen, ihr Ergebnis fehlt.", meldung);
        Pruefe.Enthaelt("Dein PC ist damit nicht vollständig geprüft.", meldung);
        Pruefe.Enthaelt("Starte den Scan erneut.", meldung);
        Pruefe.Enthaelt(@"System: Moduldatei nicht geladen: modules\System.ps1 - Datei fehlt.", v.Details());

        var r = ScanBewertung.Abschluss("Vollscan", e.Ende?.Zaehlung ?? new SchwereZaehlung(), v);
        Pruefe.Gleich("Vollscan unvollständig", r.Titel);
        Pruefe.Wahr(r.Warnung, "Ein unvollständiger Scan ist nie ein Erfolg.");
        Pruefe.Enthaelt("Die Prüfung „System“ ist fehlgeschlagen", r.Text);
        NieSauber(r.Titel + " " + r.Text);
    }

    [Test(Kategorie = "robust")]
    public async Task ModulLadefehlerWieDieEngine()
    {
        var (e, ereignisse) = await LaufAsync("scan-modul-fehler", _ordner.Pfad);
        Pruefe.Wahr(e.Erfolgreich, "Exitcode 0 mit ende: " + Details(e));
        NurEinFehlerOhneLaeuft(ereignisse, "System");
        var fund = Pruefe.NichtNull(ereignisse.OfType<FundEreignis>().Single().Fund);
        Pruefe.Gleich(Schweregrad.Mittel, fund.Schwere);
        Pruefe.Gleich("Engine-Fehler", fund.Kategorie);
        Pruefe.Gleich(1, e.Ende?.AnzahlFunde);
        Pruefe.Wahr(ereignisse.OfType<LogEreignis>().Count(l => l.Stufe == LogStufe.Fehler) >= 1, "log fehler");

        var v = e.Vollstaendigkeit;
        Pruefe.Folge(["System"], v.Fehlend.Select(f => f.Modul));
        Pruefe.Wahr(v.Fehlend[0].Fehlgeschlagen);
        var r = ScanBewertung.Abschluss("Vollscan", e.Ende?.Zaehlung ?? new SchwereZaehlung(), v);
        Pruefe.Gleich("Vollscan unvollständig", r.Titel);
        Pruefe.Gleich("Die Prüfung „System“ ist fehlgeschlagen, ihr Ergebnis fehlt. 1 Fund, davon 0 kritisch und 0 hoch.", r.Text);
        Pruefe.Wahr(r.Warnung);
        NieSauber(r.Titel + " " + r.Text);
        Pruefe.Gleich(@"Grund: Moduldatei nicht geladen: modules\System.ps1 - Datei fehlt.", v.GrundSatz());
    }

    [Test(Kategorie = "robust")]
    public async Task OhneLadbaresModulIstDerScanFehlgeschlagen()
    {
        var (e, ereignisse) = await LaufAsync("scan-kein-modul", _ordner.Pfad);
        Pruefe.Falsch(e.Erfolgreich, Details(e));
        Pruefe.Gleich(1, e.ExitCode);
        Pruefe.Null(e.Ende);
        Pruefe.Falsch(ereignisse.OfType<EndeEreignis>().Any(), "kein ende");
        foreach (var m in new[] { "Persistenz", "System", "Projekte" })
        {
            NurEinFehlerOhneLaeuft(ereignisse, m);
        }
        Pruefe.Gleich(3, ereignisse.OfType<FundEreignis>().Count(f => f.Fund?.Schwere == Schweregrad.Mittel));

        var v = e.Vollstaendigkeit;
        Pruefe.Folge(["Persistenz", "System", "Projekte"], v.Fehlend.Select(f => f.Modul));
        Pruefe.Wahr(v.Fehlend.All(f => f.Fehlgeschlagen));

        var f = ScanBewertung.Fehlschlag("Vollscan", e);
        Pruefe.Gleich("Vollscan fehlgeschlagen", f.Titel);
        Pruefe.Enthaelt("Die Prüfungen „Autostarts“, „System“ und „Projekte“ sind fehlgeschlagen, ihre Ergebnisse fehlen.", f.Text);
        Pruefe.Enthaelt(@"Grund bei „Autostarts“: Moduldatei nicht geladen: modules\Persistenz.ps1 - Datei fehlt.", f.Text);
        Pruefe.Enthaelt("Kein Modul dieses Scans konnte geladen werden (Persistenz, System, Projekte).", f.Text);
        Pruefe.Enthaelt("Exitcode 1", f.Text);
        NieSauber(f.Titel + " " + f.Text);
        var details = Pruefe.NichtNull(f.Details);
        foreach (var (anzeige, datei) in new[] { ("Autostarts", "Persistenz"), ("System", "System"), ("Projekte", "Projekte") })
        {
            Pruefe.Enthaelt($@"{anzeige}: Moduldatei nicht geladen: modules\{datei}.ps1 - Datei fehlt.", details);
        }
        Pruefe.Enthaelt("FEHLER: Kein Modul dieses Scans", details, "stderr der Engine steht in den Details.");

        Pruefe.Enthaelt("„Projektdateien“", ScanBewertung.Fehlschlag("Complete Scan", e, komplett: true).Text);

        var (ohne, _) = await LaufAsync("parameterfehler", _ordner.Pfad);
        var g = ScanBewertung.Fehlschlag("Scan", ohne);
        Pruefe.Gleich("Scan fehlgeschlagen", g.Titel);
        Pruefe.Gleich(ohne.Beschreibung, g.Text);
        Pruefe.Falsch(g.Text.Contains("Prüfung", StringComparison.Ordinal), g.Text);
    }

    [Test(Kategorie = "robust")]
    public async Task ScanOhneModulFehlerIstVollstaendig()
    {
        var (e, ereignisse) = await LaufAsync("scan-sauber", _ordner.Pfad);
        Pruefe.Wahr(e.Erfolgreich, Details(e));
        Pruefe.Wahr(e.Vollstaendigkeit.IstVollstaendig, e.Vollstaendigkeit.ToString());
        Pruefe.Null(e.Vollstaendigkeit.Meldung());
        var r = ScanBewertung.Abschluss("Vollscan", e.Ende?.Zaehlung ?? new SchwereZaehlung(), e.Vollstaendigkeit);
        Pruefe.Gleich("Vollscan abgeschlossen", r.Titel);
        Pruefe.Gleich("Keine Funde.", r.Text);
        Pruefe.Falsch(r.Warnung);

        var logs = ereignisse.OfType<LogEreignis>().ToList();
        Pruefe.Gleich(2, logs.Count(l => l.Text?.StartsWith("Modul ", StringComparison.Ordinal) == true), "je Modul eine Zusammenfassung");
        Pruefe.Falsch(logs.Any(l => l.Stufe != LogStufe.Info), "nur Info-Zeilen");
        Pruefe.Falsch(logs.Any(l => l.Text?.StartsWith("Scan unvollstaendig", StringComparison.OrdinalIgnoreCase) == true), "keine Abschlusszeile");
    }

    [Test(Kategorie = "robust")]
    public async Task AbschlusszeileUndModulWarnungWieDieEngine()
    {
        foreach (var rolle in new[] { "scan-modul-fehler-ohne-fund", "scan-modul-fehler" })
        {
            var (e, ereignisse) = await LaufAsync(rolle, _ordner.Pfad);
            Pruefe.Wahr(e.Erfolgreich, rolle + ": Exitcode 0 mit ende: " + Details(e));

            var ende = ereignisse.FindIndex(x => x is EndeEreignis);
            Pruefe.Wahr(ende > 0, rolle + ": ende kommt");
            var abschluss = Pruefe.IstTyp<LogEreignis>(ereignisse[ende - 1], rolle + ": direkt vor ende");
            Pruefe.Gleich(LogStufe.Warnung, abschluss.Stufe, rolle);
            Pruefe.Gleich(FalscheEngine.AbschlussNichtGeladen + "System", abschluss.Text, rolle);
            Pruefe.Gleich(1, ereignisse.OfType<LogEreignis>().Count(l => l.Text?.StartsWith("Scan unvollstaendig:", StringComparison.Ordinal) == true),
                rolle + ": genau eine Abschlusszeile");
            Pruefe.Falsch(abschluss.DirektNachStart, rolle + ": kein Hinweis zum Start");
            Pruefe.Falsch(e.StartWarnungen.Any(w => w.Contains("Scan unvollstaendig", StringComparison.Ordinal)), rolle + ": nicht im Startband");

            Pruefe.Gleich(LogStufe.Warnung, ereignisse.OfType<LogEreignis>().Single(l => l.Text == "Modul System: 0 Fund(e) in 0 s").Stufe, rolle);
            Pruefe.Gleich(LogStufe.Info, ereignisse.OfType<LogEreignis>().Single(l => l.Text == "Modul Persistenz: 0 Fund(e) in 0 s").Stufe, rolle);

            var v = e.Vollstaendigkeit;
            Pruefe.Folge(["System"], v.Fehlend.Select(f => f.Modul), rolle);
            Pruefe.Wahr(v.Fehlend[0].Fehlgeschlagen, rolle);
            var r = ScanBewertung.Abschluss("Vollscan", e.Ende?.Zaehlung ?? new SchwereZaehlung(), v);
            Pruefe.Gleich("Vollscan unvollständig", r.Titel, rolle);
            Pruefe.Wahr(r.Warnung, rolle + ": Ein unvollständiger Scan ist nie ein Erfolg.");
            Pruefe.Enthaelt("Die Prüfung „System“ ist fehlgeschlagen", r.Text, rolle);
            NieSauber(r.Titel + " " + r.Text);
            NieSauber(Pruefe.NichtNull(v.Meldung("Der Vollscan"), rolle));
        }
    }

    [Test(Kategorie = "robust")]
    public async Task AbgebrochenesModulIstUnvollstaendig()
    {
        var (e, ereignisse) = await LaufAsync("scan-modul-abgebrochen", _ordner.Pfad);
        Pruefe.Wahr(e.Erfolgreich, "Exitcode 0 mit ende: " + Details(e));
        var vorEnde = ereignisse.TakeWhile(x => x is not EndeEreignis).ToList();
        Pruefe.Ungleich(ereignisse.Count, vorEnde.Count, "ende kommt");
        var abschluss = Pruefe.IstTyp<LogEreignis>(vorEnde[^1], "direkt vor ende");
        Pruefe.Gleich(LogStufe.Warnung, abschluss.Stufe);
        Pruefe.Gleich(FalscheEngine.AbschlussAbgebrochen + "Persistenz", abschluss.Text);
        Pruefe.Gleich(LogStufe.Warnung, ereignisse.OfType<LogEreignis>().Single(l => l.Text == "Modul Persistenz: 0 Fund(e) in 0 s").Stufe);
        Pruefe.Gleich(LogStufe.Info, ereignisse.OfType<LogEreignis>().Single(l => l.Text == "Modul System: 0 Fund(e) in 0 s").Stufe);
        var persistenz = ereignisse.OfType<ModulEreignis>().Where(m => m.Name == "Persistenz").Select(m => m.Status).ToList();
        Pruefe.Folge([ModulStatus.Laeuft, ModulStatus.Fehler], persistenz, "erst laeuft, dann fehler");

        var v = e.Vollstaendigkeit;
        Pruefe.Folge(["Persistenz"], v.Fehlend.Select(f => f.Modul));
        Pruefe.Wahr(v.Fehlend[0].Fehlgeschlagen);
        Pruefe.Gleich("Grund: Testfehler (Persistenz.ps1, Zeile 1).", v.GrundSatz());
        var r = ScanBewertung.Abschluss("Vollscan", e.Ende?.Zaehlung ?? new SchwereZaehlung(), v);
        Pruefe.Gleich("Vollscan unvollständig", r.Titel);
        Pruefe.Gleich("Die Prüfung „Autostarts“ ist fehlgeschlagen, ihr Ergebnis fehlt. Starte den Scan erneut.", r.Text);
        Pruefe.Wahr(r.Warnung);
        NieSauber(r.Titel + " " + r.Text);
        var k = ScanBewertung.Abschluss("Complete Scan", e.Ende?.Zaehlung ?? new SchwereZaehlung(), v, komplett: true);
        Pruefe.Gleich("Complete Scan unvollständig", k.Titel);
        NieSauber(k.Titel + " " + k.Text);
    }

    [Test]
    public void AngekuendigtesModulOhneErgebnisFehltAuch()
    {
        var v = ScanVollstaendigkeit.AusEreignissen(
        [
            new StartEreignis { Module = ["Persistenz", "System", "Projekte"] },
            new ModulEreignis { Name = "Persistenz", StatusText = "laeuft" },
            new ModulEreignis { Name = "Persistenz", StatusText = "fertig" },
            new ModulEreignis { Name = "system", StatusText = "fehler" },
        ]);
        Pruefe.Folge(["System", "Projekte"], v.Fehlend.Select(f => f.Modul));
        Pruefe.Gleich("Fehler ohne Beschreibung.", v.Fehlend[0].Grund);
        Pruefe.Gleich("Die Engine hat kein Ergebnis gemeldet.", v.Fehlend[1].Grund);
        Pruefe.Wahr(v.Fehlend[0].Fehlgeschlagen);
        Pruefe.Falsch(v.Fehlend[1].Fehlgeschlagen, "angekündigt, aber ohne Ergebnis");
        Pruefe.Gleich("Grund: Fehler ohne Beschreibung.", v.GrundSatz());
        Pruefe.Null(ScanVollstaendigkeit.AusEreignissen([new StartEreignis { Module = ["System"] }]).GrundSatz());
        Pruefe.Gleich("„System“ und „Projektdateien“", v.PruefungenText(komplett: true));
        Pruefe.Gleich("Die Prüfungen „System“ und „Projekte“ sind fehlgeschlagen, ihre Ergebnisse fehlen.", v.Kurzmeldung());
        Pruefe.Enthaelt("Der Scan ist unvollständig: Die Prüfungen „System“ und „Projekte“", v.Meldung());

        var spaeter = ScanVollstaendigkeit.AusEreignissen(
        [
            new StartEreignis { Module = ["System"] },
            new ModulEreignis { Name = "System", StatusText = "fehler", Fehler = "x" },
            new ModulEreignis { Name = "SYSTEM", StatusText = "fertig" },
        ]);
        Pruefe.Wahr(spaeter.IstVollstaendig);
        Pruefe.Wahr(ScanVollstaendigkeit.AusEreignissen([new StartEreignis { Module = [] }]).IstVollstaendig);
    }

    [Test]
    public void BerichtMitModulFehlerIstUnvollstaendig()
    {
        const string Json = """
            {"Format":"Waechter-Bericht","FormatVersion":1,"Modus":"Scan","Startzeit":"2026-12-06T04:14:00",
             "Module":[{"Name":"Persistenz","Status":"fertig","DauerMs":850,"Anzahl":0,"Fehler":null,"PruefFehler":0},
                       {"Name":"System","Status":"fehler","DauerMs":10,"Anzahl":0,"Fehler":"Einstiegsfunktion Invoke-WaechterSystem fehlt.\u202E","PruefFehler":0}],
             "Funde":[]}
            """;
        var inhalt = BerichtVerwaltung.Parse(Json);
        Pruefe.Gleich(0, inhalt.Funde.Count);
        Pruefe.Falsch(inhalt.Vollstaendigkeit.IstVollstaendig);
        Pruefe.Folge(["System"], inhalt.Vollstaendigkeit.Fehlend.Select(f => f.Modul));
        var details = Pruefe.NichtNull(inhalt.Vollstaendigkeit.Details());
        Pruefe.Enthaelt("System: Einstiegsfunktion Invoke-WaechterSystem fehlt.", details);
        Pruefe.Enthaelt(@"\u202E", details, "Unsichtbare Zeichen aus dem Bericht stehen sichtbar da.");

        Pruefe.Wahr(BerichtVerwaltung.Parse("""{"Modus":"Scan","Funde":[]}""").Vollstaendigkeit.IstVollstaendig);
        Pruefe.Wahr(BerichtVerwaltung.Parse("""{"Modus":"Scan","Module":["Persistenz"],"Funde":[]}""").Vollstaendigkeit.IstVollstaendig);

        var beide = ScanVollstaendigkeit.Vereinigen(ScanVollstaendigkeit.Vollstaendig, inhalt.Vollstaendigkeit);
        Pruefe.Folge(["System"], beide.Fehlend.Select(f => f.Modul));
        var doppelt = ScanVollstaendigkeit.Vereinigen(inhalt.Vollstaendigkeit, new ScanVollstaendigkeit([new FehlendePruefung("system", null)]));
        Pruefe.Gleich(1, doppelt.Fehlend.Count, "Je Modul einmal.");
    }

    [Test]
    public void RueckmeldungMitFundenBleibtWarnung()
    {
        var z = new SchwereZaehlung();
        z[Schweregrad.Mittel] = 1;
        var v = new ScanVollstaendigkeit([new FehlendePruefung("Persistenz", "Moduldatei nicht geladen")]);
        var r = ScanBewertung.Abschluss("Complete Scan", z, v, komplett: true);
        Pruefe.Gleich("Complete Scan unvollständig", r.Titel);
        Pruefe.Gleich("Die Prüfung „Autostarts“ ist fehlgeschlagen, ihr Ergebnis fehlt. 1 Fund, davon 0 kritisch und 0 hoch.", r.Text);
        Pruefe.Wahr(r.Warnung);
        var ok = ScanBewertung.Abschluss("Vollscan", z, ScanVollstaendigkeit.Vollstaendig);
        Pruefe.Gleich("Vollscan abgeschlossen", ok.Titel);
        Pruefe.Falsch(ok.Warnung);
    }
}
