using System.Collections.Concurrent;
using System.Diagnostics;
using System.Text.Json;
using Onidev.Shield.Core.Berichte;
using Onidev.Shield.Core.Engine;
using Onidev.Shield.Core.Infrastruktur;
using Onidev.Shield.Core.Modelle;
using Onidev.Shield.Core.Tests.MiniTest;

namespace Onidev.Shield.Core.Tests;

public sealed class KomplettScanTests : IDisposable
{
    private readonly TestOrdner _ordner = new("KomplettScan");

    public void Dispose() => _ordner.Dispose();

    private string Pfad(string relativ) => Path.Join(_ordner.Pfad, relativ);

    private string Ordner(string relativ)
    {
        var pfad = Pfad(relativ);
        Directory.CreateDirectory(pfad);
        return pfad;
    }

    private static string Details(EngineErgebnis e) =>
        $"{e.Beschreibung} Exit={e.ExitCode} stderr=[{string.Join(" | ", e.FehlerAusgabe)}]";

    private static async Task<(EngineErgebnis Ergebnis, List<EngineEreignis> Ereignisse)> AusfuehrenAsync(
        EngineKonfiguration k, EngineAuftrag auftrag)
    {
        var queue = new ConcurrentQueue<EngineEreignis>();
        var ergebnis = await new EngineClient(k).AusfuehrenAsync(auftrag, queue.Enqueue);
        return (ergebnis, queue.ToList());
    }

    private static async Task<(EngineErgebnis Ergebnis, List<EngineEreignis> Ereignisse)> KomplettAsync(
        EngineKonfiguration k, IEnumerable<string> wurzeln, bool mitDefender)
    {
        var queue = new ConcurrentQueue<EngineEreignis>();
        var ergebnis = await new EngineClient(k).KomplettScanAsync(wurzeln, mitDefender, queue.Enqueue);
        return (ergebnis, queue.ToList());
    }

    private static List<string> Module(IEnumerable<EngineEreignis> ereignisse) =>
        ereignisse.OfType<ModulEreignis>().Select(m => $"{m.Name}:{m.Status}").ToList();

    [Test]
    public void StandardWurzelnInDerReihenfolgeDesProtokolls()
    {
        var profil = Ordner("Profil");
        var dokumente = Ordner("Dokumente");
        var lokal = Ordner("Lokal");
        var repos = Ordner(@"Profil\source\repos");
        var nuget = Ordner(@"Profil\.nuget\packages");
        var vs2022 = Ordner(@"Dokumente\Visual Studio 2022\Projects");
        var vs2019 = Ordner(@"Dokumente\Visual Studio 2019\Projects");
        Ordner(@"Dokumente\Visual Studio 2017");
        Ordner(@"Dokumente\Visual Studios\Projects");
        Ordner(@"Dokumente\Andere Projekte\Projects");
        var ext17 = Ordner(@"Lokal\Microsoft\VisualStudio\17.0_1a2b3c4d\Extensions");
        var ext16 = Ordner(@"Lokal\Microsoft\VisualStudio\16.0_5e6f7a8b\Extensions");
        Ordner(@"Lokal\Microsoft\VisualStudio\Packages");

        var geprueft = new List<string>();
        bool Netz(string p)
        {
            geprueft.Add(p);
            return false;
        }

        var w = KomplettScanWurzeln.Standard(profil, dokumente, lokal, Netz);
        Pruefe.Folge([repos, vs2019, vs2022, nuget, ext16, ext17], w);
        foreach (var x in w)
        {
            Pruefe.Wahr(geprueft.Contains(x), x);
        }
        Pruefe.Wahr(geprueft.Contains(dokumente));
        Pruefe.Wahr(geprueft.Contains(Path.Join(lokal, @"Microsoft\VisualStudio")));

        var vscode = Ordner(@"Profil\.vscode\extensions");
        Pruefe.Folge([repos, vs2019, vs2022, nuget, ext16, ext17, vscode],
            KomplettScanWurzeln.Standard(profil + "\\", dokumente + "\\", lokal, Netz));
    }

