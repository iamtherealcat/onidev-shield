using Onidev.Shield.Core.Engine;
using Onidev.Shield.Core.Modelle;
using Onidev.Shield.Core.Tests.MiniTest;

namespace Onidev.Shield.Core.Tests;

public sealed class IdPruefungTests
{
    private const string Skript = @"C:\Program Files\ONIDEV\Shield\engine\Waechter.ps1";
    private const string Daten = @"C:\Users\Test\AppData\Local\ONIDEV\Shield";

    [Test]
    public void FundIdsNurZeichensatzUndLaenge()
    {
        string[] gut =
        [
            "PERS-3d4d8827d08c82c1", "PROJ-0123456789abcdef-2", "SYS-51B7D903", "a", "X-1-2-3", "q-20261206-0001",
            new string('A', IdPruefung.MaxFundIdLaenge),
        ];
        foreach (var id in gut)
        {
            Pruefe.Wahr(IdPruefung.IstGueltigeFundId(id), id);
        }

        string?[] schlecht =
        [
            null, "", " ", "PERS 1", "PERS_1", "PERS|1", "PERS;1", "PERS\"1", "PERS'1", "PERS:1", "C:\\x", "PÉRS-1",
            "PERS-1\u202E", "PERS-1\0", "PERS-\u0661", "\uFF30ERS-1", "PERS-1\r\n", new string('A', IdPruefung.MaxFundIdLaenge + 1),
            "-Schnell", "-Bestaetigt", "-x", "--",
        ];
        foreach (var id in schlecht)
        {
            Pruefe.Falsch(IdPruefung.IstGueltigeFundId(id), id is null ? "null" : IdPruefung.Anzeigen(id));
        }
    }

    [Test]
    public void QuarantaeneIdsExaktesFormat()
    {
        Pruefe.Wahr(IdPruefung.IstGueltigeQuarantaeneId("q-20261206-0001"));
        Pruefe.Wahr(IdPruefung.IstGueltigeQuarantaeneId("q-19990101-9999"));

        string?[] schlecht =
        [
            null, "", "q-1", "Q-20261206-0001", "q-2026120-00001", "q-20261206-001", "q-20261206-00001", "q-20261206_0001",
            "q_20261206-0001", " q-20261206-0001", "q-20261206-0001 ", "q-2026120\u0666-0001", "-q-20261206-0001",
            "q-20261206-0001|q-20261206-0002", "PERS-3d4d8827d08c82c1",
        ];
        foreach (var id in schlecht)
        {
            Pruefe.Falsch(IdPruefung.IstGueltigeQuarantaeneId(id), id is null ? "null" : IdPruefung.Anzeigen(id));
        }
    }

    [Test]
    public void UngueltigeTrimmtUndUeberspringtLeere()
    {
        Pruefe.Folge(["-x", "a b"], IdPruefung.Ungueltige([" PERS-1 ", "", null, "  ", "-x", "a b"], quarantaeneIds: false));
        Pruefe.Folge(["q-1"], IdPruefung.Ungueltige([" q-20261206-0001 ", "q-1"], quarantaeneIds: true));
        Pruefe.Gleich(0, IdPruefung.Ungueltige([], quarantaeneIds: true).Count);
    }

    [Test]
    public void EngineArgumenteLehnenUngueltigeIdsAb()
    {
        var ex = Pruefe.Wirft<UngueltigeIdException>(() =>
            EngineArgumente.Erzeugen(Skript, Daten, EngineAuftrag.Vorschau(["PERS-1", "-Schnell"], @"C:\B\Bericht.json")));
        Pruefe.Folge(["-Schnell"], ex.Ids);
        Pruefe.Falsch(ex.QuarantaeneIds);
        Pruefe.Enthaelt("Ungültige Fund-Id", ex.Message);
        Pruefe.Enthaelt("nicht an die Engine übergeben", ex.Message);
        Pruefe.Falsch(ex.Message.Contains("Parameter", StringComparison.Ordinal), "Kein '(Parameter ...)' im Text.");

        Pruefe.Wirft<UngueltigeIdException>(() => EngineArgumente.Erzeugen(Skript, Daten, EngineAuftrag.Quarantaene(["PERS-1", "PERS 2"])));
        Pruefe.Wirft<UngueltigeIdException>(() => EngineArgumente.Erzeugen(Skript, Daten, EngineAuftrag.Vorschau([new string('A', 81)])));

        var w = Pruefe.Wirft<UngueltigeIdException>(() =>
            EngineArgumente.Erzeugen(Skript, Daten, EngineAuftrag.Wiederherstellen(["q-20261206-0001", "-DatenOrdner:C:\\fremd"])));
        Pruefe.Wahr(w.QuarantaeneIds);
        Pruefe.Enthaelt("Quarantäne-Id", w.Message);

        var args = EngineArgumente.Erzeugen(Skript, Daten, EngineAuftrag.Wiederherstellen(["q-20261206-0001", " q-20261206-0002 "]));
        Pruefe.Folge(["-Modus", "Wiederherstellen", "-Ids", "q-20261206-0001|q-20261206-0002", "-Bestaetigt"], args.Skip(10));
        var lang = new string('B', 80);
        var v = EngineArgumente.Erzeugen(Skript, Daten, EngineAuftrag.Vorschau(["PROJ-0123456789abcdef-2", lang]));
        Pruefe.Gleich("PROJ-0123456789abcdef-2|" + lang, v[v.ToList().IndexOf("-Ids") + 1]);
    }

