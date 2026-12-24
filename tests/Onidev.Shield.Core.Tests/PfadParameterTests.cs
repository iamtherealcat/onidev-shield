using System.Collections.Concurrent;
using Onidev.Shield.Core.Berichte;
using Onidev.Shield.Core.Engine;
using Onidev.Shield.Core.Infrastruktur;
using Onidev.Shield.Core.Modelle;
using Onidev.Shield.Core.Tests.MiniTest;

namespace Onidev.Shield.Core.Tests;

public sealed class PfadParameterTests : IDisposable
{
    private const string Keiner = "Keiner der angegebenen Projektpfade ist verwendbar: Projektpfad nicht gefunden und uebersprungen: C:\\fehlt";

    private readonly TestOrdner _ordner = new("Pfad-Parameter");

    public void Dispose() => _ordner.Dispose();

    private static string Details(EngineErgebnis e) =>
        $"{e.Beschreibung} Exit={e.ExitCode} stderr=[{string.Join(" | ", e.FehlerAusgabe)}]";

    private static async Task<(EngineErgebnis Ergebnis, List<EngineEreignis> Ereignisse)> LaufAsync(EngineKonfiguration k, EngineAuftrag auftrag)
    {
        var queue = new ConcurrentQueue<EngineEreignis>();
        var ergebnis = await new EngineClient(k).AusfuehrenAsync(auftrag, queue.Enqueue);
        return (ergebnis, queue.ToList());
    }

    private static int Anzahl(string text, string teil)
    {
        var n = 0;
        for (var i = text.IndexOf(teil, StringComparison.Ordinal); i >= 0; i = text.IndexOf(teil, i + teil.Length, StringComparison.Ordinal))
        {
            n++;
        }
        return n;
    }

    [Test]
    public void FehlermeldungDerEngineMitRatStattPraefix()
    {
        var e = new EngineErgebnis
        {
            Modus = EngineModus.Scan,
            ExitCode = 2,
            FehlerAusgabe = ["WARNUNG: unwichtig", "FEHLER: " + Keiner],
            FehlerZeilenGesamt = 2,
            LetzterFehlerLog = Keiner,
        };
        Pruefe.Gleich(Keiner, e.Fehlermeldung);
        Pruefe.Gleich("Die Engine hat den Vorgang abgelehnt: " + Keiner + ". Prüf die ausgewählten Ordner und starte den Scan erneut.", e.Beschreibung);
        Pruefe.Falsch(e.Beschreibung.Contains("FEHLER", StringComparison.Ordinal), "Kein Praefix in Großbuchstaben.");

        var details = e.FehlerDetails();
        Pruefe.Enthaelt("FEHLER: " + Keiner, details);
        Pruefe.Gleich(1, Anzahl(details, Keiner), details);
        Pruefe.Falsch(details.Contains("Log: ", StringComparison.Ordinal), details);

        var anders = new EngineErgebnis { ExitCode = 2, FehlerAusgabe = ["FEHLER: a"], LetzterFehlerLog = "b" };
        Pruefe.Enthaelt("Log: b", anders.FehlerDetails());
        Pruefe.Gleich("a", anders.Fehlermeldung, "stderr mit FEHLER: geht vor.");
    }

