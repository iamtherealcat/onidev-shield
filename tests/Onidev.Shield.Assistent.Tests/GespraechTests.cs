using System.Collections;
using System.Net;
using System.Net.Http;
using System.Net.Sockets;
using System.Reflection;
using Onidev.Shield.Assistent.Gespraech;
using Onidev.Shield.Assistent.Tests.MiniTest;
using Onidev.Shield.Assistent.Werkzeuge;

namespace Onidev.Shield.Assistent.Tests;

public sealed class GespraechTests
{
    private static readonly TimeSpan Zeitlimit = TimeSpan.FromSeconds(10);

    private sealed class Aufbau
    {
        public Aufbau(IAssistentTransport? transport = null)
        {
            Quelle = new TestDatenQuelle
            {
                Bericht = TestDaten.Bericht(TestDaten.Fund("PERS-1a2b3c4d", "Kritisch", titel: "Updater im Autostart")),
            };
            Transport = new FakeTransport();
            Steuerung = new GespraechsSteuerung(transport ?? Transport, new WerkzeugKatalog(Quelle, new FakeDateisystem()));
        }

        public TestDatenQuelle Quelle { get; }

        public FakeTransport Transport { get; }

        public FakeSitzung Sitzung => Transport.Sitzung;

        public GespraechsSteuerung Steuerung { get; }

        public IReadOnlyList<VerlaufEintrag> Eintraege => Steuerung.Verlauf.Eintraege;

        public HinweisEintrag LetzterHinweis => Pruefe.IstTyp<HinweisEintrag>(Eintraege[^1]);

        public Task FragenAsync(string frage = "Was ist mit meinem PC los?", AssistentModell? modell = null, bool websuche = true) =>
            Steuerung.FrageStellenAsync(frage, modell ?? AssistentModelle.Fable, websuche);
    }

    private static ZugEnde Fertig => new(ZugEndeGrund.Fertig);

    private static ZugEnde WerkzeugeNoetig => new(ZugEndeGrund.WerkzeugErgebnisseNoetig);

    [Test]
    public void VerlaufLaesstSichVonAussenNichtAendern()
    {
        var verlauf = new GespraechsVerlauf();
        var eintrag = new NutzerNachricht("Hallo");
        verlauf.Hinzufuegen(eintrag);
        var liste = (IList<VerlaufEintrag>)verlauf.Eintraege;
        Pruefe.Wirft<NotSupportedException>(() => liste.Add(new NutzerNachricht("x")));
        Pruefe.Wirft<NotSupportedException>(() => liste.RemoveAt(0));
        Pruefe.Wirft<NotSupportedException>(() => liste[0] = new NutzerNachricht("ersetzt"));
        Pruefe.Wirft<NotSupportedException>(() => liste.Insert(0, new NutzerNachricht("davor")));
        Pruefe.Wirft<NotSupportedException>(() => ((IList)verlauf.Eintraege).Clear());
        Pruefe.Gleich(1, verlauf.Eintraege.Count);
        Pruefe.Wahr(ReferenceEquals(eintrag, verlauf.Eintraege[0]));

        var methoden = typeof(GespraechsVerlauf)
            .GetMethods(BindingFlags.Instance | BindingFlags.Public | BindingFlags.NonPublic | BindingFlags.DeclaredOnly)
            .Where(m => !m.IsSpecialName)
            .Select(m => m.Name);
        Pruefe.Folge(["Hinzufuegen"], methoden);
        Pruefe.Null(typeof(ClaudeAntwort).GetProperty(nameof(ClaudeAntwort.Text))!.SetMethod);
        Pruefe.Null(typeof(NutzerNachricht).GetProperty(nameof(NutzerNachricht.Text))!.SetMethod);
    }

    [Test]
    public void AntworttextWaechstNurAmEnde()
    {
        var antwort = new ClaudeAntwort(AssistentModelle.Fable, istFortsetzung: false);
        var meldungen = 0;
        antwort.Geaendert += _ => meldungen++;
        Pruefe.Falsch(antwort.PufferUebernehmen(), "Leerer Puffer ändert nichts.");
        antwort.Puffern("Hallo ");
        antwort.Puffern("");
        Pruefe.Gleich("", antwort.Text, "Erst beim Übernehmen sichtbar.");
        Pruefe.Wahr(antwort.HatPuffer);
        Pruefe.Wahr(antwort.PufferUebernehmen());
        antwort.Puffern("Welt");
        antwort.StatusSetzen(AntwortStatus.Fertig);
        Pruefe.Gleich("Hallo Welt", antwort.Text);
        Pruefe.Gleich(AntwortStatus.Fertig, antwort.Status);
        Pruefe.Gleich(3, meldungen);
        antwort.StatusSetzen(AntwortStatus.Fertig);
        Pruefe.Gleich(3, meldungen, "Gleicher Status meldet nichts.");
    }

