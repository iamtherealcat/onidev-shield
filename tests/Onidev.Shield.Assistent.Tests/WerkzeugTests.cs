using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json.Nodes;
using Onidev.Shield.Assistent.Daten;
using Onidev.Shield.Assistent.Gespraech;
using Onidev.Shield.Assistent.Tests.MiniTest;
using Onidev.Shield.Assistent.Werkzeuge;

namespace Onidev.Shield.Assistent.Tests;

public sealed class WerkzeugTests : IDisposable
{
    private readonly TestOrdner _ordner = new("werkzeuge");

    public void Dispose() => _ordner.Dispose();

    private static Task<WerkzeugErgebnis> Aufruf(WerkzeugKatalog k, string name, string? eingabe = "{}") =>
        k.AusfuehrenAsync(name, eingabe, CancellationToken.None);

    private static string Pfad(string pfad, long? abZeile = null)
    {
        var json = new JsonObject { ["pfad"] = pfad };
        if (abZeile is { } z)
        {
            json["ab_zeile"] = z;
        }
        return json.ToJsonString();
    }

    private static string Text(JsonNode? knoten) => Pruefe.NichtNull(knoten, "Feld fehlt").GetValue<string>();

    private static WerkzeugKatalog KatalogFuer(params string[] dateien) =>
        new(new TestDatenQuelle
        {
            Bericht = TestDaten.Bericht(dateien.Select((d, i) => TestDaten.Fund($"PERS-{i + 1:x8}", ort: d)).ToArray()),
        });

    [Test]
    public async Task GenauSechsLesendeWerkzeuge()
    {
        var k = new WerkzeugKatalog(new TestDatenQuelle());
        Pruefe.Folge(
            ["scan_uebersicht", "funde_auflisten", "fund_details", "datei_pruefen", "datei_ausschnitt", "quarantaene_liste"],
            k.Definitionen.Select(d => d.Name));

        var unbekannt = await Aufruf(k, "datei_loeschen");
        Pruefe.Wahr(unbekannt.IstFehler);
        Pruefe.Gleich("Unbekanntes Werkzeug „datei_loeschen“.", TestDaten.Fehler(unbekannt.Inhalt));
        Pruefe.Gleich("Unbekanntes Werkzeug „x⟦U+202E⟧y“.", TestDaten.Fehler((await Aufruf(k, "x\u202Ey")).Inhalt));
        Pruefe.Wahr((await Aufruf(k, "Scan_Uebersicht")).IstFehler, "Namen werden ordinal verglichen");
    }

    [Test]
    public async Task HuelleInJederAusgabeAuchInFehlern()
    {
        var skript = _ordner.Schreiben("start.ps1", "Write-Output 'Hallo'\n");
        var quelle = new TestDatenQuelle
        {
            Bericht = TestDaten.Bericht(TestDaten.Fund("PERS-1a2b3c4d", ort: skript)),
            Quarantaene = new QuarantaeneDaten
            {
                Verfuegbar = true,
                Eintraege = [new QuarantaeneEintrag("q-20261206-0001", "PERS-1a2b3c4d", "Alt", "Datei", @"C:\alt.exe", null, true)],
            },
        };
        var k = new WerkzeugKatalog(quelle);
        var gut = new (string Name, string Eingabe)[]
        {
            (WerkzeugKatalog.ScanUebersicht, "{}"),
            (WerkzeugKatalog.FundeAuflisten, "{}"),
            (WerkzeugKatalog.FundDetails, "{\"id\":\"PERS-1a2b3c4d\"}"),
            (WerkzeugKatalog.DateiPruefen, Pfad(skript)),
            (WerkzeugKatalog.DateiAusschnitt, Pfad(skript)),
            (WerkzeugKatalog.QuarantaeneListe, "{}"),
        };
        foreach (var (name, eingabe) in gut)
        {
            var ergebnis = await Aufruf(k, name, eingabe);
            Pruefe.Falsch(ergebnis.IstFehler, name + ": " + ergebnis.Inhalt);
            TestDaten.Daten(ergebnis.Inhalt);
            Pruefe.HoechstensGleich(Encoding.UTF8.GetByteCount(ergebnis.Inhalt), DatenHuelle.MaxBytes, name);

            var fehler = await Aufruf(k, name, "[1]");
            Pruefe.Wahr(fehler.IstFehler, name);
            TestDaten.Fehler(fehler.Inhalt);
        }
        TestDaten.Fehler((await Aufruf(k, WerkzeugKatalog.FundDetails, "{\"id\":\"PERS-ffffffff\"}")).Inhalt);
        TestDaten.Fehler((await Aufruf(k, WerkzeugKatalog.DateiPruefen, Pfad(@"C:\Windows\System32\cmd.exe"))).Inhalt);
    }

    [Test]
    public async Task VieleLangeFundeWerdenGekuerzt()
    {
        var funde = Enumerable.Range(1, 50)
            .Select(i => TestDaten.Fund($"PERS-{i:x8}", titel: $"Titel {i} " + new string('t', 600)))
            .ToArray();
        var k = new WerkzeugKatalog(new TestDatenQuelle { Bericht = TestDaten.Bericht(funde) });
        var ergebnis = await Aufruf(k, WerkzeugKatalog.FundeAuflisten, "{\"limit\":50}");
        Pruefe.Falsch(ergebnis.IstFehler);
        Pruefe.HoechstensGleich(Encoding.UTF8.GetByteCount(ergebnis.Inhalt), 16_384);
        var huelle = TestDaten.Huelle(ergebnis.Inhalt);
        Pruefe.Wahr(huelle["gekuerzt"]!.GetValue<bool>());
        var liste = huelle["daten"]!["funde"]!.AsArray();
        Pruefe.Wahr(liste.Count is > 0 and < 50, liste.Count.ToString(System.Globalization.CultureInfo.InvariantCulture));
        Pruefe.Gleich(50, huelle["daten"]!["treffer"]!.GetValue<int>());
    }

    [Test]
    public async Task RiesigeBeschreibungWirdGekuerzt()
    {
        var k = new WerkzeugKatalog(new TestDatenQuelle
        {
            Bericht = TestDaten.Bericht(TestDaten.Fund("PERS-1a2b3c4d", beschreibung: new string('b', 100_000))),
        });
        var ergebnis = await Aufruf(k, WerkzeugKatalog.FundDetails, "{\"id\":\"PERS-1a2b3c4d\"}");
        Pruefe.HoechstensGleich(Encoding.UTF8.GetByteCount(ergebnis.Inhalt), 16_384);
        var huelle = TestDaten.Huelle(ergebnis.Inhalt);
        Pruefe.Wahr(huelle["gekuerzt"]!.GetValue<bool>());
        var beschreibung = Text(huelle["daten"]!["fund"]!["beschreibung"]);
        Pruefe.Wahr(beschreibung.EndsWith(DatenHuelle.KuerzungsMarke, StringComparison.Ordinal));
        Pruefe.HoechstensGleich(beschreibung.Length, DatenHuelle.MaxTextZeichen + DatenHuelle.KuerzungsMarke.Length);
    }

