using Onidev.Shield.Core.Engine;
using Onidev.Shield.Core.Modelle;
using Onidev.Shield.Core.Tests.MiniTest;

namespace Onidev.Shield.Core.Tests;

public sealed class EreignisParserTests
{
    [Test]
    public void ZeileOhnePraefixIstFreierText()
    {
        var e = Pruefe.IstTyp<TextAusgabe>(EreignisParser.Parse("Lese Registry-Zweig HKCU ..."));
        Pruefe.Gleich("Lese Registry-Zweig HKCU ...", e.Text);
        Pruefe.Falsch(e.IstFehlerAusgabe);
        Pruefe.Null(e.Typ);
    }

    [Test]
    public void NullUndLeereZeileSindText()
    {
        Pruefe.Gleich(string.Empty, Pruefe.IstTyp<TextAusgabe>(EreignisParser.Parse(null)).Text);
        Pruefe.Gleich(string.Empty, Pruefe.IstTyp<TextAusgabe>(EreignisParser.Parse(string.Empty)).Text);
    }

    [Test]
    public void PraefixMussExaktSein()
    {
        Pruefe.IstTyp<TextAusgabe>(EreignisParser.Parse("@@af@@{\"typ\":\"start\"}"));
        Pruefe.IstTyp<TextAusgabe>(EreignisParser.Parse("AF@@{\"typ\":\"start\"}"));
    }

    [Test]
    public void StartEreignisVollstaendig()
    {
        var e = Pruefe.IstTyp<StartEreignis>(EreignisParser.Parse(
            "@@AF@@{\"typ\":\"start\",\"version\":\"1.0.0\",\"modus\":\"Scan\",\"istAdmin\":false,\"zeit\":\"2026-12-06T01:23:45\",\"module\":[\"Persistenz\",\"System\",\"Projekte\"]}"));
        Pruefe.Gleich("start", e.Typ);
        Pruefe.Gleich("1.0.0", e.Version);
        Pruefe.Gleich("Scan", e.Modus);
        Pruefe.Gleich(false, e.IstAdmin);
        Pruefe.Gleich(new DateTime(2026, 12, 6, 1, 23, 45), e.Zeit);
        Pruefe.Folge(["Persistenz", "System", "Projekte"], e.Module!);
    }

    [Test]
    public void FeldnamenOhneGrossKleinschreibung()
    {
        var e = Pruefe.IstTyp<ModulEreignis>(EreignisParser.Parse(
            "@@AF@@{\"Typ\":\"Modul\",\"Name\":\"Persistenz\",\"Status\":\"Fertig\",\"DauerMs\":5230.7,\"Anzahl\":\"4\",\"Fehler\":null}"));
        Pruefe.Gleich("Persistenz", e.Name);
        Pruefe.Gleich(ModulStatus.Fertig, e.Status);
        Pruefe.Gleich(5231L, e.DauerMs);
        Pruefe.Gleich(4, e.Anzahl);
        Pruefe.Null(e.Fehler);
    }

    [Test]
    public void TypGrossGeschrieben()
    {
        var e = EreignisParser.Parse("@@AF@@{\"TYP\":\"QUARANTAENEEINTRAG\",\"quarantaeneId\":\"q-1\",\"wiederherstellbar\":true}");
        var q = Pruefe.IstTyp<QuarantaeneEintragEreignis>(e);
        Pruefe.Gleich("q-1", q.QuarantaeneId);
        Pruefe.Gleich(true, q.Wiederherstellbar);
    }

    [Test]
    public void UnbekannteFelderWerdenIgnoriert()
    {
        var e = Pruefe.IstTyp<FortschrittEreignis>(EreignisParser.Parse(
            "@@AF@@{\"typ\":\"fortschritt\",\"neu\":{\"a\":[1,2,{\"b\":null}]},\"modul\":\"Projekte\",\"text\":\"Durchsuche D:\\\\Projekte\\\\demo ...\",\"prozent\":42,\"extra\":true}"));
        Pruefe.Gleich("Projekte", e.Modul);
        Pruefe.Gleich("Durchsuche D:\\Projekte\\demo ...", e.Text);
        Pruefe.Gleich(42d, e.Prozent);
    }

