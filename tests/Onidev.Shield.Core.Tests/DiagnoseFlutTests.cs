using Onidev.Shield.Core.Engine;
using Onidev.Shield.Core.Modelle;
using Onidev.Shield.Core.Tests.MiniTest;

namespace Onidev.Shield.Core.Tests;

public sealed class DiagnoseFlutTests
{
    [Test]
    public void FlutBestehtAusEreignissenMitPraefix()
    {
        var zeilen = DiagnoseFlut.Zeilen().ToList();
        Pruefe.Wahr(zeilen.All(z => z.StartsWith(EreignisParser.Praefix, StringComparison.Ordinal)), "Jede Zeile beginnt mit dem Praefix.");

        var ereignisse = zeilen.Select(EreignisParser.Parse).ToList();
        Pruefe.Gleich(0, ereignisse.Count(e => e is TextAusgabe or DefekteZeile or UnbekanntesEreignis), "Nur gültige Ereignisse.");
        Pruefe.IstTyp<StartEreignis>(ereignisse[0]);
        var ende = Pruefe.IstTyp<EndeEreignis>(ereignisse[^1]);
        Pruefe.Gleich(1, ereignisse.Count(e => e is EndeEreignis));
        Pruefe.Gleich(DiagnoseFlut.Funde, ende.AnzahlFunde);
        Pruefe.Gleich(DiagnoseFlut.Logzeilen, ereignisse.Count(e => e is LogEreignis));

        var funde = ereignisse.OfType<FundEreignis>().Select(f => Pruefe.NichtNull(f.Fund)).ToList();
        Pruefe.Gleich(DiagnoseFlut.Funde, funde.Count);
        Pruefe.Gleich(DiagnoseFlut.Funde, funde.Select(f => f.Id).Distinct(StringComparer.Ordinal).Count(), "Jede Id nur einmal (sonst fasst die Fundliste zusammen).");
        Pruefe.Wahr(funde.All(f => f.Titel?.StartsWith("DIAGNOSE", StringComparison.Ordinal) == true), "Als Diagnose gekennzeichnet.");

        var module = ereignisse.OfType<ModulEreignis>().Where(m => m.Status == ModulStatus.Fertig).ToList();
        Pruefe.Folge(DiagnoseFlut.Module, module.Select(m => m.Name ?? string.Empty));
        Pruefe.Gleich(DiagnoseFlut.Funde, module.Sum(m => m.Anzahl ?? 0), "Die Modul-Anzahlen ergeben alle Funde.");
    }

    [Test]
    public void EinspeisungMitPraefixIstGueltig()
    {
        var (ergebnis, funde) = Einspeisen(DiagnoseFlut.Zeilen(300, 1200));
        Pruefe.Wahr(ergebnis.Erfolgreich, ergebnis.Beschreibung);
        Pruefe.Wahr(ergebnis.Vollstaendigkeit.IstVollstaendig);
        Pruefe.Gleich(300, funde);
        Pruefe.Null(DiagnoseFlut.Ungueltig(ergebnis, funde, 300));
    }

    [Test]
    public void EinspeisungOhnePraefixIstUngueltig()
    {
        var (ergebnis, funde) = Einspeisen(DiagnoseFlut.Zeilen(300, 1200).Select(z => z[EreignisParser.Praefix.Length..]));
        Pruefe.Gleich(0, funde);
        Pruefe.Null(ergebnis.Ende);
        var grund = DiagnoseFlut.Ungueltig(ergebnis, funde, 300);
        Pruefe.Enthaelt("nicht vollständig angekommen", grund);
        Pruefe.Enthaelt("Die Fundliste hat 0 statt 300 Einträge.", grund);
    }

    [Test]
    public void UngueltigNenntJedenGrund()
    {
        var gut = new EngineErgebnis { ExitCode = 0, Ende = new EndeEreignis { AnzahlFunde = DiagnoseFlut.Funde } };
        Pruefe.Null(DiagnoseFlut.Ungueltig(gut, DiagnoseFlut.Funde));
        Pruefe.Enthaelt("Die Fundliste hat 4999 statt 5000 Einträge.", DiagnoseFlut.Ungueltig(gut, 4999));
        Pruefe.Enthaelt("kein Ergebnis", DiagnoseFlut.Ungueltig(null, DiagnoseFlut.Funde));
        Pruefe.Enthaelt("2 Zeilen waren defekt.",
            DiagnoseFlut.Ungueltig(new EngineErgebnis { ExitCode = 0, Ende = gut.Ende, AnzahlDefekteZeilen = 2 }, DiagnoseFlut.Funde));
        Pruefe.Enthaelt("nennt 10 statt 5000 Funde",
            DiagnoseFlut.Ungueltig(new EngineErgebnis { ExitCode = 0, Ende = new EndeEreignis { AnzahlFunde = 10 } }, DiagnoseFlut.Funde));
        Pruefe.Enthaelt("nicht vollständig angekommen",
            DiagnoseFlut.Ungueltig(new EngineErgebnis { ExitCode = 1, Ende = gut.Ende }, DiagnoseFlut.Funde));
        Pruefe.Wirft<ArgumentOutOfRangeException>(() => DiagnoseFlut.Zeilen(0));
        Pruefe.Wirft<ArgumentOutOfRangeException>(() => DiagnoseFlut.Zeilen(10, -1));
    }

    private static (EngineErgebnis Ergebnis, int Funde) Einspeisen(IEnumerable<string> zeilen)
    {
        StartEreignis? start = null;
        EndeEreignis? ende = null;
        int anzahl = 0, defekt = 0, funde = 0;
        var module = new ScanVollstaendigkeit.Erfassung();
        foreach (var zeile in zeilen)
        {
            var e = EreignisParser.Parse(zeile);
            anzahl++;
            switch (e)
            {
                case StartEreignis s: start ??= s; break;
                case EndeEreignis en: ende = en; break;
                case DefekteZeile: defekt++; break;
                case FundEreignis: funde++; break;
            }
            if (ende is null)
            {
                module.Aufnehmen(e);
            }
        }
        return (new EngineErgebnis
        {
            Modus = EngineModus.Scan, ExitCode = 0, Start = start, Ende = ende, AnzahlEreignisse = anzahl, AnzahlDefekteZeilen = defekt,
            Vollstaendigkeit = module.Ergebnis(),
        }, funde);
    }
}