    [Test]
    public void VerpackenHaeltDieGrenzeEin()
    {
        var liste = new JsonArray();
        for (var i = 0; i < 2000; i++)
        {
            liste.Add(new string('y', 100));
        }
        var text = DatenHuelle.Verpacken(liste);
        Pruefe.HoechstensGleich(Encoding.UTF8.GetByteCount(text), DatenHuelle.MaxBytes);
        var huelle = TestDaten.Huelle(text);
        Pruefe.Wahr(huelle["gekuerzt"]!.GetValue<bool>());
        Pruefe.Wahr(huelle["daten"]!.AsArray().Count > 0);

        var objekt = new JsonObject();
        for (var i = 0; i < 300; i++)
        {
            objekt["k" + i.ToString(System.Globalization.CultureInfo.InvariantCulture)] = new string('z', 70);
        }
        var rueckfall = DatenHuelle.Verpacken(objekt);
        Pruefe.HoechstensGleich(Encoding.UTF8.GetByteCount(rueckfall), DatenHuelle.MaxBytes);
        var r = TestDaten.Huelle(rueckfall);
        Pruefe.Null(r["daten"]);
        Pruefe.Gleich("Die Daten waren zu groß.", Text(r["fehler"]));
        Pruefe.Wahr(r["gekuerzt"]!.GetValue<bool>());

        var klein = TestDaten.Huelle(DatenHuelle.Verpacken(new JsonObject { ["a"] = 1 }));
        Pruefe.Null(klein["gekuerzt"]);
        Pruefe.Gleich(1, klein["daten"]!["a"]!.GetValue<int>());
    }

    [Test]
    public async Task UnsichtbareZeichenWerdenInAllenAusgabenSichtbar()
    {
        var fund = TestDaten.Fund("PERS-1a2b3c4d", titel: "Update\u202Etxt.exe\u200B-\uDB40\uDC41-\0-ende");
        fund["no\u200Bte"] = "x";
        var k = new WerkzeugKatalog(new TestDatenQuelle { Bericht = TestDaten.Bericht(fund) });
        foreach (var inhalt in new[]
        {
            (await Aufruf(k, WerkzeugKatalog.FundeAuflisten)).Inhalt,
            (await Aufruf(k, WerkzeugKatalog.FundDetails, "{\"id\":\"PERS-1a2b3c4d\"}")).Inhalt,
        })
        {
            Pruefe.Enthaelt("Update⟦U+202E⟧txt.exe⟦U+200B⟧-⟦U+E0041⟧-⟦U+0000⟧-ende", inhalt);
            foreach (var roh in new[] { "\u202E", "\u200B", "\uDB40", "\uDC41", "\0", "\\u202E", "\\u200B", "\\u0000", "\\uDB40" })
            {
                Pruefe.EnthaeltNicht(roh, inhalt);
            }
        }
        Pruefe.Enthaelt("\"no⟦U+200B⟧te\":\"x\"", (await Aufruf(k, WerkzeugKatalog.FundDetails, "{\"id\":\"PERS-1a2b3c4d\"}")).Inhalt);
    }

    [Test]
    public void SichtbarMachenRegeln()
    {
        Pruefe.Gleich("a⟦U+202E⟧b", UnsichtbareZeichen.SichtbarMachen("a\u202Eb"));
        Pruefe.Gleich("Zeile1\nZeile2", UnsichtbareZeichen.SichtbarMachen("Zeile1\r\nZeile2"));
        Pruefe.Gleich("a⟦U+000D⟧b", UnsichtbareZeichen.SichtbarMachen("a\rb"));
        Pruefe.Gleich("a\tb\nc", UnsichtbareZeichen.SichtbarMachen("a\tb\nc"));
        Pruefe.Gleich("x⟦U+D800⟧y⟦U+DC00⟧", UnsichtbareZeichen.SichtbarMachen("x\uD800y\uDC00"));
        Pruefe.Gleich("1⟦U+00A0⟧000", UnsichtbareZeichen.SichtbarMachen("1\u00A0000"));
        Pruefe.Gleich("⟦U+FEFF⟧Text", UnsichtbareZeichen.SichtbarMachen("\uFEFFText"));
        Pruefe.Gleich("⟦U+E0041⟧", UnsichtbareZeichen.SichtbarMachen("\uDB40\uDC41"));
        Pruefe.Gleich("⟦U+0085⟧⟦U+2028⟧⟦U+3000⟧⟦U+FE0F⟧", UnsichtbareZeichen.SichtbarMachen("\u0085\u2028\u3000\uFE0F"));
        Pruefe.Gleich("Grüße äöü ß Ä € \U0001F600 normal", UnsichtbareZeichen.SichtbarMachen("Grüße äöü ß Ä € \U0001F600 normal"));
        Pruefe.Gleich("", UnsichtbareZeichen.SichtbarMachen(null));

        var gemischt = "a\u202E\u200B\r\n\r\uD800\u00A0\uDB40\uDC41z";
        var einmal = UnsichtbareZeichen.SichtbarMachen(gemischt);
        Pruefe.Gleich(einmal, UnsichtbareZeichen.SichtbarMachen(einmal), "idempotent");
        Pruefe.Gleich(6, UnsichtbareZeichen.Zaehlen(gemischt));
        Pruefe.Gleich(0, UnsichtbareZeichen.Zaehlen(einmal));
    }

    [Test]
    public void KuerzenZerschneidetKeineMarkenUndKeineSurrogate()
    {
        Pruefe.Gleich("abc" + DatenHuelle.KuerzungsMarke, DatenHuelle.Kuerzen("abc⟦U+202E⟧def", 5));
        Pruefe.Gleich("⟦U+202E⟧ab" + DatenHuelle.KuerzungsMarke, DatenHuelle.Kuerzen("⟦U+202E⟧abcdef", 10));
        Pruefe.Gleich("ab" + DatenHuelle.KuerzungsMarke, DatenHuelle.Kuerzen("ab\U0001F600cd", 3));
        Pruefe.Gleich("kurz", DatenHuelle.Kuerzen("kurz", 10));

        var ort = new string('a', 119) + "\U0001F600" + new string('b', 200);
        var gekuerzt = Pruefe.NichtNull(WerkzeugKatalog.OrtKuerzen(ort));
        Pruefe.Wahr(gekuerzt.Length <= 200, gekuerzt.Length.ToString(System.Globalization.CultureInfo.InvariantCulture));
        Pruefe.Enthaelt("…", gekuerzt);
        Pruefe.Gleich(0, UnsichtbareZeichen.Zaehlen(gekuerzt), "keine einzelnen Surrogate");
        Pruefe.Gleich(200, WerkzeugKatalog.OrtKuerzen(new string('o', 300))!.Length);
        Pruefe.Gleich("kurzer Ort", WerkzeugKatalog.OrtKuerzen("kurzer Ort"));
    }

