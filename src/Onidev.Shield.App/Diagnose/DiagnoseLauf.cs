#if DEBUG
using System.ComponentModel;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.Json;
using System.Windows;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Threading;
using Onidev.Shield.App.Controls;
using Onidev.Shield.App.Infrastruktur;
using Onidev.Shield.App.Services;
using Onidev.Shield.App.ViewModels;
using Onidev.Shield.Core.Engine;

namespace Onidev.Shield.App.Diagnose;

public static partial class DiagnoseLauf
{
    public const int ExitAbgelehnt = 2;

    private const int FlutFunde = DiagnoseFlut.Funde;
    private const int FlutLogzeilen = DiagnoseFlut.Logzeilen;
    private const int SwShowNoActivate = 4;
    private const int SwShowMinNoActive = 7;
    private static readonly CultureInfo De = Format.De;

    public static async Task<int> AusfuehrenAsync(MainWindow fenster, ShellViewModel shell, AppKontext kontext, string basisOrdner)
    {
        ArgumentNullException.ThrowIfNull(fenster);
        ArgumentNullException.ThrowIfNull(shell);
        ArgumentNullException.ThrowIfNull(kontext);
        if (kontext.IstAdmin)
        {
            kontext.Log.Fehler("Diagnose als Administrator verweigert.");
            return 3;
        }

        string ordner;
        try
        {
            ordner = SichereAusgabe.NeuenOrdnerAnlegen(basisOrdner, "diagnose");
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or ArgumentException or NotSupportedException)
        {
            kontext.Log.Fehler("Diagnose abgebrochen: Ausgabeordner abgelehnt.", ex);
            return ExitAbgelehnt;
        }

        var b = new StringBuilder();
        void Z(string text = "")
        {
            b.AppendLine(text);
            if (text.Length > 0)
            {
                kontext.Log.Info("Diagnose: " + text);
            }
        }

        Z("ONIDEV Shield – Diagnose");
        Z($"Zeit: {DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss", De)} · Build Debug · v{kontext.Version} · .NET {Environment.Version} · {Environment.ProcessorCount} logische Kerne");
        Z($"Engine: {(kontext.IstDemo ? "MockEngine (Demo-Daten)" : kontext.Engine.Verfuegbar ? "Wächter (echt)" : "nicht gefunden")} · Datenordner {kontext.Pfade.DatenOrdner}");
        Z();

