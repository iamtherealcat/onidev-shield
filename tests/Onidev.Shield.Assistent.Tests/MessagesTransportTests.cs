using System.Net;
using System.Net.Http;
using System.Net.Http.Headers;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;
using Anthropic.Exceptions;
using Onidev.Shield.Assistent.Gespraech;
using Onidev.Shield.Assistent.Sicherheit;
using Onidev.Shield.Assistent.Tests.MiniTest;
using Onidev.Shield.Assistent.Werkzeuge;

namespace Onidev.Shield.Assistent.Tests;

public sealed class MessagesTransportTests : IDisposable
{
    private const string TestSchluessel = "sk-ant-test-0000";
    private const string TestSchluessel2 = "sk-ant-test-0001";
    private const string Frage = "Was ist mit meinem PC los?";
    private const string Signatur = "c2lnbmF0dXItdGVzdA==";
    private static readonly TimeSpan Zeitlimit = TimeSpan.FromSeconds(10);

    private readonly TestOrdner _ordner = new("transport");

    public void Dispose() => _ordner.Dispose();

    private sealed class Aufbau : IDisposable
    {
        public Aufbau(string basis, bool schluessel = true, TimeSpan? zeitlimit = null, TimeSpan? leerlauf = null)
        {
            var speicher = new SichererSpeicher(basis, "ONIDEV", "Shield", "assistent");
            Schluessel = new SchluesselSpeicher(speicher);
            if (schluessel)
            {
                Schluessel.Speichern(TestSchluessel);
            }
            Speicher = new GespraechsSpeicher(speicher.Unterordner(GespraechsSpeicher.OrdnerName));
            Quelle = new TestDatenQuelle
            {
                Bericht = TestDaten.Bericht(TestDaten.Fund("PERS-1a2b3c4d", "Kritisch", titel: "Updater im Autostart")),
            };
            Katalog = new WerkzeugKatalog(Quelle, new FakeDateisystem());
            Transport = new MessagesTransport(Schluessel, Speicher, Api, maxWiederholungen: 0, zeitlimit, leerlauf ?? TimeSpan.FromMinutes(1));
        }

        public FakeApi Api { get; } = new();

        public SchluesselSpeicher Schluessel { get; }

        public GespraechsSpeicher Speicher { get; }

        public TestDatenQuelle Quelle { get; }

        public WerkzeugKatalog Katalog { get; }

        public MessagesTransport Transport { get; }

        public string[] Dateien => Directory.Exists(Speicher.Ordner) ? Directory.GetFiles(Speicher.Ordner) : [];

        public SitzungsOptionen Optionen(AssistentModell? modell = null, bool websuche = true) =>
            new(modell ?? AssistentModelle.Fable, websuche, SystemPrompt.Text, Katalog.Definitionen);

        public async Task<MessagesSitzung> StartenAsync(AssistentModell? modell = null, bool websuche = true) =>
            (MessagesSitzung)await Transport.SitzungStartenAsync(Optionen(modell, websuche), CancellationToken.None);

        public GespraechsSteuerung Steuerung() => new(Transport, Katalog);

        public void Dispose() => Transport.Dispose();
    }

    private static async Task<List<TransportEreignis>> ZugAsync(IAssistentSitzung sitzung, SitzungsEingabe eingabe)
    {
        var liste = new List<TransportEreignis>();
        await foreach (var e in sitzung.SendenAsync(eingabe, CancellationToken.None))
        {
            liste.Add(e);
            if (e is ZugEnde)
            {
                break;
            }
        }
        return liste;
    }

    private static Task<List<TransportEreignis>> FragenAsync(IAssistentSitzung sitzung, string frage = Frage) =>
        ZugAsync(sitzung, new FrageEingabe(frage)).WaitAsync(Zeitlimit);

    private static async Task<Exception> ScheiternAsync(IAssistentSitzung sitzung, string frage = Frage)
    {
        try
        {
            await FragenAsync(sitzung, frage);
        }
        catch (Exception ex) when (ex is not TimeoutException)
        {
            return ex;
        }
        Pruefe.Wahr(false, "Der Zug hätte scheitern müssen.");
        throw new InvalidOperationException();
    }

    private static ZugEnde Ende(List<TransportEreignis> ereignisse) => Pruefe.IstTyp<ZugEnde>(ereignisse[^1]);

    private static string Texte(List<TransportEreignis> ereignisse) => string.Concat(ereignisse.OfType<TextDelta>().Select(t => t.Text));

    private static JsonElement Nachricht(FakeAnfrage anfrage, int index) => anfrage.Json.GetProperty("messages")[index];

    private static List<string> Typen(JsonElement nachricht) =>
        nachricht.GetProperty("content").EnumerateArray().Select(b => b.GetProperty("type").GetString() ?? "").ToList();

    private static JsonElement Block(JsonElement nachricht, string typ) =>
        nachricht.GetProperty("content").EnumerateArray().First(b => b.GetProperty("type").GetString() == typ);

    private static JsonElement Element(JsonNode knoten) => JsonSerializer.SerializeToElement(knoten);

    private static JsonElement ThinkingErwartet(string text) =>
        Element(new JsonObject { ["type"] = "thinking", ["thinking"] = text, ["signature"] = Signatur });

    private static void GleichesJson(JsonElement erwartet, JsonElement tatsaechlich, string beschreibung) =>
        Pruefe.Wahr(JsonElement.DeepEquals(erwartet, tatsaechlich),
            beschreibung + ": erwartet " + erwartet.GetRawText() + ", war " + tatsaechlich.GetRawText());