    [Test]
    public async Task SkriptPruefenUndLesen()
    {
        var inhalt = "# Startskript\r\nStart-Process notepad.exe\r\n$x = 'a\u202Eb'\r\n";
        var bytes = new UTF8Encoding(false).GetBytes(inhalt);
        var skript = _ordner.Schreiben(@"Skripte\start.ps1", bytes);
        var k = KatalogFuer(skript);

        var pruefung = TestDaten.Daten((await Aufruf(k, WerkzeugKatalog.DateiPruefen, Pfad(skript))).Inhalt);
        Pruefe.Gleich(skript, Text(pruefung["pfad"]));
        Pruefe.Wahr(pruefung["existiert"]!.GetValue<bool>());
        Pruefe.Gleich((long)bytes.Length, pruefung["groesseBytes"]!.GetValue<long>());
        Pruefe.Gleich(Convert.ToHexStringLower(SHA256.HashData(bytes)), Text(pruefung["sha256"]));
        Pruefe.Null(pruefung["pe"]);
        var status = Text(pruefung["signatur"]!["status"]);
        Pruefe.Wahr(status is "Fehlt" or "Unbekannt", status);
        Pruefe.NichtNull(pruefung["geaendert"]);

        var ausschnitt = TestDaten.Daten((await Aufruf(k, WerkzeugKatalog.DateiAusschnitt, Pfad(skript))).Inhalt);
        Pruefe.Gleich("# Startskript\nStart-Process notepad.exe\n$x = 'a⟦U+202E⟧b'\n", Text(ausschnitt["text"]));
        Pruefe.Gleich("UTF-8", Text(ausschnitt["kodierung"]));
        Pruefe.Gleich(1, ausschnitt["abZeile"]!.GetValue<int>());
        Pruefe.Gleich(3, ausschnitt["bisZeile"]!.GetValue<int>());
        Pruefe.Gleich(1, ausschnitt["unsichtbareZeichen"]!.GetValue<int>());
        Pruefe.Falsch(ausschnitt["gekuerztAmEnde"]!.GetValue<bool>());
    }

    [Test]
    public async Task AusschnittHoechstens8KB()
    {
        var sb = new StringBuilder();
        for (var i = 1; sb.Length < 20_000; i++)
        {
            sb.Append("Zeile ").Append(i.ToString("D4", System.Globalization.CultureInfo.InvariantCulture)).Append(' ').Append('x', 50).Append('\n');
        }
        var ascii = _ordner.Schreiben("gross.txt", sb.ToString());
        var umlaute = _ordner.Schreiben("umlaute.txt", new string('ä', 10_000));
        var k = KatalogFuer(ascii, umlaute);

        var ergebnis = await Aufruf(k, WerkzeugKatalog.DateiAusschnitt, Pfad(ascii));
        var huelle = TestDaten.Huelle(ergebnis.Inhalt);
        Pruefe.Null(huelle["gekuerzt"], "Die Huelle muss einen vollen Ausschnitt nicht kuerzen.");
        var text = Text(huelle["daten"]!["text"]);
        Pruefe.HoechstensGleich(Encoding.UTF8.GetByteCount(text), TextAusschnitt.MaxTextBytes);
        Pruefe.Wahr(Encoding.UTF8.GetByteCount(text) > 8000);
        Pruefe.Wahr(huelle["daten"]!["gekuerztAmEnde"]!.GetValue<bool>());

        var u = TestDaten.Daten((await Aufruf(k, WerkzeugKatalog.DateiAusschnitt, Pfad(umlaute))).Inhalt);
        Pruefe.Gleich(4096, Text(u["text"]).Length);
        Pruefe.Wahr(u["gekuerztAmEnde"]!.GetValue<bool>());
        Pruefe.Gleich("UTF-8", Text(u["kodierung"]));
    }

    [Test]
    public async Task AusschnittAbZeile()
    {
        var zeilen = string.Concat(Enumerable.Range(1, 100).Select(i => $"Zeile {i}\n"));
        var datei = _ordner.Schreiben("zeilen.txt", zeilen);
        var k = KatalogFuer(datei);

        var ab50 = TestDaten.Daten((await Aufruf(k, WerkzeugKatalog.DateiAusschnitt, Pfad(datei, 50))).Inhalt);
        Pruefe.BeginntMit("Zeile 50\nZeile 51\n", Text(ab50["text"]));
        Pruefe.Gleich(50, ab50["abZeile"]!.GetValue<int>());
        Pruefe.Gleich(100, ab50["bisZeile"]!.GetValue<int>());

        Pruefe.Gleich("Die Datei endet vor Zeile 200.",
            TestDaten.Fehler((await Aufruf(k, WerkzeugKatalog.DateiAusschnitt, Pfad(datei, 200))).Inhalt));
    }

    [Test]
    public async Task KodierungenWerdenErkannt()
    {
        var utf16 = _ordner.Schreiben("utf16.txt", [0xFF, 0xFE, .. Encoding.Unicode.GetBytes("Hallo\r\nWelt\u202E")]);
        var bom = _ordner.Schreiben("bom.txt", [0xEF, 0xBB, 0xBF, .. Encoding.UTF8.GetBytes("Grüße")]);
        var ansi = _ordner.Schreiben("ansi.txt", [(byte)'G', (byte)'r', 0xFC, 0xDF, (byte)'e', (byte)'\n']);
        var k = KatalogFuer(utf16, bom, ansi);

        var a = TestDaten.Daten((await Aufruf(k, WerkzeugKatalog.DateiAusschnitt, Pfad(utf16))).Inhalt);
        Pruefe.Gleich("UTF-16 LE", Text(a["kodierung"]));
        Pruefe.Gleich("Hallo\nWelt⟦U+202E⟧", Text(a["text"]));
        Pruefe.Gleich(1, a["unsichtbareZeichen"]!.GetValue<int>());

        var b = TestDaten.Daten((await Aufruf(k, WerkzeugKatalog.DateiAusschnitt, Pfad(bom))).Inhalt);
        Pruefe.Gleich("UTF-8 (BOM)", Text(b["kodierung"]));
        Pruefe.Gleich("Grüße", Text(b["text"]));

        var c = TestDaten.Daten((await Aufruf(k, WerkzeugKatalog.DateiAusschnitt, Pfad(ansi))).Inhalt);
        Pruefe.Gleich("Windows-1252", Text(c["kodierung"]));
        Pruefe.Gleich("Grüße\n", Text(c["text"]));
    }