    [Test]
    public void NetzwerkOrdnerWerdenNieDurchsucht()
    {
        var profil = Ordner("Profil");
        var dokumente = Ordner("Dokumente");
        var lokal = Ordner("Lokal");
        var repos = Ordner(@"Profil\source\repos");
        var nuget = Ordner(@"Profil\.nuget\packages");
        var projects = Ordner(@"Dokumente\Visual Studio 2022\Projects");
        var extensions = Ordner(@"Lokal\Microsoft\VisualStudio\17.0_1a2b3c4d\Extensions");
        var vs = Path.Join(lokal, @"Microsoft\VisualStudio");
        var geprueft = new List<string>();

        var w = KomplettScanWurzeln.Standard(profil, dokumente, lokal, p =>
        {
            geprueft.Add(p);
            return p.StartsWith(dokumente, StringComparison.OrdinalIgnoreCase);
        });
        Pruefe.Folge([repos, nuget, extensions], w);
        Pruefe.Folge([dokumente], geprueft.Where(p => p.StartsWith(dokumente, StringComparison.OrdinalIgnoreCase)));

        geprueft.Clear();
        w = KomplettScanWurzeln.Standard(profil, dokumente, lokal, p =>
        {
            geprueft.Add(p);
            return p.StartsWith(vs, StringComparison.OrdinalIgnoreCase);
        });
        Pruefe.Folge([repos, projects, nuget], w);
        Pruefe.Folge([vs], geprueft.Where(p => p.StartsWith(vs, StringComparison.OrdinalIgnoreCase)));

        w = KomplettScanWurzeln.Standard(profil, dokumente, lokal, p => string.Equals(p, repos, StringComparison.OrdinalIgnoreCase));
        Pruefe.Folge([projects, nuget, extensions], w);
    }

    [Test]
    public void UnvollstaendigeBekannteOrdnerEntfallen()
    {
        var aufrufe = 0;
        bool Zaehlen(string pfad)
        {
            aufrufe++;
            return false;
        }

        Pruefe.Gleich(0, KomplettScanWurzeln.Standard(null, "", "   ", Zaehlen).Count);
        Pruefe.Gleich(0, KomplettScanWurzeln.Standard("Profil", "C:Dokumente", @"\Lokal", Zaehlen).Count);
        Pruefe.Gleich(0, aufrufe, "Ohne vollständigen Pfad wird nichts geprüft und nichts gelesen.");
        Pruefe.Wirft<ArgumentNullException>(() => KomplettScanWurzeln.Standard(null, null, null, null!));
    }

    [Test]
    public void EchteStandardWurzeln()
    {
        var w = KomplettScanWurzeln.Standard();
        Pruefe.Gleich(w.Count, w.Distinct(StringComparer.OrdinalIgnoreCase).Count(), "Keine doppelten Wurzeln.");
        foreach (var x in w)
        {
            Pruefe.Wahr(Path.IsPathFullyQualified(x), x);
            Pruefe.Wahr(Directory.Exists(x), x);
            Pruefe.Falsch(PfadPruefung.IstNetzwerkpfad(x), x);
            Pruefe.Null(EngineArgumente.PfadFehler(x), x);
        }
        Console.WriteLine($"          Standard-Wurzeln auf diesem Rechner: {w.Count}");
    }