    [Test]
    public void RatJeModusUndDatenordner()
    {
        EngineErgebnis Abgelehnt(EngineModus m, string text) => new() { Modus = m, ExitCode = 2, FehlerAusgabe = ["FEHLER: " + text] };

        Pruefe.Enthaelt("Prüf die ausgewählten Ordner und starte den Scan erneut.", Abgelehnt(EngineModus.KomplettScan, "x").Beschreibung);
        Pruefe.Enthaelt("Prüf die ausgewählten Ordner", Abgelehnt(EngineModus.ProjektScan, "x").Beschreibung);
        var vorschau = Abgelehnt(EngineModus.Vorschau, "Bericht nicht gefunden: C:\\b.json").Beschreibung;
        Pruefe.Gleich("Die Engine hat den Vorgang abgelehnt: Bericht nicht gefunden: C:\\b.json. Starte einen neuen Scan und wiederhole die Aktion danach.", vorschau);
        Pruefe.Enthaelt("Starte einen neuen Scan", Abgelehnt(EngineModus.Quarantaene, "-BerichtPfad wird nicht gelesen: x").Beschreibung);
        Pruefe.Enthaelt("Lade die Quarantäne-Liste neu", Abgelehnt(EngineModus.Wiederherstellen, "x").Beschreibung);
        Pruefe.Enthaelt("Starte die App neu", Abgelehnt(EngineModus.Status, "x").Beschreibung);
        Pruefe.Enthaelt("Prüf den Datenordner der App", Abgelehnt(EngineModus.Scan, "-DatenOrdner wird nicht verwendet: \\\\s\\d - Netzwerkpfad. Nur lokale Ordner sind erlaubt.").Beschreibung);
        Pruefe.Enthaelt("Prüf den Datenordner der App", Abgelehnt(EngineModus.Status, "Admin-Lauf: Der Datenordner C:\\D ist nicht geschuetzt (Benutzer).").Beschreibung);
        Pruefe.Enthaelt("Starte einen neuen Scan", Abgelehnt(EngineModus.Vorschau, "Bericht nicht gefunden: C:\\Datenordner\\b.json").Beschreibung,
            "Ein Pfad mit \"Datenordner\" im Namen ist kein Fehler des Datenordners.");

        var laufzeit = new EngineErgebnis { Modus = EngineModus.Status, ExitCode = 1, FehlerAusgabe = ["FEHLER: Standard-Datenordner wird nicht verwendet: X."] };
        Pruefe.Gleich("Die Engine wurde mit einem Fehler beendet (Exitcode 1): Standard-Datenordner wird nicht verwendet: X. Prüf den Datenordner der App und starte den Vorgang erneut.", laufzeit.Beschreibung);
    }

    [Test]
    public void FehlermeldungOhneStderrOderAusPowerShell()
    {
        var nurLog = new EngineErgebnis { Modus = EngineModus.Scan, ExitCode = 1, LetzterFehlerLog = "  Modul kaputt  " };
        Pruefe.Gleich("Modul kaputt", nurLog.Fehlermeldung);
        Pruefe.Gleich("Die Engine wurde mit einem Fehler beendet (Exitcode 1): Modul kaputt. Starte den Vorgang erneut. Bleibt der Fehler, findest du mehr in den Details.", nurLog.Beschreibung);

        var ps = new EngineErgebnis
        {
            ExitCode = 1,
            FehlerAusgabe = ["Die Datei ist beschädigt.", "In Zeile:12 Zeichen:5", "    + CategoryInfo          : NotSpecified", "    + FullyQualifiedErrorId : x"],
        };
        Pruefe.Gleich("Die Datei ist beschädigt.", ps.Fehlermeldung);
        Pruefe.Enthaelt("(Exitcode 1): Die Datei ist beschädigt. Starte", ps.Beschreibung);

        Pruefe.Null(new EngineErgebnis { ExitCode = 2 }.Fehlermeldung);
        Pruefe.Gleich("Die Engine hat den Vorgang wegen ungültiger Angaben abgelehnt (Exitcode 2). Prüf die ausgewählten Ordner und starte den Scan erneut.",
            new EngineErgebnis { ExitCode = 2 }.Beschreibung);
        Pruefe.Gleich("Die Engine wurde mit einem Fehler beendet (Exitcode 1). Starte den Vorgang erneut. Bleibt der Fehler, findest du mehr in den Details.",
            new EngineErgebnis { ExitCode = 1 }.Beschreibung);
        Pruefe.Enthaelt("(Exitcode 3)", new EngineErgebnis { ExitCode = 3 }.Beschreibung);
        var ohneEnde = new EngineErgebnis { ExitCode = 0, FehlerAusgabe = ["FEHLER: "] };
        Pruefe.Null(ohneEnde.Fehlermeldung, "Leeres FEHLER: ist keine Meldung.");
        Pruefe.Enthaelt("ohne Abschluss-Ereignis", ohneEnde.Beschreibung);
        Pruefe.Enthaelt("Starte den Vorgang erneut.", ohneEnde.Beschreibung);
        Pruefe.Enthaelt("Starte die App neu", new EngineErgebnis { ExitCode = null }.Beschreibung);
        Pruefe.Gleich("Erfolgreich abgeschlossen.", new EngineErgebnis { ExitCode = 0, Ende = new EndeEreignis(), FehlerAusgabe = ["FEHLER: x"] }.Beschreibung);
    }

