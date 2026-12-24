using Onidev.Shield.Core.Engine;
using Onidev.Shield.Core.Modelle;
using Onidev.Shield.Core.Tests.MiniTest;

namespace Onidev.Shield.Core.Tests;

public sealed class EngineGrenzenTests
{
    [Test]
    public void ZeitlimitsJeModus()
    {
        var s = EngineZeitlimits.Standard;
        Pruefe.Gleich(TimeSpan.FromSeconds(90), s.Fuer(EngineModus.Status));
        Pruefe.Gleich(TimeSpan.FromSeconds(90), s.Fuer(EngineModus.QuarantaeneListe));
        Pruefe.Gleich(TimeSpan.FromSeconds(90), s.Fuer(EngineModus.Vorschau));
        Pruefe.Gleich(TimeSpan.FromMinutes(10), s.Fuer(EngineModus.Quarantaene));
        Pruefe.Gleich(TimeSpan.FromMinutes(10), s.Fuer(EngineModus.Wiederherstellen));
        Pruefe.Null(s.Fuer(EngineModus.Scan), "Scans haben kein hartes Limit.");
        Pruefe.Null(s.Fuer(EngineModus.ProjektScan));
        Pruefe.Null(s.Fuer(EngineModus.KomplettScan), "KomplettScan (mit Defender lang): kein hartes Limit.");
        Pruefe.Gleich(TimeSpan.FromMinutes(45), (s with { KomplettScan = TimeSpan.FromMinutes(45) }).Fuer(EngineModus.KomplettScan));
        Pruefe.Gleich(TimeSpan.FromMinutes(2), s.StillstandNach);
        Pruefe.Gleich(TimeSpan.FromMinutes(2), s.StillstandGrenze);

        var eigene = s with { Scan = TimeSpan.FromHours(3), Status = TimeSpan.Zero, Vorschau = TimeSpan.FromSeconds(-1), Quarantaene = TimeSpan.FromDays(30) };
        Pruefe.Gleich(TimeSpan.FromHours(3), eigene.Fuer(EngineModus.Scan));
        Pruefe.Null(eigene.Fuer(EngineModus.Status), "0 = kein Limit");
        Pruefe.Null(eigene.Fuer(EngineModus.Vorschau), "negativ = kein Limit");
        Pruefe.Null(eigene.Fuer(EngineModus.Quarantaene), "über 24 Tage = kein Limit");
        Pruefe.Gleich(TimeSpan.FromSeconds(90), EngineZeitlimits.Standard.Fuer(EngineModus.Status), "Standard bleibt unverändert.");

        foreach (var m in Enum.GetValues<EngineModus>())
        {
            Pruefe.Null(EngineZeitlimits.Keine.Fuer(m), m.ToString());
        }
        Pruefe.Null(EngineZeitlimits.Keine.StillstandGrenze);
        Pruefe.Gleich(EngineZeitlimits.Standard, new EngineKonfiguration("ps", "s", "d").Zeitlimits);
    }

    [Test]
    public void ErgebnisNachZeitlimit()
    {
        var e = new EngineErgebnis { Modus = EngineModus.Status, ZeitlimitUeberschritten = true, Zeitlimit = TimeSpan.FromSeconds(90), ExitCode = -1 };
        Pruefe.Falsch(e.Erfolgreich);
        Pruefe.Enthaelt("Zeitlimit (90 s) überschritten", e.Beschreibung);
        var q = new EngineErgebnis { ZeitlimitUeberschritten = true, Zeitlimit = TimeSpan.FromMinutes(10), ExitCode = 0, Ende = new EndeEreignis() };
        Pruefe.Falsch(q.Erfolgreich, "Auch mit ende und Exitcode 0 kein Erfolg.");
        Pruefe.Enthaelt("(10 min)", q.Beschreibung);
    }

    [Test]
    public void FehlerDetailsNennenAusgelasseneZeilen()
    {
        var e = new EngineErgebnis { ExitCode = 1, FehlerAusgabe = ["a", "b", "c"], FehlerZeilenGesamt = 1003, FehlerAusgabeAusgelassen = 1000 };
        var text = e.FehlerDetails(maxZeilen: 2);
        Pruefe.Enthaelt("a", text);
        Pruefe.Enthaelt("… 1001 weitere Zeilen", text);
        Pruefe.Falsch(text.Contains("\nc", StringComparison.Ordinal), text);
        Pruefe.Gleich("a", e.Fehlermeldung);
        Pruefe.Enthaelt("(Exitcode 1): a. Starte den Vorgang erneut.", e.Beschreibung);
    }