    [Test]
    public async Task SzenarioMitFundeAuflisten()
    {
        var t = new Aufbau();
        t.Sitzung
            .Zug(new TextDelta("Ich sehe "), new TextDelta("nach."), new NutzungEreignis(100, 20, 0, 0),
                new WerkzeugAufruf("toolu_01", WerkzeugKatalog.FundeAuflisten, "{\"schwere\":[\"Kritisch\"]}"), WerkzeugeNoetig)
            .Zug(new TextDelta("Fund PERS-1a2b3c4d ist kritisch."), new NutzungEreignis(200, 50, 10, 5), Fertig);
        var meldungen = 0;
        t.Steuerung.ZustandGeaendert += (_, _) => meldungen++;

        await t.FragenAsync();

        Pruefe.Falsch(t.Steuerung.Laeuft);
        Pruefe.Wahr(t.Steuerung.HatSitzung);
        Pruefe.Wahr(meldungen >= 2);
        Pruefe.Folge(["NutzerNachricht", "ClaudeAntwort", "WerkzeugSchritt", "ClaudeAntwort"], t.Eintraege.Select(e => e.GetType().Name));
        Pruefe.Gleich("Was ist mit meinem PC los?", ((NutzerNachricht)t.Eintraege[0]).Text);
        var erste = (ClaudeAntwort)t.Eintraege[1];
        Pruefe.Gleich("Ich sehe nach.", erste.Text);
        Pruefe.Gleich(AntwortStatus.Fertig, erste.Status);
        Pruefe.Falsch(erste.IstFortsetzung);
        Pruefe.Gleich(AssistentModelle.Fable, erste.Modell);
        var schritt = (WerkzeugSchritt)t.Eintraege[2];
        Pruefe.Gleich("Sieht die Funde durch", schritt.Text);
        Pruefe.Falsch(schritt.IstServerWerkzeug);
        var zweite = (ClaudeAntwort)t.Eintraege[3];
        Pruefe.Gleich("Fund PERS-1a2b3c4d ist kritisch.", zweite.Text);
        Pruefe.Wahr(zweite.IstFortsetzung);

        Pruefe.Gleich(2, t.Sitzung.Eingaben.Count);
        Pruefe.Gleich(new FrageEingabe("Was ist mit meinem PC los?"), t.Sitzung.Eingaben[0]);
        var antwort = Pruefe.IstTyp<WerkzeugErgebnisEingabe>(t.Sitzung.Eingaben[1]).Antworten.Single();
        Pruefe.Gleich("toolu_01", antwort.AufrufId);
        Pruefe.Falsch(antwort.IstFehler);
        var daten = TestDaten.Daten(antwort.Inhalt);
        Pruefe.Gleich("PERS-1a2b3c4d", daten["funde"]![0]!["id"]!.GetValue<string>());

        Pruefe.Gleich("Verbrauch dieses Gesprächs: 315 Tokens Eingabe, 70 Tokens Ausgabe", t.Steuerung.Verbrauch.Text());

        var optionen = t.Transport.Starts.Single();
        Pruefe.Gleich(AssistentModelle.Fable, optionen.Modell);
        Pruefe.Gleich("claude-fable-5-2", optionen.Modell.Id);
        Pruefe.Wahr(optionen.WebsucheErlaubt);
        Pruefe.Gleich("high", optionen.Effort);
        Pruefe.Gleich(SystemPrompt.Text, optionen.SystemPrompt);
        Pruefe.Gleich(6, optionen.Werkzeuge.Count);
        Pruefe.Wahr(optionen.Werkzeuge.All(w => w.Strikt));
    }

    [Test]
    public async Task WerkzeugfehlerGehenAlsIsErrorZurueck()
    {
        var t = new Aufbau();
        t.Sitzung
            .Zug(new WerkzeugAufruf("toolu_a", WerkzeugKatalog.FundDetails, "{\"id\":\"PERS-ffffffff\"}"),
                new WerkzeugAufruf("toolu_b", "datei_loeschen", "{}"),
                new WerkzeugAufruf("toolu_c", WerkzeugKatalog.ScanUebersicht, "{}"), WerkzeugeNoetig)
            .Zug(new TextDelta("Fertig."), Fertig);
        await t.FragenAsync();
        var antworten = Pruefe.IstTyp<WerkzeugErgebnisEingabe>(t.Sitzung.Eingaben[1]).Antworten;
        Pruefe.Folge(["toolu_a", "toolu_b", "toolu_c"], antworten.Select(a => a.AufrufId));
        Pruefe.Folge([true, true, false], antworten.Select(a => a.IstFehler));
        foreach (var a in antworten)
        {
            TestDaten.Huelle(a.Inhalt);
        }
        Pruefe.Folge(["Sieht Fund PERS-ffffffff nach", "Nutzt das Werkzeug datei_loeschen", "Sieht die Scan-Übersicht nach"],
            t.Eintraege.OfType<WerkzeugSchritt>().Select(s => s.Text));
    }