    [Test]
    public async Task TextStromUndAnfrage()
    {
        using var t = new Aufbau(_ordner.Pfad);
        t.Api.Strom(Sse.Start() + Sse.Text(0, "Hallo ", "Welt.") + Sse.Ende("end_turn"));
        var sitzung = await t.StartenAsync();
        var ereignisse = await FragenAsync(sitzung);

        Pruefe.Gleich("Hallo Welt.", Texte(ereignisse));
        Pruefe.Gleich(new NutzungEreignis(100, 42, 20, 50), ereignisse.OfType<NutzungEreignis>().Single());
        var ende = Ende(ereignisse);
        Pruefe.Gleich(ZugEndeGrund.Fertig, ende.Grund);
        Pruefe.Null(ende.Hinweis);

        var anfrage = t.Api.Anfragen.Single();
        Pruefe.Gleich("POST", anfrage.Methode);
        Pruefe.Gleich("https://api.anthropic.com/v1/messages", anfrage.Url);
        Pruefe.Wahr(anfrage.Kopf("x-api-key") == TestSchluessel || anfrage.Kopf("Authorization") == "Bearer " + TestSchluessel,
            "Der Testschlüssel steht im Kopf der Anfrage.");
        Pruefe.EnthaeltNicht(TestSchluessel, anfrage.Text, "Der Schlüssel steht nie im Inhalt.");
        Pruefe.NichtNull(anfrage.Kopf("anthropic-version"));
        var json = anfrage.Json;
        Pruefe.Gleich("claude-fable-5-2", json.GetProperty("model").GetString());
        Pruefe.Gleich(64_000, json.GetProperty("max_tokens").GetInt32());
        Pruefe.Wahr(json.GetProperty("stream").GetBoolean());
        GleichesJson(Element(new JsonObject { ["type"] = "adaptive" }), json.GetProperty("thinking"), "thinking");
        GleichesJson(Element(new JsonObject { ["effort"] = "high" }), json.GetProperty("output_config"), "output_config");
        GleichesJson(Element(new JsonObject { ["type"] = "ephemeral" }), json.GetProperty("cache_control"), "automatisches Caching");
        GleichesJson(Element(new JsonArray(new JsonObject
        {
            ["type"] = "text",
            ["text"] = SystemPrompt.Text,
            ["cache_control"] = new JsonObject { ["type"] = "ephemeral" },
        })), json.GetProperty("system"), "System-Prompt mit Breakpoint");
        GleichesJson(Element(new JsonArray(new JsonObject { ["role"] = "user", ["content"] = Frage })), json.GetProperty("messages"), "messages");
        foreach (var verboten in new[] { "budget_tokens", "temperature", "top_p", "top_k", "tool_choice" })
        {
            Pruefe.EnthaeltNicht("\"" + verboten + "\"", anfrage.Text);
        }

        var werkzeuge = json.GetProperty("tools").EnumerateArray().ToList();
        Pruefe.Gleich(t.Katalog.Definitionen.Count + 1, werkzeuge.Count);
        for (var i = 0; i < t.Katalog.Definitionen.Count; i++)
        {
            var w = werkzeuge[i];
            Pruefe.Gleich(t.Katalog.Definitionen[i].Name, w.GetProperty("name").GetString());
            Pruefe.Wahr(w.GetProperty("eager_input_streaming").GetBoolean(), "eager_input_streaming");
            Pruefe.Wahr(w.GetProperty("strict").GetBoolean(), "strict");
            Pruefe.Falsch(w.GetProperty("input_schema").GetProperty("additionalProperties").GetBoolean());
            GleichesJson(Element(t.Katalog.Definitionen[i].Schema()), w.GetProperty("input_schema"), "input_schema");
        }
        GleichesJson(Element(new JsonObject { ["name"] = "web_search", ["type"] = "web_search_20260209", ["max_uses"] = 5 }), werkzeuge[^1],
            "Websuche mit höchstens 5 Suchen je Anfrage");

        Pruefe.Gleich(1, t.Dateien.Length);
        Pruefe.Gleich(2, sitzung.Nachrichten.Count);
    }

    [Test]
    public async Task WerkzeugrundeGibtThinkingUnveraendertZurueck()
    {
        using var t = new Aufbau(_ordner.Pfad);
        t.Api
            .Strom(Sse.Start() + Sse.Thinking(0, "Ich prüfe den Fund.") + Sse.Text(1, "Ich sehe nach.")
                + Sse.ToolUse(2, "toolu_01", WerkzeugKatalog.FundDetails, "{\"id\": \"PERS-", "1a2b3c4d\"}") + Sse.Ende("tool_use"))
            .Strom(Sse.Start() + Sse.Text(0, "Der Fund ist ein Updater.") + Sse.Ende("end_turn"))
            .Strom(Sse.Start() + Sse.Text(0, "Gern.") + Sse.Ende("end_turn"));
        var sitzung = await t.StartenAsync();

        var erste = await FragenAsync(sitzung);
        Pruefe.Gleich("Ich sehe nach.", Texte(erste));
        var aufruf = erste.OfType<WerkzeugAufruf>().Single();
        Pruefe.Gleich("toolu_01", aufruf.AufrufId);
        Pruefe.Gleich(WerkzeugKatalog.FundDetails, aufruf.Name);
        Pruefe.Gleich("{\"id\": \"PERS-1a2b3c4d\"}", aufruf.EingabeJson);
        Pruefe.Null(aufruf.FehlerInhalt);
        Pruefe.Gleich(ZugEndeGrund.WerkzeugErgebnisseNoetig, Ende(erste).Grund);
        Pruefe.Gleich(0, t.Dateien.Length, "Ein unfertiger Zug wird nicht gespeichert.");

        var zweite = await ZugAsync(sitzung, new WerkzeugErgebnisEingabe([new WerkzeugAntwort("toolu_01", "{\"ergebnis\":\"harmlos\"}", false)]))
            .WaitAsync(Zeitlimit);
        Pruefe.Gleich("Der Fund ist ein Updater.", Texte(zweite));
        Pruefe.Gleich(ZugEndeGrund.Fertig, Ende(zweite).Grund);
        Pruefe.Gleich(1, t.Dateien.Length);

        var anfrage = t.Api.Anfragen[1];
        Pruefe.Gleich(3, anfrage.Json.GetProperty("messages").GetArrayLength());
        var antwort = Nachricht(anfrage, 1);
        Pruefe.Gleich("assistant", antwort.GetProperty("role").GetString());
        Pruefe.Folge(["thinking", "text", "tool_use"], Typen(antwort));
        GleichesJson(ThinkingErwartet("Ich prüfe den Fund."), Block(antwort, "thinking"), "Thinking-Block");
        var werkzeug = Block(antwort, "tool_use");
        Pruefe.Gleich("toolu_01", werkzeug.GetProperty("id").GetString());
        Pruefe.Gleich("PERS-1a2b3c4d", werkzeug.GetProperty("input").GetProperty("id").GetString());
        GleichesJson(Element(new JsonArray(new JsonObject
        {
            ["type"] = "tool_result",
            ["tool_use_id"] = "toolu_01",
            ["content"] = "{\"ergebnis\":\"harmlos\"}",
        })), Nachricht(anfrage, 2).GetProperty("content"), "tool_result");

        await FragenAsync(sitzung, "Danke!");
        var dritte = t.Api.Anfragen[2];
        Pruefe.Gleich(5, dritte.Json.GetProperty("messages").GetArrayLength());
        for (var i = 0; i < 3; i++)
        {
            GleichesJson(Nachricht(anfrage, i), Nachricht(dritte, i), "Nachricht " + i);
        }
        GleichesJson(Element(new JsonObject { ["role"] = "assistant", ["content"] = new JsonArray(new JsonObject { ["type"] = "text", ["text"] = "Der Fund ist ein Updater." }) }),
            Nachricht(dritte, 3), "Antwort nach dem Werkzeug");
    }

