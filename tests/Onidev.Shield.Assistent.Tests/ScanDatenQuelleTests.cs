using System.Text.Json.Nodes;
using System.Windows.Threading;
using Onidev.Shield.Assistent.Daten;
using Onidev.Shield.Assistent.Tests.MiniTest;
using Onidev.Shield.Assistent.Werkzeuge;
using Onidev.Shield.Core.Engine;
using Onidev.Shield.Core.Modelle;

namespace Onidev.Shield.Assistent.Tests;

public sealed class ScanDatenQuelleTests : IDisposable
{
    private const string StatusZeile =
        """{"typ":"status","istAdmin":true,"quarantaeneAnzahl":2,"engineVersion":"1.4.0","defender":{"echtzeit":true,"signaturAlterTage":1},"letzterKomplettScan":"2026-12-05T08:00:00"}""";

    private const string QuarantaeneZeile =
        """{"typ":"quarantaeneEintrag","quarantaeneId":"q-20261206-0001","fundId":"PERS-1a2b3c4d","titel":"Updater","aktionTyp":"Datei","ort":"C:\\x\\a.exe","zeitpunkt":"2026-12-06T10:00:00","wiederherstellbar":true}""";

    private readonly TestOrdner _ordner = new("quelle");

    public void Dispose() => _ordner.Dispose();

    private sealed class FakeEngine
    {
        public List<EngineAuftrag> Auftraege { get; } = [];

        public List<string> Zeilen { get; } = [];

        public int ExitCode { get; set; }

        public Exception? Fehler { get; set; }

        public int? Thread { get; private set; }

        public Task<EngineErgebnis> AusfuehrenAsync(EngineAuftrag auftrag, Action<IReadOnlyList<EngineEreignis>>? beiStapel, CancellationToken abbruch)
        {
            Auftraege.Add(auftrag);
            Thread = Environment.CurrentManagedThreadId;
            if (Fehler is { } fehler)
            {
                return Task.FromException<EngineErgebnis>(fehler);
            }
            beiStapel?.Invoke(Zeilen.Select(z => EreignisParser.Parse(EreignisParser.Praefix + z)).ToList());
            return Task.FromResult(new EngineErgebnis
            {
                Modus = auftrag.Modus,
                ExitCode = ExitCode,
                Ende = ExitCode == 0 ? new EndeEreignis { Modus = auftrag.Modus.ToString() } : null,
            });
        }
    }

    private string Berichte() => Directory.CreateDirectory(_ordner.Datei("Berichte")).FullName;

    private static Task<BerichtStand> LadenAsync(string ordner) => new ScanDatenQuelle(ordner, null, null).BerichteLadenAsync(CancellationToken.None);

    private static string Schreiben(string ordner, string zeit, string json)
    {
        var pfad = Path.Combine(ordner, "Bericht_" + zeit + ".json");
        File.WriteAllText(pfad, json);
        return pfad;
    }

    private static List<string> Abbild(string ordner) =>
        Directory.EnumerateFileSystemEntries(ordner, "*", SearchOption.AllDirectories)
            .Select(p => $"{p}|{File.GetLastWriteTimeUtc(p).Ticks}|{(File.Exists(p) ? new FileInfo(p).Length : -1)}")
            .OrderBy(s => s, StringComparer.Ordinal)
            .ToList();