    [Test]
    public void FehlermeldungMachtUnsichtbaresSichtbarUndKappt()
    {
        var e = new EngineErgebnis { ExitCode = 2, FehlerAusgabe = ["fehler: Ordner C:\\x\u202Eyz fehlt."] };
        var m = Pruefe.NichtNull(e.Fehlermeldung);
        Pruefe.Gleich("Ordner C:\\x\\u202Eyz fehlt.", m, "Praefix ohne Gross-/Kleinschreibung, Bidi-Zeichen sichtbar.");
        Pruefe.Falsch(e.Beschreibung.Contains('\u202E', StringComparison.Ordinal));
        Pruefe.Falsch(e.FehlerDetails().Contains('\u202E', StringComparison.Ordinal));
        Pruefe.Wahr(e.Beschreibung.EndsWith("fehlt. Prüf die ausgewählten Ordner und starte den Scan erneut.", StringComparison.Ordinal), "Kein doppelter Punkt.");

        var lang = new EngineErgebnis { ExitCode = 1, FehlerAusgabe = ["FEHLER: " + new string('x', 5000)] };
        Pruefe.Kleiner(Pruefe.NichtNull(lang.Fehlermeldung).Length, 1100);
        Pruefe.Enthaelt("(5000 Zeichen)", lang.Fehlermeldung);
    }

