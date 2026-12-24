using System.Text.Json.Nodes;
using Onidev.Shield.Assistent.Tests.MiniTest;
using Onidev.Shield.Assistent.Werkzeuge;

namespace Onidev.Shield.Assistent.Tests;

public sealed class EingabePruefungTests
{
    private static readonly WerkzeugKatalog Katalog = new(new TestDatenQuelle(), new FakeDateisystem());

    private static IReadOnlyList<EingabeFeld> Felder(string werkzeug) =>
        Katalog.Definitionen.First(d => string.Equals(d.Name, werkzeug, StringComparison.Ordinal)).Felder;

    private static string? Fehler(string werkzeug, string? json)
    {
        var ok = EingabePruefung.Pruefen(json, Felder(werkzeug), out _, out var fehler);
        Pruefe.Gleich(ok, fehler is null, "Ergebnis und Fehlertext passen nicht zusammen.");
        return fehler;
    }

    [Test]
    public void LimitGrenzenUndTyp()
    {
        const string Bereich = "Das Feld „limit“ muss zwischen 1 und 50 sein.";
        Pruefe.Gleich(Bereich, Fehler(WerkzeugKatalog.FundeAuflisten, """{"limit":0}"""));
        Pruefe.Gleich(Bereich, Fehler(WerkzeugKatalog.FundeAuflisten, """{"limit":51}"""));
        Pruefe.Gleich(Bereich, Fehler(WerkzeugKatalog.FundeAuflisten, """{"limit":-3}"""));
        Pruefe.Gleich("Das Feld „limit“ muss eine ganze Zahl sein.", Fehler(WerkzeugKatalog.FundeAuflisten, """{"limit":"5"}"""));
        Pruefe.Gleich("Das Feld „limit“ muss eine ganze Zahl sein.", Fehler(WerkzeugKatalog.FundeAuflisten, """{"limit":5.5}"""));
        Pruefe.Gleich("Das Feld „limit“ muss eine ganze Zahl sein.", Fehler(WerkzeugKatalog.FundeAuflisten, """{"limit":1e40}"""));
        Pruefe.Null(Fehler(WerkzeugKatalog.FundeAuflisten, """{"limit":1}"""));
        Pruefe.Null(Fehler(WerkzeugKatalog.FundeAuflisten, """{"limit":50}"""));

        Pruefe.Wahr(EingabePruefung.Pruefen("""{"limit":7}""", Felder(WerkzeugKatalog.FundeAuflisten), out var eingabe, out _));
        Pruefe.Gleich(7L, eingabe.Zahl("limit"));
    }

    [Test]
    public void SchwereNurErlaubteWerte()
    {
        Pruefe.Null(Fehler(WerkzeugKatalog.FundeAuflisten, """{"schwere":["Kritisch","Hoch"]}"""));
        Pruefe.Null(Fehler(WerkzeugKatalog.FundeAuflisten, """{"schwere":[]}"""));
        Pruefe.Gleich("Ungültiger Wert für „schwere“. Erlaubt: Kritisch, Hoch, Mittel, Niedrig, Info.",
            Fehler(WerkzeugKatalog.FundeAuflisten, """{"schwere":["kritisch"]}"""));
        Pruefe.Gleich("Ungültiger Wert für „schwere“. Erlaubt: Kritisch, Hoch, Mittel, Niedrig, Info.",
            Fehler(WerkzeugKatalog.FundeAuflisten, """{"schwere":["Kritisch\u200B"]}"""));
        Pruefe.Gleich("Das Feld „schwere“ muss eine Liste von Texten sein.", Fehler(WerkzeugKatalog.FundeAuflisten, """{"schwere":"Kritisch"}"""));
        Pruefe.Gleich("Das Feld „schwere“ darf nur Texte enthalten.", Fehler(WerkzeugKatalog.FundeAuflisten, """{"schwere":[1]}"""));
        Pruefe.Gleich("Das Feld „schwere“ hat zu viele Einträge (höchstens 5).",
            Fehler(WerkzeugKatalog.FundeAuflisten, """{"schwere":["Info","Info","Info","Info","Info","Info"]}"""));
    }