    [Test]
    public async Task NeuesterJsonBerichtWirdGelesen()
    {
        var ordner = Berichte();
        File.WriteAllText(Path.Combine(ordner, "Bericht_20261205_090000.json"), TestDaten.BerichtJson(TestDaten.Fund("PERS-00000001")));
        File.WriteAllText(Path.Combine(ordner, "Bericht_20261206_100000.json"),
            TestDaten.BerichtJson(TestDaten.Fund("PERS-00000002"), TestDaten.Fund("PERS-00000003")));
        File.WriteAllText(Path.Combine(ordner, "Bericht_20261206_100000.html"), "<html></html>");
        File.WriteAllText(Path.Combine(ordner, "Bericht_20261207_080000.html"), "<html>nur HTML</html>");
        File.WriteAllText(Path.Combine(ordner, "Notiz.json"), "{}");

        var stand = await LadenAsync(ordner);
        var bericht = Pruefe.NichtNull(stand.Scan);
        Pruefe.Gleich("Bericht_20261206_100000.json", bericht.DateiName);
        Pruefe.Gleich(2, bericht.Funde.Count);
        Pruefe.Gleich("Scan", bericht.Modus);
        Pruefe.Gleich(new DateTime(2026, 12, 6, 10, 0, 0), bericht.Zeit);
        Pruefe.Wahr(bericht.RohFunde.ContainsKey("PERS-00000003"));
        Pruefe.Falsch(bericht.RohFunde.ContainsKey("pers-00000003"), "Fund-Ids ordinal");
        Pruefe.Gleich("nur-fuer-die-engine", bericht.RohFunde["PERS-00000002"].GetProperty("daten").GetProperty("intern").GetString());
        Pruefe.Null(bericht.Hinweis);
        Pruefe.Null(stand.KomplettScan);
        Pruefe.Null(stand.Lesefehler);
    }

    [Test]
    public async Task ZeitAusDemDateinamen()
    {
        var ordner = Berichte();
        File.WriteAllText(Path.Combine(ordner, "Bericht_20261204_235959.json"), """{"funde":[]}""");
        var bericht = Pruefe.NichtNull((await LadenAsync(ordner)).Scan);
        Pruefe.Gleich(new DateTime(2026, 12, 4, 23, 59, 59), bericht.Zeit);
        Pruefe.Gleich(0, bericht.Funde.Count);
        Pruefe.Falsch(bericht.IstDemo);
    }

    [Test]
    public async Task OhneBerichtNull()
    {
        foreach (var ordner in new[] { Berichte(), _ordner.Datei("gibt-es-nicht") })
        {
            var stand = await LadenAsync(ordner);
            Pruefe.Null(stand.Scan, ordner);
            Pruefe.Null(stand.KomplettScan, ordner);
            Pruefe.Null(stand.Lesefehler, ordner);
        }

        var netz = await LadenAsync(@"\\server.invalid\share\Berichte");
        Pruefe.Null(netz.Scan);
        Pruefe.Null(netz.KomplettScan);
        Pruefe.Gleich(ScanDatenQuelle.NetzwerkOrdnerMeldung, netz.Lesefehler);
    }

    [Test]
    public async Task BerichtsordnerWirdBeiJedemLesenErfragt()
    {
        var ordner = Berichte();
        Schreiben(ordner, "20261206_100000", TestDaten.BerichtJson(TestDaten.Fund("PERS-00000001")));
        string? aktuell = null;
        var fragen = 0;
        var quelle = new ScanDatenQuelle(() =>
        {
            fragen++;
            return aktuell;
        }, null, null);

        var ohne = await quelle.BerichteLadenAsync(CancellationToken.None);
        Pruefe.Null(ohne.Scan);
        Pruefe.Gleich(ScanDatenQuelle.KeinOrdnerMeldung, ohne.Lesefehler);

        aktuell = ordner;
        var mit = await quelle.BerichteLadenAsync(CancellationToken.None);
        Pruefe.NichtNull(mit.Scan);
        Pruefe.Null(mit.Lesefehler);
        Pruefe.Gleich(2, fragen);

        aktuell = @"\\server.invalid\share\Berichte";
        Pruefe.Gleich(ScanDatenQuelle.NetzwerkOrdnerMeldung, (await quelle.BerichteLadenAsync(CancellationToken.None)).Lesefehler);

        var wirft = new ScanDatenQuelle(() => throw new InvalidOperationException("Engine weg"), null, null);
        Pruefe.Gleich(ScanDatenQuelle.KeinOrdnerMeldung, (await wirft.BerichteLadenAsync(CancellationToken.None)).Lesefehler);
    }