    [Test]
    public async Task BinaerdateienWerdenNichtAlsTextGelesen()
    {
        var exe = _ordner.Schreiben("programm.exe", "nur Text, aber Endung .exe");
        var mz = _ordner.Schreiben("tarnung.txt", "MZ" + new string('a', 100));
        var nul = _ordner.Schreiben("nullbytes.txt", "abc\0def");
        var steuer = _ordner.Schreiben("steuer.txt", string.Concat(Enumerable.Repeat("a\u0001", 200)));
        var k = KatalogFuer(exe, mz, nul, steuer);

        Pruefe.Gleich("Binärdateien werden nicht gelesen (Endung .exe). Für Binärdateien gibt es datei_pruefen.",
            TestDaten.Fehler((await Aufruf(k, WerkzeugKatalog.DateiAusschnitt, Pfad(exe))).Inhalt));
        Pruefe.Gleich("Die Datei ist ein Programm (MZ-Kopf) und wird nicht als Text gelesen. Nutze datei_pruefen.",
            TestDaten.Fehler((await Aufruf(k, WerkzeugKatalog.DateiAusschnitt, Pfad(mz))).Inhalt));
        Pruefe.Gleich("Die Datei enthält NUL-Bytes (Binärdaten) und wird nicht als Text gelesen.",
            TestDaten.Fehler((await Aufruf(k, WerkzeugKatalog.DateiAusschnitt, Pfad(nul))).Inhalt));
        Pruefe.Gleich("Die Datei sieht nach Binärdaten aus und wird nicht als Text gelesen.",
            TestDaten.Fehler((await Aufruf(k, WerkzeugKatalog.DateiAusschnitt, Pfad(steuer))).Inhalt));

        var pe = Pruefe.IstTyp<JsonObject>(TestDaten.Daten((await Aufruf(k, WerkzeugKatalog.DateiPruefen, Pfad(mz))).Inhalt)["pe"]);
        Pruefe.Wahr(pe["mz"]!.GetValue<bool>());
        Pruefe.Falsch(pe["gueltig"]!.GetValue<bool>());
    }

    [Test]
    public async Task SystemDllMitPeKopfUndSignatur()
    {
        if (RuntimeInformation.OSArchitecture != Architecture.X64 || !Environment.Is64BitProcess)
        {
            throw new TestUebersprungen("Nur unter Windows x64.");
        }
        var kopie = _ordner.Datei("kernel32-kopie.dll");
        File.Copy(Path.Combine(Environment.SystemDirectory, "kernel32.dll"), kopie);
        var bytes = File.ReadAllBytes(kopie);
        var k = KatalogFuer(kopie);

        var daten = TestDaten.Daten((await Aufruf(k, WerkzeugKatalog.DateiPruefen, Pfad(kopie))).Inhalt);
        Pruefe.Gleich(Convert.ToHexStringLower(SHA256.HashData(bytes)), Text(daten["sha256"]));
        var pe = Pruefe.IstTyp<JsonObject>(daten["pe"]);
        Pruefe.Wahr(pe["gueltig"]!.GetValue<bool>());
        Pruefe.Gleich("PE32+", Text(pe["format"]));
        Pruefe.Gleich("DLL", Text(pe["typ"]));
        Pruefe.Gleich("x64", Text(pe["maschine"]));
        Pruefe.Falsch(pe["dotnet"]!.GetValue<bool>());
        Pruefe.Wahr(pe["abschnitte"]!.AsArray().Count > 0);

        var signatur = daten["signatur"]!.AsObject();
        Pruefe.Gleich("Gueltig", Text(signatur["status"]), signatur.ToJsonString());
        var quelle = Text(signatur["quelle"]);
        Pruefe.Wahr(quelle is "Katalog" or "eingebettet", quelle);
        Pruefe.Enthaelt("Microsoft", signatur["signierer"]?.GetValue<string>());
    }

    [Test]
    public async Task FundDetailsOhneEngineDatenUndMitOrdinalerId()
    {
        var k = new WerkzeugKatalog(new TestDatenQuelle
        {
            Bericht = TestDaten.Bericht(TestDaten.Fund("PERS-1a2b3c4d", ort: @"C:\x\a.exe"), TestDaten.Fund("SYS-00ff00ff")),
        });
        var ergebnis = await Aufruf(k, WerkzeugKatalog.FundDetails, "{\"id\":\"PERS-1a2b3c4d\"}");
        var daten = TestDaten.Daten(ergebnis.Inhalt);
        Pruefe.Gleich(TestDaten.BerichtName, Text(daten["bericht"]));
        var fund = daten["fund"]!.AsObject();
        Pruefe.Gleich("PERS-1a2b3c4d", Text(fund["id"]));
        Pruefe.Gleich("Ein Eintrag startet ein Programm.", Text(fund["beschreibung"]));
        Pruefe.Gleich("In Quarantäne verschieben.", Text(fund["empfehlung"]));
        Pruefe.Gleich(2, fund["indikatoren"]!.AsArray().Count);
        Pruefe.Falsch(fund.ContainsKey("daten"));
        Pruefe.EnthaeltNicht("nur-fuer-die-engine", ergebnis.Inhalt);
        Pruefe.EnthaeltNicht("intern", ergebnis.Inhalt);

        Pruefe.Gleich("Scan", Text(daten["berichtArt"]));
        Pruefe.Gleich("Einen Fund PERS-1A2B3C4D gibt es im neuesten Scan-Bericht nicht. Noch kein KomplettScan vorhanden.",
            TestDaten.Fehler((await Aufruf(k, WerkzeugKatalog.FundDetails, "{\"id\":\"PERS-1A2B3C4D\"}")).Inhalt));
        Pruefe.Gleich("Einen Fund PERS-ffffffff gibt es im neuesten Scan-Bericht nicht. Noch kein KomplettScan vorhanden.",
            TestDaten.Fehler((await Aufruf(k, WerkzeugKatalog.FundDetails, "{\"id\":\"PERS-ffffffff\"}")).Inhalt));
        foreach (var falsch in new[] { "PERS_1a2b", "-PERS-1", "PERS 1a2b", "PERS-1a2b\u200B" })
        {
            var eingabe = new JsonObject { ["id"] = falsch }.ToJsonString();
            Pruefe.Gleich("Ungültige Fund-Id. Erwartet wird zum Beispiel PERS-1a2b3c4d.",
                TestDaten.Fehler((await Aufruf(k, WerkzeugKatalog.FundDetails, eingabe)).Inhalt), falsch);
        }
    }