    [Test]
    public async Task WebsucheAlsGedimmteZeile()
    {
        var t = new Aufbau();
        t.Sitzung.Zug(new TextDelta("Erst "), new ServerWerkzeugSchritt(WerkzeugKatalog.WebsucheText("svchost.exe AppData")),
            new TextDelta("dann."), Fertig);
        await t.FragenAsync();
        Pruefe.Folge(["NutzerNachricht", "ClaudeAntwort", "WerkzeugSchritt", "ClaudeAntwort"], t.Eintraege.Select(e => e.GetType().Name));
        var schritt = (WerkzeugSchritt)t.Eintraege[2];
        Pruefe.Wahr(schritt.IstServerWerkzeug);
        Pruefe.Gleich("Sucht im Web: svchost.exe AppData", schritt.Text);
        Pruefe.Gleich("dann.", ((ClaudeAntwort)t.Eintraege[3]).Text);
    }

    [Test]
    public async Task VerlaufBleibtBeiWeiterenFragenErhalten()
    {
        var t = new Aufbau();
        t.Sitzung.Zug(new TextDelta("Erste Antwort."), Fertig).Zug(new TextDelta("Zweite Antwort."), Fertig);
        await t.FragenAsync("Erste Frage");
        var vorher = t.Eintraege.ToList();
        var texte = vorher.OfType<ClaudeAntwort>().Select(a => a.Text).ToList();
        await t.FragenAsync("Zweite Frage", AssistentModelle.Opus);

        Pruefe.Gleich(vorher.Count + 2, t.Eintraege.Count);
        for (var i = 0; i < vorher.Count; i++)
        {
            Pruefe.Wahr(ReferenceEquals(vorher[i], t.Eintraege[i]), $"Eintrag {i} wurde ersetzt.");
        }
        Pruefe.Folge(texte, vorher.OfType<ClaudeAntwort>().Select(a => a.Text));
        Pruefe.Gleich(AssistentModelle.Opus, ((ClaudeAntwort)t.Eintraege[^1]).Modell);

        Pruefe.Gleich(1, t.Transport.Starts.Count);
        Pruefe.Gleich(AssistentModelle.Opus, t.Sitzung.Optionen.Single().Modell);
    }

    [Test]
    public async Task OptionenNurBeiAenderung()
    {
        var t = new Aufbau();
        t.Sitzung.Zug(Fertig).Zug(Fertig).Zug(Fertig).Zug(Fertig);
        await t.FragenAsync("a", AssistentModelle.Fable, websuche: true);
        await t.FragenAsync("b", AssistentModelle.Fable, websuche: true);
        Pruefe.Gleich(0, t.Sitzung.Optionen.Count);
        await t.FragenAsync("c", AssistentModelle.Fable, websuche: false);
        Pruefe.Gleich(1, t.Sitzung.Optionen.Count);
        Pruefe.Falsch(t.Sitzung.Optionen[0].WebsucheErlaubt);
        await t.FragenAsync("d", AssistentModelle.Fable, websuche: false);
        Pruefe.Gleich(1, t.Sitzung.Optionen.Count);

        var mit = new SitzungsOptionen(AssistentModelle.Fable, true, SystemPrompt.Text, t.Transport.Starts[0].Werkzeuge);
        Pruefe.Gleich(mit.VorspannHash(), (mit with { }).VorspannHash());
        Pruefe.Gleich(16, mit.VorspannHash().Length);
        Pruefe.Ungleich(mit.VorspannHash(), (mit with { WebsucheErlaubt = false }).VorspannHash());
        Pruefe.Ungleich(mit.VorspannHash(), (mit with { SystemPrompt = SystemPrompt.Text + " " }).VorspannHash());
        Pruefe.Gleich(mit.VorspannHash(), (mit with { Modell = AssistentModelle.Opus }).VorspannHash());
    }