    [Test]
    public async Task KaputterBerichtWirdGemeldet()
    {
        var ordner = Berichte();
        var datei = Path.Combine(ordner, "Bericht_20261206_100000.json");
        File.WriteAllText(datei, "{kaputt");
        var quelle = new ScanDatenQuelle(ordner, null, null);
        var stand = await quelle.BerichteLadenAsync(CancellationToken.None);
        Pruefe.Null(stand.Scan);
        Pruefe.Null(stand.KomplettScan);
        Pruefe.BeginntMit("Der Bericht ist kein gültiges JSON", stand.Lesefehler);

        File.WriteAllText(datei, """{"zeit":"2026-12-06T10:00:00"}""");
        Pruefe.Gleich("Im Bericht wurde keine Fundliste gefunden.", (await quelle.BerichteLadenAsync(CancellationToken.None)).Lesefehler);

        var k = new WerkzeugKatalog(quelle);
        var daten = TestDaten.Daten((await k.AusfuehrenAsync(WerkzeugKatalog.ScanUebersicht, "{}", CancellationToken.None)).Inhalt);
        Pruefe.Gleich("Kein lesbarer Scan-Bericht gefunden. Ein Bericht ließ sich nicht lesen: Im Bericht wurde keine Fundliste gefunden.",
            daten["berichtHinweis"]!.GetValue<string>());
        Pruefe.Gleich("Kein lesbarer KomplettScan-Bericht gefunden. Ein Bericht ließ sich nicht lesen: Im Bericht wurde keine Fundliste gefunden.",
            daten["komplettScanHinweis"]!.GetValue<string>());
    }

    [Test]
    public async Task ScanUndKomplettScanNachModus()
    {
        var ordner = Berichte();
        Schreiben(ordner, "20261206_120000", TestDaten.BerichtJsonMit("KomplettScan", "2026-12-06T12:00:00", TestDaten.BibliothekFund("BIB-0000000a")));
        Schreiben(ordner, "20261206_110000", TestDaten.BerichtJsonMit("ProjektScan", "2026-12-06T11:00:00", TestDaten.Fund("PROJ-0000000b", modul: "Projekte")));
        Schreiben(ordner, "20261206_100000", TestDaten.BerichtJson(TestDaten.Fund("PERS-0000000c")));
        Schreiben(ordner, "20261205_100000", TestDaten.BerichtJsonMit("KomplettScan", "2026-12-05T10:00:00", TestDaten.BibliothekFund("BIB-0000000d")));
        Schreiben(ordner, "20261204_100000", TestDaten.BerichtJson(TestDaten.Fund("PERS-0000000e")));

        var stand = await LadenAsync(ordner);
        var scan = Pruefe.NichtNull(stand.Scan);
        Pruefe.Gleich("Bericht_20261206_100000.json", scan.DateiName);
        Pruefe.Wahr(scan.RohFunde.ContainsKey("PERS-0000000c"));
        var komplett = Pruefe.NichtNull(stand.KomplettScan);
        Pruefe.Gleich("Bericht_20261206_120000.json", komplett.DateiName);
        Pruefe.Gleich("KomplettScan", komplett.Modus);
        var fund = komplett.Funde.Single();
        Pruefe.Gleich("BIB-0000000a", fund.Id);
        Pruefe.Gleich("Bibliotheken", fund.Modul);
        Pruefe.Gleich("PE32+", fund.Dateityp);
        Pruefe.Null(stand.Lesefehler);
        Pruefe.Null(scan.Hinweis);
        Pruefe.Null(komplett.Hinweis);
    }

    [Test]
    public async Task OhneScanModusGiltDerNeuesteAndere()
    {
        var ordner = Berichte();
        Schreiben(ordner, "20261206_120000", TestDaten.BerichtJsonMit("KomplettScan", "2026-12-06T12:00:00", TestDaten.BibliothekFund("BIB-0000000a")));
        var stand = await LadenAsync(ordner);
        Pruefe.Null(stand.Scan, "Ein KomplettScan ist kein Scan-Bericht.");
        Pruefe.NichtNull(stand.KomplettScan);

        Schreiben(ordner, "20261206_100000", """{"funde":[]}""");
        Schreiben(ordner, "20261206_110000", TestDaten.BerichtJsonMit("ProjektScan", "2026-12-06T11:00:00"));
        stand = await LadenAsync(ordner);
        Pruefe.Gleich("Bericht_20261206_110000.json", Pruefe.NichtNull(stand.Scan).DateiName);
        Pruefe.Gleich("Bericht_20261206_120000.json", Pruefe.NichtNull(stand.KomplettScan).DateiName);
    }