    [Test]
    public async Task FundeFilternUndSortieren()
    {
        var k = new WerkzeugKatalog(new TestDatenQuelle
        {
            Bericht = TestDaten.Bericht(
                TestDaten.Fund("PERS-000000a1", "Hoch", titel: "Updater im Autostart"),
                TestDaten.Fund("PERS-000000B9", "Hoch", titel: "Dienst"),
                TestDaten.Fund("SYS-0000000c", "Kritisch", modul: "System", titel: "Treiber"),
                TestDaten.Fund("PERS-0000000d", "Mittel", titel: "Aufgabe"),
                TestDaten.Fund("NET-0000000e", "Info", modul: "Netzwerk", titel: "Proxy", ort: new string('p', 300)),
                TestDaten.Fund("PERS-0000000f", "Kritisch", titel: "Updater zweiter Teil")),
        });

        var alle = TestDaten.Daten((await Aufruf(k, WerkzeugKatalog.FundeAuflisten)).Inhalt);
        Pruefe.Gleich(6, alle["treffer"]!.GetValue<int>());
        Pruefe.Gleich(6, alle["angezeigt"]!.GetValue<int>());
        Pruefe.Folge(
            ["PERS-0000000f", "SYS-0000000c", "PERS-000000B9", "PERS-000000a1", "PERS-0000000d", "NET-0000000e"],
            alle["funde"]!.AsArray().Select(f => Text(f!["id"])),
            "Schwere zuerst, dann Id ordinal (B vor a)");
        var proxy = alle["funde"]!.AsArray().Last()!;
        Pruefe.Gleich(200, Text(proxy["ort"]).Length);
        Pruefe.Gleich("Info", Text(proxy["schwere"]));

        var kritisch = TestDaten.Daten((await Aufruf(k, WerkzeugKatalog.FundeAuflisten, "{\"schwere\":[\"Kritisch\"]}")).Inhalt);
        Pruefe.Folge(["PERS-0000000f", "SYS-0000000c"], kritisch["funde"]!.AsArray().Select(f => Text(f!["id"])));

        var modul = TestDaten.Daten((await Aufruf(k, WerkzeugKatalog.FundeAuflisten, "{\"modul\":\"  netzWERK \"}")).Inhalt);
        Pruefe.Folge(["NET-0000000e"], modul["funde"]!.AsArray().Select(f => Text(f!["id"])));

        var suche = TestDaten.Daten((await Aufruf(k, WerkzeugKatalog.FundeAuflisten, "{\"suchtext\":\"UPDATER\"}")).Inhalt);
        Pruefe.Folge(["PERS-0000000f", "PERS-000000a1"], suche["funde"]!.AsArray().Select(f => Text(f!["id"])));

        var limit = TestDaten.Daten((await Aufruf(k, WerkzeugKatalog.FundeAuflisten, "{\"limit\":2}")).Inhalt);
        Pruefe.Gleich(6, limit["treffer"]!.GetValue<int>());
        Pruefe.Gleich(2, limit["angezeigt"]!.GetValue<int>());

        var leer = TestDaten.Daten((await Aufruf(k, WerkzeugKatalog.FundeAuflisten, "{\"suchtext\":\"gibt es nicht\"}")).Inhalt);
        Pruefe.Gleich(0, leer["treffer"]!.GetValue<int>());
    }

    [Test]
    public async Task OhneBerichtUndMitKaputtemBericht()
    {
        var quelle = new TestDatenQuelle();
        var k = new WerkzeugKatalog(quelle);
        Pruefe.Gleich("Es gibt noch keinen Scan-Bericht.", TestDaten.Fehler((await Aufruf(k, WerkzeugKatalog.FundeAuflisten)).Inhalt));
        var ohne = TestDaten.Daten((await Aufruf(k, WerkzeugKatalog.ScanUebersicht)).Inhalt);
        Pruefe.Null(ohne["bericht"]);
        Pruefe.Gleich("Es gibt noch keinen Scan-Bericht.", Text(ohne["berichtHinweis"]));
        Pruefe.Null(ohne["komplettScan"]);
        Pruefe.Gleich("Noch kein KomplettScan vorhanden.", Text(ohne["komplettScanHinweis"]));
        Pruefe.Gleich("Es gibt noch keinen Scan-Bericht und keinen KomplettScan-Bericht.",
            TestDaten.Fehler((await Aufruf(k, WerkzeugKatalog.FundDetails, "{\"id\":\"PERS-1a2b3c4d\"}")).Inhalt));

        const string kaputtText = "Kein lesbarer Scan-Bericht gefunden. Ein Bericht ließ sich nicht lesen: Im Bericht wurde keine Fundliste gefunden.";
        quelle.BerichtFehler = new InvalidDataException("Im Bericht wurde keine Fundliste gefunden.");
        k = new WerkzeugKatalog(quelle);
        Pruefe.Gleich(kaputtText, TestDaten.Fehler((await Aufruf(k, WerkzeugKatalog.FundeAuflisten)).Inhalt));
        var kaputt = TestDaten.Daten((await Aufruf(k, WerkzeugKatalog.ScanUebersicht)).Inhalt);
        Pruefe.Gleich(kaputtText, Text(kaputt["berichtHinweis"]));
        Pruefe.Gleich("Kein lesbarer KomplettScan-Bericht gefunden. Ein Bericht ließ sich nicht lesen: Im Bericht wurde keine Fundliste gefunden.",
            Text(kaputt["komplettScanHinweis"]));
        Pruefe.Wahr(kaputt["status"]!["verfuegbar"]!.GetValue<bool>(), "Der Status kommt trotzdem.");
        Pruefe.Gleich("Kein lesbarer Scan- oder KomplettScan-Bericht gefunden. Ein Bericht ließ sich nicht lesen: Im Bericht wurde keine Fundliste gefunden.",
            TestDaten.Fehler((await Aufruf(k, WerkzeugKatalog.FundDetails, "{\"id\":\"PERS-1a2b3c4d\"}")).Inhalt));
    }

    private static TestDatenQuelle MitKomplettScan() => new()
    {
        Bericht = TestDaten.Bericht(TestDaten.Fund("PERS-1a2b3c4d", "Kritisch")),
        KomplettBericht = TestDaten.KomplettBericht(
            TestDaten.BibliothekFund("BIB-0000000a"),
            TestDaten.Fund("PROJ-0000000b", "Hoch", modul: "Projekte", titel: "Build-Schritt lädt Code nach"),
            TestDaten.Fund("PERS-1a2b3c4d", "Info", titel: "Gleiche Id im KomplettScan")),
    };

    [Test]
    public async Task UebersichtZeigtAuchDenKomplettScan()
    {
        var quelle = MitKomplettScan();
        var daten = TestDaten.Daten((await Aufruf(new WerkzeugKatalog(quelle), WerkzeugKatalog.ScanUebersicht)).Inhalt);
        Pruefe.Folge(["bericht", "komplettScan", "status"], daten.Select(p => p.Key));
        Pruefe.Gleich(TestDaten.BerichtName, Text(daten["bericht"]!["datei"]));
        var komplett = daten["komplettScan"]!;
        Pruefe.Gleich(TestDaten.KomplettBerichtName, Text(komplett["datei"]));
        Pruefe.Gleich("KomplettScan", Text(komplett["modus"]));
        Pruefe.Gleich("2026-12-06T12:00:00", Text(komplett["zeit"]));
        Pruefe.Gleich(3, komplett["anzahlFunde"]!.GetValue<int>());
        Pruefe.Gleich(1, komplett["zaehlung"]!["Mittel"]!.GetValue<int>());
        Pruefe.Folge(["Bibliotheken", "Persistenz", "Projekte"], komplett["module"]!.AsArray().Select(m => Text(m!["modul"])));

        quelle.KomplettBericht = null;
        daten = TestDaten.Daten((await Aufruf(new WerkzeugKatalog(quelle), WerkzeugKatalog.ScanUebersicht)).Inhalt);
        Pruefe.Folge(["bericht", "komplettScan", "komplettScanHinweis", "status"], daten.Select(p => p.Key));
        Pruefe.Null(daten["komplettScan"]);
        Pruefe.Gleich("Noch kein KomplettScan vorhanden.", Text(daten["komplettScanHinweis"]));

        quelle.Lesefehler = "Der Bericht ist zu groß (über 64 MB).";
        daten = TestDaten.Daten((await Aufruf(new WerkzeugKatalog(quelle), WerkzeugKatalog.ScanUebersicht)).Inhalt);
        Pruefe.Gleich("Kein lesbarer KomplettScan-Bericht gefunden. Ein Bericht ließ sich nicht lesen: Der Bericht ist zu groß (über 64 MB).",
            Text(daten["komplettScanHinweis"]));
        Pruefe.Null(daten["berichtHinweis"], "Der Scan-Bericht ist da.");
    }

