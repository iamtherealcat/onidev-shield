using System.Collections.Concurrent;
using System.Diagnostics;
using Onidev.Shield.Core.Engine;
using Onidev.Shield.Core.Tests.MiniTest;

namespace Onidev.Shield.Core.Tests;

public sealed class EngineClientRobustheitTests : IDisposable
{
    private readonly TestOrdner _daten = new("Schein-Engine");

    public void Dispose() => _daten.Dispose();

    private EngineKonfiguration Konfiguration(string rolle, Dictionary<string, string>? zusatz = null) =>
        FalscheEngine.Konfiguration(rolle, _daten.Pfad, zusatz);

    private static async Task<(EngineErgebnis Ergebnis, List<EngineEreignis> Ereignisse)> LaufAsync(
        EngineKonfiguration k, Action<EngineEreignis>? auch = null, CancellationToken abbruch = default)
    {
        var queue = new ConcurrentQueue<EngineEreignis>();
        var ergebnis = await new EngineClient(k).AusfuehrenAsync(
            EngineAuftrag.Status(),
            e =>
            {
                queue.Enqueue(e);
                auch?.Invoke(e);
            },
            abbruch);
        return (ergebnis, queue.ToList());
    }

    private static string Details(EngineErgebnis e) =>
        $"{e.Beschreibung} Exit={e.ExitCode} Start={e.StartFehler} Hinweise=[{string.Join(" | ", e.Hinweise)}] " +
        $"stderr=[{string.Join(" | ", e.FehlerAusgabe.Take(5))}]";

    [Test(Kategorie = "robust", ZeitlimitMs = 120_000)]
    public async Task RiesenzeileWirdOhneSpeicherhungerVerworfen()
    {
        var vorher = GC.GetTotalAllocatedBytes(precise: true);
        var (e, ereignisse) = await LaufAsync(Konfiguration("riesenzeile", new() { ["AF_TEST_MB"] = "64" }));
        var allokiert = GC.GetTotalAllocatedBytes(precise: true) - vorher;

        Pruefe.Wahr(e.Erfolgreich, Details(e));
        Pruefe.Gleich(1, e.AnzahlZuLangeZeilen);
        Pruefe.Gleich(1, e.AnzahlDefekteZeilen);
        var defekt = ereignisse.OfType<DefekteZeile>().Single();
        Pruefe.Wahr(defekt.ZuLang);
        Pruefe.Wahr(defekt.Laenge > 64L << 20 && defekt.Laenge < (64L << 20) + 100, $"Länge {defekt.Laenge}");
        Pruefe.Kleiner(defekt.Zeile.Length, 1024, "Nur der Anfang der Zeile bleibt erhalten.");
        Pruefe.Enthaelt("Zeile zu lang", defekt.Grund);
        Pruefe.Wahr(ereignisse.OfType<LogEreignis>().Any(l => l.Text == "nach der riesenzeile"), "Danach wird normal weitergelesen.");
        Pruefe.Kleiner(allokiert, 32L << 20, $"{allokiert / 1024} KB allokiert");
        Console.WriteLine($"          64 MB in einer Zeile: {allokiert / 1024:N0} KB allokiert, {e.Dauer.TotalMilliseconds:F0} ms.");

        var (ohne, ohneEreignisse) = await LaufAsync(Konfiguration("riesenzeile-ohne-umbruch", new() { ["AF_TEST_MB"] = "16" }));
        Pruefe.Gleich(0, ohne.ExitCode);
        Pruefe.Null(ohne.Ende);
        Pruefe.Falsch(ohne.Erfolgreich);
        Pruefe.Gleich(1, ohne.AnzahlZuLangeZeilen);
        Pruefe.Wahr(ohneEreignisse.OfType<DefekteZeile>().Single().Laenge == 16L << 20);
        Pruefe.Enthaelt("ohne Abschluss-Ereignis", ohne.Beschreibung);
    }