    [Test]
    public async Task UnlesbarerBerichtWirdUebersprungen()
    {
        var ordner = Berichte();
        Schreiben(ordner, "20261206_130000", "{kaputt");
        Schreiben(ordner, "20261206_100000", TestDaten.BerichtJson(TestDaten.Fund("PERS-0000000c")));
        var stand = await LadenAsync(ordner);
        var scan = Pruefe.NichtNull(stand.Scan, "Der nächstältere lesbare Bericht gilt.");
        Pruefe.Gleich("Bericht_20261206_100000.json", scan.DateiName);
        Pruefe.BeginntMit("Ein neuerer Bericht ließ sich nicht lesen: Der Bericht ist kein gültiges JSON", scan.Hinweis);
        Pruefe.Null(stand.KomplettScan);
        Pruefe.BeginntMit("Der Bericht ist kein gültiges JSON", stand.Lesefehler);

        var k = new WerkzeugKatalog(new ScanDatenQuelle(ordner, null, null));
        var daten = TestDaten.Daten((await k.AusfuehrenAsync(WerkzeugKatalog.ScanUebersicht, "{}", CancellationToken.None)).Inhalt);
        Pruefe.BeginntMit("Ein neuerer Bericht ließ sich nicht lesen: ", daten["bericht"]!["hinweis"]!.GetValue<string>());
        Pruefe.Null(daten["berichtHinweis"]);
        Pruefe.BeginntMit("Kein lesbarer KomplettScan-Bericht gefunden. Ein Bericht ließ sich nicht lesen: ",
            daten["komplettScanHinweis"]!.GetValue<string>());

        File.Delete(Path.Combine(ordner, "Bericht_20261206_130000.json"));
        Schreiben(ordner, "20261205_100000", "{kaputt");
        stand = await LadenAsync(ordner);
        Pruefe.Null(Pruefe.NichtNull(stand.Scan).Hinweis);
        Pruefe.BeginntMit("Der Bericht ist kein gültiges JSON", stand.Lesefehler);
    }

    [Test]
    public async Task BerichtDerNurOnlineLiegtWirdNichtGelesen()
    {
        var ordner = Berichte();
        Schreiben(ordner, "20261206_100000", TestDaten.BerichtJson(TestDaten.Fund("PERS-0000000c")));
        var online = Schreiben(ordner, "20261206_120000",
            TestDaten.BerichtJsonMit("KomplettScan", "2026-12-06T12:00:00", TestDaten.BibliothekFund("BIB-0000000a")));
        File.SetAttributes(online, FileAttributes.Offline);
        if ((File.GetAttributes(online) & FileAttributes.Offline) == 0)
        {
            throw new TestUebersprungen("Das Offline-Attribut lässt sich hier nicht setzen.");
        }
        using (new FileStream(online, FileMode.Open, FileAccess.Read, FileShare.None))
        {
            var stand = await LadenAsync(ordner);
            Pruefe.Null(stand.KomplettScan);
            Pruefe.Gleich(ScanDatenQuelle.NurOnlineMeldung, stand.Lesefehler);
            var scan = Pruefe.NichtNull(stand.Scan);
            Pruefe.Gleich("Ein neuerer Bericht ließ sich nicht lesen: " + ScanDatenQuelle.NurOnlineMeldung, scan.Hinweis);
        }
    }

    [Test]
    public async Task HoechstensZwoelfBerichte()
    {
        var ordner = Berichte();
        Schreiben(ordner, "20261205_100000", TestDaten.BerichtJsonMit("KomplettScan", "2026-12-05T10:00:00", TestDaten.BibliothekFund("BIB-0000000a")));
        for (var i = 0; i < ScanDatenQuelle.MaxBerichte - 1; i++)
        {
            Schreiben(ordner, $"20261206_{i:00}0000", TestDaten.BerichtJson(TestDaten.Fund($"PERS-{i + 1:x8}")));
        }
        Pruefe.NichtNull((await LadenAsync(ordner)).KomplettScan, "Der zwölftneueste Bericht wird noch gelesen.");

        Schreiben(ordner, "20261206_200000", TestDaten.BerichtJson(TestDaten.Fund("PERS-000000ff")));
        var stand = await LadenAsync(ordner);
        Pruefe.Null(stand.KomplettScan, "Wie in der App: nur die zwölf neuesten Berichte.");
        Pruefe.Gleich("Bericht_20261206_200000.json", Pruefe.NichtNull(stand.Scan).DateiName);
        Pruefe.Null(stand.Lesefehler);
    }