        fenster.WindowStartupLocation = WindowStartupLocation.Manual;
        fenster.Left = -30000;
        fenster.Top = -30000;
        fenster.ShowActivated = false;
        fenster.ShowInTaskbar = false;
        fenster.Show();
        var code = 0;
        try
        {
            shell.Navigation.Zeigen(shell.Dashboard);

            var ersterFrame = await Task.WhenAny(Startmessung.ErsterFrame, Task.Delay(10000));
            Z("[start]");
            Z($"  Prozessstart -> OnStartup:      {Ms(Startmessung.BisOnStartupMs)}");
            Z($"  Prozessstart -> erster Frame:   {Ms(Startmessung.ErsterFrameMs)}{(ersterFrame == Startmessung.ErsterFrame ? string.Empty : " (Zeitüberschreitung)")}");
            Z($"  DPI-Skalierung:                 {VisualTreeHelper.GetDpi(fenster).DpiScaleX.ToString("0.00", De)}");
            Z($"  Darstellung:                    {shell.Einstellungen.Darstellung} ({(kontext.Darstellung.IstDunkel ? "dunkel" : "hell")})");
            Z();

            await RessourcenMessenAsync(fenster, shell, kontext, Z);
            Z();

            Z("[seiten · erstes anzeigen bis leerlauf]");
            foreach (var seite in kontext.Navigation.Seiten.ToArray())
            {
                var t = Stopwatch.StartNew();
                kontext.Navigation.Zeigen(seite);
                await fenster.Dispatcher.InvokeAsync(() => { }, DispatcherPriority.ApplicationIdle);
                Z($"  {seite.Titel,-14} {t.Elapsed.TotalMilliseconds.ToString("0.0", De),7} ms");
            }
            Z();

            Z("[darstellung · wechsel bis leerlauf · seite scan mit funden]");
            shell.Navigation.Zeigen(shell.Scan);
            shell.Einstellungen.Darstellung = EinstellungenViewModel.Hell;
            await fenster.Dispatcher.InvokeAsync(() => { }, DispatcherPriority.ApplicationIdle);
            foreach (var (wahl, text) in new[]
                     {
                         (EinstellungenViewModel.Dunkel, "hell -> dunkel"), (EinstellungenViewModel.Hell, "dunkel -> hell"),
                         (EinstellungenViewModel.Dunkel, "hell -> dunkel"), (EinstellungenViewModel.Hell, "dunkel -> hell"),
                     })
            {
                var t = Stopwatch.StartNew();
                shell.Einstellungen.Darstellung = wahl;
                fenster.UpdateLayout();
                await fenster.Dispatcher.InvokeAsync(() => { }, DispatcherPriority.ApplicationIdle);
                Z($"  {text,-14} {t.Elapsed.TotalMilliseconds.ToString("0.0", De),7} ms");
            }
            Z();

            shell.Navigation.Zeigen(shell.Scan);
            await fenster.Dispatcher.InvokeAsync(() => { }, DispatcherPriority.ApplicationIdle);
            Z($"[ereignisflut · {FlutFunde.ToString("N0", De)} funde + {FlutLogzeilen.ToString("N0", De)} protokollzeilen · seite scan sichtbar]");
            Z("  a) In-Process-Einspeisung (Parser, Channel, 50-ms-Stapel, Protokoll-Ringpuffer, Fundliste – ohne PowerShell):");
            if (!await FlutMessenAsync(fenster, kontext, shell.Scan.Sitzung,
                    () => shell.Scan.Sitzung.EinspeisenAsync(EngineAuftrag.Scan(tage: 1, schnell: true, projektPfade: null), "Diagnose",
                        DiagnoseFlut.Zeilen(FlutFunde, FlutLogzeilen), DiagnoseFlut.Module), Z))
            {
                code = 1;
            }

            if (kontext.IstDemo && kontext.Engine.Verfuegbar)
            {
                Z($"  b) MockEngine-Stresstest (PowerShell-Prozess, AF_MOCK_STRESS={FlutFunde},{FlutLogzeilen}):");
                kontext.Engine.ZusatzUmgebung = new Dictionary<string, string>
                {
                    ["AF_MOCK_TEMPO"] = "0",
                    ["AF_MOCK_STRESS"] = $"{FlutFunde},{FlutLogzeilen}",
                };
                if (!await FlutMessenAsync(fenster, kontext, shell.Scan.Sitzung,
                        () => shell.Scan.Sitzung.AusfuehrenAsync(EngineAuftrag.Scan(tage: 1, schnell: true, projektPfade: null),
                            ScanViewModel.Schnellscan, "Scan gestartet: Stresstest der MockEngine"), Z))
                {
                    code = 1;
                }
                kontext.Engine.ZusatzUmgebung = null;
            }
            else
            {
                Z("  b) MockEngine-Stresstest: übersprungen (nur mit --mock).");
            }
            Z();

            if (kontext.IstDemo && kontext.Engine.Verfuegbar)
            {
                if (!await OrdnerauswahlPruefenAsync(shell, kontext, Z))
                {
                    code = 1;
                }
            }
            else
            {
                Z("[ordnerauswahl · hinweise zum start]");
                Z("  übersprungen (nur mit --mock).");
            }
            Z();

            shell.Navigation.Zeigen(shell.Scan);
            if (!await UnvollstaendigPruefenAsync(shell, kontext, Z))
            {
                code = 1;
            }
            Z();

            Z("[speicher · ende]");
            Z($"  {Speicher()}");
            Z($"  Bindungsfehler: {BindungsFehlerListener.Anzahl}");
            foreach (var m in BindungsFehlerListener.Meldungen.Take(20))
            {
                Z("    " + m);
            }
        }
        catch (Exception ex) when (ex is not OutOfMemoryException)
        {
            Z("FEHLER: " + ex);
            kontext.Log.Fehler("Diagnose fehlgeschlagen.", ex);
            code = 1;
        }
        finally
        {
            try
            {
                await using var strom = SichereAusgabe.NeueDatei(ordner, "diagnose.txt");
                await using var schreiber = new StreamWriter(strom, new UTF8Encoding(false));
                await schreiber.WriteAsync(b.ToString());
                kontext.Log.Info("Diagnose geschrieben: " + Path.Combine(ordner, "diagnose.txt"));
            }
            catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or ArgumentException)
            {
                kontext.Log.Fehler("Diagnose konnte nicht geschrieben werden.", ex);
                code = ExitAbgelehnt;
            }
            Environment.ExitCode = code;
            fenster.Close();
        }
        return code;
    }

    private static async Task RessourcenMessenAsync(MainWindow fenster, ShellViewModel shell, AppKontext kontext, Action<string> z)
    {
        z("[ressourcen · fenster 1280x800 außerhalb des bildschirms, ohne fokus]");

        var ruhe = Stopwatch.StartNew();
        var grenze = Stopwatch.StartNew();
        while (grenze.Elapsed < TimeSpan.FromSeconds(90) && (kontext.Engine.Laeuft || ruhe.Elapsed < TimeSpan.FromSeconds(2)))
        {
            if (kontext.Engine.Laeuft)
            {
                ruhe.Restart();
            }
            await Task.Delay(100);
        }
        await fenster.Dispatcher.InvokeAsync(() => { }, DispatcherPriority.ApplicationIdle);
        z($"  leerlauf, übersicht   (10 s): {(await MessenAsync(() => Task.Delay(10000))).Text}");

        var hwnd = new WindowInteropHelper(fenster).Handle;
        _ = ShowWindow(hwnd, SwShowMinNoActive);
        await WartenBisAsync(() => fenster.WindowState == WindowState.Minimized, TimeSpan.FromSeconds(3));
        var minimiert = await MessenAsync(() => Task.Delay(8000));
        var warMinimiert = fenster.WindowState == WindowState.Minimized;
        _ = ShowWindow(hwnd, SwShowNoActivate);
        await WartenBisAsync(() => fenster.WindowState == WindowState.Normal, TimeSpan.FromSeconds(3));
        z($"  minimiert{(warMinimiert ? string.Empty : " (nicht erreicht!)")}             (8 s): {minimiert.Text}");

        var seitStart = TimeSpan.FromMilliseconds(Startmessung.SeitProzessstartMs());
        if (seitStart < TimeSpan.FromMinutes(1))
        {
            await Task.Delay(TimeSpan.FromMinutes(1) - seitStart);
        }
        GC.Collect();
        GC.WaitForPendingFinalizers();
        z($"  speicher nach {(Startmessung.SeitProzessstartMs() / 1000).ToString("0", De)} s laufzeit: {Speicher()}");

        if (!kontext.Engine.Verfuegbar)
        {
            z("  scan: übersprungen (keine Engine).");
            return;
        }
        EngineAuftrag auftrag;
        string art;
        if (kontext.IstDemo)
        {
            kontext.Engine.ZusatzUmgebung = null;
            auftrag = EngineAuftrag.Scan(tage: 30, schnell: false, projektPfade: null);
            art = "MockEngine, normales Tempo";
        }
        else
        {
            var projekte = TestProjekte.Anlegen(Path.Combine(Path.GetTempPath(), "OnidevShield-Diagnose", "projekte"));
            auftrag = EngineAuftrag.Scan(tage: 30, schnell: false, projektPfade: [projekte]);
            art = "Wächter, Vollscan 30 Tage, Projekte = harmlose Testprojekte";
        }
        shell.Navigation.Zeigen(shell.Scan);
        EngineErgebnis? ergebnis = null;
        using var herz = new Herzschlag(fenster.Dispatcher);
        var scan = await MessenAsync(async () => ergebnis = await shell.Scan.Sitzung.AusfuehrenAsync(
            auftrag, ScanViewModel.Vollscan, "Scan gestartet: Diagnose", ["Persistenz", "System", "Projekte"]));
        var latenz = await herz.BeendenAsync();
        z($"  scan ({art}):");
        z($"     {scan.Sekunden.ToString("0.0", De)} s · {ergebnis?.Beschreibung ?? "–"} · {shell.Scan.Sitzung.Funde.Anzahl} Funde");
        z($"     {scan.Text}");
        z($"     Eingabe-Latenz UI-Thread: {latenz}");
    }

    private static async Task<bool> OrdnerauswahlPruefenAsync(ShellViewModel shell, AppKontext kontext, Action<string> z)
    {
        z("[ordnerauswahl · hinweise zum start · MockEngine]");
        var basis = Path.Combine(Path.GetTempPath(), "OnidevShield-Diagnose", "ordnerauswahl");
        var da1 = Directory.CreateDirectory(Path.Combine(basis, "projekt-a")).FullName;
        var da2 = Directory.CreateDirectory(Path.Combine(basis, "projekt-b")).FullName;
        var fehlt = Path.Combine(basis, "fehlt-" + Guid.NewGuid().ToString("N")[..8]);
        const string Relativ = @"relativ\ordner";
        const string MitProzent = @"C:\Diagnose\%NICHT_GESETZT%";

        var ok = true;
        void Pruefen(string name, bool bedingung)
        {
            z($"  {(bedingung ? "ok    " : "FEHLER")} {name}");
            ok &= bedingung;
        }
        static string Erster(string? text) => (text ?? string.Empty).Split(Environment.NewLine)[0].TrimStart('•', ' ');

        var umgebung = kontext.Engine.ZusatzUmgebung;
        var einstellungen = kontext.Einstellungen.Aktuell.Kopie();
        kontext.Engine.ZusatzUmgebung = new Dictionary<string, string> { ["AF_MOCK_FEHLEND"] = da2 };
        try
        {
            var sitzung = shell.Scan.Sitzung;
            var waehrendDesLaufs = new List<string>();
            void Beobachten(object? s, PropertyChangedEventArgs e)
            {
                if (e.PropertyName == nameof(ScanSitzung.StartHinweisText) && sitzung.Laeuft && sitzung.Ende is null
                    && sitzung.Funde.Anzahl == 0 && sitzung.StartHinweisText is { } t)
                {
                    waehrendDesLaufs.Add(t);
                }
            }
            kontext.Einstellungen.Aendern(e =>
            {
                e.ScanProjekteEinbeziehen = true;
                e.ScanSchnell = true;
                e.ProjektOrdner = [da1, da2, fehlt, Relativ, MitProzent];
            });
            sitzung.PropertyChanged += Beobachten;
            try
            {
                await shell.Scan.StartenAsync();
            }
            finally
            {
                sitzung.PropertyChanged -= Beobachten;
            }
            var text = sitzung.StartHinweisText ?? string.Empty;
            var engineHinweis = "Projektpfad nicht gefunden und uebersprungen: " + da2;
            Pruefen("Scan läuft mit den verwendbaren Ordnern", sitzung.Phase == ScanPhase.Fertig);
            Pruefen("Band nennt die drei verworfenen Ordner zuerst", Erster(text).StartsWith("3 Ordner werden nicht geprüft", StringComparison.Ordinal));
            Pruefen("Warnung der Engine direkt nach start steht schon während des Laufs im Band",
                waehrendDesLaufs.Any(t => t.Contains(engineHinweis, StringComparison.Ordinal)));
            Pruefen("nach dem Lauf: Band aus EngineErgebnis.StartWarnungen", text.Contains(engineHinweis, StringComparison.Ordinal));
            Pruefen("verworfene Ordner gingen nicht an die Engine",
                !text.Contains("Projektpfad uebersprungen", StringComparison.Ordinal) && !text.Contains(Relativ + " -", StringComparison.Ordinal));
            Pruefen("Band als Warnung", sitzung.StartHinweisTon == Ton.Hoch);

            var abschluss = sitzung.Abschluss;
            kontext.Einstellungen.Aendern(e => e.ProjektOrdner = [fehlt, Relativ]);
            await shell.Scan.StartenAsync();
            text = sitzung.StartHinweisText ?? string.Empty;
            Pruefen("Scan ohne verwendbaren Ordner startet nicht", sitzung.Abschluss == abschluss && !sitzung.Laeuft);
            Pruefen("rotes Band mit Grund und Rat (Einstellungen)", sitzung.StartHinweisTon == Ton.Kritisch
                && Erster(text).StartsWith("Keiner der ausgewählten Ordner lässt sich prüfen", StringComparison.Ordinal)
                && text.Contains("Einstellungen", StringComparison.Ordinal));

            var komplett = shell.Komplett;
            var k = komplett.Sitzung;
            var kAbschluss = k.Abschluss;
            komplett.DemoOrdnerSetzen([(fehlt, true), (Relativ, true)], beispielPfade: false);
            await komplett.StartenAsync();
            Pruefen("Complete Scan ohne verwendbaren Ordner startet nicht", k.Abschluss == kAbschluss && !k.Laeuft);
            Pruefen("rotes Band mit Grund", k.StartHinweisTon == Ton.Kritisch
                && Erster(k.StartHinweisText).StartsWith("Keiner der ausgewählten Ordner lässt sich prüfen", StringComparison.Ordinal));
            komplett.DemoOrdnerSetzen([(da1, true), (fehlt, true)], beispielPfade: false);
            await komplett.StartenAsync();
            Pruefen("Complete Scan läuft mit dem vorhandenen Ordner", k.Phase == ScanPhase.Fertig);
            Pruefen("neuer Lauf ersetzt das rote Band: Warnung zum verworfenen Ordner",
                k.StartHinweisTon == Ton.Hoch && Erster(k.StartHinweisText).StartsWith("Ein Ordner wird nicht geprüft", StringComparison.Ordinal));
        }
        finally
        {
            kontext.Engine.ZusatzUmgebung = umgebung;
            kontext.Einstellungen.Uebernehmen(einstellungen);
        }
        return ok;
    }

    private static readonly string[] SauberWoerter = ["Keine Funde", "0 Funde", "abgeschlossen", "sauber", "in Ordnung", "Keine Bedrohungen"];

    private static async Task<bool> UnvollstaendigPruefenAsync(ShellViewModel shell, AppKontext kontext, Action<string> z)
    {
        z("[scan unvollständig · meldungen der engine (abschlusszeile, modul-zusammenfassung als warnung) · einspeisung]");
        var ok = true;
        void Pruefen(string name, bool bedingung)
        {
            z($"  {(bedingung ? "ok    " : "FEHLER")} {name}");
            ok &= bedingung;
        }
        static bool Sauber(string? text) => text is not null && SauberWoerter.Any(w => text.Contains(w, StringComparison.OrdinalIgnoreCase));
        static string J(string text) => "\"" + JsonEncodedText.Encode(text) + "\"";
        static string Start(bool mitModulen) =>
            "@@AF@@{\"typ\":\"start\",\"version\":\"diagnose\",\"modus\":\"Scan\",\"istAdmin\":false,\"zeit\":\"2026-12-06T00:00:00\",\"module\":"
            + (mitModulen ? "[\"Persistenz\",\"System\"]" : "[]") + "}";
        static string Log(string stufe, string text) => "@@AF@@{\"typ\":\"log\",\"stufe\":\"" + stufe + "\",\"text\":" + J(text) + "}";
        static string Modul(string name, string status, string? fehler = null) =>
            "@@AF@@{\"typ\":\"modul\",\"name\":" + J(name) + ",\"status\":\"" + status + "\",\"dauerMs\":"
            + (status == "laeuft" ? "null" : status == "fehler" ? "0" : "3") + ",\"anzahl\":" + (status == "laeuft" ? "null" : "0")
            + ",\"fehler\":" + (fehler is null ? "null" : J(fehler)) + "}";
        const string Ende = "@@AF@@{\"typ\":\"ende\",\"modus\":\"Scan\",\"anzahlFunde\":0,\"zaehlung\":{\"Kritisch\":0,\"Hoch\":0,\"Mittel\":0,"
                            + "\"Niedrig\":0,\"Info\":0},\"berichtHtml\":null,\"berichtJson\":null,\"dauerMs\":7}";
        const string ZusammenfassungPersistenz = "Modul Persistenz: 0 Fund(e) in 0 s";
        const string ZusammenfassungSystem = "Modul System: 0 Fund(e) in 0 s";
        const string AbschlussNichtGeladen = "Scan unvollstaendig: nicht geladen: System";

        var sitzung = shell.Scan.Sitzung;
        var auftrag = EngineAuftrag.Scan(tage: 1, schnell: false, projektPfade: null);
        ToastViewModel? LetzterToast() => kontext.Toasts.Liste.LastOrDefault();
        bool ImProtokoll(LogArt art, string text) => sitzung.Log.Zeilen.Any(l => l.Art == art && string.Equals(l.Text, text, StringComparison.Ordinal));

        var gelesen = ScanSitzung.EngineAbschlussLesen("Scan unvollstaendig: nicht geladen: Persistenz, System; abgebrochen: Projekte");
        Pruefen("Abschlusszeile: drei Prüfungen in der Reihenfolge der Engine, mit Grund je Teil",
            gelesen is { } g && g.Fehlend.Select(f => f.Modul).SequenceEqual(["Persistenz", "System", "Projekte"])
            && g.Fehlend.All(f => f.Fehlgeschlagen)
            && g.Fehlend[1].Grund == "Die Engine konnte die Prüfung nicht laden."
            && g.Fehlend[2].Grund == "Die Prüfung ist mit einem Fehler abgebrochen.");
        Pruefen("Zusammenfassung, Einschränkungshinweis und leere Zeile sind keine Abschlusszeile",
            ScanSitzung.EngineAbschlussLesen(ZusammenfassungSystem) is null
            && ScanSitzung.EngineAbschlussLesen(@"KomplettScan eingeschraenkt: modules\Bibliotheken.ps1 ist nicht nutzbar.") is null
            && ScanSitzung.EngineAbschlussLesen("  ") is null);
        Pruefen("Abschlusszeile ohne lesbaren Namen: trotzdem unvollständig",
            ScanSitzung.EngineAbschlussLesen("Scan unvollstaendig:") is { IstVollstaendig: false });

        await sitzung.EinspeisenAsync(auftrag, ScanViewModel.Vollscan,
        [
            Start(mitModulen: true),
            Modul("Persistenz", "laeuft"), Modul("Persistenz", "fertig"), Log("info", ZusammenfassungPersistenz),
            Modul("System", "laeuft"), Modul("System", "fertig"), Log("info", ZusammenfassungSystem),
            Ende,
        ]);
        Pruefen("Gegenprobe: vollständiger Lauf ist abgeschlossen, Rückmeldung als Erfolg",
            sitzung.Phase == ScanPhase.Fertig && !sitzung.IstUnvollstaendig && sitzung.PhaseText == "Abgeschlossen"
            && LetzterToast() is { Titel: "Vollscan abgeschlossen", Art: ToastArt.Erfolg });

        await sitzung.EinspeisenAsync(auftrag, ScanViewModel.Vollscan,
        [
            Start(mitModulen: true),
            Log("fehler", @"Moduldatei nicht geladen: C:\Diagnose\modules\System.ps1 - Datei fehlt."),
            Modul("Persistenz", "laeuft"), Modul("Persistenz", "fertig"), Log("info", ZusammenfassungPersistenz),
            Modul("System", "fehler", @"Moduldatei nicht geladen: modules\System.ps1 - Datei fehlt."),
            Log("warnung", ZusammenfassungSystem),
            Log("warnung", AbschlussNichtGeladen),
            Ende,
        ]);
        var toast = LetzterToast();
        Pruefen("Lauf endet als unvollständig (nie abgeschlossen)",
            sitzung.Phase == ScanPhase.Fertig && sitzung.IstUnvollstaendig && sitzung.PhaseText == "Unvollständig" && sitzung.PhaseTon == Ton.Hoch);
        Pruefen("Zusammenfassung im Seitenkopf: unvollständig, nichts Sauberes",
            sitzung.Zusammenfassung is { } zf && zf.Contains("unvollständig", StringComparison.Ordinal) && !Sauber(zf));
        Pruefen("Band nennt die fehlende Prüfung „System“ und den Grund der Engine",
            sitzung.UnvollstaendigText is { } ut && ut.Contains("„System“", StringComparison.Ordinal) && !Sauber(ut)
            && (sitzung.UnvollstaendigDetails ?? string.Empty).Contains(@"System: Moduldatei nicht geladen: modules\System.ps1", StringComparison.Ordinal));
        Pruefen("Protokoll: Abschlusszeile der Engine als Warnung",
            ImProtokoll(LogArt.Warnung, AbschlussNichtGeladen));
        Pruefen("Protokoll: Zusammenfassung von System als Warnung, von Persistenz als Info",
            ImProtokoll(LogArt.Warnung, ZusammenfassungSystem) && ImProtokoll(LogArt.Info, ZusammenfassungPersistenz));
        Pruefen("Abschlusszeile steht nicht im Band mit den Hinweisen zum Start",
            !(sitzung.StartHinweisText ?? string.Empty).Contains("Scan unvollstaendig", StringComparison.Ordinal));
        Pruefen("leere Fundliste sagt nicht nur „Keine Funde“, sondern verweist auf den unvollständigen Scan",
            sitzung.Funde.LeerText.Contains("unvollständig", StringComparison.Ordinal));
        Pruefen("Rückmeldung: „Vollscan unvollständig“ als Warnung, nichts Sauberes",
            toast is { Titel: "Vollscan unvollständig", Art: ToastArt.Warnung } && !Sauber(toast.Titel + " " + toast.Text));

        var dashboard = shell.Dashboard;
        await WartenBisAsync(() => dashboard.Zustand != UebersichtZustand.Laedt, TimeSpan.FromSeconds(10));
        Pruefen("Übersicht: nie „Alles in Ordnung“, Kachel „Letzter Scan“ mit Hinweis",
            dashboard.Zustand != UebersichtZustand.InOrdnung && dashboard.StatusTitel != "Alles in Ordnung"
            && (dashboard.LetzterScanHinweis ?? string.Empty).Contains("„System“", StringComparison.Ordinal));
        if (kontext.Engine.Verfuegbar)
        {
            Pruefen("Übersicht: Statusband nennt den unvollständigen Scan",
                (dashboard.StatusTitel + " " + dashboard.StatusText).Contains("unvollständig", StringComparison.Ordinal));
        }

        await sitzung.EinspeisenAsync(auftrag, ScanViewModel.Vollscan,
        [
            Start(mitModulen: false),
            Modul("Persistenz", "laeuft"), Modul("Persistenz", "fertig"), Log("info", ZusammenfassungPersistenz),
            Log("warnung", "Scan unvollstaendig: abgebrochen: System"),
            Ende,
        ]);
        toast = LetzterToast();
        Pruefen("nur Abschlusszeile: unvollständig mit „System“ und Grund",
            sitzung.Phase == ScanPhase.Fertig && sitzung.IstUnvollstaendig
            && (sitzung.UnvollstaendigText ?? string.Empty).Contains("„System“", StringComparison.Ordinal)
            && (sitzung.UnvollstaendigDetails ?? string.Empty).Contains("System: Die Prüfung ist mit einem Fehler abgebrochen.", StringComparison.Ordinal));
        Pruefen("nur Abschlusszeile: Rückmeldung als Warnung, nichts Sauberes",
            toast is { Titel: "Vollscan unvollständig", Art: ToastArt.Warnung } && !Sauber(toast.Titel + " " + toast.Text));
        return ok;
    }

    private sealed record Messung(double Sekunden, double CpuKern, double CpuGesamt, long Allokiert, int Gc0)
    {
        public string Text =>
            $"CPU {CpuGesamt.ToString("0.0", De)} % gesamt ({CpuKern.ToString("0.0", De)} % eines Kerns) · allokiert {Format.Groesse(Allokiert)} · GC gen0 {Gc0}";
    }

    private static async Task<Messung> MessenAsync(Func<Task> dauer)
    {
        using var prozess = Process.GetCurrentProcess();
        prozess.Refresh();
        var cpu0 = prozess.TotalProcessorTime;
        var allokiert0 = GC.GetTotalAllocatedBytes();
        var gc0 = GC.CollectionCount(0);
        var uhr = Stopwatch.StartNew();
        await dauer();
        var wand = uhr.Elapsed;
        prozess.Refresh();
        var kern = (prozess.TotalProcessorTime - cpu0).TotalMilliseconds / Math.Max(1, wand.TotalMilliseconds) * 100;
        return new Messung(wand.TotalSeconds, kern, kern / Environment.ProcessorCount, GC.GetTotalAllocatedBytes() - allokiert0,
            GC.CollectionCount(0) - gc0);
    }

    private sealed class Herzschlag : IDisposable
    {
        private readonly CancellationTokenSource _stopp = new();
        private readonly List<double> _latenzen = new(4096);
        private readonly Task _lauf;

        public Herzschlag(Dispatcher dispatcher)
        {
            _lauf = Task.Run(async () =>
            {
                while (!_stopp.IsCancellationRequested)
                {
                    var t0 = Stopwatch.GetTimestamp();
                    await dispatcher.InvokeAsync(() => { }, DispatcherPriority.Input);
                    lock (_latenzen)
                    {
                        _latenzen.Add(Stopwatch.GetElapsedTime(t0).TotalMilliseconds);
                    }
                    try
                    {
                        await Task.Delay(16, _stopp.Token);
                    }
                    catch (OperationCanceledException)
                    {
                        break;
                    }
                }
            });
        }

        public async Task<string> BeendenAsync()
        {
            await _stopp.CancelAsync();
            await _lauf;
            double[] l;
            lock (_latenzen)
            {
                l = [.. _latenzen];
            }
            Array.Sort(l);
            return $"Ø {Ms(l.Length > 0 ? l.Average() : 0)} · p95 {Ms(Perzentil(l, 0.95))} · max {Ms(l.Length > 0 ? l[^1] : 0)} ({l.Length} Proben)";
        }

        public void Dispose()
        {
            _stopp.Cancel();
            _stopp.Dispose();
        }
    }

    private static async Task<bool> FlutMessenAsync(MainWindow fenster, AppKontext kontext, ScanSitzung sitzung,
        Func<Task<EngineErgebnis?>> lauf, Action<string> z)
    {
        kontext.Engine.MesswerteZuruecksetzen();
        GC.Collect();
        var gc0 = GC.CollectionCount(0);
        var gc2 = GC.CollectionCount(2);
        var allokiert = GC.GetTotalAllocatedBytes();

        using var herz = new Herzschlag(fenster.Dispatcher);

        var frames = 0;
        var groessteLuecke = 0.0;
        var letzte = TimeSpan.Zero;
        void BeimRendern(object? s, EventArgs e)
        {
            var zeit = ((RenderingEventArgs)e).RenderingTime;
            if (zeit == letzte)
            {
                return;
            }
            if (letzte != TimeSpan.Zero)
            {
                groessteLuecke = Math.Max(groessteLuecke, (zeit - letzte).TotalMilliseconds);
            }
            letzte = zeit;
            frames++;
        }
        CompositionTarget.Rendering += BeimRendern;

        var uhr = Stopwatch.StartNew();
        EngineErgebnis? ergebnis;
        string latenz;
        try
        {
            ergebnis = await lauf();
        }
        finally
        {
            CompositionTarget.Rendering -= BeimRendern;
            latenz = await herz.BeendenAsync();
        }
        var dauer = uhr.Elapsed;
        await fenster.Dispatcher.InvokeAsync(() => { }, DispatcherPriority.ApplicationIdle);
        var bisLeerlauf = uhr.Elapsed;

        var e = kontext.Engine;
        z($"     Ergebnis: {ergebnis?.Beschreibung ?? "–"}");
        z($"     Dauer {Ms(dauer.TotalMilliseconds)} (bis UI-Leerlauf {Ms(bisLeerlauf.TotalMilliseconds)}) · {e.EreignisseGesamt.ToString("N0", De)} Ereignisse in {e.StapelGesamt.ToString("N0", De)} Stapeln");
        z($"     größter Stapel {e.GroessterStapel.ToString("N0", De)} Ereignisse · längste Stapel-Verarbeitung auf dem UI-Thread {Ms(e.LaengsterStapelMs)}");
        z($"     Eingabe-Latenz UI-Thread: {latenz}");
        z($"     Frames während der Flut: {frames} · größte Lücke {Ms(groessteLuecke)}");
        z($"     Fundliste {sitzung.Funde.Anzahl.ToString("N0", De)} Einträge · Protokoll {sitzung.Log.Zeilen.Count.ToString("N0", De)} Zeilen sichtbar (Ringpuffer {LogViewModel.Kapazitaet.ToString("N0", De)}, gesamt {sitzung.Log.ZeilenGesamt.ToString("N0", De)})");
        z($"     Allokiert {Format.Groesse(GC.GetTotalAllocatedBytes() - allokiert)} · GC gen0 {GC.CollectionCount(0) - gc0} · gen2 {GC.CollectionCount(2) - gc2}");
        if (DiagnoseFlut.Ungueltig(ergebnis, sitzung.Funde.Anzahl, FlutFunde) is { } grund)
        {
            z($"     UNGÜLTIG: {grund} Die Werte oben sagen nichts über Fundliste und Stapel-Verarbeitung.");
            return false;
        }
        return true;
    }

    private static string Speicher()
    {
        using var p = Process.GetCurrentProcess();
        p.Refresh();
        return $"Arbeitssatz {Format.Groesse(p.WorkingSet64)} · privat {Format.Groesse(p.PrivateMemorySize64)} · verwaltet {Format.Groesse(GC.GetTotalMemory(false))} · GC gen0/1/2 {GC.CollectionCount(0)}/{GC.CollectionCount(1)}/{GC.CollectionCount(2)}";
    }

    private static async Task WartenBisAsync(Func<bool> bedingung, TimeSpan grenze)
    {
        var uhr = Stopwatch.StartNew();
        while (!bedingung() && uhr.Elapsed < grenze)
        {
            await Task.Delay(100);
        }
    }

    private static string Ms(double? ms) => ms is { } m && !double.IsNaN(m) ? m.ToString("0.0", De) + " ms" : "–";

    private static double Perzentil(double[] sortiert, double p)
    {
        if (sortiert.Length == 0)
        {
            return 0;
        }
        var i = (int)Math.Ceiling(p * sortiert.Length) - 1;
        return sortiert[Math.Clamp(i, 0, sortiert.Length - 1)];
    }

    [LibraryImport("user32.dll")]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static partial bool ShowWindow(IntPtr hwnd, int befehl);
}
#endif