    [Test(Kategorie = "robust", ZeitlimitMs = 120_000)]
    public async Task StderrFlutBleibtBegrenzt()
    {
        var k = Konfiguration("stderr-flut", new() { ["AF_TEST_N"] = "20000" });
        var (e, ereignisse) = await LaufAsync(k);

        Pruefe.Wahr(e.Erfolgreich, Details(e));
        Pruefe.Gleich(20_002, e.FehlerZeilenGesamt);
        Pruefe.Gleich(k.MaxFehlerZeilen, e.FehlerAusgabe.Count);
        Pruefe.Gleich(e.FehlerZeilenGesamt - e.FehlerAusgabe.Count, e.FehlerAusgabeAusgelassen);
        Pruefe.Gleich("Fehlerzeile 0", e.FehlerAusgabe[0]);
        Pruefe.Gleich("letzte Fehlerzeile", e.FehlerAusgabe[^1], "Das Ende der Fehlerausgabe bleibt erhalten.");
        Pruefe.Enthaelt("[Fehlerzeile mit 2.097.152 Bytes verworfen", e.FehlerAusgabe[^2]);
        Pruefe.Wahr(e.FehlerAusgabe.Sum(z => (long)z.Length) <= k.MaxFehlerZeichen);
        Pruefe.Gleich(1, e.AnzahlZuLangeZeilen);
        Pruefe.Enthaelt("weitere Zeilen", e.FehlerDetails());

        var rot = ereignisse.OfType<TextAusgabe>().Where(t => t.IstFehlerAusgabe).ToList();
        Pruefe.Gleich(k.MaxFehlerZeilen + 1, rot.Count, "Obergrenze plus ein Hinweis an den Empfänger");
        Pruefe.Enthaelt("nicht mehr einzeln angezeigt", rot[^1].Text);
        Pruefe.Wahr(ereignisse.OfType<LogEreignis>().Any(l => l.Text == "stdout laeuft weiter"));
    }

    [Test(Kategorie = "robust")]
    public async Task HaengendeEngineEndetNachDemZeitlimit()
    {
        var k = Konfiguration("haengt") with { Zeitlimits = EngineZeitlimits.Standard with { Status = TimeSpan.FromSeconds(1.5) } };
        var (e, _) = await LaufAsync(k);

        Pruefe.Wahr(e.ZeitlimitUeberschritten, Details(e));
        Pruefe.Falsch(e.Abgebrochen);
        Pruefe.Falsch(e.Erfolgreich);
        Pruefe.Gleich(TimeSpan.FromSeconds(1.5), e.Zeitlimit);
        Pruefe.NichtNull(e.Start);
        Pruefe.Null(e.Ende);
        Pruefe.Kleiner(e.Dauer.TotalSeconds, 10);
        Pruefe.Enthaelt("Zeitlimit (1,5 s) überschritten", e.Beschreibung);
        var pid = Pruefe.NichtNull(e.ProzessId);
        Pruefe.Wahr(TestProzesse.WartenBisBeendet(pid), $"Schein-Engine (PID {pid}) läuft noch.");
    }

    [Test(Kategorie = "robust")]
    public async Task AbbruchBeendetEngineUndEnkel()
    {
        foreach (var ohneJob in new[] { false, true })
        {
            using var abbruch = new CancellationTokenSource();
            var enkelGemeldet = new TaskCompletionSource<int>(TaskCreationOptions.RunContinuationsAsynchronously);
            var lauf = LaufAsync(
                Konfiguration("kill-baum") with { OhneJobObjekt = ohneJob },
                x =>
                {
                    if (TestProzesse.EnkelId([x]) is { } id)
                    {
                        enkelGemeldet.TrySetResult(id);
                    }
                },
                abbruch.Token);
            var enkel = await enkelGemeldet.Task.WaitAsync(TimeSpan.FromSeconds(30));
            try
            {
                var uhr = Stopwatch.StartNew();
                await abbruch.CancelAsync();
                var (e, _) = await lauf;
                uhr.Stop();

                var art = ohneJob ? "ohne Job" : "im Job";
                Pruefe.Wahr(e.Abgebrochen, art + ": " + Details(e));
                Pruefe.Falsch(e.Erfolgreich);
                Pruefe.Gleich(!ohneJob, e.ProzessbaumImJob, art);
                Pruefe.Kleiner(uhr.Elapsed.TotalSeconds, 8, art + ": Der Abbruch muss sofort wirken.");
                Pruefe.Wahr(TestProzesse.WartenBisBeendet(Pruefe.NichtNull(e.ProzessId)), art + ": Die Engine läuft noch.");
                Pruefe.Wahr(TestProzesse.WartenBisBeendet(enkel), $"{art}: Der Enkel (PID {enkel}) läuft noch.");
            }
            finally
            {
                TestProzesse.Beenden(enkel);
            }
        }
    }