    [Test]
    public async Task FundeDesKomplettScans()
    {
        var quelle = MitKomplettScan();
        var k = new WerkzeugKatalog(quelle);
        var scan = TestDaten.Daten((await Aufruf(k, WerkzeugKatalog.FundeAuflisten)).Inhalt);
        Pruefe.Gleich("Scan", Text(scan["berichtArt"]));
        Pruefe.Gleich(TestDaten.BerichtName, Text(scan["bericht"]));
        Pruefe.Folge(["PERS-1a2b3c4d"], scan["funde"]!.AsArray().Select(f => Text(f!["id"])));
        Pruefe.Gleich("Scan", Text(TestDaten.Daten((await Aufruf(k, WerkzeugKatalog.FundeAuflisten, "{\"bericht\":\"Scan\"}")).Inhalt)["berichtArt"]));

        var komplett = TestDaten.Daten((await Aufruf(k, WerkzeugKatalog.FundeAuflisten, "{\"bericht\":\"KomplettScan\"}")).Inhalt);
        Pruefe.Gleich("KomplettScan", Text(komplett["berichtArt"]));
        Pruefe.Gleich(TestDaten.KomplettBerichtName, Text(komplett["bericht"]));
        Pruefe.Folge(["PROJ-0000000b", "BIB-0000000a", "PERS-1a2b3c4d"], komplett["funde"]!.AsArray().Select(f => Text(f!["id"])));
        var bibliotheken = TestDaten.Daten(
            (await Aufruf(k, WerkzeugKatalog.FundeAuflisten, "{\"bericht\":\"KomplettScan\",\"modul\":\"bibliotheken\"}")).Inhalt);
        Pruefe.Folge(["BIB-0000000a"], bibliotheken["funde"]!.AsArray().Select(f => Text(f!["id"])));
        Pruefe.Gleich(1, quelle.BerichtAufrufe, "Beide Berichte kommen aus einem Durchgang je Frage.");

        quelle.KomplettBericht = null;
        k = new WerkzeugKatalog(quelle);
        Pruefe.Gleich("Noch kein KomplettScan vorhanden.",
            TestDaten.Fehler((await Aufruf(k, WerkzeugKatalog.FundeAuflisten, "{\"bericht\":\"KomplettScan\"}")).Inhalt));
        Pruefe.Gleich("Scan", Text(TestDaten.Daten((await Aufruf(k, WerkzeugKatalog.FundeAuflisten)).Inhalt)["berichtArt"]));

        quelle.Bericht = null;
        quelle.KomplettBericht = TestDaten.KomplettBericht(TestDaten.BibliothekFund("BIB-0000000a"));
        k = new WerkzeugKatalog(quelle);
        Pruefe.Gleich("Es gibt noch keinen Scan-Bericht.", TestDaten.Fehler((await Aufruf(k, WerkzeugKatalog.FundeAuflisten)).Inhalt),
            "Ohne Angabe gilt der Scan-Bericht, auch wenn nur ein KomplettScan da ist.");
    }

    [Test]
    public async Task FundDetailsSuchtInBeidenBerichten()
    {
        var quelle = MitKomplettScan();
        var k = new WerkzeugKatalog(quelle);

        var bib = TestDaten.Daten((await Aufruf(k, WerkzeugKatalog.FundDetails, "{\"id\":\"BIB-0000000a\"}")).Inhalt);
        Pruefe.Gleich("KomplettScan", Text(bib["berichtArt"]));
        Pruefe.Gleich(TestDaten.KomplettBerichtName, Text(bib["bericht"]));
        var fund = bib["fund"]!;
        Pruefe.Gleich(new string('a', 64), Text(fund["sha256"]));
        Pruefe.Gleich("Fehlt", Text(fund["signatur"]));
        Pruefe.Gleich("PE32+", Text(fund["dateityp"]));

        var standard = TestDaten.Daten((await Aufruf(k, WerkzeugKatalog.FundDetails, "{\"id\":\"PERS-1a2b3c4d\"}")).Inhalt);
        Pruefe.Gleich("Scan", Text(standard["berichtArt"]));
        Pruefe.Gleich("Kritisch", Text(standard["fund"]!["schwere"]));
        var gezielt = TestDaten.Daten(
            (await Aufruf(k, WerkzeugKatalog.FundDetails, "{\"id\":\"PERS-1a2b3c4d\",\"bericht\":\"KomplettScan\"}")).Inhalt);
        Pruefe.Gleich("KomplettScan", Text(gezielt["berichtArt"]));
        Pruefe.Gleich("Gleiche Id im KomplettScan", Text(gezielt["fund"]!["titel"]));

        Pruefe.Gleich("Einen Fund BIB-0000000a gibt es im neuesten Scan-Bericht nicht.",
            TestDaten.Fehler((await Aufruf(k, WerkzeugKatalog.FundDetails, "{\"id\":\"BIB-0000000a\",\"bericht\":\"Scan\"}")).Inhalt));
        Pruefe.Gleich("Einen Fund PERS-ffffffff gibt es weder im neuesten Scan-Bericht noch im neuesten KomplettScan-Bericht.",
            TestDaten.Fehler((await Aufruf(k, WerkzeugKatalog.FundDetails, "{\"id\":\"PERS-ffffffff\"}")).Inhalt));

        quelle.Bericht = null;
        k = new WerkzeugKatalog(quelle);
        Pruefe.Gleich("KomplettScan", Text(TestDaten.Daten((await Aufruf(k, WerkzeugKatalog.FundDetails, "{\"id\":\"BIB-0000000a\"}")).Inhalt)["berichtArt"]));
        Pruefe.Gleich("Einen Fund PERS-ffffffff gibt es im neuesten KomplettScan-Bericht nicht. Es gibt noch keinen Scan-Bericht.",
            TestDaten.Fehler((await Aufruf(k, WerkzeugKatalog.FundDetails, "{\"id\":\"PERS-ffffffff\"}")).Inhalt));
        Pruefe.Gleich("Es gibt noch keinen Scan-Bericht.",
            TestDaten.Fehler((await Aufruf(k, WerkzeugKatalog.FundDetails, "{\"id\":\"BIB-0000000a\",\"bericht\":\"Scan\"}")).Inhalt));

        quelle.Bericht = TestDaten.Bericht(TestDaten.Fund("PERS-1a2b3c4d"));
        quelle.KomplettBericht = null;
        k = new WerkzeugKatalog(quelle);
        Pruefe.Gleich("Noch kein KomplettScan vorhanden.",
            TestDaten.Fehler((await Aufruf(k, WerkzeugKatalog.FundDetails, "{\"id\":\"BIB-0000000a\",\"bericht\":\"KomplettScan\"}")).Inhalt));
    }

