using Onidev.Shield.Core.Berichte;
using Onidev.Shield.Core.Einstellungen;
using Onidev.Shield.Core.Engine;
using Onidev.Shield.Core.Modelle;
using Onidev.Shield.Core.Tests.MiniTest;

namespace Onidev.Shield.Core.Tests;

public sealed class EinstellungenTests : IDisposable
{
    private readonly TestOrdner _ordner = new("Einstellungen");

    public void Dispose() => _ordner.Dispose();

    [Test]
    public void RoundtripErhaeltAlleWerte()
    {
        var speicher = new EinstellungenSpeicher(_ordner.Datei("einstellungen.json"));
        var original = new AppEinstellungen
        {
            ProjektOrdner = [@"C:\Projekte mit Leerzeichen", @"D:\Projekte\demo", @"D:\Ümläute\Ordner"],
            ScanTage = 14,
            ScanSchnell = true,
            ScanProjekteEinbeziehen = false,
        };
        speicher.Speichern(original);
        var geladen = speicher.Laden();
        Pruefe.Folge(original.ProjektOrdner, geladen.ProjektOrdner);
        Pruefe.Gleich(14, geladen.ScanTage);
        Pruefe.Gleich(true, geladen.ScanSchnell);
        Pruefe.Gleich(false, geladen.ScanProjekteEinbeziehen);
        Pruefe.Null(speicher.LadeHinweis);
        Pruefe.Falsch(File.Exists(_ordner.Datei("einstellungen.json.tmp")), "Temporäre Datei wurde ersetzt.");
    }

    [Test]
    public async Task RoundtripAsynchron()
    {
        var speicher = new EinstellungenSpeicher(_ordner.Datei("unter\\ordner\\einstellungen.json"));
        await speicher.SpeichernAsync(new AppEinstellungen { ScanTage = 200 });
        var geladen = await speicher.LadenAsync();
        Pruefe.Gleich(200, geladen.ScanTage);
    }

    [Test]
    public void FehlendeDateiLiefertStandardwerte()
    {
        var e = new EinstellungenSpeicher(_ordner.Datei("gibtsnicht.json")).Laden();
        Pruefe.Gleich(AppEinstellungen.TageStandard, e.ScanTage);
        Pruefe.Gleich(true, e.ScanProjekteEinbeziehen);
        Pruefe.Gleich(0, e.ProjektOrdner.Count);
    }

    [Test]
    public void DefekteDateiWirdGesichertUndZurueckgesetzt()
    {
        var datei = _ordner.Datei("einstellungen.json");
        File.WriteAllText(datei, "{ \"scanTage\": 50, kaputt");
        var speicher = new EinstellungenSpeicher(datei);
        var e = speicher.Laden();
        Pruefe.Gleich(AppEinstellungen.TageStandard, e.ScanTage);
        Pruefe.NichtNull(speicher.LadeHinweis);
        Pruefe.Wahr(File.Exists(datei + ".defekt"));
    }

    [Test]
    public void WerteWerdenNormalisiert()
    {
        var datei = _ordner.Datei("einstellungen.json");
        File.WriteAllText(datei, "{\"scanTage\": -5, \"projektOrdner\": [\"C:\\\\a\", \"c:\\\\A\", \" \", \"x|y\", null], \"unbekannt\": 1}");
        var e = new EinstellungenSpeicher(datei).Laden();
        Pruefe.Gleich(AppEinstellungen.TageMinimum, e.ScanTage);
        Pruefe.Folge([@"C:\a"], e.ProjektOrdner);
        File.WriteAllText(datei, "{\"scanTage\": 99999}");
        Pruefe.Gleich(AppEinstellungen.TageMaximum, new EinstellungenSpeicher(datei).Laden().ScanTage);
    }

    [Test]
    public void AlteDateiMitPartikelFeldernBleibtLesbar()
    {
        var datei = _ordner.Datei("einstellungen.json");
        File.WriteAllText(datei, "{\"version\": 1, \"partikelAktiv\": true, \"partikelAnzahl\": 120, \"scanTage\": 7, \"scanSchnell\": true}");
        var speicher = new EinstellungenSpeicher(datei);
        var e = speicher.Laden();
        Pruefe.Null(speicher.LadeHinweis);
        Pruefe.Gleich(7, e.ScanTage);
        Pruefe.Gleich(true, e.ScanSchnell);
        speicher.Speichern(e);
        Pruefe.Falsch(File.ReadAllText(datei).Contains("partikel", StringComparison.OrdinalIgnoreCase), "Beim Speichern entfernt.");
    }
}

public sealed class BerichtVerwaltungTests : IDisposable
{
    private readonly TestOrdner _ordner = new("Berichte");

    public void Dispose() => _ordner.Dispose();

    [Test]
    public void AuflistenGruppiertUndSortiert()
    {
        File.WriteAllText(_ordner.Datei("Bericht_20261206_013000.html"), "<html></html>");
        File.WriteAllText(_ordner.Datei("Bericht_20261206_013000.json"), "{\"funde\":[]}");
        File.WriteAllText(_ordner.Datei("Bericht_20261205_120000.json"), "{\"funde\":[]}");
        File.WriteAllText(_ordner.Datei("Bericht_kaputt.html"), "x");
        File.SetLastWriteTime(_ordner.Datei("Bericht_kaputt.html"), new DateTime(2025, 1, 1, 12, 0, 0));
        File.WriteAllText(_ordner.Datei("notiz.txt"), "x");
        File.WriteAllText(_ordner.Datei("Bericht_20261201_080000.txt"), "x");

        var liste = BerichtVerwaltung.Auflisten(_ordner.Pfad);
        Pruefe.Gleich(3, liste.Count);
        Pruefe.Gleich("Bericht_20261206_013000", liste[0].Name);
        Pruefe.Gleich(new DateTime(2026, 12, 6, 1, 30, 0), liste[0].Zeitpunkt);
        Pruefe.NichtNull(liste[0].HtmlPfad);
        Pruefe.NichtNull(liste[0].JsonPfad);
        Pruefe.Gleich("Bericht_20261205_120000", liste[1].Name);
        Pruefe.Null(liste[1].HtmlPfad);
        Pruefe.Gleich("Bericht_kaputt", liste[2].Name);
        Pruefe.Gleich(new DateTime(2025, 1, 1, 12, 0, 0), liste[2].Zeitpunkt);
    }

