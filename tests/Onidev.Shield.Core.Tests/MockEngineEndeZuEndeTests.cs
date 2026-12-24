using System.Collections.Concurrent;
using System.Diagnostics;
using System.Text;
using System.Text.Json;
using Onidev.Shield.Core.Berichte;
using Onidev.Shield.Core.Engine;
using Onidev.Shield.Core.Infrastruktur;
using Onidev.Shield.Core.Modelle;
using Onidev.Shield.Core.Tests.MiniTest;

namespace Onidev.Shield.Core.Tests;

public sealed class MockEngineEndeZuEndeTests : IDisposable
{
    private readonly TestOrdner _daten = new("E2E Daten mit Leerzeichen");

    public void Dispose() => _daten.Dispose();

    private static async Task<(EngineErgebnis Ergebnis, List<EngineEreignis> Ereignisse)> AusfuehrenAsync(
        EngineKonfiguration konfiguration, EngineAuftrag auftrag, CancellationToken abbruch = default)
    {
        var queue = new ConcurrentQueue<EngineEreignis>();
        var ergebnis = await new EngineClient(konfiguration).AusfuehrenAsync(auftrag, queue.Enqueue, abbruch);
        return (ergebnis, queue.ToList());
    }

    private static string Details(EngineErgebnis e) =>
        $"{e.Beschreibung} Exit={e.ExitCode} stderr=[{string.Join(" | ", e.FehlerAusgabe)}]";

    [Test(Kategorie = "e2e")]
    public async Task ScanLiefertAlleEreignisseInReihenfolge()
    {
        var (ergebnis, ereignisse) = await AusfuehrenAsync(
            MockEngine.Konfiguration(_daten.Pfad), EngineAuftrag.Scan(14, schnell: false, [@"C:\Projekte"]));

        Pruefe.Wahr(ergebnis.Erfolgreich, Details(ergebnis));
        Pruefe.Gleich(0, ergebnis.AnzahlDefekteZeilen);
        Pruefe.Gleich(0, ergebnis.FehlerAusgabe.Count);

        var protokoll = ereignisse.Where(e => e is not TextAusgabe).ToList();
        var start = Pruefe.IstTyp<StartEreignis>(protokoll[0]);
        Pruefe.Gleich("Scan", start.Modus);
        Pruefe.Folge(["Persistenz", "System", "Projekte"], start.Module!);
        var ende = Pruefe.IstTyp<EndeEreignis>(protokoll[^1]);

        var module = ereignisse.OfType<ModulEreignis>().Select(m => $"{m.Name}:{m.Status}").ToList();
        Pruefe.Folge(
            ["Persistenz:Laeuft", "Persistenz:Fertig", "System:Laeuft", "System:Fertig", "Projekte:Laeuft", "Projekte:Fertig"],
            module);
        Pruefe.Wahr(ereignisse.OfType<FortschrittEreignis>().Count() >= 10);
        Pruefe.Wahr(ereignisse.OfType<LogEreignis>().Any(l => l.Stufe == LogStufe.Fehler));
        Pruefe.Wahr(ereignisse.OfType<TextAusgabe>().Any(t => !t.IstFehlerAusgabe), "Freier Log-Text ohne Präfix.");

        var funde = ereignisse.OfType<FundEreignis>().Select(f => f.Fund!).ToList();
        Pruefe.Gleich(15, funde.Count);
        Pruefe.Gleich(ende.AnzahlFunde, funde.Count);
        var zaehlung = SchwereZaehlung.Aus(funde);
        foreach (var s in SchweregradHelfer.Alle)
        {
            Pruefe.Gleich(Pruefe.NichtNull(ende.Zaehlung)[s], zaehlung[s], $"Zählung {s}");
            Pruefe.Wahr(zaehlung[s] > 0, $"Mindestens ein Fund mit Schwere {s}.");
        }

        var winlogon = funde.Single(f => f.Titel == "Versteckter Autostart über Winlogon");
        Pruefe.Gleich(Schweregrad.Kritisch, winlogon.Schwere);
        Pruefe.Gleich(AktionTyp.RegistryWert, winlogon.AktionTyp);
        var preBuild = funde.Single(f => f.Titel == "Versteckter PreBuildEvent-Befehl");
        Pruefe.Gleich(AktionTyp.DateiBereinigen, preBuild.AktionTyp);
        Pruefe.Enthaelt(new string(' ', 200), preBuild.Wert);
        Pruefe.Wahr(preBuild.Ort!.EndsWith(".vcxproj", StringComparison.Ordinal));
        Pruefe.Wahr(funde.Any(f => f.Ort?.EndsWith(".jpeg", StringComparison.Ordinal) == true));
        Pruefe.Wahr(funde.Any(f => f.Titel == "Defender-Manipulationsschutz aus"));

        var bericht = BerichtVerwaltung.Laden(Pruefe.NichtNull(ende.BerichtJson));
        Pruefe.Wahr(bericht.IstDemo);
        Pruefe.Gleich(15, bericht.Funde.Count);
        Pruefe.Wahr(File.Exists(ende.BerichtHtml));
        Pruefe.Wahr(ende.BerichtJson!.StartsWith(_daten.Pfad, StringComparison.OrdinalIgnoreCase));
        Pruefe.Gleich(1, BerichtVerwaltung.Auflisten(Path.Combine(_daten.Pfad, "Berichte")).Count);
    }