    [Test(Kategorie = "robust")]
    public async Task EnkelHaeltDiePipesNichtOffen()
    {
        var (e, ereignisse) = await LaufAsync(Konfiguration("enkel-haelt-pipe"));
        var enkel = Pruefe.NichtNull(TestProzesse.EnkelId(ereignisse));
        try
        {
            Pruefe.Wahr(e.Erfolgreich, Details(e));
            Pruefe.Wahr(e.ProzessbaumImJob, Details(e));
            Pruefe.Falsch(e.LeserZwangsweiseBeendet, "Im Job endet der Enkel mit der Engine, die Pipes schließen sofort.");
            Pruefe.Kleiner(e.Dauer.TotalSeconds, 4, "Kein Warten auf den Enkel (Nachlauf 5 s).");
            Pruefe.Wahr(TestProzesse.WartenBisBeendet(enkel), $"Der Enkel (PID {enkel}) läuft noch.");
        }
        finally
        {
            TestProzesse.Beenden(enkel);
        }
    }

    [Test(Kategorie = "robust")]
    public async Task OhneJobWerdenGehaltenePipesZwangsweiseGeschlossen()
    {
        var k = Konfiguration("enkel-haelt-pipe") with { OhneJobObjekt = true, NachlaufZeit = TimeSpan.FromSeconds(1) };
        var (e, ereignisse) = await LaufAsync(k);
        var enkel = Pruefe.NichtNull(TestProzesse.EnkelId(ereignisse));
        try
        {
            Pruefe.Wahr(e.Erfolgreich, Details(e));
            Pruefe.Falsch(e.ProzessbaumImJob);
            Pruefe.Wahr(e.LeserZwangsweiseBeendet, "Der Enkel hält die Pipes offen: nach dem Nachlauf schließen.");
            Pruefe.Kleiner(e.Dauer.TotalSeconds, 8);
        }
        finally
        {
            TestProzesse.Beenden(enkel);
        }
    }

    [Test(Kategorie = "robust")]
    public async Task NachDerRueckkehrKommtKeinEreignisMehr()
    {
        var k = Konfiguration("enkel-haelt-pipe", new() { ["AF_TEST_ENKEL_ROLLE"] = "enkel-schreibt", ["AF_TEST_ENKEL_MS"] = "0" })
            with { OhneJobObjekt = true, NachlaufZeit = TimeSpan.FromMilliseconds(500) };
        var gemeldet = 0;
        var (e, ereignisse) = await LaufAsync(k, _ => Interlocked.Increment(ref gemeldet));
        var beiRueckkehr = Volatile.Read(ref gemeldet);
        var enkel = TestProzesse.EnkelId(ereignisse);
        try
        {
            Pruefe.NichtNull(enkel);
            Pruefe.Wahr(e.LeserZwangsweiseBeendet, Details(e));
            Pruefe.Wahr(
                ereignisse.OfType<LogEreignis>().Any(l => l.Text?.StartsWith("spaet ", StringComparison.Ordinal) == true),
                "Solange Daten kommen, wird nach dem Prozessende weitergelesen.");
            Pruefe.Kleiner(e.Dauer.TotalSeconds, 20, "Obergrenze des Nachlaufs");
            await Task.Delay(800);
            Pruefe.Gleich(beiRueckkehr, Volatile.Read(ref gemeldet), "Nach der Rückkehr wird nichts mehr gemeldet.");
        }
        finally
        {
            if (enkel is { } id)
            {
                TestProzesse.Beenden(id);
            }
        }
    }