    [Test]
    public async Task WerkzeugrundeUeberDieSteuerung()
    {
        using var t = new Aufbau(_ordner.Pfad);
        t.Api
            .Strom(Sse.Start() + Sse.Text(0, "Ich sehe nach.") + Sse.ToolUse(1, "toolu_01", WerkzeugKatalog.ScanUebersicht, "{}") + Sse.Ende("tool_use"))
            .Strom(Sse.Start() + Sse.Text(0, "Ein kritischer Fund.") + Sse.Ende("end_turn"));
        var steuerung = t.Steuerung();
        await steuerung.FrageStellenAsync(Frage, AssistentModelle.Fable, websucheErlaubt: false).WaitAsync(Zeitlimit);

        var eintraege = steuerung.Verlauf.Eintraege;
        Pruefe.Gleich(4, eintraege.Count);
        Pruefe.Gleich("Ich sehe nach.", Pruefe.IstTyp<ClaudeAntwort>(eintraege[1]).Text);
        Pruefe.Gleich("Sieht die Scan-Übersicht nach", Pruefe.IstTyp<WerkzeugSchritt>(eintraege[2]).Text);
        Pruefe.Gleich("Ein kritischer Fund.", Pruefe.IstTyp<ClaudeAntwort>(eintraege[3]).Text);
        Pruefe.Gleich(1, t.Quelle.BerichtAufrufe, "Das Werkzeug wurde ausgeführt.");

        var ergebnis = Nachricht(t.Api.Anfragen[1], 2).GetProperty("content")[0];
        Pruefe.Gleich("toolu_01", ergebnis.GetProperty("tool_use_id").GetString());
        Pruefe.Falsch(ergebnis.TryGetProperty("is_error", out _));
        TestDaten.Daten(ergebnis.GetProperty("content").GetString()!);
        Pruefe.Falsch(t.Api.Anfragen[0].Json.GetProperty("tools").EnumerateArray()
            .Any(w => w.TryGetProperty("type", out var typ) && typ.GetString() == MessagesTransport.WebsucheTyp), "Websuche aus: kein Server-Werkzeug.");
        Pruefe.Falsch(steuerung.Verbrauch.Leer);
        await steuerung.DisposeAsync();
    }

    [Test]
    public async Task AbgeschnitteneOderUngueltigeEingabeWirdNichtAusgefuehrt()
    {
        using var t = new Aufbau(_ordner.Pfad);
        t.Api
            .Strom(Sse.Start()
                + Sse.ToolUse(0, "toolu_a", WerkzeugKatalog.FundDetails, "{\"id\": \"PERS-1a")
                + Sse.ToolUse(1, "toolu_b", WerkzeugKatalog.FundeAuflisten, "{\"limit\": 0}")
                + Sse.Ende("tool_use"))
            .Strom(Sse.Start() + Sse.Text(0, "Die Eingabe war fehlerhaft.") + Sse.Ende("end_turn"));
        var steuerung = t.Steuerung();
        await steuerung.FrageStellenAsync(Frage, AssistentModelle.Fable, websucheErlaubt: false).WaitAsync(Zeitlimit);

        Pruefe.Gleich(0, t.Quelle.BerichtAufrufe, "Nichts wurde ausgeführt.");
        var schritte = steuerung.Verlauf.Eintraege.OfType<WerkzeugSchritt>().Select(s => s.Text).ToList();
        Pruefe.Folge([GespraechsSteuerung.UngueltigerAufrufText, GespraechsSteuerung.UngueltigerAufrufText], schritte);

        var ergebnisse = Nachricht(t.Api.Anfragen[1], 2).GetProperty("content").EnumerateArray().ToList();
        Pruefe.Gleich(2, ergebnisse.Count);
        var roh = new[] { "{\"id\": \"PERS-1a", "{\"limit\": 0}" };
        for (var i = 0; i < 2; i++)
        {
            Pruefe.Wahr(ergebnisse[i].GetProperty("is_error").GetBoolean());
            var inhalt = JsonNode.Parse(ergebnisse[i].GetProperty("content").GetString()!)!;
            Pruefe.Gleich(roh[i], inhalt["INVALID_JSON"]!.GetValue<string>());
            Pruefe.Wahr(inhalt["fehler"]!.GetValue<string>().Length > 0);
        }
        Pruefe.Gleich("Die Eingabe war fehlerhaft.", Pruefe.IstTyp<ClaudeAntwort>(steuerung.Verlauf.Eintraege[^1]).Text);

        var fehler = MessagesSitzung.FehlerInhalt("{\"a\": \"x\"y\"}", "kaputt");
        Pruefe.Gleich("{\"a\": \"x\"y\"}", JsonNode.Parse(fehler)!["INVALID_JSON"]!.GetValue<string>());
        await steuerung.DisposeAsync();
    }