    [Test]
    public void OrdnerauswahlVorDemScan()
    {
        var a = Directory.CreateDirectory(Path.Join(_ordner.Pfad, "A")).FullName;
        var b = Directory.CreateDirectory(Path.Join(_ordner.Pfad, "B mit Leerzeichen")).FullName;
        var fehlt = Path.Join(_ordner.Pfad, "fehlt");

        var auswahl = EngineArgumente.PfadeAuswaehlen([a, null, "  ", fehlt, @"\\server\freigabe", @"relativ\x", a.ToUpperInvariant() + "\\", b]);
        Pruefe.Folge([a, b], auswahl.Verwendbar);
        Pruefe.Falsch(auswahl.KeinerVerwendbar);
        Pruefe.Gleich(3, auswahl.Verworfen.Count);
        Pruefe.Gleich(fehlt, auswahl.Verworfen[0].Pfad);
        Pruefe.Enthaelt("wurde nicht gefunden", auswahl.Verworfen[0].Grund);
        Pruefe.Enthaelt("Netzwerkpfade werden nicht verwendet", auswahl.Verworfen[1].Grund);
        Pruefe.Enthaelt("nicht vollständig", auswahl.Verworfen[2].Grund);
        var meldung = Pruefe.NichtNull(auswahl.Meldung);
        Pruefe.Wahr(meldung.StartsWith("3 Ordner werden nicht geprüft, der Scan läuft mit den übrigen.", StringComparison.Ordinal), meldung);
        Pruefe.Enthaelt(auswahl.Verworfen[1].Grund, meldung);

        Pruefe.Folge([a, fehlt], EngineArgumente.PfadeAuswaehlen([a, fehlt], nurVorhandene: false).Verwendbar);
        Pruefe.Null(EngineArgumente.PfadeAuswaehlen([a]).Meldung);

        var nbsp = Directory.CreateDirectory(Path.Join(_ordner.Pfad, "A\u00A0")).FullName;
        var prozent = Directory.CreateDirectory(Path.Join(_ordner.Pfad, "100%")).FullName;
        Pruefe.Wahr(nbsp.EndsWith('\u00A0'));
        var spezial = EngineArgumente.PfadeAuswaehlen([nbsp, prozent, "\t\"" + a + "\" "]);
        Pruefe.Folge([nbsp, a], spezial.Verwendbar);
        Pruefe.Gleich(prozent, spezial.Verworfen.Single().Pfad);
        Pruefe.Enthaelt("%-Zeichen", spezial.Verworfen.Single().Grund);

        var keiner = EngineArgumente.PfadeAuswaehlen([fehlt, @"\\server\x", @"\ohne-laufwerk", @"C:\a|b", "C:\\x\ny"]);
        Pruefe.Wahr(keiner.KeinerVerwendbar);
        Pruefe.Gleich(5, keiner.Verworfen.Count);
        var text = Pruefe.NichtNull(keiner.Meldung);
        Pruefe.Wahr(text.StartsWith("Keiner der ausgewählten Ordner lässt sich prüfen, der Scan startet deshalb nicht. Wähl mindestens", StringComparison.Ordinal), text);
        Pruefe.Enthaelt("Dazu 2 weitere.", text);
        Pruefe.Enthaelt("kein Ordner ausgewählt", EngineArgumente.PfadeAuswaehlen([]).Meldung);
        Pruefe.Wahr(EngineArgumente.PfadeAuswaehlen([" "]).KeinerVerwendbar);
        Pruefe.Wirft<ArgumentNullException>(() => EngineArgumente.PfadeAuswaehlen(null!));

        var ex = Pruefe.Wirft<ArgumentException>(() => EngineArgumente.Erzeugen(@"C:\e\Waechter.ps1", @"C:\d", EngineAuftrag.KomplettScan([a, @"\\server\x"])));
        Pruefe.Enthaelt("Entfern den Ordner aus der Auswahl", ex.Message);
    }

    [Test]
    public void NurOnlineDateienWerdenNieGeoeffnet()
    {
        var datei = _ordner.Datei("Bericht_20261206_010000.json");
        File.WriteAllText(datei, "{\"funde\":[]}");
        Pruefe.Falsch(PfadPruefung.IstNurOnline(datei));
        Pruefe.Falsch(PfadPruefung.IstNurOnline(Path.Join(_ordner.Pfad, "fehlt.json")), "Fehlend ist nicht online.");
        Pruefe.Falsch(PfadPruefung.IstNurOnline(null));
        Pruefe.Wahr(PfadPruefung.IstNurOnline(@"\\server\x\b.json"), "Netzwerkpfad: fail-closed, ohne Zugriff.");
        Pruefe.Gleich(0, BerichtVerwaltung.Laden(datei).Funde.Count);

        File.SetAttributes(datei, FileAttributes.Offline);
        if ((File.GetAttributes(datei) & FileAttributes.Offline) == 0)
        {
            throw new TestUebersprungen("Das Attribut Offline lässt sich hier nicht setzen.");
        }
        try
        {
            Pruefe.Wahr(PfadPruefung.IstNurOnline(datei));
            Pruefe.Enthaelt("nur online", Pruefe.Wirft<InvalidDataException>(() => BerichtVerwaltung.Laden(datei)).Message);
        }
        finally
        {
            File.SetAttributes(datei, FileAttributes.Normal);
        }
    }