    [Test(Kategorie = "robust")]
    public async Task NachDemEndeNurNochLogUndText()
    {
        var (e, ereignisse) = await LaufAsync(Konfiguration("ende-dann-weiter"));

        Pruefe.Wahr(e.Erfolgreich, Details(e));
        Pruefe.Gleich(3, e.VerworfenNachEnde, "fund, status und das zweite ende");
        Pruefe.Gleich(1L, Pruefe.NichtNull(e.Ende).DauerMs, "Das erste ende zählt.");
        Pruefe.Gleich(1, ereignisse.OfType<EndeEreignis>().Count());
        Pruefe.Gleich(0, ereignisse.OfType<FundEreignis>().Count());
        Pruefe.Gleich(0, ereignisse.OfType<StatusEreignis>().Count());
        Pruefe.Wahr(ereignisse.OfType<LogEreignis>().Any(l => l.Text == "log nach ende"));
        Pruefe.Wahr(ereignisse.OfType<TextAusgabe>().Any(t => !t.IstFehlerAusgabe && t.Text == "freier Text nach ende"));
    }

    [Test(Kategorie = "robust")]
    public async Task StillstandWirdGemeldetUndAufgehoben()
    {
        var k = Konfiguration("still-dann-weiter", new() { ["AF_TEST_PAUSE_MS"] = "2000", ["AF_TEST_DANACH_MS"] = "400" })
            with { Zeitlimits = EngineZeitlimits.Standard with { StillstandNach = TimeSpan.FromMilliseconds(600) } };
        var (e, ereignisse) = await LaufAsync(k);

        Pruefe.Wahr(e.Erfolgreich, Details(e));
        Pruefe.Falsch(e.ZeitlimitUeberschritten, "Ein Stillstand beendet den Lauf nicht.");
        Pruefe.Wahr(e.AnzahlStillstaende >= 1, $"Stillstände: {e.AnzahlStillstaende}");
        var still = ereignisse.OfType<StillstandEreignis>().ToList();
        var gemeldet = still.FindIndex(s => !s.Beendet);
        Pruefe.Wahr(gemeldet >= 0, "Stillstand gemeldet");
        Pruefe.Wahr(still.Where(s => !s.Beendet).All(s => s.OhneAusgabe >= TimeSpan.FromMilliseconds(600)));
        Pruefe.Wahr(
            still.Skip(gemeldet + 1).Any(s => s.Beendet && s.OhneAusgabe >= TimeSpan.FromSeconds(1.5)),
            "Das Ende der Pause wird gemeldet: " + string.Join(", ", still.Select(s => $"{s.Beendet}/{s.OhneAusgabe.TotalMilliseconds:F0}")));
        Pruefe.Wahr(e.LaengstePause >= TimeSpan.FromSeconds(1.5), $"Längste Pause {e.LaengstePause}");
        Pruefe.Wahr(ereignisse.OfType<LogEreignis>().Any(l => l.Text == "wieder da"));
    }

    [Test(Kategorie = "robust")]
    public async Task ZeilenendenNurMitCr()
    {
        var (e, ereignisse) = await LaufAsync(Konfiguration("cr"));
        Pruefe.Wahr(e.Erfolgreich, Details(e));
        Pruefe.Folge(["cr1", "cr2"], ereignisse.OfType<LogEreignis>().Select(l => l.Text));
        Pruefe.Folge(["frei"], ereignisse.OfType<TextAusgabe>().Where(t => !t.IstFehlerAusgabe).Select(t => t.Text));
        Pruefe.Gleich(0, e.AnzahlDefekteZeilen);
    }

    [Test(Kategorie = "robust")]
    public async Task LangsamerEmpfaengerVerliertNichts()
    {
        var k = Konfiguration("viele-zeilen", new() { ["AF_TEST_N"] = "150" }) with { NachlaufZeit = TimeSpan.FromMilliseconds(300) };
        var (e, ereignisse) = await LaufAsync(k, x =>
        {
            if (x is LogEreignis)
            {
                Thread.Sleep(10);
            }
        });
        Pruefe.Wahr(e.Erfolgreich, Details(e));
        Pruefe.Gleich(150, ereignisse.OfType<LogEreignis>().Count());
        Pruefe.Falsch(e.LeserZwangsweiseBeendet);
    }
}