    [Test]
    public async Task MaxTokensUndAblehnungFuehrenNieWerkzeugeAus()
    {
        using var t = new Aufbau(_ordner.Pfad);
        t.Api
            .Strom(Sse.Start() + Sse.Text(0, "Lang") + Sse.ToolUse(1, "toolu_x", WerkzeugKatalog.FundDetails, "{\"id\": \"PERS-1a") + Sse.Ende("max_tokens"))
            .Strom(Sse.Start() + Sse.Text(0, "Teil") + Sse.ToolUse(1, "toolu_y", WerkzeugKatalog.ScanUebersicht, "{}")
                + Sse.Ende("refusal", new JsonObject { ["type"] = "refusal", ["category"] = "cyber", ["explanation"] = null }))
            .Strom(Sse.Start() + Sse.Text(0, "Zu viel") + Sse.Ende("model_context_window_exceeded"))
            .Strom(Sse.Start() + Sse.Text(0, "?") + Sse.Ende("neuer_grund"))
            .Strom(Sse.Start() + Sse.Text(0, "Antwort.") + Sse.Ende("end_turn"));
        var sitzung = await t.StartenAsync();

        var lang = await FragenAsync(sitzung);
        Pruefe.Falsch(lang.OfType<WerkzeugAufruf>().Any(), "max_tokens: keine Werkzeuge.");
        Pruefe.Gleich(ZugEndeGrund.Fehler, Ende(lang).Grund);
        Pruefe.Gleich(FehlerArt.BudgetErschoepft, Ende(lang).Fehler);
        Pruefe.Gleich(0, sitzung.Nachrichten.Count, "Der abgeschnittene Zug fällt weg.");

        var abgelehnt = await FragenAsync(sitzung);
        Pruefe.Falsch(abgelehnt.OfType<WerkzeugAufruf>().Any(), "refusal: keine Werkzeuge.");
        Pruefe.Gleich(ZugEndeGrund.Abgelehnt, Ende(abgelehnt).Grund);
        Pruefe.Gleich("cyber", Ende(abgelehnt).Kategorie);
        Pruefe.Gleich(0, sitzung.Nachrichten.Count);

        var zuGross = await FragenAsync(sitzung);
        Pruefe.Gleich(FehlerArt.ZuGross, Ende(zuGross).Fehler);
        var unbekannt = await FragenAsync(sitzung);
        Pruefe.Gleich(FehlerArt.Unbekannt, Ende(unbekannt).Fehler);
        Pruefe.Enthaelt("neuer_grund", Ende(unbekannt).Detail);
        Pruefe.Gleich(0, sitzung.Nachrichten.Count);
        Pruefe.Gleich(0, t.Dateien.Length);

        await FragenAsync(sitzung, "Neu");
        GleichesJson(Element(new JsonArray(new JsonObject { ["role"] = "user", ["content"] = "Neu" })),
            t.Api.Anfragen[^1].Json.GetProperty("messages"), "messages nach den Fehlern");
    }

    [Test]
    public async Task WebsucheAlsServerWerkzeug()
    {
        using var t = new Aufbau(_ordner.Pfad);
        t.Api
            .Strom(Sse.Start() + Sse.Thinking(0, "Suche nötig.") + Sse.ServerToolUse(1, "srvtoolu_1", "{\"query\": \"beispiel", " datei\"}")
                + Sse.SuchErgebnis(2, "srvtoolu_1") + Sse.Text(3, "Laut Quelle harmlos.") + Sse.Ende("end_turn"))
            .Strom(Sse.Start() + Sse.Text(0, "Gern.") + Sse.Ende("end_turn"));
        var sitzung = await t.StartenAsync();
        var ereignisse = await FragenAsync(sitzung);

        var schritt = ereignisse.OfType<ServerWerkzeugSchritt>().Single();
        Pruefe.Gleich("Sucht im Web: beispiel datei", schritt.Text);
        Pruefe.Wahr(ereignisse.IndexOf(schritt) < ereignisse.FindIndex(e => e is TextDelta), "Der Suchschritt kommt vor dem Text.");
        Pruefe.Gleich(ZugEndeGrund.Fertig, Ende(ereignisse).Grund);

        await FragenAsync(sitzung, "Danke!");
        var antwort = Nachricht(t.Api.Anfragen[1], 1);
        Pruefe.Folge(["thinking", "server_tool_use", "web_search_tool_result", "text"], Typen(antwort));
        GleichesJson(ThinkingErwartet("Suche nötig."), Block(antwort, "thinking"), "Thinking");
        var suche = Block(antwort, "server_tool_use");
        Pruefe.Gleich("srvtoolu_1", suche.GetProperty("id").GetString());
        Pruefe.Gleich("web_search", suche.GetProperty("name").GetString());
        Pruefe.Gleich("beispiel datei", suche.GetProperty("input").GetProperty("query").GetString());
        var ergebnis = Block(antwort, "web_search_tool_result");
        Pruefe.Gleich("srvtoolu_1", ergebnis.GetProperty("tool_use_id").GetString());
        Pruefe.Gleich("ZW5j", ergebnis.GetProperty("content")[0].GetProperty("encrypted_content").GetString());
        GleichesJson(sitzung.Nachrichten[1].Nachricht, antwort, "gespeichert wie gesendet");

        var geladen = Pruefe.NichtNull(t.Transport.GespraechLaden());
        Pruefe.Folge(["Sucht im Web: beispiel datei"], geladen.Eintraege.OfType<WerkzeugSchritt>().Select(s => s.Text));
        Pruefe.Wahr(geladen.Eintraege.OfType<WerkzeugSchritt>().Single().IstServerWerkzeug);
        await geladen.Sitzung.DisposeAsync();
    }

    [Test]
    public async Task PauseTurnWirdFortgesetzt()
    {
        using var t = new Aufbau(_ordner.Pfad);
        t.Api
            .Strom(Sse.Start() + Sse.RedactedThinking(0, "cmVkYWN0ZWQ=") + Sse.ServerToolUse(1, "srvtoolu_2", "{\"query\":\"x\"}") + Sse.Ende("pause_turn"))
            .Strom(Sse.Start() + Sse.SuchErgebnis(0, "srvtoolu_2") + Sse.Text(1, "Ergebnis.") + Sse.Ende("end_turn"));
        var sitzung = await t.StartenAsync();
        var ereignisse = await FragenAsync(sitzung);

        Pruefe.Gleich(2, t.Api.Anfragen.Count);
        Pruefe.Gleich(2, ereignisse.OfType<NutzungEreignis>().Count());
        Pruefe.Gleich("Ergebnis.", Texte(ereignisse));
        Pruefe.Gleich(ZugEndeGrund.Fertig, Ende(ereignisse).Grund);

        var fortsetzung = t.Api.Anfragen[1].Json.GetProperty("messages");
        Pruefe.Gleich(2, fortsetzung.GetArrayLength());
        var pausiert = fortsetzung[1];
        Pruefe.Folge(["redacted_thinking", "server_tool_use"], Typen(pausiert));
        GleichesJson(Element(new JsonObject { ["type"] = "redacted_thinking", ["data"] = "cmVkYWN0ZWQ=" }), Block(pausiert, "redacted_thinking"), "redacted_thinking");

        var gespeichert = sitzung.Nachrichten;
        Pruefe.Gleich(2, gespeichert.Count);
        Pruefe.Folge(["redacted_thinking", "server_tool_use", "web_search_tool_result", "text"], Typen(gespeichert[1].Nachricht));

        for (var i = 0; i <= MessagesTransport.MaxFortsetzungen; i++)
        {
            t.Api.Strom(Sse.Start() + Sse.ServerToolUse(0, "srvtoolu_p" + i, "{\"query\":\"y\"}") + Sse.Ende("pause_turn"));
        }
        var endlos = await FragenAsync(sitzung, "Noch einmal");
        Pruefe.Gleich(FehlerArt.ZuVieleSchritte, Ende(endlos).Fehler);
        Pruefe.Gleich(2 + MessagesTransport.MaxFortsetzungen + 1, t.Api.Anfragen.Count);
        Pruefe.Gleich(2, sitzung.Nachrichten.Count);
    }