    [Test(Kategorie = "robust")]
    public async Task HinweiseDirektNachStartWerdenMarkiertUndGesammelt()
    {
        var (e, ereignisse) = await LaufAsync(FalscheEngine.Konfiguration("vorlauf", _ordner.Pfad), EngineAuftrag.Status());
        Pruefe.Wahr(e.Erfolgreich, Details(e));
        var logs = ereignisse.OfType<LogEreignis>().ToList();
        Pruefe.Folge(
            [true, true, true, true, true, true, false, false],
            logs.Select(l => l.DirektNachStart),
            "Vorlauf bis zum ersten modul; freier Text und unbekannte Ereignisse beenden ihn nicht.");
        Pruefe.Folge(
            [
                "Projektpfad uebersprungen: C:\\a - Netzwerkpfad, nicht geprueft",
                "Moduldatei nicht geladen: X.ps1",
                "Ordner C:\\x\\u202Eyz uebersprungen",
                "nach dem unbekannten Ereignis",
            ],
            e.StartWarnungen,
            "Nur warnung und fehler, ohne Doppelte, Bidi-Zeichen sichtbar.");

        var zusatz = new Dictionary<string, string> { ["AF_TEST_N"] = "150" };
        var (flut, _) = await LaufAsync(FalscheEngine.Konfiguration("vorlauf-flut", _ordner.Pfad, zusatz), EngineAuftrag.Status());
        Pruefe.Gleich(EngineErgebnis.MaxStartWarnungen + 1, flut.StartWarnungen.Count);
        Pruefe.Gleich("Wurzel 99 uebersprungen", flut.StartWarnungen[EngineErgebnis.MaxStartWarnungen - 1]);
        Pruefe.Gleich("… und 50 weitere Warnungen (siehe Protokoll).", flut.StartWarnungen[^1]);
    }

    [Test(Kategorie = "robust")]
    public async Task ParameterfehlerVorStartWieDieEngine()
    {
        var (e, ereignisse) = await LaufAsync(FalscheEngine.Konfiguration("parameterfehler", _ordner.Pfad), EngineAuftrag.Scan());
        Pruefe.Gleich(2, e.ExitCode);
        Pruefe.Null(e.Start);
        Pruefe.Falsch(Pruefe.IstTyp<LogEreignis>(ereignisse.First(x => x is LogEreignis)).DirektNachStart, "Vor start gibt es keinen Vorlauf.");
        Pruefe.Gleich(0, e.StartWarnungen.Count);
        Pruefe.Gleich(Keiner, e.LetzterFehlerLog);
        Pruefe.Gleich(Keiner, e.Fehlermeldung);
        Pruefe.Gleich("Die Engine hat den Vorgang abgelehnt: " + Keiner + ". Prüf die ausgewählten Ordner und starte den Scan erneut.", e.Beschreibung);
        Pruefe.Gleich(1, Anzahl(e.FehlerDetails(), Keiner), e.FehlerDetails());
    }