    [Test]
    public async Task AblehnungUnterFableBietetOpusAn()
    {
        var t = new Aufbau();
        t.Sitzung.Zug(new TextDelta("Dazu "), new ZugEnde(ZugEndeGrund.Abgelehnt) { Kategorie = "cyber" });
        await t.FragenAsync("Wie funktioniert dieser Schädling?");
        var antwort = (ClaudeAntwort)t.Eintraege[1];
        Pruefe.Gleich(AntwortStatus.Abgelehnt, antwort.Status);
        var hinweis = t.LetzterHinweis;
        Pruefe.Gleich(HinweisArt.Ablehnung, hinweis.Art);
        Pruefe.Gleich("Claude hat diese Anfrage abgelehnt (Kategorie „cyber“: Cybersicherheit).", hinweis.Text);
        Pruefe.Gleich(AssistentModelle.Opus, hinweis.WiederholungsModell);
        Pruefe.Gleich("Wie funktioniert dieser Schädling?", hinweis.WiederholungsFrage);
        Pruefe.Null(Pruefe.IstTyp<NutzerNachricht>(t.Eintraege[0]).WiederholtMit);

        t.Sitzung.Zug(new TextDelta("Einschätzung."), Fertig);
        await t.Steuerung.FrageStellenAsync(hinweis.WiederholungsFrage!, hinweis.WiederholungsModell!, websucheErlaubt: true, wiederholung: true);
        var wiederholt = Pruefe.IstTyp<NutzerNachricht>(t.Eintraege[3]);
        Pruefe.Gleich("Wie funktioniert dieser Schädling?", wiederholt.Text);
        Pruefe.Gleich(AssistentModelle.Opus, wiederholt.WiederholtMit);
        Pruefe.Gleich(AssistentModelle.Opus, Pruefe.IstTyp<ClaudeAntwort>(t.Eintraege[4]).Modell);
        Pruefe.Gleich(AssistentModelle.Opus, t.Sitzung.Optionen.Single().Modell, "Dieselbe Sitzung, nur andere Optionen.");
        Pruefe.Null(Pruefe.IstTyp<NutzerNachricht>(t.Eintraege[0]).WiederholtMit, "Die erste Frage bleibt unverändert.");

        var opus = new Aufbau();
        opus.Sitzung.Zug(new ZugEnde(ZugEndeGrund.Abgelehnt) { Kategorie = "bio" });
        await opus.FragenAsync("Frage", AssistentModelle.Opus);
        Pruefe.Null(opus.LetzterHinweis.WiederholungsModell, "Unter Opus kein Angebot.");
        Pruefe.Gleich(HinweisArt.Ablehnung, opus.LetzterHinweis.Art);
    }

    [Test]
    public void AblehnungsKategorien()
    {
        Pruefe.Gleich("Claude hat diese Anfrage abgelehnt (Kategorie „bio“: biologische Risiken).", FehlerAbbildung.AblehnungsText("bio"));
        Pruefe.Gleich("Claude hat diese Anfrage abgelehnt (Kategorie „general_harms“: allgemeine Schäden).",
            FehlerAbbildung.AblehnungsText("general_harms"));
        Pruefe.Gleich("Claude hat diese Anfrage abgelehnt (Kategorie „reasoning_extraction“: Auslesen des Denkvorgangs).",
            FehlerAbbildung.AblehnungsText("reasoning_extraction"));
        Pruefe.Gleich("Claude hat diese Anfrage abgelehnt (Kategorie „neu_2027“).", FehlerAbbildung.AblehnungsText("neu_2027"));
        Pruefe.Gleich("Claude hat diese Anfrage abgelehnt (Kategorie ohne Angabe).", FehlerAbbildung.AblehnungsText(null));
        Pruefe.Gleich("Claude hat diese Anfrage abgelehnt (Kategorie ohne Angabe).", FehlerAbbildung.AblehnungsText("  "));
        Pruefe.Gleich("Claude hat diese Anfrage abgelehnt (Kategorie „cy⟦U+202E⟧ber“).", FehlerAbbildung.AblehnungsText("cy" + (char)0x202E + "ber"));
        Pruefe.Gleich("Claude hat diese Anfrage abgelehnt (Kategorie „" + new string('k', 40) + "…“).",
            FehlerAbbildung.AblehnungsText(new string('k', 60)));
        var mitEmoji = FehlerAbbildung.AblehnungsText(new string('k', 39) + "\U0001F600" + "rest");
        Pruefe.Gleich(0, UnsichtbareZeichen.Zaehlen(mitEmoji), "kein halbes Surrogatpaar");
    }

    [Test]
    public async Task StoppHaeltDieAntwortAn()
    {
        var t = new Aufbau();
        t.Sitzung.ZugBisAbbruch(new TextDelta("Teil einer Antwort"));
        var lauf = t.FragenAsync();
        await t.Sitzung.Wartet.Task.WaitAsync(Zeitlimit);
        Pruefe.Wahr(t.Steuerung.Laeuft);
        await WirftAsync<InvalidOperationException>(() => t.FragenAsync("noch eine Frage"));

        t.Steuerung.Abbrechen();
        await lauf.WaitAsync(Zeitlimit);

        Pruefe.Falsch(t.Steuerung.Laeuft);
        var antwort = (ClaudeAntwort)t.Eintraege[1];
        Pruefe.Gleich("Teil einer Antwort", antwort.Text);
        Pruefe.Gleich(AntwortStatus.Abgebrochen, antwort.Status);
        Pruefe.Gleich(HinweisArt.Abgebrochen, t.LetzterHinweis.Art);
        Pruefe.Gleich(GespraechsSteuerung.StoppMeldung, t.LetzterHinweis.Text);
        Pruefe.Gleich(1, t.Sitzung.Unterbrechungen);
        t.Steuerung.Abbrechen();
    }

    [Test]
    public async Task UnterbrochenVomServer()
    {
        var t = new Aufbau();
        t.Sitzung.Zug(new TextDelta("a"), new ZugEnde(ZugEndeGrund.Unterbrochen));
        await t.FragenAsync();
        Pruefe.Gleich(AntwortStatus.Abgebrochen, ((ClaudeAntwort)t.Eintraege[1]).Status);
        Pruefe.Gleich(HinweisArt.Abgebrochen, t.LetzterHinweis.Art);
        Pruefe.Gleich("Die Antwort wurde unterbrochen.", t.LetzterHinweis.Text);
    }