    [Test]
    public void UnsichtbareZeichenMachenEineIdUngueltig()
    {
        string[] unsichtbar =
        [
            "ENG-0000abcd\u200B", "\u200BENG-0000abcd", "ENG\u2066-0000abcd", "ENG-0000abcd\u2069", "ENG-0000ab\u00ADcd",
            "ENG-0000abcd\uFEFF", "ENG-0000\u0430bcd", "\u212AENG-1", "ENG-\uFF10",
        ];
        foreach (var id in unsichtbar)
        {
            Pruefe.Falsch(IdPruefung.IstGueltigeFundId(id), IdPruefung.Anzeigen(id));
        }
        Pruefe.Falsch(IdPruefung.IstGueltigeQuarantaeneId("q-20261206-0001\u200B"));
        Pruefe.Falsch(IdPruefung.IstGueltigeQuarantaeneId("q-20261206-000\u0661"));
        var ex = Pruefe.Wirft<UngueltigeIdException>(() =>
            EngineArgumente.Erzeugen(Skript, Daten, EngineAuftrag.Vorschau(["ENG-0000abcd", "ENG-0000abcd\u200B"])));
        Pruefe.Enthaelt("\\u200B", ex.Message);

        Pruefe.Wahr(EngineManifest.IstDatenPfad(@"Berichte\Bericht_x.json"));
        Pruefe.Wahr(EngineManifest.IstDatenPfad(@"QUARANTAENE\q-1\x"));
        Pruefe.Falsch(EngineManifest.IstDatenPfad("Berichte\u200B\\x.ps1"));
        Pruefe.Falsch(EngineManifest.IstDatenPfad("Ber\u0131chte\\x.ps1"));
        Pruefe.Falsch(EngineManifest.IstDatenPfad(@"Berichte\"));
        Pruefe.Falsch(EngineManifest.IstDatenPfad(@"lib\Berichte\x.ps1"));
    }

    [Test]
    public void MeldungMachtSteuerzeichenSichtbar()
    {
        var ex = new UngueltigeIdException(["a\u202Eb", "x\n", new string('z', 100), "1", "2", "3", "4"], quarantaeneIds: false);
        Pruefe.Enthaelt("\\u202E", ex.Message);
        Pruefe.Enthaelt("\\u000A", ex.Message);
        Pruefe.Enthaelt("(100 Zeichen)", ex.Message);
        Pruefe.Enthaelt("und 2 weitere", ex.Message);
        Pruefe.Falsch(ex.Message.Contains('\u202E', StringComparison.Ordinal));
        Pruefe.Falsch(ex.Message.Contains('\n', StringComparison.Ordinal));
        Pruefe.Gleich(7, ex.Ids.Count);
    }

    [Test]
    public async Task ClientStartetBeiUngueltigenIdsNichts()
    {
        var client = new EngineClient(new EngineKonfiguration(@"C:\gibt\es\nicht\powershell.exe", Skript, Daten));
        var gemeldet = 0;
        var ergebnis = await client.AusfuehrenAsync(EngineAuftrag.Quarantaene(["PERS-1", "-Bestaetigt"]), _ => gemeldet++);
        Pruefe.Enthaelt("Ungültige Fund-Id", ergebnis.StartFehler);
        Pruefe.Folge(["-Bestaetigt"], ergebnis.UngueltigeIds);
        Pruefe.Null(ergebnis.ProzessId);
        Pruefe.Falsch(ergebnis.Erfolgreich);
        Pruefe.Gleich(0, gemeldet);
        Pruefe.Enthaelt("Die Engine konnte nicht gestartet werden: Ungültige Fund-Id", ergebnis.Beschreibung);

        var w = await client.AusfuehrenAsync(EngineAuftrag.Wiederherstellen(["q-1"]), _ => gemeldet++);
        Pruefe.Folge(["q-1"], w.UngueltigeIds);
        Pruefe.Enthaelt("Quarantäne-Id", w.StartFehler);
        Pruefe.Gleich(EngineModus.Wiederherstellen, w.Modus);
    }
}