    [Test]
    public async Task HttpFehlerWerdenEingeordnet()
    {
        using var t = new Aufbau(_ordner.Pfad);
        var faelle = new (int Status, string Typ, FehlerArt Art)[]
        {
            (400, "invalid_request_error", FehlerArt.AnfrageUngueltig),
            (401, "authentication_error", FehlerArt.SchluesselUngueltig),
            (402, "billing_error", FehlerArt.Abrechnung),
            (403, "permission_error", FehlerArt.KeineBerechtigung),
            (404, "not_found_error", FehlerArt.NichtGefunden),
            (429, "rate_limit_error", FehlerArt.ZuVieleAnfragen),
            (500, "api_error", FehlerArt.Ueberlastet),
            (529, "overloaded_error", FehlerArt.Ueberlastet),
        };
        var sitzung = await t.StartenAsync();
        foreach (var (status, typ, art) in faelle)
        {
            t.Api.Fehler(status, typ, "Testmeldung " + status);
            var ex = await ScheiternAsync(sitzung);
            Pruefe.IstTyp<AnthropicApiException>(ex, status.ToString(System.Globalization.CultureInfo.InvariantCulture));
            Pruefe.Gleich(art, FehlerAbbildung.AusAusnahme(ex), "Status " + status);
            Pruefe.Gleich(0, sitzung.Nachrichten.Count, "Nach Fehler " + status + " fällt der Zug weg.");
        }
        Pruefe.Gleich(faelle.Length, t.Api.Anfragen.Count, "Keine Wiederholungen im Test.");

        t.Api.Strom(Sse.Start() + Sse.Text(0, "Halb") + Sse.FehlerImStrom("overloaded_error", "Overloaded"));
        var imStrom = await ScheiternAsync(sitzung);
        Pruefe.IstTyp<AnthropicSseException>(imStrom);
        Pruefe.Gleich(FehlerArt.Ueberlastet, FehlerAbbildung.AusAusnahme(imStrom));
        Pruefe.Gleich(0, sitzung.Nachrichten.Count);

        t.Api.Fehler(403, "permission_error", "Testmeldung Berechtigung");
        var steuerung = t.Steuerung();
        await steuerung.FrageStellenAsync(Frage, AssistentModelle.Fable, websucheErlaubt: true).WaitAsync(Zeitlimit);
        var hinweis = Pruefe.IstTyp<HinweisEintrag>(steuerung.Verlauf.Eintraege[^1]);
        Pruefe.BeginntMit(FehlerAbbildung.Text(FehlerArt.KeineBerechtigung), hinweis.Text);
        Pruefe.Enthaelt("Anthropic meldet: „Testmeldung Berechtigung“.", hinweis.Text);
        Pruefe.EnthaeltNicht(TestSchluessel, hinweis.Text);
        await steuerung.DisposeAsync();
    }

    [Test]
    public async Task ZeitlimitUndLeerlauf()
    {
        using (var t = new Aufbau(_ordner.Pfad, zeitlimit: TimeSpan.FromMilliseconds(300)))
        {
            t.Api.Verzoegert(TimeSpan.FromSeconds(30), Sse.Start() + Sse.Text(0, "spät") + Sse.Ende("end_turn"));
            var sitzung = await t.StartenAsync();
            var ex = await ScheiternAsync(sitzung);
            Pruefe.Gleich(FehlerArt.Zeitueberschreitung, FehlerAbbildung.AusAusnahme(ex));
            Pruefe.Gleich(0, sitzung.Nachrichten.Count);
        }

        using (var t = new Aufbau(_ordner.Pfad, leerlauf: TimeSpan.FromMilliseconds(300)))
        {
            t.Api.Haengend(Sse.Start() + Sse.TextAnfang(0, "Halb"));
            var sitzung = await t.StartenAsync();
            var ereignisse = new List<TransportEreignis>();
            Exception? fehler = null;
            try
            {
                await foreach (var e in sitzung.SendenAsync(new FrageEingabe(Frage), CancellationToken.None))
                {
                    ereignisse.Add(e);
                }
            }
            catch (AssistentTransportFehler ex)
            {
                fehler = ex;
            }
            Pruefe.Gleich("Halb", Texte(ereignisse));
            Pruefe.Gleich(FehlerArt.Zeitueberschreitung, FehlerAbbildung.AusAusnahme(Pruefe.NichtNull(fehler)));
            Pruefe.Gleich(0, sitzung.Nachrichten.Count);
        }
    }

    [Test]
    public async Task KaputterStromIstKeinApiFehler()
    {
        using var t = new Aufbau(_ordner.Pfad);
        t.Api
            .Strom(Sse.Start() + "event: content_block_start\ndata: {\"type\":\"content_block_start\",\"index\":0,kaputt\n\n")
            .Strom(Sse.Start() + Sse.TextAnfang(0, "Abgerissen"));
        var sitzung = await t.StartenAsync();
        foreach (var name in new[] { "kaputtes JSON", "abgerissener Strom" })
        {
            var ereignisse = await FragenAsync(sitzung);
            var ende = Ende(ereignisse);
            Pruefe.Gleich(ZugEndeGrund.Fehler, ende.Grund, name);
            Pruefe.Gleich(FehlerArt.AntwortAbgebrochen, ende.Fehler, name);
            Pruefe.Gleich(0, sitzung.Nachrichten.Count, name);
        }
    }