    [Test]
    public void ProzentNullIstUnbestimmt()
    {
        var e = Pruefe.IstTyp<FortschrittEreignis>(EreignisParser.Parse("@@AF@@{\"typ\":\"fortschritt\",\"modul\":\"System\",\"text\":\"x\",\"prozent\":null}"));
        Pruefe.Null(e.Prozent);
    }

    [Test]
    public void UnbekannterTypWirdGemeldet()
    {
        var e = Pruefe.IstTyp<UnbekanntesEreignis>(EreignisParser.Parse("@@AF@@{\"typ\":\"zukunft\",\"x\":1}"));
        Pruefe.Gleich("zukunft", e.Typ);
    }

    [Test]
    public void TypNurAsciiUndOrdinal()
    {
        const string fund = ",\"fund\":{\"id\":\"ENG-0000abcd\",\"schwere\":\"Hoch\"}}";
        Pruefe.IstTyp<FundEreignis>(EreignisParser.Parse("@@AF@@{\"typ\":\"FUND\"" + fund));
        Pruefe.IstTyp<FundEreignis>(EreignisParser.Parse("@@AF@@{\"typ\":\" fund\\t\"" + fund));
        foreach (var typ in new[] { "fun\\u200Bd", "fund\\u200B", "\\u2066fund", "fund\\u00A0", "\\u017Ftart", "\\u017FTATUS", "fund\\u0000", "f\\u0131nd" })
        {
            var e = EreignisParser.Parse("@@AF@@{\"typ\":\"" + typ + "\"" + fund);
            Pruefe.IstTyp<UnbekanntesEreignis>(e, typ);
        }
        Pruefe.IstTyp<UnbekanntesEreignis>(EreignisParser.Parse("@@AF@@{\"typ\":\"ende\\u200B\",\"modus\":\"Scan\"}"));
        Pruefe.IstTyp<EndeEreignis>(EreignisParser.Parse("@@AF@@{\"typ\":\"Ende\",\"modus\":\"Scan\"}"));
    }

    [Test]
    public void KomplettScanFelder()
    {
        var f = Pruefe.NichtNull(Pruefe.IstTyp<FundEreignis>(EreignisParser.Parse(
            "@@AF@@{\"typ\":\"fund\",\"fund\":{\"id\":\"BIB-00112233aabbccdd\",\"modul\":\"Bibliotheken\",\"schwere\":\"Mittel\"," +
            "\"sha256\":\"" + new string('a', 63) + "F\",\"signatur\":\"Ungueltig\",\"signierer\":\"CN=Test\",\"dateityp\":\"PE32+\"}}")).Fund);
        Pruefe.Gleich("Bibliotheken", f.Modul);
        Pruefe.Gleich(SignaturStatus.Ungueltig, f.Signatur);
        Pruefe.Gleich("Ungueltig", f.SignaturText);
        Pruefe.Gleich("CN=Test", f.Signierer);
        Pruefe.Gleich("PE32+", f.Dateityp);
        Pruefe.Wahr(f.HatSha256);

        var ohne = Pruefe.NichtNull(Pruefe.IstTyp<FundEreignis>(EreignisParser.Parse(
            "@@AF@@{\"typ\":\"fund\",\"fund\":{\"id\":\"X\",\"sha256\":\"" + new string('a', 63) + "g\",\"signatur\":\"vielleicht\"}}")).Fund);
        Pruefe.Falsch(ohne.HatSha256, "Kein Hex-Zeichen");
        Pruefe.Gleich(SignaturStatus.Unbekannt, ohne.Signatur);
        Pruefe.Null(Pruefe.NichtNull(Pruefe.IstTyp<FundEreignis>(EreignisParser.Parse(
            "@@AF@@{\"typ\":\"fund\",\"fund\":{\"id\":\"X\",\"signatur\":null}}")).Fund).Signatur);

        var s = Pruefe.IstTyp<StatusEreignis>(EreignisParser.Parse(
            "@@AF@@{\"typ\":\"status\",\"letzterKomplettScan\":\"2026-12-06T10:11:12\"," +
            "\"letzterKomplettScanFunde\":{\"Kritisch\":0,\"Hoch\":1,\"Mittel\":2,\"Niedrig\":0,\"Info\":3}}"));
        Pruefe.Gleich(new DateTime(2026, 12, 6, 10, 11, 12), s.LetzterKomplettScan);
        Pruefe.Gleich(6, Pruefe.NichtNull(s.LetzterKomplettScanFunde).Summe);
        var leer = Pruefe.IstTyp<StatusEreignis>(EreignisParser.Parse(
            "@@AF@@{\"typ\":\"status\",\"letzterKomplettScan\":null,\"letzterKomplettScanFunde\":null}"));
        Pruefe.Null(leer.LetzterKomplettScan);
        Pruefe.Null(leer.LetzterKomplettScanFunde);
    }