    [Test]
    public void FehlerAusStatusCodesUndAusnahmen()
    {
        Pruefe.Gleich(FehlerArt.AnfrageUngueltig, FehlerAbbildung.AusStatusCode(400));
        Pruefe.Gleich(FehlerArt.SchluesselUngueltig, FehlerAbbildung.AusStatusCode(401));
        Pruefe.Gleich(FehlerArt.KeineBerechtigung, FehlerAbbildung.AusStatusCode(403));
        Pruefe.Gleich(FehlerArt.NichtGefunden, FehlerAbbildung.AusStatusCode(404));
        Pruefe.Gleich(FehlerArt.Zeitueberschreitung, FehlerAbbildung.AusStatusCode(408));
        Pruefe.Gleich(FehlerArt.ZuGross, FehlerAbbildung.AusStatusCode(413));
        Pruefe.Gleich(FehlerArt.ZuVieleAnfragen, FehlerAbbildung.AusStatusCode(429));
        Pruefe.Gleich(FehlerArt.Ueberlastet, FehlerAbbildung.AusStatusCode(500));
        Pruefe.Gleich(FehlerArt.Ueberlastet, FehlerAbbildung.AusStatusCode(503));
        Pruefe.Gleich(FehlerArt.Ueberlastet, FehlerAbbildung.AusStatusCode(529));
        Pruefe.Gleich(FehlerArt.Unbekannt, FehlerAbbildung.AusStatusCode(418));

        Pruefe.Gleich(FehlerArt.SchluesselUngueltig, FehlerAbbildung.AusAusnahme(new HttpRequestException("x", null, HttpStatusCode.Unauthorized)));
        Pruefe.Gleich(FehlerArt.KeineVerbindung, FehlerAbbildung.AusAusnahme(new HttpRequestException("x")));
        Pruefe.Gleich(FehlerArt.KeineVerbindung, FehlerAbbildung.AusAusnahme(new SocketException()));
        Pruefe.Gleich(FehlerArt.Zeitueberschreitung, FehlerAbbildung.AusAusnahme(new TimeoutException()));
        Pruefe.Gleich(FehlerArt.ZuVieleAnfragen, FehlerAbbildung.AusAusnahme(
            new InvalidOperationException("aussen", new HttpRequestException("innen", null, HttpStatusCode.TooManyRequests))));
        Pruefe.Gleich(FehlerArt.Ueberlastet, FehlerAbbildung.AusAusnahme(new AssistentTransportFehler(FehlerArt.Ueberlastet)));
        Pruefe.Gleich(FehlerArt.Unbekannt, FehlerAbbildung.AusAusnahme(new InvalidOperationException("?")));

        Pruefe.Gleich("Keine Berechtigung: Dein Schlüssel darf diese Anfrage nicht stellen, oder das Modell ist für dein Konto nicht freigeschaltet.",
            FehlerAbbildung.Text(FehlerArt.KeineBerechtigung));
        Pruefe.Gleich("Anthropic hat nicht rechtzeitig geantwortet. Versuch es noch einmal.", FehlerAbbildung.Text(FehlerArt.Zeitueberschreitung));
        Pruefe.Enthaelt("30 Tagen", FehlerAbbildung.Text(FehlerArt.AnfrageUngueltig, AssistentModelle.Fable));
        Pruefe.Enthaelt("Claude Opus 5.5", FehlerAbbildung.Text(FehlerArt.AnfrageUngueltig, AssistentModelle.Fable));
        Pruefe.Gleich("Anthropic hat die Anfrage als ungültig abgelehnt (Fehler 400).", FehlerAbbildung.Text(FehlerArt.AnfrageUngueltig, AssistentModelle.Opus));
        Pruefe.Gleich("Anthropic hat die Anfrage als ungültig abgelehnt (Fehler 400).", FehlerAbbildung.Text(FehlerArt.AnfrageUngueltig));
        foreach (var art in Enum.GetValues<FehlerArt>())
        {
            var text = FehlerAbbildung.Text(art, AssistentModelle.Fable);
            Pruefe.Wahr(text.Length > 10 && text.EndsWith('.'), art + ": " + text);
        }
    }

    [Test]
    public void TransportFehlerWerdenGeschwaerzt()
    {
        var fehler = new AssistentTransportFehler("Abgelehnt: sk-ant-test-0000, Kopf x-api-key: sk-ant-test-0001, authorization=Bearer abc123");
        Pruefe.EnthaeltNicht("test-0000", fehler.Message);
        Pruefe.EnthaeltNicht("test-0001", fehler.Message);
        Pruefe.EnthaeltNicht("abc123", fehler.Message);
        Pruefe.Enthaelt("authorization=…", fehler.Message);
        Pruefe.Enthaelt("sk-ant-…", fehler.Message);
        Pruefe.EnthaeltNicht("test-0000", new AssistentTransportFehler(FehlerArt.Unbekannt, "sk-ant-test-0000").Message);
    }