    [Test]
    public void UnbekannteUndDoppelteFelder()
    {
        Pruefe.Gleich("Unbekanntes Feld „x“. Erlaubt: schwere, modul, suchtext, limit, bericht.",
            Fehler(WerkzeugKatalog.FundeAuflisten, """{"x":1}"""));
        Pruefe.Gleich("Unbekanntes Feld „Limit“. Erlaubt: schwere, modul, suchtext, limit, bericht.",
            Fehler(WerkzeugKatalog.FundeAuflisten, """{"Limit":1}"""));
        Pruefe.Gleich("Ungültiger Wert für „bericht“. Erlaubt: Scan, KomplettScan.",
            Fehler(WerkzeugKatalog.FundeAuflisten, """{"bericht":"komplettscan"}"""));
        Pruefe.Gleich("Ungültiger Wert für „bericht“. Erlaubt: Scan, KomplettScan.",
            Fehler(WerkzeugKatalog.FundDetails, """{"id":"BIB-0000000a","bericht":"ProjektScan"}"""));
        Pruefe.Gleich("Unbekanntes Feld „pfad“. Erlaubt: keine Felder.", Fehler(WerkzeugKatalog.ScanUebersicht, """{"pfad":"C:\\x"}"""));
        Pruefe.Gleich("Das Feld „limit“ kommt doppelt vor.", Fehler(WerkzeugKatalog.FundeAuflisten, """{"limit":1,"limit":2}"""));
    }

    [Test]
    public void UnsichtbareZeichenImFeldnamenWerdenSichtbar()
    {
        var fehler = Fehler(WerkzeugKatalog.FundeAuflisten, "{\"lim\u200Bit\":5}");
        Pruefe.Enthaelt("„lim⟦U+200B⟧it“", fehler);
        Pruefe.EnthaeltNicht("\u200B", fehler);
    }

    [Test]
    public void KeinObjektKeinJsonZuTiefZuGross()
    {
        Pruefe.Gleich("Die Eingabe muss ein JSON-Objekt sein.", Fehler(WerkzeugKatalog.FundeAuflisten, "[1]"));
        Pruefe.Gleich("Die Eingabe muss ein JSON-Objekt sein.", Fehler(WerkzeugKatalog.FundeAuflisten, "null"));
        Pruefe.Gleich("Die Eingabe muss ein JSON-Objekt sein.", Fehler(WerkzeugKatalog.FundeAuflisten, "\"text\""));
        Pruefe.Gleich("Die Eingabe ist kein gültiges JSON.", Fehler(WerkzeugKatalog.FundeAuflisten, "nix"));
        Pruefe.Gleich("Die Eingabe ist kein gültiges JSON.", Fehler(WerkzeugKatalog.FundeAuflisten, """{"limit":1,}"""));
        Pruefe.Gleich("Die Eingabe ist kein gültiges JSON.", Fehler(WerkzeugKatalog.FundeAuflisten, "{/* x */ \"limit\":1}"));
        Pruefe.Gleich("Die Eingabe ist kein gültiges JSON.", Fehler(WerkzeugKatalog.FundeAuflisten, """{"schwere":[[[[["Info"]]]]]}"""));
        Pruefe.Gleich("Die Eingabe ist zu groß.",
            Fehler(WerkzeugKatalog.FundeAuflisten, "{\"suchtext\":\"" + new string('a', EingabePruefung.MaxEingabeZeichen) + "\"}"));
        Pruefe.Null(Fehler(WerkzeugKatalog.ScanUebersicht, null));
        Pruefe.Null(Fehler(WerkzeugKatalog.ScanUebersicht, "  "));
        Pruefe.Null(Fehler(WerkzeugKatalog.ScanUebersicht, "{}"));
    }