    [Test]
    public void KaputteZeilenSindDefekt()
    {
        Pruefe.IstTyp<DefekteZeile>(EreignisParser.Parse("@@AF@@{\"typ\":\"fund\",\"fund\":{\"id\":\"X\""));
        Pruefe.IstTyp<DefekteZeile>(EreignisParser.Parse("@@AF@@"));
        Pruefe.IstTyp<DefekteZeile>(EreignisParser.Parse("@@AF@@   "));
        Pruefe.IstTyp<DefekteZeile>(EreignisParser.Parse("@@AF@@[1,2,3]"));
        Pruefe.IstTyp<DefekteZeile>(EreignisParser.Parse("@@AF@@\"start\""));
        Pruefe.IstTyp<DefekteZeile>(EreignisParser.Parse("@@AF@@{\"modul\":\"ohne typ\"}"));
        Pruefe.IstTyp<DefekteZeile>(EreignisParser.Parse("@@AF@@{\"typ\":\"fund\"}"));
        Pruefe.IstTyp<DefekteZeile>(EreignisParser.Parse("@@AF@@{\"typ\":\"fund\",\"fund\":\"kein objekt\"}"));
        var d = Pruefe.IstTyp<DefekteZeile>(EreignisParser.Parse("@@AF@@{typ:start}"));
        Pruefe.Wahr(d.Grund.Length > 0);
        Pruefe.Gleich("@@AF@@{typ:start}", d.Zeile);
    }

    [Test]
    public void BomUndZeilenendeWerdenEntfernt()
    {
        var e = Pruefe.IstTyp<LogEreignis>(EreignisParser.Parse("\uFEFF@@AF@@{\"typ\":\"log\",\"stufe\":\"warnung\",\"text\":\"Ohne Admin-Rechte\"}\r"));
        Pruefe.Gleich(LogStufe.Warnung, e.Stufe);
        Pruefe.Gleich("Ohne Admin-Rechte", e.Text);
    }

    [Test]
    public void FundVollstaendig()
    {
        const string zeile = "@@AF@@{\"typ\":\"fund\",\"fund\":{\"id\":\"PERS-3fa9c1d2\",\"modul\":\"Persistenz\",\"kategorie\":\"Winlogon-Shell\","
            + "\"schwere\":\"Kritisch\",\"titel\":\"Versteckter Autostart über Winlogon\",\"beschreibung\":\"Erklärung\","
            + "\"ort\":\"HKCU:\\\\Software\\\\Microsoft\\\\Windows NT\\\\CurrentVersion\\\\Winlogon\",\"wert\":\"explorer.exe, Write-Output test\","
            + "\"empfehlung\":\"In Quarantäne verschieben\",\"zeile\":null,\"indikatoren\":[\"conhost-headless\",\"hidden\"],"
            + "\"aktion\":{\"typ\":\"RegistryWert\",\"schluessel\":\"HKCU:\\\\...\",\"name\":\"Shell\"},\"zeit\":\"2026-12-06T01:23:45\"}}";
        var f = Pruefe.NichtNull(Pruefe.IstTyp<FundEreignis>(EreignisParser.Parse(zeile)).Fund);
        Pruefe.Gleich("PERS-3fa9c1d2", f.Id);
        Pruefe.Gleich(Schweregrad.Kritisch, f.Schwere);
        Pruefe.Gleich("Versteckter Autostart über Winlogon", f.Titel);
        Pruefe.Gleich("HKCU:\\Software\\Microsoft\\Windows NT\\CurrentVersion\\Winlogon", f.Ort);
        Pruefe.Null(f.Zeile);
        Pruefe.Folge(["conhost-headless", "hidden"], f.Indikatoren!);
        Pruefe.Gleich(AktionTyp.RegistryWert, f.AktionTyp);
        Pruefe.Gleich(new DateTime(2026, 12, 6, 1, 23, 45), f.Zeit);
    }