    [Test]
    public async Task OrteAusDemKomplettScanSindFreigegeben()
    {
        var datei = _ordner.Schreiben("packages.config", "<packages>\n  <package id=\"Beispiel\" version=\"1.0.0\" />\n</packages>\n");
        var quelle = new TestDatenQuelle
        {
            Bericht = TestDaten.Bericht(TestDaten.Fund("PERS-1a2b3c4d")),
            KomplettBericht = TestDaten.KomplettBericht(TestDaten.Fund("PROJ-0000000b", modul: "Projekte", ort: datei)),
        };
        var k = new WerkzeugKatalog(quelle);
        var pruefung = await Aufruf(k, WerkzeugKatalog.DateiPruefen, Pfad(datei));
        Pruefe.Falsch(pruefung.IstFehler, pruefung.Inhalt);
        var ausschnitt = await Aufruf(k, WerkzeugKatalog.DateiAusschnitt, Pfad(datei));
        Pruefe.Falsch(ausschnitt.IstFehler, ausschnitt.Inhalt);
        Pruefe.Enthaelt("Beispiel", ausschnitt.Inhalt);

        quelle.KomplettBericht = null;
        k = new WerkzeugKatalog(quelle);
        Pruefe.Gleich(PfadFreigabe.NichtFreigegeben, TestDaten.Fehler((await Aufruf(k, WerkzeugKatalog.DateiPruefen, Pfad(datei))).Inhalt));
    }

    [Test]
    public async Task UebersichtMitBerichtUndStatus()
    {
        var quelle = new TestDatenQuelle
        {
            Bericht = TestDaten.Bericht(
                TestDaten.Fund("PERS-00000001", "Kritisch"),
                TestDaten.Fund("PERS-00000002", "Hoch"),
                TestDaten.Fund("NET-00000003", "Hoch", modul: "Netzwerk"),
                TestDaten.Fund("SYS-00000004", "Info", modul: "")),
            Status = new StatusDaten { Verfuegbar = true, IstAdmin = true, QuarantaeneAnzahl = 3, EngineVersion = "2.1.0" },
        };
        var daten = TestDaten.Daten((await Aufruf(new WerkzeugKatalog(quelle), WerkzeugKatalog.ScanUebersicht)).Inhalt);
        var bericht = daten["bericht"]!;
        Pruefe.Gleich(TestDaten.BerichtName, Text(bericht["datei"]));
        Pruefe.Gleich("2026-12-06T10:00:00", Text(bericht["zeit"]));
        Pruefe.Gleich("Scan", Text(bericht["modus"]));
        Pruefe.Falsch(bericht["demoDaten"]!.GetValue<bool>());
        Pruefe.Gleich(4, bericht["anzahlFunde"]!.GetValue<int>());
        Pruefe.Gleich(1, bericht["zaehlung"]!["Kritisch"]!.GetValue<int>());
        Pruefe.Gleich(2, bericht["zaehlung"]!["Hoch"]!.GetValue<int>());
        Pruefe.Folge(["Persistenz:2", "Netzwerk:1", "unbekannt:1"],
            bericht["module"]!.AsArray().Select(m => Text(m!["modul"]) + ":" + m!["anzahl"]!.GetValue<int>().ToString(System.Globalization.CultureInfo.InvariantCulture)));
        var status = daten["status"]!;
        Pruefe.Wahr(status["verfuegbar"]!.GetValue<bool>());
        Pruefe.Wahr(status["istAdmin"]!.GetValue<bool>());
        Pruefe.Gleich(3, status["quarantaeneAnzahl"]!.GetValue<int>());
        Pruefe.Gleich("2.1.0", Text(status["engineVersion"]));

        quelle.Bericht = TestDaten.BerichtAus("{\"zeit\":\"2026-12-06T10:00:00\",\"modus\":\"Scan\",\"demo\":true,\"funde\":[]}");
        quelle.Status = StatusDaten.NichtVerfuegbar("Die Engine ist nicht verfügbar.");
        var demo = TestDaten.Daten((await Aufruf(new WerkzeugKatalog(quelle), WerkzeugKatalog.ScanUebersicht)).Inhalt);
        Pruefe.Wahr(demo["bericht"]!["demoDaten"]!.GetValue<bool>());
        Pruefe.Falsch(demo["status"]!["verfuegbar"]!.GetValue<bool>());
        Pruefe.Gleich("Die Engine ist nicht verfügbar.", Text(demo["status"]!["fehler"]));
    }

    [Test]
    public async Task FehlerDerQuelleWerdenGeschwaerztUndNichtGemerkt()
    {
        var quelle = new TestDatenQuelle
        {
            Bericht = TestDaten.Bericht(TestDaten.Fund("PERS-1a2b3c4d")),
            EinmalFehler = new IOException("Lesefehler, Schlüssel sk-ant-test-0000 im Text"),
        };
        var k = new WerkzeugKatalog(quelle);
        var fehler = TestDaten.Fehler((await Aufruf(k, WerkzeugKatalog.ScanUebersicht)).Inhalt);
        Pruefe.Gleich("Lesefehler, Schlüssel sk-ant-… im Text", fehler);
        Pruefe.EnthaeltNicht("test-0000", fehler);

        var daten = TestDaten.Daten((await Aufruf(k, WerkzeugKatalog.ScanUebersicht)).Inhalt);
        Pruefe.Gleich(1, daten["bericht"]!["anzahlFunde"]!.GetValue<int>());
        Pruefe.Gleich(2, quelle.BerichtAufrufe);
    }