    [Test(Kategorie = "e2e")]
    public async Task KomplettScanMitProjektenBibliothekenUndDefender()
    {
        using var daten = new TestOrdner("KomplettScan Daten");
        var repos = Pfad(@"Profil\source\repos");
        var nuget = Pfad(@"Profil\.nuget\packages");
        var vscode = Pfad(@"Profil\.vscode\extensions");
        var (e, ereignisse) = await KomplettAsync(MockEngine.Konfiguration(daten.Pfad), [repos, nuget, vscode], mitDefender: true);

        Pruefe.Wahr(e.Erfolgreich, Details(e));
        Pruefe.Gleich(EngineModus.KomplettScan, e.Modus);
        Pruefe.Gleich(0, e.AnzahlDefekteZeilen);
        var start = Pruefe.NichtNull(e.Start);
        Pruefe.Gleich("KomplettScan", start.Modus);
        Pruefe.Folge(["Projekte", "Bibliotheken"], start.Module!);
        using (var json = JsonDocument.Parse(start.Zeile[EreignisParser.Praefix.Length..]))
        {
            var mock = json.RootElement.GetProperty("mock");
            Pruefe.Wahr(mock.GetProperty("mitDefender").GetBoolean());
            Pruefe.Falsch(mock.GetProperty("ohneProjekte").GetBoolean());
            Pruefe.Folge([repos, nuget, vscode], mock.GetProperty("projektPfade").EnumerateArray().Select(x => x.GetString()));
        }
        Pruefe.Folge(["Projekte:Laeuft", "Projekte:Fertig", "Bibliotheken:Laeuft", "Bibliotheken:Fertig"], Module(ereignisse));

        var funde = ereignisse.OfType<FundEreignis>().Select(f => f.Fund!).ToList();
        var ende = Pruefe.NichtNull(e.Ende);
        Pruefe.Gleich(10, funde.Count);
        Pruefe.Gleich(ende.AnzahlFunde, funde.Count);
        Pruefe.Gleich(5, funde.Count(f => f.Id.StartsWith("PROJ-", StringComparison.Ordinal)));
        var bib = funde.Where(f => f.Id.StartsWith("BIB-", StringComparison.Ordinal)).ToList();
        Pruefe.Gleich(5, bib.Count);
        foreach (var f in bib)
        {
            Pruefe.Gleich("Bibliotheken", f.Modul);
            Pruefe.Wahr(f.HatSha256, f.ToString());
            Pruefe.NichtNull(f.Signatur, f.ToString());
            Pruefe.NichtNull(f.Dateityp, f.ToString());
        }
        var microsoft = bib.Single(f => f.Signatur == SignaturStatus.Gueltig);
        Pruefe.Gleich("Microsoft Corporation", microsoft.Signierer);
        Pruefe.Wahr(microsoft.IstBekannt);
        Pruefe.Wahr(bib.Any(f => f.Signatur == SignaturStatus.Ungueltig && f.Ort!.StartsWith(vscode, StringComparison.Ordinal)));
        Pruefe.Wahr(bib.Any(f => f.Kategorie == "NuGet-Paket" && f.Ort!.StartsWith(nuget, StringComparison.Ordinal)));
        var defender = bib.Single(f => f.Kategorie == "Defender-Treffer");
        Pruefe.Gleich(Schweregrad.Kritisch, defender.Schwere);
        Pruefe.Gleich("Virus:DOS/EICAR_Test_File", defender.Name);
        Pruefe.Gleich(SignaturStatus.Fehlt, defender.Signatur);
        Pruefe.Wahr(ereignisse.OfType<FortschrittEreignis>().Any(p => p.Text?.StartsWith("Windows Defender prüft", StringComparison.Ordinal) == true));
        Pruefe.Gleich(5, ereignisse.OfType<ModulEreignis>().Single(m => m.Name == "Bibliotheken" && m.Status == ModulStatus.Fertig).Anzahl);

        var abgleich = await FundAbgleich.NachEndeAsync(funde, ende);
        Pruefe.Wahr(abgleich.AusBericht, abgleich.Fehler);
        Pruefe.Gleich(0, abgleich.NurImStrom.Count);
        Pruefe.Gleich(0, abgleich.SchwereGeaendert);
        Pruefe.Folge(funde.Select(f => f.Id).Order(StringComparer.Ordinal), abgleich.Funde.Select(f => f.Id).Order(StringComparer.Ordinal));
        var bericht = BerichtVerwaltung.Laden(Pruefe.NichtNull(ende.BerichtJson));
        Pruefe.Gleich("KomplettScan", bericht.Modus);
        Pruefe.Wahr(bericht.IstDemo);
        Pruefe.Wahr(bericht.Funde.Where(f => f.Id.StartsWith("BIB-", StringComparison.Ordinal)).All(f => f.HatSha256 && f.Signatur is not null));
    }