    [Test(Kategorie = "e2e", ZeitlimitMs = 120_000)]
    public async Task MockEngineUeberspringtProjektpfadeUndMeldetSieDirektNachStart()
    {
        using var daten = new TestOrdner("Pfad-Parameter Daten");
        var basis = MockEngine.Konfiguration(daten.Pfad);
        var k = basis with { Umgebung = new Dictionary<string, string>(basis.Umgebung!) { ["AF_MOCK_FEHLEND"] = @"C:\fehlt" } };

        var (e, ereignisse) = await LaufAsync(k, EngineAuftrag.Scan(7, schnell: true, [@"C:\Projekte", @"C:\fehlt"]));
        Pruefe.Wahr(e.Erfolgreich, Details(e));
        const string Hinweis = @"Projektpfad nicht gefunden und uebersprungen: C:\fehlt";
        Pruefe.Gleich(Hinweis, e.StartWarnungen[0], "Der Hinweis kommt als erstes nach start.");
        var protokoll = ereignisse.Where(x => x is not TextAusgabe).ToList();
        Pruefe.IstTyp<StartEreignis>(protokoll[0]);
        var log = Pruefe.IstTyp<LogEreignis>(protokoll[1]);
        Pruefe.Gleich(Hinweis, log.Text);
        Pruefe.Gleich(LogStufe.Warnung, log.Stufe);
        Pruefe.Wahr(log.DirektNachStart);
        Pruefe.Falsch(ereignisse.OfType<FortschrittEreignis>().Any(f => f.Text?.Contains(@"C:\fehlt", StringComparison.OrdinalIgnoreCase) == true), "Der fehlende Ordner wird nicht durchsucht.");
        Pruefe.Wahr(ereignisse.OfType<FortschrittEreignis>().Any(f => f.Text?.Contains(@"C:\Projekte", StringComparison.Ordinal) == true));

        var (komplett, _) = await LaufAsync(k, EngineAuftrag.KomplettScan([@"C:\fehlt", @"C:\x\%AF_NICHT_GESETZT%", @"C:\Projekte"]));
        Pruefe.Wahr(komplett.Erfolgreich, Details(komplett));
        Pruefe.Gleich(Hinweis, komplett.StartWarnungen[0]);
        Pruefe.Wahr(komplett.StartWarnungen[1].StartsWith(@"Projektpfad uebersprungen: C:\x\%AF_NICHT_GESETZT% - enthaelt nach dem Ersetzen", StringComparison.Ordinal),
            komplett.StartWarnungen[1]);

        var (keiner, kEreignisse) = await LaufAsync(k, EngineAuftrag.ProjektScan([@"C:\fehlt"]));
        Pruefe.Gleich(2, keiner.ExitCode, Details(keiner));
        Pruefe.Null(keiner.Start);
        Pruefe.Gleich("Keiner der angegebenen Projektpfade ist verwendbar: " + Hinweis, keiner.Fehlermeldung);
        Pruefe.Gleich("Die Engine hat den Vorgang abgelehnt: Keiner der angegebenen Projektpfade ist verwendbar: " + Hinweis
                      + ". Prüf die ausgewählten Ordner und starte den Scan erneut.", keiner.Beschreibung);
        Pruefe.Gleich(1, Anzahl(keiner.FehlerDetails(), Hinweis), keiner.FehlerDetails());
        Pruefe.Wahr(kEreignisse.OfType<LogEreignis>().Any(l => l.Stufe == LogStufe.Fehler), "Wie die Engine: log fehler auch vor start.");
    }

    [Test(Kategorie = "e2e", ZeitlimitMs = 120_000)]
    public async Task MockEngineLehntBerichtPfadVorStartAb()
    {
        using var daten = new TestOrdner("Pfad-Parameter Bericht");
        var k = MockEngine.Konfiguration(daten.Pfad);
        var fehlt = Path.Join(daten.Pfad, "Bericht_fehlt.json");
        var (e, ereignisse) = await LaufAsync(k, EngineAuftrag.Vorschau(["PERS-1"], fehlt));
        Pruefe.Gleich(2, e.ExitCode, Details(e));
        Pruefe.Null(e.Start);
        Pruefe.Gleich(0, ereignisse.OfType<VorschauEreignis>().Count());
        Pruefe.Gleich("Die Engine hat den Vorgang abgelehnt: Bericht nicht gefunden: " + fehlt + ". Starte einen neuen Scan und wiederhole die Aktion danach.", e.Beschreibung);

        var online = daten.Datei("Bericht_online.json");
        File.WriteAllText(online, "{\"funde\":[]}");
        File.SetAttributes(online, FileAttributes.Offline);
        if ((File.GetAttributes(online) & FileAttributes.Offline) == 0)
        {
            throw new TestUebersprungen("Das Attribut Offline lässt sich hier nicht setzen.");
        }
        try
        {
            var (o, _) = await LaufAsync(k, EngineAuftrag.Quarantaene(["PERS-1"], online));
            Pruefe.Gleich(2, o.ExitCode, Details(o));
            Pruefe.Enthaelt("liegt nur online", o.Fehlermeldung);
            Pruefe.Enthaelt("Starte einen neuen Scan", o.Beschreibung);
        }
        finally
        {
            File.SetAttributes(online, FileAttributes.Normal);
        }
    }
}