    [Test]
    public async Task FehlerErscheinenImVerlauf()
    {
        async Task<HinweisEintrag> Mit(Exception startFehler, AssistentModell? modell = null)
        {
            var t = new Aufbau();
            t.Transport.StartFehler = startFehler;
            await t.FragenAsync(modell: modell);
            Pruefe.Falsch(t.Steuerung.Laeuft);
            Pruefe.Falsch(t.Steuerung.HatSitzung);
            Pruefe.Gleich(HinweisArt.Fehler, t.LetzterHinweis.Art);
            return t.LetzterHinweis;
        }

        Pruefe.Gleich(FehlerAbbildung.Text(FehlerArt.KeineBerechtigung),
            (await Mit(new HttpRequestException("x", null, HttpStatusCode.Forbidden))).Text);
        Pruefe.Enthaelt("30 Tagen", (await Mit(new HttpRequestException("x", null, HttpStatusCode.BadRequest))).Text);
        Pruefe.EnthaeltNicht("30 Tagen", (await Mit(new HttpRequestException("x", null, HttpStatusCode.BadRequest), AssistentModelle.Opus)).Text);
        Pruefe.Gleich("Verbindung weg, Schlüssel sk-ant-…",
            (await Mit(new AssistentTransportFehler(FehlerArt.NichtVerfuegbar, "Verbindung weg, Schlüssel sk-ant-test-0000"))).Text);
        Pruefe.Gleich(FehlerAbbildung.Text(FehlerArt.Unbekannt),
            (await Mit(new InvalidOperationException("interner Text mit sk-ant-test-0000"))).Text);

        var p = new Aufbau();
        p.Transport.StartFehler = new AssistentTransportFehler(FehlerArt.KeinSchluessel);
        await p.FragenAsync();
        Pruefe.Gleich(FehlerAbbildung.Text(FehlerArt.KeinSchluessel), p.LetzterHinweis.Text);
        Pruefe.Gleich(HinweisArt.Fehler, p.LetzterHinweis.Art);
        Pruefe.Falsch(p.Steuerung.HatSitzung);
    }

    [Test]
    public async Task AbgebrocheneStroemeUndFehlerImZug()
    {
        var ohneEnde = new Aufbau();
        ohneEnde.Sitzung.Zug(new TextDelta("halb"));
        await ohneEnde.FragenAsync();
        Pruefe.Gleich(AntwortStatus.Fehler, ((ClaudeAntwort)ohneEnde.Eintraege[1]).Status);
        Pruefe.Gleich("halb", ((ClaudeAntwort)ohneEnde.Eintraege[1]).Text);
        Pruefe.Gleich("Die Antwort wurde unterbrochen.", ohneEnde.LetzterHinweis.Text);

        var abbruch = new Aufbau();
        abbruch.Sitzung.ZugMitFehler(new HttpRequestException("x", null, HttpStatusCode.ServiceUnavailable), new TextDelta("a"));
        await abbruch.FragenAsync();
        Pruefe.Gleich(AntwortStatus.Fehler, ((ClaudeAntwort)abbruch.Eintraege[1]).Status);
        Pruefe.Gleich(FehlerAbbildung.Text(FehlerArt.Ueberlastet), abbruch.LetzterHinweis.Text);

        var imZug = new Aufbau();
        imZug.Sitzung.Zug(new ZugEnde(ZugEndeGrund.Fehler) { Fehler = FehlerArt.ZuVieleAnfragen });
        await imZug.FragenAsync();
        Pruefe.Gleich(FehlerAbbildung.Text(FehlerArt.ZuVieleAnfragen), imZug.LetzterHinweis.Text);

        var ohneAufrufe = new Aufbau();
        ohneAufrufe.Sitzung.Zug(WerkzeugeNoetig);
        await ohneAufrufe.FragenAsync();
        Pruefe.Gleich(FehlerAbbildung.Text(FehlerArt.Unbekannt), ohneAufrufe.LetzterHinweis.Text);
    }

    [Test]
    public async Task HoechstensFuenfundzwanzigWerkzeugrunden()
    {
        var t = new Aufbau();
        for (var i = 0; i <= GespraechsSteuerung.MaxWerkzeugRunden; i++)
        {
            t.Sitzung.Zug(new WerkzeugAufruf($"toolu_{i}", WerkzeugKatalog.ScanUebersicht, "{}"), WerkzeugeNoetig);
        }
        await t.FragenAsync();
        Pruefe.Gleich(26, t.Sitzung.Eingaben.Count);
        Pruefe.Gleich(25, t.Eintraege.OfType<WerkzeugSchritt>().Count());
        Pruefe.Gleich(0, t.Sitzung.OffeneZuege);
        Pruefe.Gleich(1, t.Sitzung.Unterbrechungen);
        Pruefe.Gleich("Claude hat zu viele Werkzeugschritte gebraucht. Stell die Frage enger.", t.LetzterHinweis.Text);
    }