    [Test]
    public void TextlaengenUndSteuerzeichen()
    {
        Pruefe.Gleich("Das Feld „suchtext“ ist zu lang (höchstens 200 Zeichen).",
            Fehler(WerkzeugKatalog.FundeAuflisten, "{\"suchtext\":\"" + new string('a', 201) + "\"}"));
        Pruefe.Gleich("Das Feld „modul“ ist zu lang (höchstens 100 Zeichen).",
            Fehler(WerkzeugKatalog.FundeAuflisten, "{\"modul\":\"" + new string('a', 101) + "\"}"));
        Pruefe.Gleich("Das Feld „suchtext“ enthält Steuerzeichen.", Fehler(WerkzeugKatalog.FundeAuflisten, """{"suchtext":"a\u0001b"}"""));
        Pruefe.Gleich("Das Feld „suchtext“ enthält Steuerzeichen.", Fehler(WerkzeugKatalog.FundeAuflisten, """{"suchtext":"a\nb"}"""));
        Pruefe.Gleich("Das Feld „pfad“ enthält Steuerzeichen.", Fehler(WerkzeugKatalog.DateiPruefen, """{"pfad":"C:\\a\u0000.exe"}"""));
        Pruefe.Gleich("Das Feld „id“ ist zu lang (höchstens 80 Zeichen).",
            Fehler(WerkzeugKatalog.FundDetails, "{\"id\":\"PERS-" + new string('a', 80) + "\"}"));
        Pruefe.Gleich("Das Feld „pfad“ ist zu lang (höchstens 2048 Zeichen).",
            Fehler(WerkzeugKatalog.DateiPruefen, "{\"pfad\":\"C:\\\\" + new string('a', 2050) + "\"}"));
    }

    [Test]
    public void PflichtfelderUndAbZeile()
    {
        Pruefe.Gleich("Das Pflichtfeld „id“ fehlt.", Fehler(WerkzeugKatalog.FundDetails, "{}"));
        Pruefe.Gleich("Das Pflichtfeld „pfad“ fehlt.", Fehler(WerkzeugKatalog.DateiPruefen, "{}"));
        Pruefe.Gleich("Das Pflichtfeld „pfad“ fehlt.", Fehler(WerkzeugKatalog.DateiAusschnitt, """{"ab_zeile":3}"""));
        Pruefe.Gleich("Das Feld „ab_zeile“ muss zwischen 1 und 100000000 sein.",
            Fehler(WerkzeugKatalog.DateiAusschnitt, """{"pfad":"C:\\x.txt","ab_zeile":0}"""));
        Pruefe.Gleich("Das Feld „id“ muss ein Text sein.", Fehler(WerkzeugKatalog.FundDetails, """{"id":12}"""));
        Pruefe.Null(Fehler(WerkzeugKatalog.DateiAusschnitt, """{"pfad":"C:\\x.txt","ab_zeile":100000000}"""));
    }

