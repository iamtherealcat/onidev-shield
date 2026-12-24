using Onidev.Shield.Core.Engine;
using Onidev.Shield.Core.Tests.MiniTest;

namespace Onidev.Shield.Core.Tests;

public sealed class EngineArgumenteTests
{
    private const string Skript = @"C:\Program Files\ONIDEV\Shield\engine\Waechter.ps1";
    private const string Daten = @"C:\Users\Test User\AppData\Local\ONIDEV\Shield";

    [Test]
    public void GrundaufrufNachProtokoll()
    {
        var args = EngineArgumente.Erzeugen(Skript, Daten, EngineAuftrag.Status());
        Pruefe.Folge(
            ["-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-File", Skript,
             "-Ausgabe", "JsonStream", "-DatenOrdner", Daten, "-Modus", "Status"],
            args);
    }

    [Test]
    public void ScanMitAllenOptionen()
    {
        var args = EngineArgumente.Erzeugen(Skript, Daten, EngineAuftrag.Scan(14, schnell: true, [@"C:\Projekte", @"D:\Spiele\demo"]));
        Pruefe.Folge(
            ["-Modus", "Scan", "-ProjektPfade", @"C:\Projekte|D:\Spiele\demo", "-Tage", "14", "-Schnell"],
            args.Skip(10));
    }

    [Test]
    public void ScanOhneOptionenHatKeineZusatzargumente()
    {
        var args = EngineArgumente.Erzeugen(Skript, Daten, EngineAuftrag.Scan());
        Pruefe.Gleich("Scan", args[^1]);
    }

    [Test]
    public void ListenMitTrennstrichUndOhneDuplikate()
    {
        Pruefe.Gleich("a|b|c", EngineArgumente.ListeVerbinden(["a", " b ", "", null, "A", "c"]));
        Pruefe.Gleich(string.Empty, EngineArgumente.ListeVerbinden([]));
        Pruefe.Wirft<ArgumentException>(() => EngineArgumente.ListeVerbinden(["gut", "bö|se"]));
    }