    [Test]
    public async Task StatusUeberDieEngine()
    {
        var engine = new FakeEngine();
        engine.Zeilen.Add(StatusZeile);
        var status = await new ScanDatenQuelle(Berichte(), engine.AusfuehrenAsync, null).StatusLadenAsync(CancellationToken.None);
        Pruefe.Wahr(status.Verfuegbar);
        Pruefe.Gleich(true, status.IstAdmin);
        Pruefe.Gleich(2, status.QuarantaeneAnzahl);
        Pruefe.Gleich("1.4.0", status.EngineVersion);
        Pruefe.Gleich(true, status.Defender?.Echtzeit);
        Pruefe.Gleich(1, status.Defender?.SignaturAlterTage);
        Pruefe.Gleich(new DateTime(2026, 12, 5, 8, 0, 0), status.LetzterKomplettScan);
        Pruefe.Folge([EngineModus.Status], engine.Auftraege.Select(a => a.Modus));
    }

    [Test]
    public async Task StatusNichtVerfuegbar()
    {
        var ordner = Berichte();
        var ohne = await new ScanDatenQuelle(ordner, null, null).StatusLadenAsync(CancellationToken.None);
        Pruefe.Falsch(ohne.Verfuegbar);
        Pruefe.Gleich("Die Engine ist nicht verfügbar.", ohne.Fehler);

        var kaputt = new FakeEngine { Fehler = new InvalidOperationException("powershell.exe fehlt") };
        var s = await new ScanDatenQuelle(ordner, kaputt.AusfuehrenAsync, null).StatusLadenAsync(CancellationToken.None);
        Pruefe.Falsch(s.Verfuegbar);
        Pruefe.Gleich("Die Engine ließ sich nicht abfragen: powershell.exe fehlt", s.Fehler);

        var stumm = new FakeEngine();
        s = await new ScanDatenQuelle(ordner, stumm.AusfuehrenAsync, null).StatusLadenAsync(CancellationToken.None);
        Pruefe.Falsch(s.Verfuegbar);
        Pruefe.Gleich("Die Engine hat keinen Status geliefert.", s.Fehler);

        var fehlerhaft = new FakeEngine { ExitCode = 1 };
        s = await new ScanDatenQuelle(ordner, fehlerhaft.AusfuehrenAsync, null).StatusLadenAsync(CancellationToken.None);
        Pruefe.Falsch(s.Verfuegbar);
        Pruefe.BeginntMit("Die Engine wurde mit einem Fehler beendet (Exitcode 1)", s.Fehler);
    }