    [Test(Kategorie = "e2e")]
    public async Task ArgumenteKommenUnveraendertAn()
    {
        using var daten = new TestOrdner("Daten mit Leerzeichen und Ümlaut");
        string[] pfade = [@"C:\Pfad mit Leerzeichen\", @"C:\Ä Ö Ü\ß & Co", @"E:\"];
        var (ergebnis, _) = await AusfuehrenAsync(MockEngine.Konfiguration(daten.Pfad + "\\"), EngineAuftrag.ProjektScan(pfade));
        Pruefe.Wahr(ergebnis.Erfolgreich, Details(ergebnis));

        var start = Pruefe.NichtNull(ergebnis.Start);
        using var json = JsonDocument.Parse(start.Zeile[EreignisParser.Praefix.Length..]);
        var mock = json.RootElement.GetProperty("mock");
        var erhalten = mock.GetProperty("projektPfade").EnumerateArray().Select(e => e.GetString()).ToList();
        Pruefe.Folge([@"C:\Pfad mit Leerzeichen", @"C:\Ä Ö Ü\ß & Co", @"E:\"], erhalten);
        Pruefe.Gleich(daten.Pfad, mock.GetProperty("datenOrdner").GetString());
    }

    [Test(Kategorie = "e2e")]
    public async Task StatusLiefertDefenderWerte()
    {
        var (ergebnis, ereignisse) = await AusfuehrenAsync(MockEngine.Konfiguration(_daten.Pfad), EngineAuftrag.Status());
        Pruefe.Wahr(ergebnis.Erfolgreich, Details(ergebnis));
        var status = ereignisse.OfType<StatusEreignis>().Single();
        var d = Pruefe.NichtNull(status.Defender);
        Pruefe.Gleich(true, d.Echtzeit);
        Pruefe.Gleich(false, d.Manipulationsschutz);
        Pruefe.Gleich(3, status.QuarantaeneAnzahl);
        Pruefe.Null(Pruefe.NichtNull(ergebnis.Ende).BerichtHtml);
    }

    [Test(Kategorie = "e2e")]
    public async Task VorschauDannQuarantaeneMitBestaetigung()
    {
        var konfiguration = MockEngine.Konfiguration(_daten.Pfad);
        var (scan, scanEreignisse) = await AusfuehrenAsync(konfiguration, EngineAuftrag.Scan());
        Pruefe.Wahr(scan.Erfolgreich, Details(scan));
        var berichtJson = Pruefe.NichtNull(scan.Ende?.BerichtJson);
        var fund = scanEreignisse.OfType<FundEreignis>().Select(f => f.Fund!).First(f => f.AktionTyp == AktionTyp.DateiBereinigen);

        var (vorschau, vEreignisse) = await AusfuehrenAsync(konfiguration, EngineAuftrag.Vorschau([fund.Id, "GIBTS-NICHT"], berichtJson));
        Pruefe.Wahr(vorschau.Erfolgreich, Details(vorschau));
        var v = vEreignisse.OfType<VorschauEreignis>().ToList();
        Pruefe.Gleich(2, v.Count);
        Pruefe.Gleich(AktionTyp.DateiBereinigen, v[0].AktionTyp);
        Pruefe.Enthaelt("<PreBuildEvent>", v[0].Text);
        Pruefe.Enthaelt(new string(' ', 200), v[0].Text);
        Pruefe.Null(v[1].Text);
        Pruefe.NichtNull(v[1].Fehler);

        var (q, qEreignisse) = await AusfuehrenAsync(konfiguration, EngineAuftrag.Quarantaene([fund.Id], berichtJson));
        Pruefe.Wahr(q.Erfolgreich, Details(q));
        var aktion = qEreignisse.OfType<AktionEreignis>().Single();
        Pruefe.Gleich(AktionErgebnis.Ok, aktion.Ergebnis);
        Pruefe.Gleich(fund.Id, aktion.Id);
        Pruefe.NichtNull(aktion.QuarantaeneId);
    }

    [Test(Kategorie = "e2e")]
    public async Task QuarantaeneListeUndWiederherstellen()
    {
        var konfiguration = MockEngine.Konfiguration(_daten.Pfad);
        var (liste, lEreignisse) = await AusfuehrenAsync(konfiguration, EngineAuftrag.QuarantaeneListe());
        Pruefe.Wahr(liste.Erfolgreich, Details(liste));
        var eintraege = lEreignisse.OfType<QuarantaeneEintragEreignis>().ToList();
        Pruefe.Gleich(3, eintraege.Count);
        Pruefe.Wahr(eintraege.Any(e => e.Wiederherstellbar == false));

        var (w, wEreignisse) = await AusfuehrenAsync(konfiguration, EngineAuftrag.Wiederherstellen([eintraege[0].QuarantaeneId!]));
        Pruefe.Wahr(w.Erfolgreich, Details(w));
        Pruefe.Gleich(AktionErgebnis.Ok, wEreignisse.OfType<AktionEreignis>().Single().Ergebnis);
    }

    [Test(Kategorie = "e2e")]
    public async Task AbbruchBeendetDenProzessbaum()
    {
        using var abbruch = new CancellationTokenSource();
        var modulGestartet = new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously);
        var client = new EngineClient(MockEngine.Konfiguration(_daten.Pfad, tempo: 1));
        var lauf = client.AusfuehrenAsync(
            EngineAuftrag.Scan(),
            e =>
            {
                if (e is ModulEreignis)
                {
                    modulGestartet.TrySetResult();
                }
            },
            abbruch.Token);

        await modulGestartet.Task.WaitAsync(TimeSpan.FromSeconds(30));
        var uhr = Stopwatch.StartNew();
        await abbruch.CancelAsync();
        var ergebnis = await lauf;
        uhr.Stop();

        Pruefe.Wahr(ergebnis.Abgebrochen);
        Pruefe.Falsch(ergebnis.Erfolgreich);
        Pruefe.Null(ergebnis.Ende);
        Pruefe.Kleiner(uhr.Elapsed.TotalSeconds, 5, "Abbruch muss sofort wirken.");
        var pid = Pruefe.NichtNull(ergebnis.ProzessId);
        Pruefe.Wahr(ProzessBeendet(pid), $"powershell.exe (PID {pid}) läuft noch.");
        Console.WriteLine($"          Abbruch nach {uhr.ElapsedMilliseconds} ms abgeschlossen.");
    }

    [Test(Kategorie = "e2e", ZeitlimitMs = 180_000)]
    public async Task StressmodusLiefertAlleEreignisse()
    {
        int funde = 0, logs = 0, texte = 0, defekt = 0;
        var uhr = Stopwatch.StartNew();
        var ergebnis = await new EngineClient(MockEngine.Konfiguration(_daten.Pfad, 0, "5000,20000")).AusfuehrenAsync(
            EngineAuftrag.Scan(),
            e =>
            {
                switch (e)
                {
                    case FundEreignis:
                        Interlocked.Increment(ref funde);
                        break;
                    case LogEreignis:
                        Interlocked.Increment(ref logs);
                        break;
                    case TextAusgabe { IstFehlerAusgabe: false }:
                        Interlocked.Increment(ref texte);
                        break;
                    case DefekteZeile:
                        Interlocked.Increment(ref defekt);
                        break;
                }
            });
        uhr.Stop();
        Pruefe.Wahr(ergebnis.Erfolgreich, Details(ergebnis));
        Pruefe.Gleich(5000, funde);
        Pruefe.Gleich(10000, logs);
        Pruefe.Gleich(10000, texte);
        Pruefe.Gleich(0, defekt);
        Pruefe.Gleich(5000, ergebnis.Ende!.AnzahlFunde);
        Console.WriteLine($"          Stress: {ergebnis.AnzahlEreignisse} Ereignisse in {uhr.ElapsedMilliseconds} ms gelesen und geparst.");
    }

    [Test(Kategorie = "e2e")]
    public async Task ExitcodeStderrUndDefekteZeilen()
    {
        using var ordner = new TestOrdner("Skript");
        var skript = ordner.Datei("Kaputt.ps1");
        File.WriteAllText(skript, string.Join("\r\n",
            "param([string]$Ausgabe, [string]$DatenOrdner, [string]$Modus)",
            "$o = New-Object System.IO.StreamWriter([Console]::OpenStandardOutput(), (New-Object System.Text.UTF8Encoding($false)))",
            "$o.AutoFlush = $true",
            "$o.WriteLine('@@AF@@{\"typ\":\"start\",\"modus\":\"Status\"}')",
            "$o.WriteLine('@@AF@@{kaputt')",
            "$o.WriteLine('@@AF@@{\"typ\":\"neuerTyp\",\"wert\":1}')",
            "$o.WriteLine('freier Text mit Umlaut: Prüfung')",
            "[Console]::Error.WriteLine('Fehler: absichtlich')",
            "exit 2"), new UTF8Encoding(encoderShouldEmitUTF8Identifier: true));

        var (ergebnis, ereignisse) = await AusfuehrenAsync(
            new EngineKonfiguration(AppPfade.PowerShellPfad(), skript, ordner.Pfad), EngineAuftrag.Status());
        Pruefe.Gleich(2, ergebnis.ExitCode);
        Pruefe.Falsch(ergebnis.Erfolgreich);
        Pruefe.Gleich(1, ergebnis.AnzahlDefekteZeilen);
        Pruefe.Wahr(ereignisse.OfType<UnbekanntesEreignis>().Any(e => e.Typ == "neuerTyp"));
        Pruefe.Wahr(ereignisse.OfType<TextAusgabe>().Any(t => t.Text == "freier Text mit Umlaut: Prüfung"));
        Pruefe.Wahr(ereignisse.OfType<TextAusgabe>().Any(t => t.IstFehlerAusgabe && t.Text.Contains("absichtlich", StringComparison.Ordinal)));
        Pruefe.Gleich("absichtlich", ergebnis.Fehlermeldung);
        Pruefe.Gleich("Die Engine hat den Vorgang abgelehnt: absichtlich. Starte die App neu und versuch es noch einmal.", ergebnis.Beschreibung);
    }

    [Test]
    public async Task FehlendePowerShellMeldetStartfehler()
    {
        var client = new EngineClient(new EngineKonfiguration(@"C:\gibt\es\nicht\powershell.exe", @"C:\x\Waechter.ps1", _daten.Pfad));
        var ergebnis = await client.AusfuehrenAsync(EngineAuftrag.Status(), _ => { });
        Pruefe.NichtNull(ergebnis.StartFehler);
        Pruefe.Falsch(ergebnis.Erfolgreich);
        Pruefe.Enthaelt("nicht gestartet", ergebnis.Beschreibung);
    }

    private static bool ProzessBeendet(int pid)
    {
        try
        {
            using var p = Process.GetProcessById(pid);
            return p.HasExited;
        }
        catch (ArgumentException)
        {
            return true;
        }
        catch (InvalidOperationException)
        {
            return true;
        }
    }
}