    [Test]
    public void ParserVerwirftZuLangeZeilen()
    {
        var zeile = "@@AF@@{\"typ\":\"log\",\"text\":\"" + new string('x', EreignisParser.MaxZeichen) + "\"}";
        var d = Pruefe.IstTyp<DefekteZeile>(EreignisParser.Parse(zeile));
        Pruefe.Wahr(d.ZuLang);
        Pruefe.Gleich((long)zeile.Length, d.Laenge);
        Pruefe.Gleich(EreignisParser.VorschauZeichen, d.Zeile.Length);
        Pruefe.Enthaelt("Zeile zu lang", d.Grund);

        var emoji = new string('x', EreignisParser.VorschauZeichen - 1) + "\U0001F600" + new string('y', EreignisParser.MaxZeichen);
        var e = Pruefe.IstTyp<DefekteZeile>(EreignisParser.Parse(emoji));
        Pruefe.Falsch(char.IsHighSurrogate(e.Zeile[^1]));

        var grenze = "@@AF@@{\"typ\":\"log\",\"text\":\"" + new string('x', EreignisParser.MaxZeichen - 30) + "\"}";
        Pruefe.Wahr(grenze.Length <= EreignisParser.MaxZeichen);
        Pruefe.IstTyp<LogEreignis>(EreignisParser.Parse(grenze));
    }

    [Test]
    public void GekuerztImFundObjekt()
    {
        var f = Pruefe.NichtNull(Pruefe.IstTyp<FundEreignis>(EreignisParser.Parse(
            "@@AF@@{\"typ\":\"fund\",\"fund\":{\"Id\":\"PERS-0123456789abcdef\",\"Titel\":\"T...\",\"Gekuerzt\":true}}")).Fund);
        Pruefe.Wahr(f.Gekuerzt);

        var klein = Pruefe.NichtNull(Pruefe.IstTyp<FundEreignis>(EreignisParser.Parse(
            "@@AF@@{\"typ\":\"fund\",\"fund\":{\"id\":\"PERS-1\",\"gekuerzt\":false}}")).Fund);
        Pruefe.Falsch(klein.Gekuerzt);
    }

    [Test]
    public void GekuerztAufEreignisebene()
    {
        var e = Pruefe.IstTyp<FundEreignis>(EreignisParser.Parse("@@AF@@{\"typ\":\"fund\",\"gekuerzt\":true,\"fund\":{\"id\":\"PERS-1\"}}"));
        Pruefe.Wahr(e.Gekuerzt);
        Pruefe.Wahr(Pruefe.NichtNull(e.Fund).Gekuerzt);
    }

    [Test]
    public void GekuerztFehltOderUnlesbarIstFalse()
    {
        string[] varianten =
        [
            "{\"id\":\"PERS-1\"}",
            "{\"id\":\"PERS-1\",\"gekuerzt\":null}",
            "{\"id\":\"PERS-1\",\"gekuerzt\":\"vielleicht\"}",
            "{\"id\":\"PERS-1\",\"gekuerzt\":{\"x\":[1,2]}}",
            "{\"id\":\"PERS-1\",\"gekuerzt\":[true]}",
        ];
        foreach (var v in varianten)
        {
            var e = EreignisParser.Parse("@@AF@@{\"typ\":\"fund\",\"fund\":" + v + "}");
            var f = Pruefe.NichtNull(Pruefe.IstTyp<FundEreignis>(e, v).Fund);
            Pruefe.Falsch(f.Gekuerzt, v);
            Pruefe.Gleich("PERS-1", f.Id);
        }
        Pruefe.Wahr(Pruefe.NichtNull(Pruefe.IstTyp<FundEreignis>(EreignisParser.Parse(
            "@@AF@@{\"typ\":\"fund\",\"fund\":{\"id\":\"PERS-1\",\"gekuerzt\":\"True\"}}")).Fund).Gekuerzt);
        Pruefe.Wahr(Pruefe.NichtNull(Pruefe.IstTyp<FundEreignis>(EreignisParser.Parse(
            "@@AF@@{\"typ\":\"fund\",\"fund\":{\"id\":\"PERS-1\",\"gekuerzt\":1}}")).Fund).Gekuerzt);
        Pruefe.Falsch(new Fund().Gekuerzt, "Standard false");
    }
}