    [Test]
    public async Task QuarantaeneUeberDieEngine()
    {
        var ordner = Berichte();
        var engine = new FakeEngine();
        engine.Zeilen.Add(QuarantaeneZeile);
        var q = await new ScanDatenQuelle(ordner, engine.AusfuehrenAsync, null).QuarantaeneLadenAsync(CancellationToken.None);
        Pruefe.Wahr(q.Verfuegbar);
        var e = q.Eintraege.Single();
        Pruefe.Gleich("q-20261206-0001", e.QuarantaeneId);
        Pruefe.Gleich("PERS-1a2b3c4d", e.FundId);
        Pruefe.Gleich("Updater", e.Titel);
        Pruefe.Gleich("Datei", e.Aktion);
        Pruefe.Gleich(@"C:\x\a.exe", e.Ort);
        Pruefe.Gleich(new DateTime(2026, 12, 6, 10, 0, 0), e.Zeitpunkt);
        Pruefe.Gleich(true, e.Wiederherstellbar);
        Pruefe.Folge([EngineModus.QuarantaeneListe], engine.Auftraege.Select(a => a.Modus));

        var leer = await new ScanDatenQuelle(ordner, new FakeEngine().AusfuehrenAsync, null).QuarantaeneLadenAsync(CancellationToken.None);
        Pruefe.Wahr(leer.Verfuegbar, "Eine leere Quarantäne ist kein Fehler.");
        Pruefe.Gleich(0, leer.Eintraege.Count);

        var fehlerhaft = await new ScanDatenQuelle(ordner, new FakeEngine { ExitCode = 1 }.AusfuehrenAsync, null).QuarantaeneLadenAsync(CancellationToken.None);
        Pruefe.Falsch(fehlerhaft.Verfuegbar);
        Pruefe.BeginntMit("Die Engine wurde mit einem Fehler beendet (Exitcode 1)", fehlerhaft.Fehler);

        var ausnahme = await new ScanDatenQuelle(ordner, new FakeEngine { Fehler = new IOException("weg") }.AusfuehrenAsync, null)
            .QuarantaeneLadenAsync(CancellationToken.None);
        Pruefe.Gleich("Die Engine ließ sich nicht abfragen: weg", ausnahme.Fehler);

        var ohne = await new ScanDatenQuelle(ordner, null, null).QuarantaeneLadenAsync(CancellationToken.None);
        Pruefe.Falsch(ohne.Verfuegbar);
        Pruefe.Gleich("Die Engine ist nicht verfügbar.", ohne.Fehler);
    }

    [Test]
    public async Task AbbruchWirdWeitergegeben()
    {
        var engine = new FakeEngine();
        engine.Zeilen.Add(StatusZeile);
        var quelle = new ScanDatenQuelle(Berichte(), engine.AusfuehrenAsync, null);
        await WirftAsync<OperationCanceledException>(() => quelle.StatusLadenAsync(new CancellationToken(true)));
        engine.Fehler = new OperationCanceledException();
        await WirftAsync<OperationCanceledException>(() => quelle.QuarantaeneLadenAsync(CancellationToken.None));
    }

    [Test(Kategorie = "ui")]
    public void EngineLaeuftAufDemUiThread()
    {
        var ordner = Berichte();
        Sta.Ausfuehren(async () =>
        {
            var uiThread = Environment.CurrentManagedThreadId;
            var engine = new FakeEngine();
            engine.Zeilen.Add(StatusZeile);
            var quelle = new ScanDatenQuelle(ordner, engine.AusfuehrenAsync, Dispatcher.CurrentDispatcher);
            var status = await Task.Run(() => quelle.StatusLadenAsync(CancellationToken.None));
            Pruefe.Wahr(status.Verfuegbar);
            Pruefe.Gleich(uiThread, engine.Thread);
        });
    }

    [Test]
    public async Task NurLesendeAuftraegeUndNichtsWirdGeschrieben()
    {
        var ordner = Berichte();
        var skript = _ordner.Schreiben("start.ps1", "Write-Output 1\n");
        File.WriteAllText(Path.Combine(ordner, "Bericht_20261206_100000.json"),
            TestDaten.BerichtJson(TestDaten.Fund("PERS-00000001", ort: skript)));
        Schreiben(ordner, "20261206_120000", TestDaten.BerichtJsonMit("KomplettScan", "2026-12-06T12:00:00", TestDaten.BibliothekFund("BIB-0000000a")));
        var engine = new FakeEngine();
        engine.Zeilen.Add(StatusZeile);
        engine.Zeilen.Add(QuarantaeneZeile);
        var vorher = Abbild(_ordner.Pfad);

        var k = new WerkzeugKatalog(new ScanDatenQuelle(ordner, engine.AusfuehrenAsync, null));
        foreach (var name in k.Definitionen.Select(d => d.Name))
        {
            var eingabe = name switch
            {
                WerkzeugKatalog.FundDetails => "{\"id\":\"PERS-00000001\"}",
                WerkzeugKatalog.DateiPruefen or WerkzeugKatalog.DateiAusschnitt => new JsonObject { ["pfad"] = skript }.ToJsonString(),
                _ => "{}",
            };
            var ergebnis = await k.AusfuehrenAsync(name, eingabe, CancellationToken.None);
            Pruefe.Falsch(ergebnis.IstFehler, name + ": " + ergebnis.Inhalt);
        }

        Pruefe.Folge(vorher, Abbild(_ordner.Pfad), "Keine Datei angelegt oder verändert.");
        Pruefe.Wahr(engine.Auftraege.Count > 0);
        Pruefe.Wahr(engine.Auftraege.All(a => a.Modus is EngineModus.Status or EngineModus.QuarantaeneListe),
            string.Join(", ", engine.Auftraege.Select(a => a.Modus)));
    }