    [Test]
    public void FundToleranteWerte()
    {
        var f = Pruefe.NichtNull(Pruefe.IstTyp<FundEreignis>(EreignisParser.Parse(
            "@@AF@@{\"typ\":\"fund\",\"fund\":{\"id\":\"PROJ-1\",\"schwere\":\"hoch\",\"zeile\":\"42\",\"indikatoren\":\"PreBuildEvent\","
            + "\"zeit\":\"\\/Date(1733448225000)\\/\",\"aktion\":{\"typ\":\"dateibereinigen\"},\"wert\":12345}}")).Fund);
        Pruefe.Gleich(Schweregrad.Hoch, f.Schwere);
        Pruefe.Gleich(42, f.Zeile);
        Pruefe.Folge(["PreBuildEvent"], f.Indikatoren!);
        Pruefe.Gleich(DateTimeOffset.FromUnixTimeMilliseconds(1733448225000).LocalDateTime, f.Zeit);
        Pruefe.Gleich(AktionTyp.DateiBereinigen, f.AktionTyp);
        Pruefe.Gleich("12345", f.Wert);
    }

    [Test]
    public void FundUnbekannteWerte()
    {
        var f = Pruefe.NichtNull(Pruefe.IstTyp<FundEreignis>(EreignisParser.Parse(
            "@@AF@@{\"typ\":\"fund\",\"fund\":{\"id\":null,\"schwere\":\"katastrophal\",\"aktion\":{\"typ\":\"Teleportieren\"},\"zeit\":\"gestern\"}}")).Fund);
        Pruefe.Gleich(string.Empty, f.Id);
        Pruefe.Gleich(Schweregrad.Info, f.Schwere);
        Pruefe.Gleich(AktionTyp.Unbekannt, f.AktionTyp);
        Pruefe.Wahr(AktionTypHelfer.IstAusfuehrbar(f.AktionTyp), "Unbekannte Typen reicht die GUI an die Engine weiter.");
        Pruefe.Null(f.Zeit);
    }

    [Test]
    public void FundOhneAktionIstKeine()
    {
        var f = Pruefe.NichtNull(Pruefe.IstTyp<FundEreignis>(EreignisParser.Parse("@@AF@@{\"typ\":\"fund\",\"fund\":{\"id\":\"A\"}}")).Fund);
        Pruefe.Gleich(AktionTyp.Keine, f.AktionTyp);
        Pruefe.Falsch(AktionTypHelfer.IstAusfuehrbar(f.AktionTyp));
    }