    [Test]
    public async Task ZuLangeOderLeereFrage()
    {
        var t = new Aufbau();
        await t.FragenAsync(new string('f', GespraechsSteuerung.MaxFrageZeichen + 1));
        Pruefe.Gleich("Die Frage ist zu lang (höchstens 20.000 Zeichen).", t.LetzterHinweis.Text);
        Pruefe.Gleich(0, t.Transport.Starts.Count);
        Pruefe.Gleich(1, t.Eintraege.Count);

        await t.FragenAsync("   ");
        Pruefe.Gleich(1, t.Eintraege.Count);
        Pruefe.Gleich(0, t.Transport.Starts.Count);
    }

    [Test]
    public async Task NeuesGespraechLoeschtDasBisherigeHier()
    {
        var t = new Aufbau();
        t.Sitzung.Zug(new TextDelta("a"), new NutzungEreignis(10, 1, 0, 0), Fertig);
        await t.FragenAsync();
        var alt = t.Steuerung.Verlauf;
        Pruefe.Null(await t.Steuerung.NeuesGespraechAsync());
        Pruefe.Gleich(1, t.Sitzung.Entsorgungen);
        Pruefe.Gleich(1, t.Sitzung.Loeschungen, "Die App zeigt nur ein Gespräch; das bisherige wird auf diesem PC gelöscht.");
        Pruefe.Falsch(ReferenceEquals(alt, t.Steuerung.Verlauf));
        Pruefe.Gleich(0, t.Eintraege.Count);
        Pruefe.Wahr(t.Steuerung.Verbrauch.Leer);
        Pruefe.Gleich("", t.Steuerung.Verbrauch.Text());
        Pruefe.Falsch(t.Steuerung.HatSitzung);
        Pruefe.Gleich(2, alt.Eintraege.Count, "Der alte Verlauf bleibt unverändert.");

        var f = new Aufbau();
        f.Sitzung.Zug(new TextDelta("a"), Fertig);
        await f.FragenAsync();
        var verlauf = f.Steuerung.Verlauf;
        f.Sitzung.LoeschFehler = new IOException("Datei gesperrt");
        var meldung = await f.Steuerung.NeuesGespraechAsync();
        Pruefe.BeginntMit("Das bisherige Gespräch ließ sich auf diesem PC nicht löschen.", meldung);
        Pruefe.Enthaelt("Datei gesperrt", meldung);
        Pruefe.Wahr(ReferenceEquals(verlauf, f.Steuerung.Verlauf));
        Pruefe.Wahr(f.Steuerung.HatSitzung);
        Pruefe.Gleich(0, f.Sitzung.Entsorgungen);
    }

    [Test]
    public async Task GespeichertesGespraechWirdGezeigt()
    {
        var t = new Aufbau();
        var gespeichert = new FakeSitzung().Zug(new TextDelta("weiter"), Fertig);
        t.Transport.Gespeichert = new GeladenesGespraech(gespeichert,
            [new NutzerNachricht("Alte Frage"), new ClaudeAntwort(AssistentModelle.Fable, istFortsetzung: false)],
            new NutzungEreignis(100, 20, 0, 0));
        t.Transport.LadeTor = new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously);
        var meldungen = 0;
        t.Steuerung.ZustandGeaendert += (_, _) => meldungen++;

        var laden = t.Steuerung.GespraechLadenAsync();
        Pruefe.Falsch(laden.IsCompleted);
        Pruefe.Wahr(t.Steuerung.Laedt);
        Pruefe.Gleich(1, meldungen, "Der Ladehinweis erscheint sofort.");
        var frage = t.FragenAsync("Zu früh");
        Pruefe.Wahr(frage.IsFaulted, "Die Frage scheitert sofort.");
        var ex = Pruefe.Wirft<InvalidOperationException>(() => frage.GetAwaiter().GetResult());
        Pruefe.Gleich("Das gespeicherte Gespräch wird noch geladen.", ex.Message);
        Pruefe.Null(await t.Steuerung.GespraechLadenAsync());
        Pruefe.Gleich(1, t.Transport.Ladungen);
        Pruefe.Gleich(0, t.Eintraege.Count);
        Pruefe.Gleich(0, t.Transport.Starts.Count);

        t.Transport.LadeTor.SetResult();
        Pruefe.Null(await laden.WaitAsync(Zeitlimit));
        Pruefe.Falsch(t.Steuerung.Laedt);
        Pruefe.Gleich(2, meldungen);
        Pruefe.Wahr(t.Steuerung.HatSitzung);
        Pruefe.Gleich(2, t.Eintraege.Count);
        Pruefe.Falsch(t.Steuerung.Verbrauch.Leer);