    [Test]
    public async Task UnterbrechenHinterlaesstGueltigenVerlauf()
    {
        using var t = new Aufbau(_ordner.Pfad);
        t.Api
            .Strom(Sse.Start() + Sse.Text(0, "Erste Antwort.") + Sse.Ende("end_turn"))
            .Haengend(Sse.Start() + Sse.Thinking(0, "Denke.") + Sse.TextAnfang(1, "Halb"))
            .Strom(Sse.Start() + Sse.Text(0, "Dritte Antwort.") + Sse.Ende("end_turn"));
        var sitzung = await t.StartenAsync();
        await FragenAsync(sitzung, "Erste Frage");

        var ereignisse = new List<TransportEreignis>();
        Task? unterbrechen = null;
        await foreach (var e in sitzung.SendenAsync(new FrageEingabe("Zweite Frage"), CancellationToken.None))
        {
            ereignisse.Add(e);
            if (e is TextDelta && unterbrechen is null)
            {
                unterbrechen = sitzung.UnterbrechenAsync(CancellationToken.None);
            }
            if (e is ZugEnde)
            {
                break;
            }
        }
        await Pruefe.NichtNull(unterbrechen).WaitAsync(Zeitlimit);
        Pruefe.Gleich("Halb", Texte(ereignisse));
        Pruefe.Gleich(ZugEndeGrund.Unterbrochen, Ende(ereignisse).Grund);
        Pruefe.Gleich(2, sitzung.Nachrichten.Count, "Der unterbrochene Zug fällt weg.");

        await FragenAsync(sitzung, "Dritte Frage");
        var nachrichten = t.Api.Anfragen[2].Json.GetProperty("messages");
        Pruefe.Gleich(3, nachrichten.GetArrayLength());
        Pruefe.Gleich("Erste Frage", nachrichten[0].GetProperty("content").GetString());
        Pruefe.Gleich("Dritte Frage", nachrichten[2].GetProperty("content").GetString());
        Pruefe.Gleich(4, sitzung.Nachrichten.Count);

        await sitzung.UnterbrechenAsync(CancellationToken.None).WaitAsync(Zeitlimit);
        Pruefe.Gleich(4, sitzung.Nachrichten.Count);
    }

    [Test]
    public async Task VerlaufWirdVerschluesseltGespeichertGeladenUndGeloescht()
    {
        const string geheim = "Geheime Frage zu PERS-1a2b3c4d";
        using var t = new Aufbau(_ordner.Pfad);
        t.Api.Strom(Sse.Start() + Sse.Thinking(0, "Ich prüfe den Fund.") + Sse.Text(1, "Gespeicherte Antwort.") + Sse.Ende("end_turn"));
        var sitzung = await t.StartenAsync();
        await FragenAsync(sitzung, geheim);

        var datei = t.Dateien.Single();
        Pruefe.Gleich(GespraechsSpeicher.Praefix + sitzung.Id + GespraechsSpeicher.Endung, Path.GetFileName(datei));
        var bytes = File.ReadAllBytes(datei);
        Pruefe.Wahr(bytes.AsSpan().StartsWith("AFG1"u8));
        foreach (var klar in new[] { geheim, "Ich prüfe", "Gespeicherte Antwort", Signatur, "PERS-1a2b3c4d" })
        {
            Pruefe.Falsch(bytes.AsSpan().IndexOf(Encoding.UTF8.GetBytes(klar)) >= 0, klar + " (UTF-8)");
            Pruefe.Falsch(bytes.AsSpan().IndexOf(Encoding.Unicode.GetBytes(klar)) >= 0, klar + " (UTF-16)");
        }

        var api2 = new FakeApi();
        using var transport2 = new MessagesTransport(t.Schluessel, t.Speicher, api2, maxWiederholungen: 0, zeitlimit: null, TimeSpan.FromMinutes(1));
        var abgebrochen = transport2.GespraechLadenAsync(new CancellationToken(canceled: true));
        await Task.WhenAny(abgebrochen).WaitAsync(Zeitlimit);
        Pruefe.Wahr(abgebrochen.IsCanceled);
        var geladen = Pruefe.NichtNull(await transport2.GespraechLadenAsync(CancellationToken.None).WaitAsync(Zeitlimit));
        Pruefe.Gleich(2, geladen.Eintraege.Count);
        Pruefe.Gleich(geheim, Pruefe.IstTyp<NutzerNachricht>(geladen.Eintraege[0]).Text);
        var antwort = Pruefe.IstTyp<ClaudeAntwort>(geladen.Eintraege[1]);
        Pruefe.Gleich("Gespeicherte Antwort.", antwort.Text);
        Pruefe.Gleich(AntwortStatus.Fertig, antwort.Status);
        Pruefe.Gleich(new NutzungEreignis(100, 42, 20, 50), geladen.Verbrauch);

        var weiter = geladen.Sitzung;
        await weiter.OptionenAendernAsync(t.Optionen(), CancellationToken.None);
        api2.Strom(Sse.Start() + Sse.Text(0, "Weiter.") + Sse.Ende("end_turn"));
        await FragenAsync(weiter, "Zweite Frage");
        var anfrage = api2.Anfragen.Single();
        Pruefe.Gleich(3, anfrage.Json.GetProperty("messages").GetArrayLength());
        GleichesJson(sitzung.Nachrichten[0].Nachricht, Nachricht(anfrage, 0), "Frage");
        GleichesJson(sitzung.Nachrichten[1].Nachricht, Nachricht(anfrage, 1), "Antwort");
        GleichesJson(ThinkingErwartet("Ich prüfe den Fund."), Block(Nachricht(anfrage, 1), "thinking"), "Thinking nach dem Laden");

        t.Api.Strom(Sse.Start() + Sse.Text(0, "Andere Antwort.") + Sse.Ende("end_turn"));
        var andere = await t.StartenAsync();
        await FragenAsync(andere, "Andere Frage");
        File.WriteAllText(Path.Combine(t.Speicher.Ordner, "notiz.txt"), "bleibt");
        Pruefe.Gleich(2, t.Speicher.Ids().Count);

        var anfragenVorher = api2.Anfragen.Count + t.Api.Anfragen.Count;
        await weiter.LoeschenAsync(CancellationToken.None).WaitAsync(Zeitlimit);
        Pruefe.Gleich(anfragenVorher, api2.Anfragen.Count + t.Api.Anfragen.Count, "Löschen schickt nichts an Anthropic.");
        Pruefe.Gleich(0, t.Speicher.Ids().Count);
        Pruefe.Folge(["notiz.txt"], t.Dateien.Select(Path.GetFileName));
        Pruefe.Null(transport2.GespraechLaden());
        Pruefe.Wirft<InvalidOperationException>(() =>
            weiter.SendenAsync(new FrageEingabe("x"), CancellationToken.None).GetAsyncEnumerator().MoveNextAsync().AsTask().GetAwaiter().GetResult());
        await weiter.DisposeAsync();
        await sitzung.DisposeAsync();
        await andere.DisposeAsync();
        Pruefe.Gleich(0, t.Speicher.Ids().Count, "Entsorgen speichert nichts neu.");
    }