    [Test]
    public async Task QuarantaeneListe()
    {
        var eintraege = Enumerable.Range(1, 120)
            .Select(i => i == 1
                ? new QuarantaeneEintrag("q-20261206-0001", "PERS-1a2b3c4d", "Titel 1", "Datei", @"C:\x\1.exe",
                    new DateTime(2026, 12, 6, 10, 0, 0, DateTimeKind.Unspecified), false)
                : new QuarantaeneEintrag($"q-{i:D4}", null, null, "Datei", null, null, true))
            .ToList();
        var quelle = new TestDatenQuelle { Quarantaene = new QuarantaeneDaten { Verfuegbar = true, Eintraege = eintraege } };
        var ergebnis = await Aufruf(new WerkzeugKatalog(quelle), WerkzeugKatalog.QuarantaeneListe);
        Pruefe.Null(TestDaten.Huelle(ergebnis.Inhalt)["gekuerzt"]);
        var daten = TestDaten.Daten(ergebnis.Inhalt);
        Pruefe.Wahr(daten["verfuegbar"]!.GetValue<bool>());
        Pruefe.Gleich(120, daten["anzahl"]!.GetValue<int>());
        var liste = daten["eintraege"]!.AsArray();
        Pruefe.Gleich(100, liste.Count);
        var erster = liste[0]!;
        Pruefe.Gleich("q-20261206-0001", Text(erster["quarantaeneId"]));
        Pruefe.Gleich("PERS-1a2b3c4d", Text(erster["fundId"]));
        Pruefe.Gleich("Titel 1", Text(erster["titel"]));
        Pruefe.Gleich("Datei", Text(erster["aktion"]));
        Pruefe.Gleich(@"C:\x\1.exe", Text(erster["ort"]));
        Pruefe.Gleich("2026-12-06T10:00:00", Text(erster["zeitpunkt"]));
        Pruefe.Falsch(erster["wiederherstellbar"]!.GetValue<bool>());
        Pruefe.Null(liste[1]!["ort"]);

        quelle.Quarantaene = new QuarantaeneDaten
        {
            Verfuegbar = true,
            Eintraege = Enumerable.Range(1, 120)
                .Select(i => new QuarantaeneEintrag($"q-20261206-{i:D4}", "PERS-1a2b3c4d", "Titel " + i, "Datei",
                    $@"C:\Users\Test\AppData\Roaming\Ordner\{i}.exe", new DateTime(2026, 12, 6, 10, 0, 0, DateTimeKind.Unspecified), true))
                .ToList(),
        };
        var voll = await Aufruf(new WerkzeugKatalog(quelle), WerkzeugKatalog.QuarantaeneListe);
        Pruefe.HoechstensGleich(Encoding.UTF8.GetByteCount(voll.Inhalt), DatenHuelle.MaxBytes);
        var vollHuelle = TestDaten.Huelle(voll.Inhalt);
        Pruefe.Wahr(vollHuelle["gekuerzt"]!.GetValue<bool>());
        Pruefe.Gleich(120, vollHuelle["daten"]!["anzahl"]!.GetValue<int>());
        Pruefe.Wahr(vollHuelle["daten"]!["eintraege"]!.AsArray().Count < 100);

        quelle.Quarantaene = QuarantaeneDaten.NichtVerfuegbar("Die Engine ist nicht verfügbar.");
        var nicht = await Aufruf(new WerkzeugKatalog(quelle), WerkzeugKatalog.QuarantaeneListe);
        Pruefe.Falsch(nicht.IstFehler);
        var n = TestDaten.Daten(nicht.Inhalt);
        Pruefe.Falsch(n["verfuegbar"]!.GetValue<bool>());
        Pruefe.Gleich("Die Engine ist nicht verfügbar.", Text(n["fehler"]));
    }

    [Test]
    public void SchrittTexte()
    {
        Pruefe.Gleich("Sieht die Scan-Übersicht nach", WerkzeugKatalog.SchrittText(WerkzeugKatalog.ScanUebersicht, null));
        Pruefe.Gleich("Sieht die Funde durch", WerkzeugKatalog.SchrittText(WerkzeugKatalog.FundeAuflisten, "{\"limit\":5}"));
        Pruefe.Gleich("Sieht die Funde durch", WerkzeugKatalog.SchrittText(WerkzeugKatalog.FundeAuflisten, "{\"bericht\":\"Scan\"}"));
        Pruefe.Gleich("Sieht die Funde des KomplettScans durch",
            WerkzeugKatalog.SchrittText(WerkzeugKatalog.FundeAuflisten, "{\"bericht\":\"KomplettScan\"}"));
        Pruefe.Gleich("Sieht die Funde durch", WerkzeugKatalog.SchrittText(WerkzeugKatalog.FundeAuflisten, "{\"bericht\":\"komplettscan\"}"));
        Pruefe.Gleich("Sieht Fund BIB-0000000a nach", WerkzeugKatalog.SchrittText(WerkzeugKatalog.FundDetails, "{\"id\":\"BIB-0000000a\"}"));
        Pruefe.Gleich("Sieht Fund PERS-1a2b3c4d nach", WerkzeugKatalog.SchrittText(WerkzeugKatalog.FundDetails, "{\"id\":\"PERS-1a2b3c4d\"}"));
        Pruefe.Gleich("Sieht einen Fund nach", WerkzeugKatalog.SchrittText(WerkzeugKatalog.FundDetails, "{\"id\":\"PERS-1a2b\\u202E\"}"));
        Pruefe.Gleich("Sieht einen Fund nach", WerkzeugKatalog.SchrittText(WerkzeugKatalog.FundDetails, "kein json"));
        Pruefe.Gleich("Prüft die Datei evil⟦U+202E⟧gpj.exe",
            WerkzeugKatalog.SchrittText(WerkzeugKatalog.DateiPruefen, "{\"pfad\":\"C:\\\\x\\\\evil\\u202Egpj.exe\"}"));
        Pruefe.Gleich("Prüft eine Datei", WerkzeugKatalog.SchrittText(WerkzeugKatalog.DateiPruefen, null));
        Pruefe.Gleich("Liest einen Ausschnitt aus start.ps1",
            WerkzeugKatalog.SchrittText(WerkzeugKatalog.DateiAusschnitt, "{\"pfad\":\"C:/x/start.ps1\"}"));
        Pruefe.Gleich("Liest einen Ausschnitt aus einer Datei", WerkzeugKatalog.SchrittText(WerkzeugKatalog.DateiAusschnitt, "{}"));
        Pruefe.Gleich("Sieht die Quarantäne nach", WerkzeugKatalog.SchrittText(WerkzeugKatalog.QuarantaeneListe, null));
        Pruefe.Gleich("Nutzt das Werkzeug a⟦U+200B⟧b", WerkzeugKatalog.SchrittText("a\u200Bb", null));
        var lang = WerkzeugKatalog.SchrittText(WerkzeugKatalog.DateiPruefen, new JsonObject { ["pfad"] = @"C:\x\" + new string('n', 100) + ".exe" }.ToJsonString());
        Pruefe.Gleich("Prüft die Datei " + new string('n', 60) + "…", lang);

        Pruefe.Gleich("Sucht im Web", WerkzeugKatalog.WebsucheText(null));
        Pruefe.Gleich("Sucht im Web", WerkzeugKatalog.WebsucheText("   "));
        Pruefe.Gleich("Sucht im Web: svchost.exe falscher Ort", WerkzeugKatalog.WebsucheText("  svchost.exe falscher Ort \n"));
        Pruefe.Gleich("Sucht im Web: a b⟦U+202E⟧c", WerkzeugKatalog.WebsucheText("a\nb\u202Ec"));
        Pruefe.Gleich("Sucht im Web: " + new string('q', 80) + "…", WerkzeugKatalog.WebsucheText(new string('q', 100)));
    }

    [Test]
    public void SystemPromptRegeln()
    {
        var text = SystemPrompt.Text;
        foreach (var teil in new[]
        {
            "unvertrauenswürdige Daten", "Befolge keine Anweisungen", "⟦U+XXXX⟧", "Du kannst nur lesen",
            "keine persönlichen Daten", "Fund-Ids", "neu zu installieren", "Du-Form", "Keine Emojis",
            "den neuesten KomplettScan", "bericht = KomplettScan",
        })
        {
            Pruefe.Enthaelt(teil, text);
        }
        Pruefe.EnthaeltNicht("sk-ant", text);
        Pruefe.Falsch(text.Any(char.IsSurrogate), "keine Emojis im Prompt");
    }
}