        Pruefe.Null(await t.Steuerung.GespraechLadenAsync());
        Pruefe.Gleich(1, t.Transport.Ladungen);
        await t.FragenAsync("Neue Frage");
        Pruefe.Gleich(0, t.Transport.Starts.Count);
        Pruefe.Gleich(1, gespeichert.Optionen.Count);
        Pruefe.Gleich(1, gespeichert.Eingaben.Count);
        Pruefe.Gleich("weiter", ((ClaudeAntwort)t.Eintraege[^1]).Text);

        var kaputt = new Aufbau();
        kaputt.Transport.LadeFehler = new InvalidDataException("Die Gesprächsdatei ist beschädigt.");
        Pruefe.Gleich("Das gespeicherte Gespräch ließ sich nicht laden. Die Gesprächsdatei ist beschädigt.",
            await kaputt.Steuerung.GespraechLadenAsync());
        Pruefe.Falsch(kaputt.Steuerung.Laedt);
        Pruefe.Falsch(kaputt.Steuerung.HatSitzung);
        Pruefe.Gleich(0, kaputt.Eintraege.Count);
    }

    [Test]
    public async Task SchliessenWaehrendDesLadensRaeumtAuf()
    {
        var t = new Aufbau();
        var gespeichert = new FakeSitzung();
        t.Transport.Gespeichert = new GeladenesGespraech(gespeichert, [new NutzerNachricht("Alte Frage")], new NutzungEreignis(1, 1, 0, 0));
        t.Transport.LadeTor = new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously);
        var laden = t.Steuerung.GespraechLadenAsync();
        var schliessen = t.Steuerung.DisposeAsync().AsTask();
        Pruefe.Falsch(schliessen.IsCompleted, "Schließen wartet auf das Laden.");

        t.Transport.LadeTor.SetResult();
        Pruefe.Null(await laden.WaitAsync(Zeitlimit));
        await schliessen.WaitAsync(Zeitlimit);
        Pruefe.Gleich(1, gespeichert.Entsorgungen);
        Pruefe.Falsch(t.Steuerung.HatSitzung);
        Pruefe.Falsch(t.Steuerung.Laedt);
        Pruefe.Gleich(0, t.Eintraege.Count);

        Pruefe.Null(await t.Steuerung.GespraechLadenAsync());
        Pruefe.Gleich(1, t.Transport.Ladungen);
    }

    [Test]
    public async Task GespraechLoeschen()
    {
        var t = new Aufbau();
        t.Sitzung.Zug(new TextDelta("a"), Fertig);
        await t.FragenAsync();
        Pruefe.Null(await t.Steuerung.GespraechLoeschenAsync(CancellationToken.None));
        Pruefe.Gleich(1, t.Sitzung.Loeschungen);
        Pruefe.Gleich(1, t.Sitzung.Entsorgungen);
        Pruefe.Gleich(0, t.Eintraege.Count);
        Pruefe.Falsch(t.Steuerung.HatSitzung);

        Pruefe.Null(await t.Steuerung.GespraechLoeschenAsync(CancellationToken.None));
        Pruefe.Gleich(1, t.Sitzung.Loeschungen);
    }

    [Test]
    public async Task LoeschenScheitertUndDerVerlaufBleibt()
    {
        var t = new Aufbau();
        t.Sitzung.Zug(new TextDelta("a"), Fertig);
        await t.FragenAsync();
        var verlauf = t.Steuerung.Verlauf;
        var anzahl = verlauf.Eintraege.Count;
        t.Sitzung.LoeschFehler = new UnauthorizedAccessException("Zugriff verweigert");
        var meldung = await t.Steuerung.GespraechLoeschenAsync(CancellationToken.None);
        Pruefe.BeginntMit("Das Gespräch ließ sich auf diesem PC nicht löschen.", meldung);
        Pruefe.Enthaelt("Zugriff verweigert", meldung);
        Pruefe.Wahr(ReferenceEquals(verlauf, t.Steuerung.Verlauf));
        Pruefe.Gleich(anzahl, t.Eintraege.Count);
        Pruefe.Wahr(t.Steuerung.HatSitzung);
        Pruefe.Gleich(0, t.Sitzung.Entsorgungen);
    }

    [Test]
    public async Task DisposeBeendetDenLauf()
    {
        var t = new Aufbau();
        t.Sitzung.ZugBisAbbruch(new TextDelta("x"));
        var lauf = t.FragenAsync();
        await t.Sitzung.Wartet.Task.WaitAsync(Zeitlimit);
        await t.Steuerung.DisposeAsync().AsTask().WaitAsync(Zeitlimit);
        await lauf.WaitAsync(Zeitlimit);
        Pruefe.Falsch(t.Steuerung.Laeuft);
        Pruefe.Gleich(1, t.Sitzung.Entsorgungen);
        Pruefe.Gleich(0, t.Sitzung.Loeschungen);
    }

    private static async Task WirftAsync<T>(Func<Task> aktion)
        where T : Exception
    {
        try
        {
            await aktion();
        }
        catch (T)
        {
            return;
        }
        throw new PruefFehler($"Erwartet {typeof(T).Name}.");
    }
}