    [Test]
    public async Task ThinkingNachVorspannAenderungEntfernt()
    {
        using var t = new Aufbau(_ordner.Pfad);
        var sitzung = await t.StartenAsync();
        t.Api.Strom(Sse.Start() + Sse.Thinking(0, "Erstes Denken.") + Sse.Text(1, "Eins.") + Sse.Ende("end_turn"));
        await FragenAsync(sitzung, "Eins");

        await sitzung.OptionenAendernAsync(t.Optionen(AssistentModelle.Opus), CancellationToken.None);
        t.Api.Strom(Sse.Start("claude-opus-5-5") + Sse.Text(0, "Zwei.") + Sse.Ende("end_turn"));
        await FragenAsync(sitzung, "Zwei");
        var zwei = t.Api.Anfragen[1];
        Pruefe.Gleich("claude-opus-5-5", zwei.Json.GetProperty("model").GetString());
        GleichesJson(ThinkingErwartet("Erstes Denken."), Block(Nachricht(zwei, 1), "thinking"), "Thinking nach dem Modellwechsel");

        await sitzung.OptionenAendernAsync(t.Optionen(AssistentModelle.Opus, websuche: false), CancellationToken.None);
        t.Api.Strom(Sse.Start("claude-opus-5-5") + Sse.Text(0, "Drei.") + Sse.Ende("end_turn"));
        await FragenAsync(sitzung, "Drei");
        var drei = t.Api.Anfragen[2];
        Pruefe.Folge(["text"], Typen(Nachricht(drei, 1)));
        Pruefe.Gleich(t.Katalog.Definitionen.Count, drei.Json.GetProperty("tools").GetArrayLength());
        Pruefe.Falsch(sitzung.Nachrichten.Any(n => n.IstAntwort && Typen(n.Nachricht).Contains("thinking")));
        var geladen = Pruefe.NichtNull(t.Transport.GespraechLaden());
        Pruefe.Gleich(6, geladen.Eintraege.Count);
        await geladen.Sitzung.DisposeAsync();

        var neu = await t.StartenAsync(AssistentModelle.Opus, websuche: false);
        t.Api.Strom(Sse.Start("claude-opus-5-5") + Sse.Thinking(0, "Neues Denken.") + Sse.Text(1, "Vier.") + Sse.Ende("end_turn"));
        await FragenAsync(neu, "Vier");
        t.Schluessel.Speichern(TestSchluessel2);
        t.Api.Strom(Sse.Start("claude-opus-5-5") + Sse.Text(0, "Fünf.") + Sse.Ende("end_turn"));
        await FragenAsync(neu, "Fünf");
        var fuenf = t.Api.Anfragen[^1];
        Pruefe.Folge(["text"], Typen(Nachricht(fuenf, 1)));
        Pruefe.Wahr(fuenf.Kopf("x-api-key") == TestSchluessel2 || fuenf.Kopf("Authorization") == "Bearer " + TestSchluessel2,
            "Der Schlüssel wird je Anfrage aus dem Schlüsselspeicher gelesen.");
    }

    [Test]
    public async Task OhneSchluesselKeineSitzungUndKeineAnfrage()
    {
        using var t = new Aufbau(_ordner.Pfad, schluessel: false);
        var fehler = Pruefe.Wirft<AssistentTransportFehler>(() =>
            t.Transport.SitzungStartenAsync(t.Optionen(), CancellationToken.None).GetAwaiter().GetResult());
        Pruefe.Gleich(FehlerArt.KeinSchluessel, fehler.Art);
        Pruefe.Gleich(0, t.Api.Anfragen.Count);

        t.Schluessel.Speichern(TestSchluessel);
        var sitzung = await t.StartenAsync();
        t.Schluessel.Loeschen();
        var ex = await ScheiternAsync(sitzung);
        Pruefe.Gleich(FehlerArt.KeinSchluessel, FehlerAbbildung.AusAusnahme(ex));
        Pruefe.Gleich(0, t.Api.Anfragen.Count);
        Pruefe.Gleich(0, sitzung.Nachrichten.Count);
        Pruefe.Null(t.Transport.GespraechLaden());
    }
}

internal sealed record FakeAnfrage(string Methode, string Url, IReadOnlyDictionary<string, string> Koepfe, string Text)
{
    public JsonElement Json { get; } = JsonSerializer.Deserialize<JsonElement>(Text);

    public string? Kopf(string name) => Koepfe.TryGetValue(name, out var wert) ? wert : null;
}

internal sealed class FakeApi : HttpMessageHandler
{
    private readonly object _sperre = new();
    private readonly Queue<Func<CancellationToken, Task<HttpResponseMessage>>> _antworten = new();
    private readonly List<FakeAnfrage> _anfragen = [];

    public IReadOnlyList<FakeAnfrage> Anfragen
    {
        get
        {
            lock (_sperre)
            {
                return _anfragen.ToList();
            }
        }
    }

    public FakeApi Strom(string sse) => Hinzu(_ => Task.FromResult(Antwort(HttpStatusCode.OK, sse, "text/event-stream")));

    public FakeApi Fehler(int status, string typ, string text) => Hinzu(_ => Task.FromResult(Antwort((HttpStatusCode)status,
        new JsonObject
        {
            ["type"] = "error",
            ["error"] = new JsonObject { ["type"] = typ, ["message"] = text },
            ["request_id"] = "req_test",
        }.ToJsonString(),
        "application/json")));

    public FakeApi Haengend(string sseAnfang) => Hinzu(_ =>
    {
        var antwort = new HttpResponseMessage(HttpStatusCode.OK)
        {
            Content = new StreamContent(new HaengenderStrom(Encoding.UTF8.GetBytes(sseAnfang))),
        };
        antwort.Content.Headers.ContentType = new MediaTypeHeaderValue("text/event-stream");
        return Task.FromResult(antwort);
    });

    public FakeApi Verzoegert(TimeSpan dauer, string sse) => Hinzu(async abbruch =>
    {
        await Task.Delay(dauer, abbruch);
        return Antwort(HttpStatusCode.OK, sse, "text/event-stream");
    });

    protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken)
    {
        var text = request.Content is null ? "" : await request.Content.ReadAsStringAsync(cancellationToken);
        var koepfe = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        foreach (var kopf in request.Headers)
        {
            koepfe[kopf.Key] = string.Join(",", kopf.Value);
        }
        Func<CancellationToken, Task<HttpResponseMessage>> naechste;
        lock (_sperre)
        {
            _anfragen.Add(new FakeAnfrage(request.Method.Method, request.RequestUri?.ToString() ?? "", koepfe, text));
            if (_antworten.Count == 0)
            {
                throw new InvalidOperationException("FakeApi: keine Antwort vorbereitet.");
            }
            naechste = _antworten.Dequeue();
        }
        return await naechste(cancellationToken);
    }

    private FakeApi Hinzu(Func<CancellationToken, Task<HttpResponseMessage>> antwort)
    {
        lock (_sperre)
        {
            _antworten.Enqueue(antwort);
        }
        return this;
    }

    private static HttpResponseMessage Antwort(HttpStatusCode status, string inhalt, string art)
    {
        var antwort = new HttpResponseMessage(status) { Content = new StringContent(inhalt, Encoding.UTF8, art) };
        antwort.Headers.Add("request-id", "req_test");
        return antwort;
    }
}

internal sealed class HaengenderStrom(byte[] daten) : Stream
{
    private int _position;

    public override bool CanRead => true;

    public override bool CanSeek => false;

    public override bool CanWrite => false;

    public override long Length => throw new NotSupportedException();

    public override long Position
    {
        get => throw new NotSupportedException();
        set => throw new NotSupportedException();
    }

    public override void Flush()
    {
    }

    public override int Read(byte[] buffer, int offset, int count) =>
        ReadAsync(buffer.AsMemory(offset, count), CancellationToken.None).AsTask().GetAwaiter().GetResult();

    public override Task<int> ReadAsync(byte[] buffer, int offset, int count, CancellationToken cancellationToken) =>
        ReadAsync(buffer.AsMemory(offset, count), cancellationToken).AsTask();

    public override async ValueTask<int> ReadAsync(Memory<byte> buffer, CancellationToken cancellationToken = default)
    {
        if (_position >= daten.Length)
        {
            await Task.Delay(Timeout.Infinite, cancellationToken);
        }
        var n = Math.Min(buffer.Length, daten.Length - _position);
        daten.AsSpan(_position, n).CopyTo(buffer.Span);
        _position += n;
        return n;
    }

    public override long Seek(long offset, SeekOrigin origin) => throw new NotSupportedException();

    public override void SetLength(long value) => throw new NotSupportedException();

    public override void Write(byte[] buffer, int offset, int count) => throw new NotSupportedException();
}

internal static class Sse
{
    public static string Start(string modell = "claude-fable-5-2") => E("message_start", ("message", new JsonObject
    {
        ["id"] = "msg_test",
        ["type"] = "message",
        ["role"] = "assistant",
        ["model"] = modell,
        ["content"] = new JsonArray(),
        ["stop_reason"] = null,
        ["stop_sequence"] = null,
        ["usage"] = new JsonObject
        {
            ["input_tokens"] = 100,
            ["output_tokens"] = 1,
            ["cache_creation_input_tokens"] = 50,
            ["cache_read_input_tokens"] = 20,
        },
    }));

    public static string Text(int index, params string[] teile) => TextAnfang(index, teile) + Stopp(index);

    public static string TextAnfang(int index, params string[] teile)
    {
        var sse = new StringBuilder(E("content_block_start", ("index", index), ("content_block", new JsonObject { ["type"] = "text", ["text"] = "" })));
        foreach (var teil in teile)
        {
            sse.Append(E("content_block_delta", ("index", index), ("delta", new JsonObject { ["type"] = "text_delta", ["text"] = teil })));
        }
        return sse.ToString();
    }

    public static string Thinking(int index, string text) =>
        E("content_block_start", ("index", index), ("content_block", new JsonObject { ["type"] = "thinking", ["thinking"] = "", ["signature"] = "" }))
        + E("content_block_delta", ("index", index), ("delta", new JsonObject { ["type"] = "thinking_delta", ["thinking"] = text }))
        + E("content_block_delta", ("index", index), ("delta", new JsonObject { ["type"] = "signature_delta", ["signature"] = "c2lnbmF0dXItdGVzdA==" }))
        + Stopp(index);

    public static string RedactedThinking(int index, string daten) =>
        E("content_block_start", ("index", index), ("content_block", new JsonObject { ["type"] = "redacted_thinking", ["data"] = daten }))
        + Stopp(index);

    public static string ToolUse(int index, string id, string name, params string[] teile) =>
        Eingabe(index, new JsonObject { ["type"] = "tool_use", ["id"] = id, ["name"] = name, ["input"] = new JsonObject() }, teile);

    public static string ServerToolUse(int index, string id, params string[] teile) =>
        Eingabe(index, new JsonObject { ["type"] = "server_tool_use", ["id"] = id, ["name"] = "web_search", ["input"] = new JsonObject() }, teile);

    public static string SuchErgebnis(int index, string werkzeugId) =>
        E("content_block_start", ("index", index), ("content_block", new JsonObject
        {
            ["type"] = "web_search_tool_result",
            ["tool_use_id"] = werkzeugId,
            ["content"] = new JsonArray(new JsonObject
            {
                ["type"] = "web_search_result",
                ["title"] = "Beispiel",
                ["url"] = "https://example.com/a",
                ["encrypted_content"] = "ZW5j",
                ["page_age"] = null,
            }),
        }))
        + Stopp(index);

    public static string Ende(string grund, JsonObject? details = null)
    {
        var delta = new JsonObject { ["stop_reason"] = grund, ["stop_sequence"] = null };
        if (details is not null)
        {
            delta["stop_details"] = details;
        }
        return E("message_delta", ("delta", delta), ("usage", new JsonObject { ["output_tokens"] = 42 })) + E("message_stop");
    }

    public static string FehlerImStrom(string typ, string text) =>
        E("error", ("error", new JsonObject { ["type"] = typ, ["message"] = text }));

    private static string Eingabe(int index, JsonObject block, string[] teile)
    {
        var sse = new StringBuilder(E("content_block_start", ("index", index), ("content_block", block)));
        foreach (var teil in teile)
        {
            sse.Append(E("content_block_delta", ("index", index), ("delta", new JsonObject { ["type"] = "input_json_delta", ["partial_json"] = teil })));
        }
        return sse.Append(Stopp(index)).ToString();
    }

    private static string Stopp(int index) => E("content_block_stop", ("index", index));

    private static string E(string typ, params (string Name, JsonNode? Wert)[] felder)
    {
        var daten = new JsonObject { ["type"] = typ };
        foreach (var (name, wert) in felder)
        {
            daten[name] = wert;
        }
        return "event: " + typ + "\ndata: " + daten.ToJsonString() + "\n\n";
    }
}