    [Test]
    public async Task ZwischenspeicherJeFrage()
    {
        var test = new TestDatenQuelle { Bericht = TestDaten.Bericht(TestDaten.Fund("PERS-00000001")) };
        var z = new ZwischenspeicherQuelle(test);
        await z.BerichteLadenAsync(CancellationToken.None);
        await z.BerichteLadenAsync(CancellationToken.None);
        await z.StatusLadenAsync(CancellationToken.None);
        await z.StatusLadenAsync(CancellationToken.None);
        await z.QuarantaeneLadenAsync(CancellationToken.None);
        await z.QuarantaeneLadenAsync(CancellationToken.None);
        Pruefe.Gleich(1, test.BerichtAufrufe);
        Pruefe.Gleich(1, test.StatusAufrufe);
        Pruefe.Gleich(1, test.QuarantaeneAufrufe);

        z.Leeren();
        await z.BerichteLadenAsync(CancellationToken.None);
        await z.StatusLadenAsync(CancellationToken.None);
        await z.QuarantaeneLadenAsync(CancellationToken.None);
        Pruefe.Gleich(2, test.BerichtAufrufe);
        Pruefe.Gleich(2, test.StatusAufrufe);
        Pruefe.Gleich(2, test.QuarantaeneAufrufe);
    }

    [Test]
    public async Task FehlerWerdenNichtGemerkt()
    {
        var test = new TestDatenQuelle
        {
            Bericht = TestDaten.Bericht(TestDaten.Fund("PERS-00000001")),
            EinmalFehler = new IOException("kurz weg"),
        };
        var z = new ZwischenspeicherQuelle(test);
        await WirftAsync<IOException>(() => z.BerichteLadenAsync(CancellationToken.None));
        Pruefe.NichtNull((await z.BerichteLadenAsync(CancellationToken.None)).Scan);
        Pruefe.Gleich(2, test.BerichtAufrufe);
    }

    [Test]
    public async Task NeueFrageLeertDenZwischenspeicher()
    {
        var test = new TestDatenQuelle { Bericht = TestDaten.Bericht(TestDaten.Fund("PERS-00000001")) };
        var k = new WerkzeugKatalog(test);
        await k.AusfuehrenAsync(WerkzeugKatalog.ScanUebersicht, "{}", CancellationToken.None);
        await k.AusfuehrenAsync(WerkzeugKatalog.FundeAuflisten, "{}", CancellationToken.None);
        Pruefe.Gleich(1, test.BerichtAufrufe);
        Pruefe.Gleich(1, test.StatusAufrufe);

        test.Bericht = TestDaten.Bericht(TestDaten.Fund("PERS-00000001"), TestDaten.Fund("PERS-00000002"));
        k.NeueFrage();
        var daten = TestDaten.Daten((await k.AusfuehrenAsync(WerkzeugKatalog.FundeAuflisten, "{}", CancellationToken.None)).Inhalt);
        Pruefe.Gleich(2, daten["treffer"]!.GetValue<int>(), "Nach einer neuen Frage gelten die neuen Daten.");
        Pruefe.Gleich(2, test.BerichtAufrufe);
    }

    private static async Task<T> WirftAsync<T>(Func<Task> aktion)
        where T : Exception
    {
        try
        {
            await aktion();
        }
        catch (T ex)
        {
            return ex;
        }
        catch (Exception ex)
        {
            throw new PruefFehler($"Erwartet {typeof(T).Name}, geworfen wurde {ex.GetType().Name}: {ex.Message}");
        }
        throw new PruefFehler($"Erwartet {typeof(T).Name}, es wurde nichts geworfen.");
    }
}