    [Test]
    public void StatusMitNullWerten()
    {
        var s = Pruefe.IstTyp<StatusEreignis>(EreignisParser.Parse(
            "@@AF@@{\"typ\":\"status\",\"istAdmin\":false,\"defender\":{\"echtzeit\":true,\"verhalten\":true,\"manipulationsschutz\":false,"
            + "\"cloud\":null,\"pua\":0,\"probenUebermittlung\":\"false\",\"signaturVersion\":\"1.463.622.0\",\"signaturAlterTage\":0,"
            + "\"letzterSchnellscan\":\"2026-12-05T12:00:00\",\"letzterVollscan\":null,\"aktiveBedrohungen\":0},"
            + "\"letzterScan\":\"2026-12-06T01:30:00\",\"letzterScanFunde\":{\"kritisch\":0,\"HOCH\":2,\"Mittel\":5,\"Niedrig\":1,\"Info\":7,\"Neu\":3},"
            + "\"quarantaeneAnzahl\":3,\"engineVersion\":\"1.0.0\"}"));
        var d = Pruefe.NichtNull(s.Defender);
        Pruefe.Gleich(true, d.Echtzeit);
        Pruefe.Gleich(false, d.Manipulationsschutz);
        Pruefe.Null(d.Cloud);
        Pruefe.Gleich(false, d.Pua);
        Pruefe.Gleich(false, d.ProbenUebermittlung);
        Pruefe.Gleich(0, d.SignaturAlterTage);
        Pruefe.Null(d.LetzterVollscan);
        var z = Pruefe.NichtNull(s.LetzterScanFunde);
        Pruefe.Gleich(2, z.Hoch);
        Pruefe.Gleich(15, z.Summe);
        Pruefe.Wahr(z.HatHandlungsbedarf);
        Pruefe.Gleich(3, s.QuarantaeneAnzahl);
    }

    [Test]
    public void VorschauAktionUndEnde()
    {
        var v = Pruefe.IstTyp<VorschauEreignis>(EreignisParser.Parse(
            "@@AF@@{\"typ\":\"vorschau\",\"id\":\"X\",\"titel\":null,\"aktionTyp\":null,\"ort\":null,\"text\":null,\"fehler\":\"Unbekannte Id\"}"));
        Pruefe.Null(v.Text);
        Pruefe.Gleich("Unbekannte Id", v.Fehler);

        var a = Pruefe.IstTyp<AktionEreignis>(EreignisParser.Parse(
            "@@AF@@{\"typ\":\"aktion\",\"id\":\"PERS-1\",\"ergebnis\":\"uebersprungen\",\"text\":\"nichts zu tun\",\"sicherung\":null,\"quarantaeneId\":null}"));
        Pruefe.Gleich(AktionErgebnis.Uebersprungen, a.Ergebnis);

        var e = Pruefe.IstTyp<EndeEreignis>(EreignisParser.Parse(
            "@@AF@@{\"typ\":\"ende\",\"modus\":\"Scan\",\"anzahlFunde\":19,\"zaehlung\":{\"Kritisch\":0,\"Hoch\":2,\"Mittel\":5,\"Niedrig\":1,\"Info\":11},"
            + "\"berichtHtml\":\"C:\\\\B\\\\Bericht_20261206_013000.html\",\"berichtJson\":null,\"dauerMs\":183000}"));
        Pruefe.Gleich(19, e.AnzahlFunde);
        Pruefe.Gleich(11, Pruefe.NichtNull(e.Zaehlung).Info);
        Pruefe.Gleich("C:\\B\\Bericht_20261206_013000.html", e.BerichtHtml);
        Pruefe.Null(e.BerichtJson);
        Pruefe.Gleich(183000L, e.DauerMs);
    }

    [Test]
    public void StderrZeile()
    {
        var e = EreignisParser.FehlerZeile("Fehler: Zugriff verweigert\r");
        Pruefe.Wahr(e.IstFehlerAusgabe);
        Pruefe.Gleich("Fehler: Zugriff verweigert", e.Text);
    }

    [Test]
    public void SchweregradLesen()
    {
        Pruefe.Gleich(Schweregrad.Kritisch, SchweregradHelfer.Parse(" KRITISCH "));
        Pruefe.Gleich(Schweregrad.Niedrig, SchweregradHelfer.Parse("niedrig"));
        Pruefe.Gleich(Schweregrad.Info, SchweregradHelfer.Parse(null));
        Pruefe.Falsch(SchweregradHelfer.TryParse("egal", out _));
    }
}