    [Test]
    public void AbschliessenderBackslashWirdEntfernt()
    {
        Pruefe.Gleich(@"C:\Pfad mit Leerzeichen", EngineArgumente.PfadNormalisieren(@"C:\Pfad mit Leerzeichen\"));
        Pruefe.Gleich(@"C:\Pfad", EngineArgumente.PfadNormalisieren("  \"C:\\Pfad\\\"  "));
        Pruefe.Gleich(@"E:\", EngineArgumente.PfadNormalisieren(@"E:\"));
        Pruefe.Gleich(@"E:\", EngineArgumente.PfadNormalisieren("E:"));
        Pruefe.Gleich(@"\\server\freigabe\ordner", EngineArgumente.PfadNormalisieren(@"\\server\freigabe\ordner\"));
    }

    [Test]
    public void NurAsciiLeerraumUndAnfuehrungszeichenFallenWeg()
    {
        Pruefe.Gleich(@"C:\x", EngineArgumente.PfadNormalisieren("\t\r\n\v\f \"C:\\x\" \n"));
        foreach (var rand in new[] { "\u00A0", "\u2007", "\u202F", "\u3000", "\u0085", "'", "\u2019" })
        {
            Pruefe.Gleich(@"C:\x\proj" + rand, EngineArgumente.PfadNormalisieren(@"C:\x\proj" + rand + " "), IdPruefung.Anzeigen(rand, 10));
            Pruefe.Gleich(@"C:\a|C:\x\proj" + rand, EngineArgumente.ListeVerbinden([@"C:\a", @"C:\x\proj" + rand]));
        }
        Pruefe.Gleich("a|b", EngineArgumente.ListeVerbinden(["\ta\r\n", " \"b\" "]));

        Pruefe.Gleich(0, IdPruefung.Ungueltige([" PERS-1\t", "\"ENG-2\""], quarantaeneIds: false).Count);
        Pruefe.Folge(["PERS-1\u00A0"], IdPruefung.Ungueltige(["PERS-1\u00A0"], quarantaeneIds: false));
        Pruefe.Wirft<UngueltigeIdException>(() => EngineArgumente.Erzeugen(Skript, Daten, EngineAuftrag.Vorschau(["PERS-1\u3000"])));

        var einstellungen = new Einstellungen.AppEinstellungen { ProjektOrdner = [" C:\\x ", "C:\\x\\proj\u00A0", "C:\\X"] }.Normalisieren();
        Pruefe.Folge([@"C:\x", "C:\\x\\proj\u00A0"], einstellungen.ProjektOrdner);
    }

    [Test]
    public void ProzentZeichenMeldetDieOrdnerauswahl()
    {
        foreach (var pfad in new[] { @"C:\x\%USERPROFILE%", @"C:\100%\proj", "%TEMP%" })
        {
            Pruefe.Enthaelt("%-Zeichen", EngineArgumente.PfadFehler(pfad), pfad);
            Pruefe.Enthaelt("%-Zeichen", EngineArgumente.PfadeAuswaehlen([pfad], nurVorhandene: false).Verworfen.Single().Grund);
        }
        Pruefe.Null(EngineArgumente.PfadFehler(@"C:\x\proj"));

        var args = EngineArgumente.Erzeugen(Skript, Daten, EngineAuftrag.ProjektScan([@"C:\x\%USERPROFILE%", @"C:\a"]));
        Pruefe.Gleich(@"C:\x\%USERPROFILE%|C:\a", args[args.ToList().IndexOf("-ProjektPfade") + 1]);
        var vorschau = EngineArgumente.Erzeugen(Skript, Daten, EngineAuftrag.Vorschau(["PERS-1"], @"C:\d%x%\Berichte\b.json"));
        Pruefe.Gleich(@"C:\d%x%\Berichte\b.json", vorschau[^1]);
    }

    [Test]
    public void PfadlisteMitLeerzeichenUndWurzelBleibtEinArgument()
    {
        var auftrag = EngineAuftrag.ProjektScan([@"C:\Pfad mit Leerzeichen\", @"E:\", @"C:\Pfad mit Leerzeichen"]);
        var psi = EngineArgumente.StartInfoErzeugen(new EngineKonfiguration("powershell.exe", Skript, Daten + "\\"), auftrag);
        var liste = psi.ArgumentList.ToList();
        var i = liste.IndexOf("-ProjektPfade");
        Pruefe.Wahr(i > 0);
        Pruefe.Gleich(@"C:\Pfad mit Leerzeichen|E:\", liste[i + 1]);
        Pruefe.Gleich(Daten, liste[liste.IndexOf("-DatenOrdner") + 1]);
        Pruefe.Falsch(psi.UseShellExecute);
        Pruefe.Wahr(psi.CreateNoWindow);
        Pruefe.Wahr(psi.RedirectStandardOutput && psi.RedirectStandardError);
        Pruefe.Gleich(string.Empty, psi.Arguments, "Argumente laufen ausschließlich über ArgumentList.");
    }

    [Test]
    public void VorschauQuarantaeneWiederherstellen()
    {
        var v = EngineArgumente.Erzeugen(Skript, Daten, EngineAuftrag.Vorschau(["PERS-1", "PROJ-2"], @"C:\B\Bericht_1.json"));
        Pruefe.Folge(["-Modus", "Vorschau", "-Ids", "PERS-1|PROJ-2", "-BerichtPfad", @"C:\B\Bericht_1.json"], v.Skip(10));

        var q = EngineArgumente.Erzeugen(Skript, Daten, EngineAuftrag.Quarantaene(["PERS-1"]));
        Pruefe.Folge(["-Modus", "Quarantaene", "-Ids", "PERS-1", "-Bestaetigt"], q.Skip(10));

        var w = EngineArgumente.Erzeugen(Skript, Daten, EngineAuftrag.Wiederherstellen(["q-20261206-0001", "q-20261206-0002"]));
        Pruefe.Folge(["-Modus", "Wiederherstellen", "-Ids", "q-20261206-0001|q-20261206-0002", "-Bestaetigt"], w.Skip(10));

        var l = EngineArgumente.Erzeugen(Skript, Daten, EngineAuftrag.QuarantaeneListe());
        Pruefe.Gleich("QuarantaeneListe", l[^1]);
    }

    [Test]
    public void UngueltigeAuftraegeWerdenAbgelehnt()
    {
        Pruefe.Wirft<InvalidOperationException>(() => EngineArgumente.Erzeugen(Skript, Daten,
            new EngineAuftrag { Modus = Modelle.EngineModus.Quarantaene, Ids = ["PERS-1"], Bestaetigt = false }));
        Pruefe.Wirft<InvalidOperationException>(() => EngineArgumente.Erzeugen(Skript, Daten,
            new EngineAuftrag { Modus = Modelle.EngineModus.Wiederherstellen, Ids = ["q-1"] }));
        Pruefe.Wirft<ArgumentException>(() => EngineArgumente.Erzeugen(Skript, Daten, EngineAuftrag.Vorschau([])));
        Pruefe.Wirft<ArgumentException>(() => EngineArgumente.Erzeugen(Skript, Daten, EngineAuftrag.ProjektScan([" "])));
        Pruefe.Wirft<ArgumentOutOfRangeException>(() => EngineArgumente.Erzeugen(Skript, Daten, EngineAuftrag.Scan(0)));
        Pruefe.Wirft<ArgumentException>(() => EngineArgumente.Erzeugen(Skript, Daten, EngineAuftrag.Vorschau(["a|b"])));
    }

    [Test]
    public void ScanOhneProjekte()
    {
        var args = EngineArgumente.Erzeugen(Skript, Daten, EngineAuftrag.ScanOhneProjekte(7, schnell: true));
        Pruefe.Folge(["-Modus", "Scan", "-OhneProjekte", "-Tage", "7", "-Schnell"], args.Skip(10));

        var beides = EngineAuftrag.ScanOhneProjekte() with { ProjektPfade = [@"C:\Projekte"] };
        Pruefe.Enthaelt("schließen sich aus", Pruefe.Wirft<ArgumentException>(() => EngineArgumente.Erzeugen(Skript, Daten, beides)).Message);
        var leer = EngineAuftrag.ScanOhneProjekte() with { ProjektPfade = [" ", ""] };
        Pruefe.Folge(["-Modus", "Scan", "-OhneProjekte"], EngineArgumente.Erzeugen(Skript, Daten, leer).Skip(10));

        var falscherModus = EngineAuftrag.ProjektScan([@"C:\Projekte"]) with { OhneProjekte = true };
        Pruefe.Enthaelt("nur im Modus Scan", Pruefe.Wirft<ArgumentException>(() => EngineArgumente.Erzeugen(Skript, Daten, falscherModus)).Message);
    }

    [Test]
    public void KomplettScanMitWurzelnUndDefender()
    {
        var args = EngineArgumente.Erzeugen(Skript, Daten,
            EngineAuftrag.KomplettScan([@"C:\Users\Test\source\repos\", @"C:\Users\Test\.nuget\packages", @"c:\users\test\SOURCE\repos"], mitDefender: true));
        Pruefe.Folge(["-Modus", "KomplettScan", "-ProjektPfade", @"C:\Users\Test\source\repos|C:\Users\Test\.nuget\packages", "-MitDefender"],
            args.Skip(10));

        var ohne = EngineArgumente.Erzeugen(Skript, Daten, EngineAuftrag.KomplettScan([@"E:\"]));
        Pruefe.Folge(["-Modus", "KomplettScan", "-ProjektPfade", @"E:\"], ohne.Skip(10));

        Pruefe.Enthaelt("mindestens einen Ordner",
            Pruefe.Wirft<ArgumentException>(() => EngineArgumente.Erzeugen(Skript, Daten, EngineAuftrag.KomplettScan([" "]))).Message);
        var scan = EngineAuftrag.Scan() with { MitDefender = true };
        Pruefe.Enthaelt("nur im Modus KomplettScan", Pruefe.Wirft<ArgumentException>(() => EngineArgumente.Erzeugen(Skript, Daten, scan)).Message);
    }

    [Test]
    public void PfadeMuessenVollstaendigUndLokalSein()
    {
        foreach (var pfad in new[] { @"relativ\ordner", @"\ohne\laufwerk", "C:ohne-backslash", "-Bestaetigt" })
        {
            var ex = Pruefe.Wirft<ArgumentException>(() => EngineArgumente.Erzeugen(Skript, Daten, EngineAuftrag.ProjektScan([pfad])), pfad);
            Pruefe.Enthaelt("vollständig", ex.Message, pfad);
            Pruefe.NichtNull(EngineArgumente.PfadFehler(pfad), pfad);
        }
        Pruefe.Wirft<ArgumentException>(() => EngineArgumente.Erzeugen(Skript, Daten, EngineAuftrag.KomplettScan(["C:\\a\nb"])));

        foreach (var netz in new[] { @"\\server\freigabe", "//server/freigabe", @"\\?\UNC\server\freigabe", @"\\localhost\c$", "file://server/x" })
        {
            var ex = Pruefe.Wirft<ArgumentException>(() => EngineArgumente.Erzeugen(Skript, Daten, EngineAuftrag.KomplettScan([@"C:\Projekte", netz])), netz);
            Pruefe.Enthaelt("Netzwerkpfade werden nicht verwendet", ex.Message, netz);
            Pruefe.Enthaelt("Netzwerkpfade werden nicht verwendet", EngineArgumente.PfadFehler(netz), netz);
        }
        Pruefe.Wirft<ArgumentException>(() => EngineArgumente.Erzeugen(Skript, Daten, EngineAuftrag.Scan(projektPfade: [@"\\server\x"])));
        Pruefe.Enthaelt("Bericht", Pruefe.Wirft<ArgumentException>(() =>
            EngineArgumente.Erzeugen(Skript, Daten, EngineAuftrag.Vorschau(["PERS-1"], @"\\server\Berichte\Bericht_1.json"))).Message);
        Pruefe.Wirft<ArgumentException>(() => EngineArgumente.Erzeugen(Skript, Daten, EngineAuftrag.Vorschau(["PERS-1"], @"Berichte\Bericht_1.json")));

        Pruefe.Enthaelt("Engine liegt im Netzwerk",
            Pruefe.Wirft<ArgumentException>(() => EngineArgumente.Erzeugen(@"\\server\app\engine\Waechter.ps1", Daten, EngineAuftrag.Status())).Message);
        Pruefe.Enthaelt("Datenordner liegt im Netzwerk",
            Pruefe.Wirft<ArgumentException>(() => EngineArgumente.Erzeugen(Skript, @"\\server\daten", EngineAuftrag.Status())).Message);

        Pruefe.Null(EngineArgumente.PfadFehler(null));
        Pruefe.Null(EngineArgumente.PfadFehler("  "));
        Pruefe.Null(EngineArgumente.PfadFehler(@"C:\Projekte\demo"));
    }

    [Test]
    public async Task StartfehlerStattNetzwerkzugriff()
    {
        var ergebnis = await new EngineClient(new EngineKonfiguration(@"C:\gibt-es-nicht\powershell.exe", Skript, Daten))
            .KomplettScanAsync([@"\\server\freigabe\repos"], mitDefender: false, _ => { });
        Pruefe.Enthaelt("Netzwerkpfade werden nicht verwendet", ergebnis.StartFehler);
        Pruefe.Null(ergebnis.ProzessId);
        Pruefe.Falsch(ergebnis.Erfolgreich);
    }

    [Test]
    public void UmgebungsvariablenWerdenGesetzt()
    {
        var k = new EngineKonfiguration("powershell.exe", Skript, Daten)
        {
            Umgebung = new Dictionary<string, string> { ["AF_MOCK_TEMPO"] = "0" },
        };
        var psi = EngineArgumente.StartInfoErzeugen(k, EngineAuftrag.Status());
        Pruefe.Gleich("0", psi.Environment["AF_MOCK_TEMPO"]);
    }
}