    [Test]
    public async Task UngueltigeEingabeWirdNichtAusgefuehrt()
    {
        var quelle = new TestDatenQuelle { Bericht = TestDaten.Bericht(TestDaten.Fund("PERS-1a2b3c4d", ort: @"C:\Users\Test\x.exe")) };
        var fs = new FakeDateisystem().Datei(@"C:\Users\Test\x.exe");
        var katalog = new WerkzeugKatalog(quelle, fs);

        foreach (var (werkzeug, json) in new[]
        {
            (WerkzeugKatalog.FundeAuflisten, """{"limit":0}"""),
            (WerkzeugKatalog.FundDetails, """{"id":"PERS-1a2b3c4d","x":1}"""),
            (WerkzeugKatalog.DateiPruefen, """{"pfad":["C:\\Users\\Test\\x.exe"]}"""),
            (WerkzeugKatalog.DateiAusschnitt, """{"pfad":"C:\\Users\\Test\\x.exe","ab_zeile":"1"}"""),
            (WerkzeugKatalog.ScanUebersicht, """{"alles":true}"""),
            (WerkzeugKatalog.QuarantaeneListe, "[]"),
        })
        {
            var ergebnis = await katalog.AusfuehrenAsync(werkzeug, json, CancellationToken.None);
            Pruefe.Wahr(ergebnis.IstFehler, werkzeug);
            TestDaten.Fehler(ergebnis.Inhalt);
        }

        Pruefe.Gleich(0, quelle.BerichtAufrufe, "Bei ungültiger Eingabe wird nichts gelesen.");
        Pruefe.Gleich(0, quelle.StatusAufrufe);
        Pruefe.Gleich(0, quelle.QuarantaeneAufrufe);
        Pruefe.Gleich(0, fs.Zugriffe);
        Pruefe.Gleich(0, fs.LaufwerkAufrufe);
    }

    [Test]
    public void SchemasSindStrikt()
    {
        Pruefe.Gleich(6, Katalog.Definitionen.Count);
        var verboten = new[] { "minimum", "maximum", "exclusiveMinimum", "exclusiveMaximum", "minLength", "maxLength", "minItems", "maxItems", "pattern", "format", "default" };
        foreach (var d in Katalog.Definitionen)
        {
            Pruefe.Wahr(d.Strikt, d.Name);
            var schema = d.Schema();
            Pruefe.Gleich("object", schema["type"]?.GetValue<string>(), d.Name);
            Pruefe.Falsch(schema["additionalProperties"]!.GetValue<bool>(), d.Name);
            Pruefe.IstTyp<JsonArray>(schema["required"], d.Name);
            var schluessel = new List<string>();
            Sammeln(schema, schluessel);
            foreach (var v in verboten)
            {
                Pruefe.Falsch(schluessel.Contains(v, StringComparer.Ordinal), $"{d.Name}: Schema enthält „{v}“.");
            }
            Pruefe.Wahr(d.Beschreibung.Length > 20, d.Name);
        }

        Pruefe.Folge(["id"], Pflicht(WerkzeugKatalog.FundDetails));
        Pruefe.Folge(["pfad"], Pflicht(WerkzeugKatalog.DateiPruefen));
        Pruefe.Folge(["pfad"], Pflicht(WerkzeugKatalog.DateiAusschnitt));
        Pruefe.Folge([], Pflicht(WerkzeugKatalog.FundeAuflisten));
        Pruefe.Folge([], Pflicht(WerkzeugKatalog.ScanUebersicht));

        var schwere = Katalog.Definitionen.First(d => d.Name == WerkzeugKatalog.FundeAuflisten).Schema()["properties"]!["schwere"]!;
        Pruefe.Gleich("array", schwere["type"]!.GetValue<string>());
        Pruefe.Folge(["Kritisch", "Hoch", "Mittel", "Niedrig", "Info"],
            schwere["items"]!["enum"]!.AsArray().Select(n => n!.GetValue<string>()));
        Pruefe.Gleich("integer",
            Katalog.Definitionen.First(d => d.Name == WerkzeugKatalog.FundeAuflisten).Schema()["properties"]!["limit"]!["type"]!.GetValue<string>());
    }

    private static List<string> Pflicht(string werkzeug) =>
        Katalog.Definitionen.First(d => d.Name == werkzeug).Schema()["required"]!.AsArray().Select(n => n!.GetValue<string>()).ToList();

    private static void Sammeln(JsonNode? knoten, List<string> schluessel)
    {
        switch (knoten)
        {
            case JsonObject o:
                foreach (var (name, wert) in o)
                {
                    schluessel.Add(name);
                    Sammeln(wert, schluessel);
                }
                break;
            case JsonArray a:
                foreach (var e in a)
                {
                    Sammeln(e, schluessel);
                }
                break;
        }
    }
}