    [Test]
    public void AuflistenOhneOrdner()
    {
        Pruefe.Gleich(0, BerichtVerwaltung.Auflisten(_ordner.Datei("gibtsnicht")).Count);
    }

    [Test]
    public void LadenMitFundliste()
    {
        var b = BerichtVerwaltung.Parse(
            "{\"Demo\":true,\"Modus\":\"Scan\",\"Zeit\":\"2026-12-06T01:30:00\",\"Funde\":[{\"Id\":\"A\",\"Schwere\":\"Hoch\",\"Titel\":\"x\"},"
            + "{\"id\":\"B\",\"schwere\":\"Kritisch\",\"aktion\":{\"typ\":\"Datei\"}},42]}");
        Pruefe.Wahr(b.IstDemo);
        Pruefe.Gleich("Scan", b.Modus);
        Pruefe.Gleich(new DateTime(2026, 12, 6, 1, 30, 0), b.Zeit);
        Pruefe.Gleich(2, b.Funde.Count);
        Pruefe.Gleich(AktionTyp.Datei, b.Funde[1].AktionTyp);
        Pruefe.Gleich(1, b.Zaehlung.Kritisch);
    }

    [Test]
    public void LadenAlsArrayUndVerschachtelt()
    {
        Pruefe.Gleich(1, BerichtVerwaltung.Parse("[{\"id\":\"A\",\"schwere\":\"Info\",\"titel\":\"x\"}]").Funde.Count);
        Pruefe.Gleich(2, BerichtVerwaltung.Parse(
            "{\"kopf\":{\"v\":1},\"ergebnis\":{\"liste\":[{\"id\":\"A\",\"titel\":\"x\"},{\"id\":\"B\",\"schwere\":\"Hoch\"}]}}").Funde.Count);
    }

    [Test]
    public void UngueltigeBerichteMeldenVerstaendlich()
    {
        Pruefe.Wirft<InvalidDataException>(() => BerichtVerwaltung.Parse("kein json"));
        Pruefe.Wirft<InvalidDataException>(() => BerichtVerwaltung.Parse("{\"x\":1}"));
        Pruefe.Wirft<InvalidDataException>(() => BerichtVerwaltung.Parse("\"text\""));
        Pruefe.Wirft<InvalidDataException>(() => BerichtVerwaltung.Laden(_ordner.Datei("fehlt.json")));
    }

    [Test]
    public void ZeitstempelAusNamen()
    {
        Pruefe.Wahr(BerichtVerwaltung.TryZeitAusName("Bericht_20261206_013000", out var zeit));
        Pruefe.Gleich(new DateTime(2026, 12, 6, 1, 30, 0), zeit);
        Pruefe.Falsch(BerichtVerwaltung.TryZeitAusName("Bericht_2026", out _));
        Pruefe.Falsch(BerichtVerwaltung.TryZeitAusName("Report_20261206_013000", out _));
    }
}

public sealed class EngineLocatorTests : IDisposable
{
    private readonly TestOrdner _ordner = new("Locator");

    public void Dispose() => _ordner.Dispose();

    [Test]
    public void EchteEngineHatVorrang()
    {
        var app = Directory.CreateDirectory(_ordner.Datei("app")).FullName;
        Directory.CreateDirectory(Path.Combine(app, "engine"));
        Directory.CreateDirectory(Path.Combine(app, "tools"));
        File.WriteAllText(Path.Combine(app, "engine", "Waechter.ps1"), "# echt");
        File.WriteAllText(Path.Combine(app, "tools", "MockEngine.ps1"), "# mock");
        var f = EngineLocator.Finden(app, mockErlaubt: true);
        Pruefe.Wahr(f.Vorhanden);
        Pruefe.Falsch(f.IstMock);
        Pruefe.Gleich(Path.Combine(app, "engine", "Waechter.ps1"), f.SkriptPfad);
    }

    [Test]
    public void MockNurWennErlaubt()
    {
        var wurzel = _ordner.Pfad;
        Directory.CreateDirectory(Path.Combine(wurzel, "tools"));
        File.WriteAllText(Path.Combine(wurzel, "tools", "MockEngine.ps1"), "# mock");
        var app = Directory.CreateDirectory(Path.Combine(wurzel, "src", "App", "bin", "Debug")).FullName;

        var ohne = EngineLocator.Finden(app, mockErlaubt: false);
        Pruefe.Falsch(ohne.Vorhanden);
        Pruefe.Gleich(Path.Combine(app, "engine", "Waechter.ps1"), ohne.ErwarteterPfad);

        var mit = EngineLocator.Finden(app, mockErlaubt: true);
        Pruefe.Wahr(mit.Vorhanden);
        Pruefe.Wahr(mit.IstMock);
        Pruefe.Gleich(Path.Combine(wurzel, "tools", "MockEngine.ps1"), mit.SkriptPfad);
    }
}