    [Test(Kategorie = "e2e", ZeitlimitMs = 120_000)]
    public async Task NurBibliothekenOhneDefenderDannStatusUndScanOhneProjekte()
    {
        using var daten = new TestOrdner("KomplettScan Status");
        var basis = MockEngine.Konfiguration(daten.Pfad);
        var k = basis with { Umgebung = new Dictionary<string, string>(basis.Umgebung!) { ["AF_MOCK_DEFENDER"] = "aus" } };
        var nuget = Pfad(@"Profil\.nuget\packages");

        var (e, ereignisse) = await KomplettAsync(k, [nuget], mitDefender: true);
        Pruefe.Wahr(e.Erfolgreich, Details(e));
        Pruefe.Folge(["Projekte:Fertig", "Bibliotheken:Laeuft", "Bibliotheken:Fertig"], Module(ereignisse));
        Pruefe.Gleich(0, ereignisse.OfType<ModulEreignis>().First().Anzahl);
        var fund = ereignisse.OfType<FundEreignis>().Select(f => f.Fund!).Single();
        Pruefe.Gleich("NuGet-Paket", fund.Kategorie);
        Pruefe.Gleich(Schweregrad.Mittel, fund.Schwere);
        Pruefe.Wahr(
            ereignisse.OfType<LogEreignis>().Any(l => l.Stufe == LogStufe.Warnung && l.Text?.Contains("Defender", StringComparison.Ordinal) == true),
            "Defender nicht verfügbar: Warnung statt Treffer.");
        Pruefe.Gleich(1, Pruefe.NichtNull(e.Ende).AnzahlFunde);

        var (s1, s1Ereignisse) = await AusfuehrenAsync(k, EngineAuftrag.Status());
        Pruefe.Wahr(s1.Erfolgreich, Details(s1));
        var status1 = s1Ereignisse.OfType<StatusEreignis>().Single();
        Pruefe.NichtNull(status1.LetzterKomplettScan);
        Pruefe.Gleich(1, Pruefe.NichtNull(status1.LetzterKomplettScanFunde).Summe);
        Pruefe.Null(status1.LetzterScan, "Ein KomplettScan ist kein Scan.");

        var (scan, scanEreignisse) = await AusfuehrenAsync(k, EngineAuftrag.ScanOhneProjekte(7));
        Pruefe.Wahr(scan.Erfolgreich, Details(scan));
        var start = Pruefe.NichtNull(scan.Start);
        Pruefe.Folge(["Persistenz", "System"], start.Module!);
        using (var json = JsonDocument.Parse(start.Zeile[EreignisParser.Praefix.Length..]))
        {
            var mock = json.RootElement.GetProperty("mock");
            Pruefe.Wahr(mock.GetProperty("ohneProjekte").GetBoolean());
            Pruefe.Gleich(0, mock.GetProperty("projektPfade").GetArrayLength());
        }
        Pruefe.Falsch(Module(scanEreignisse).Any(m => m.StartsWith("Projekte:", StringComparison.Ordinal)));
        var scanFunde = scanEreignisse.OfType<FundEreignis>().Select(f => f.Fund!).ToList();
        Pruefe.Gleich(10, scanFunde.Count);
        Pruefe.Falsch(scanFunde.Any(f => f.Id.StartsWith("PROJ-", StringComparison.Ordinal)));
        Pruefe.Wahr(scanEreignisse.OfType<LogEreignis>().Any(l => l.Text?.Contains("-OhneProjekte", StringComparison.Ordinal) == true));

        var (s2, s2Ereignisse) = await AusfuehrenAsync(k, EngineAuftrag.Status());
        Pruefe.Wahr(s2.Erfolgreich, Details(s2));
        var status2 = s2Ereignisse.OfType<StatusEreignis>().Single();
        Pruefe.NichtNull(status2.LetzterScan);
        Pruefe.Gleich(10, Pruefe.NichtNull(status2.LetzterScanFunde).Summe);
        Pruefe.Gleich(1, Pruefe.NichtNull(status2.LetzterKomplettScanFunde).Summe);
    }

    [Test(Kategorie = "e2e")]
    public async Task MockEngineLehntFalscheKombinationenAb()
    {
        using var daten = new TestOrdner("KomplettScan Exit2");
        var k = MockEngine.Konfiguration(daten.Pfad);
        var repos = Pfad(@"Profil\source\repos");
        (EngineAuftrag Auftrag, string Zusatz, string Meldung)[] faelle =
        [
            (EngineAuftrag.Status(), "-MitDefender", "-MitDefender gibt es nur im Modus KomplettScan."),
            (EngineAuftrag.KomplettScan([repos]), "-OhneProjekte", "-OhneProjekte gibt es nur im Modus Scan."),
            (EngineAuftrag.Scan(null, false, [repos]), "-OhneProjekte", "-OhneProjekte und -ProjektPfade schließen sich aus."),
        ];
        foreach (var (auftrag, zusatz, meldung) in faelle)
        {
            var psi = EngineArgumente.StartInfoErzeugen(k, auftrag);
            psi.ArgumentList.Add(zusatz);
            using var p = Process.Start(psi) ?? throw new PruefFehler("powershell.exe wurde nicht gestartet.");
            var fehlerLesen = p.StandardError.ReadToEndAsync();
            var ausLesen = p.StandardOutput.ReadToEndAsync();
            await p.WaitForExitAsync().WaitAsync(TimeSpan.FromSeconds(60));
            var fehler = await fehlerLesen;
            var aus = await ausLesen;
            Pruefe.Gleich(2, p.ExitCode, $"{auftrag.Modus} {zusatz}: {fehler}");
            Pruefe.Enthaelt(meldung, fehler);
            Pruefe.Falsch(aus.Contains("\"typ\":\"start\"", StringComparison.Ordinal), "Bei Exitcode 2 beginnt kein Lauf.");
        }

        Pruefe.Enthaelt("KomplettScan", (await AusfuehrenAsync(k, EngineAuftrag.Status() with { MitDefender = true })).Ergebnis.StartFehler);
        Pruefe.NichtNull((await AusfuehrenAsync(k, EngineAuftrag.KomplettScan([repos]) with { OhneProjekte = true })).Ergebnis.StartFehler);
    }
}
