using Onidev.Shield.Core.Modelle;
using Onidev.Shield.Core.Tests.MiniTest;

namespace Onidev.Shield.Core.Tests;

public sealed class SortierungUndModellTests
{
    private static Fund F(string id, string schwere, string modul = "System", string titel = "T") =>
        new() { Id = id, SchwereText = schwere, Modul = modul, Titel = titel };

    [Test]
    public void SortiertNachSchwereZuerst()
    {
        var sortiert = FundVergleicher.Sortiert(
        [
            F("1", "Info"), F("2", "Niedrig"), F("3", "Kritisch"), F("4", "Mittel"), F("5", "Hoch"), F("6", "unbekannt"),
        ]);
        Pruefe.Folge(["3", "5", "4", "2", "1", "6"], sortiert.Select(f => f.Id));
    }

    [Test]
    public void GleicheSchwereNachModulUndTitel()
    {
        var sortiert = FundVergleicher.Sortiert(
        [
            F("a", "Hoch", "Projekte", "Zeta"),
            F("b", "Hoch", "Persistenz", "Beta"),
            F("c", "Hoch", "Projekte", "Alpha"),
            F("d", "Hoch", "Unbekannt", "Alpha"),
            F("e", "Hoch", "System", "Alpha"),
            F("f", "Kritisch", "Engine", "Omega"),
        ]);
        Pruefe.Folge(["f", "b", "e", "c", "a", "d"], sortiert.Select(f => f.Id));
    }

    [Test]
    public void VergleicherIstStabilUndNullsicher()
    {
        var v = FundVergleicher.Instanz;
        var a = F("a", "Hoch");
        Pruefe.Gleich(0, v.Compare(a, a));
        Pruefe.Wahr(v.Compare(a, null) < 0);
        Pruefe.Wahr(v.Compare(null, a) > 0);
        Pruefe.Wahr(v.Compare(F("a", "Hoch"), F("b", "Hoch")) < 0, "Gleiche Werte werden nach Id geordnet.");
    }

    [Test]
    public void ZaehlungAusFunden()
    {
        var z = SchwereZaehlung.Aus([F("1", "Kritisch"), F("2", "Kritisch"), F("3", "Info"), F("4", "Mittel")]);
        Pruefe.Gleich(2, z.Kritisch);
        Pruefe.Gleich(0, z.Hoch);
        Pruefe.Gleich(1, z.Mittel);
        Pruefe.Gleich(1, z.Info);
        Pruefe.Gleich(4, z.Summe);
        Pruefe.Wahr(z.HatHandlungsbedarf);
        Pruefe.Falsch(SchwereZaehlung.Aus([F("1", "Niedrig")]).HatHandlungsbedarf);
    }

    [Test]
    public void AktionTypLesen()
    {
        Pruefe.Gleich(AktionTyp.DateiBereinigen, AktionTypHelfer.Parse("dateiBEREINIGEN"));
        Pruefe.Gleich(AktionTyp.Keine, AktionTypHelfer.Parse(null));
        Pruefe.Gleich(AktionTyp.Keine, AktionTypHelfer.Parse("Keine"));
        Pruefe.Gleich(AktionTyp.Unbekannt, AktionTypHelfer.Parse("Zaubern"));
        Pruefe.Gleich(AktionTyp.Unbekannt, AktionTypHelfer.Parse("99"));
        Pruefe.Gleich(AktionTyp.Datei, AktionTypHelfer.Parse("  datei "));
        Pruefe.Gleich(AktionTyp.Unbekannt, AktionTypHelfer.Parse("3"));
        Pruefe.Gleich(AktionTyp.Unbekannt, AktionTypHelfer.Parse("+1"));
        Pruefe.Gleich(AktionTyp.Unbekannt, AktionTypHelfer.Parse("RegistryWert, RegistrySchluessel"));
        Pruefe.Gleich(AktionTyp.Unbekannt, AktionTypHelfer.Parse("Date\u200Bi"));
        Pruefe.Gleich(AktionTyp.Unbekannt, AktionTypHelfer.Parse("D\u0131enst"));
        Pruefe.Gleich(AktionTyp.Unbekannt, AktionTypHelfer.Parse("Dien\u017Ft"));
    }

    [Test]
    public void ProtokollwerteOrdinalOhneUnsichtbareZeichen()
    {
        Pruefe.Gleich(ModulStatus.Fertig, StatusTextHelfer.ModulStatusLesen(" FERTIG "));
        Pruefe.Gleich(ModulStatus.Wartet, StatusTextHelfer.ModulStatusLesen("fertig\u200B"));
        Pruefe.Gleich(ModulStatus.Wartet, StatusTextHelfer.ModulStatusLesen("\u2066fertig"));
        Pruefe.Gleich(ModulStatus.Wartet, StatusTextHelfer.ModulStatusLesen("fert\u0131g"));
        Pruefe.Gleich(LogStufe.Fehler, StatusTextHelfer.LogStufeLesen("Fehler"));
        Pruefe.Gleich(LogStufe.Info, StatusTextHelfer.LogStufeLesen("fehler\u200B"));
        Pruefe.Gleich(AktionErgebnis.Ok, StatusTextHelfer.AktionErgebnisLesen("OK"));
        Pruefe.Gleich(AktionErgebnis.Unbekannt, StatusTextHelfer.AktionErgebnisLesen("ok\u200B"));
        Pruefe.Gleich(AktionErgebnis.Unbekannt, StatusTextHelfer.AktionErgebnisLesen("ueber\u017Fprungen"));
        Pruefe.Gleich(SignaturStatus.Unbekannt, StatusTextHelfer.SignaturLesen("Gueltig\u200B"));
        Pruefe.Gleich(SignaturStatus.Gueltig, StatusTextHelfer.SignaturLesen("GUELTIG"));
        Pruefe.Falsch(SchweregradHelfer.TryParse("Kritisch\u200B", out _));
        Pruefe.Falsch(SchweregradHelfer.TryParse("Kr\u0131tisch", out _));
        Pruefe.Wahr(SchweregradHelfer.TryParse("kritisch", out var k) && k == Schweregrad.Kritisch);
    }
}
