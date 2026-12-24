using System.Text;
using Onidev.Shield.Core.Berichte;
using Onidev.Shield.Core.Engine;
using Onidev.Shield.Core.Modelle;
using Onidev.Shield.Core.Tests.MiniTest;

namespace Onidev.Shield.Core.Tests;

public sealed class FundAbgleichTests : IDisposable
{
    private readonly TestOrdner _ordner = new("FundAbgleich");

    public void Dispose() => _ordner.Dispose();

    private static Fund F(string id, string schwere, string titel = "T") => new() { Id = id, SchwereText = schwere, Titel = titel };

    [Test]
    public void BerichtIstMassgeblich()
    {
        Fund[] live = [F("ENG-000000aa", "Mittel", "live"), F("ENG-000000bb", "Info"), F("ENG-000000cc", "Hoch")];
        var bericht = new BerichtInhalt
        {
            Funde = [F("ENG-000000aa", "Hoch", "bericht"), F("ENG-000000bb", "Info"), F("ENG-000000dd", "Niedrig")],
        };
        var e = FundAbgleich.MitBericht(live, bericht);
        Pruefe.Wahr(e.AusBericht);
        Pruefe.Folge(["ENG-000000aa", "ENG-000000bb", "ENG-000000dd"], e.Funde.Select(f => f.Id));
        Pruefe.Gleich(Schweregrad.Hoch, e.Funde[0].Schwere);
        Pruefe.Gleich("bericht", e.Funde[0].Titel);
        Pruefe.Folge(["ENG-000000cc"], e.NurImStrom);
        Pruefe.Gleich(1, e.SchwereGeaendert);
        Pruefe.Null(e.Fehler);
    }

    [Test]
    public void IdsOrdinalOhneGrossKleinschreibung()
    {
        Fund[] live = [F("eng-000000AA", "Info"), F("eng-000000AA", "Info"), F("", "Info"), F("ENG-000000a\u200Ba", "Info")];
        var bericht = new BerichtInhalt
        {
            Funde = [F("ENG-000000aa", "Info"), F("ENG-000000AA", "Kritisch"), F("", "Hoch"), F("", "Mittel")],
        };
        var e = FundAbgleich.MitBericht(live, bericht);
        Pruefe.Gleich(3, e.Funde.Count);
        Pruefe.Gleich(Schweregrad.Info, e.Funde[0].Schwere);
        Pruefe.Gleich(0, e.SchwereGeaendert);
        Pruefe.Folge(["ENG-000000a\u200Ba"], e.NurImStrom);
    }

    [Test]
    public async Task NachEndeOhneBerichtBleibenDieLiveFunde()
    {
        Fund[] live = [F("ENG-000000aa", "Mittel")];
        var ohneEnde = await FundAbgleich.NachEndeAsync(live, null);
        Pruefe.Falsch(ohneEnde.AusBericht);
        Pruefe.Folge(["ENG-000000aa"], ohneEnde.Funde.Select(f => f.Id));
        Pruefe.Null(ohneEnde.Fehler);

        var ohneBericht = await FundAbgleich.NachEndeAsync(live, new EndeEreignis { BerichtJson = null });
        Pruefe.Falsch(ohneBericht.AusBericht);
        Pruefe.Null(ohneBericht.Fehler);
    }

    [Test]
    public async Task NachEndeMitBerichtsdatei()
    {
        var pfad = _ordner.Datei("Bericht_20261206_101112.json");
        File.WriteAllText(pfad,
            "{\"modus\":\"Scan\",\"funde\":[{\"id\":\"ENG-000000aa\",\"schwere\":\"Hoch\",\"titel\":\"voll\",\"wert\":\"" + new string('x', 5000) + "\"}]}",
            new UTF8Encoding(false));
        Fund[] live = [new() { Id = "ENG-000000aa", SchwereText = "Mittel", Gekuerzt = true }];
        var e = await FundAbgleich.NachEndeAsync(live, new EndeEreignis { BerichtJson = pfad });
        Pruefe.Wahr(e.AusBericht);
        Pruefe.Null(e.Fehler);
        var f = e.Funde.Single();
        Pruefe.Gleich(Schweregrad.Hoch, f.Schwere);
        Pruefe.Gleich(5000, f.Wert!.Length, "Volle Werte aus dem Bericht");
        Pruefe.Gleich(1, e.SchwereGeaendert);
    }

    [Test]
    public async Task NachEndeMitUnbrauchbaremBericht()
    {
        Fund[] live = [F("ENG-000000aa", "Mittel")];
        var fehlt = await FundAbgleich.NachEndeAsync(live, new EndeEreignis { BerichtJson = _ordner.Datei("fehlt.json") });
        Pruefe.Falsch(fehlt.AusBericht);
        Pruefe.Enthaelt("nicht gelesen", fehlt.Fehler);
        Pruefe.Folge(["ENG-000000aa"], fehlt.Funde.Select(f => f.Id));

        var kaputtPfad = _ordner.Datei("kaputt.json");
        File.WriteAllText(kaputtPfad, "{ kein json");
        var kaputt = await FundAbgleich.NachEndeAsync(live, new EndeEreignis { BerichtJson = kaputtPfad });
        Pruefe.Enthaelt("kein gültiges JSON", kaputt.Fehler);

        var netz = await FundAbgleich.NachEndeAsync(live, new EndeEreignis { BerichtJson = @"\\server\share\Bericht_20261206_101112.json" });
        Pruefe.Falsch(netz.AusBericht);
        Pruefe.Enthaelt("er liegt im Netzwerk", netz.Fehler);
    }

    [Test]
    public async Task BerichteImNetzWerdenNieGeoeffnet()
    {
        Pruefe.Gleich(0, BerichtVerwaltung.Auflisten(@"\\server\share\Berichte").Count);
        Pruefe.Gleich(0, BerichtVerwaltung.Auflisten("//server/share/Berichte").Count);
        var ex = Pruefe.Wirft<InvalidDataException>(() => BerichtVerwaltung.Laden(@"\\?\UNC\server\share\Bericht_20261206_101112.json"));
        Pruefe.Enthaelt("er liegt im Netzwerk", ex.Message);
        try
        {
            await BerichtVerwaltung.LadenAsync("file://server/share/Bericht.json");
            throw new PruefFehler("Erwartet InvalidDataException.");
        }
        catch (InvalidDataException asyncEx)
        {
            Pruefe.Enthaelt("Netzwerk", asyncEx.Message);
        }
    }
}
