#if DEBUG
using System.Diagnostics;
using System.IO;
using System.Text;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Threading;
using Onidev.Shield.App.Infrastruktur;
using Onidev.Shield.App.Services;
using Onidev.Shield.App.ViewModels;
using Onidev.Shield.App.Views;
using Onidev.Shield.Core.Engine;
using Onidev.Shield.Core.Modelle;

namespace Onidev.Shield.App.Diagnose;

public static class ScreenshotLauf
{
    private const int Breite = 1280;
    private const int Hoehe = 800;

    private const string BeispielAppOrdner = @"C:\Program Files\ONIDEV\Shield";
    private const string BeispielDatenOrdner = @"C:\Users\Demo\AppData\Local\ONIDEV\Shield";

    private static readonly (string Wahl, string Name)[] Themen =
    [
        (EinstellungenViewModel.Hell, "hell"),
        (EinstellungenViewModel.Dunkel, "dunkel"),
    ];

    public static async Task<int> AusfuehrenAsync(MainWindow fenster, ShellViewModel shell, AppKontext kontext, string zielOrdner)
    {
        ArgumentNullException.ThrowIfNull(fenster);
        ArgumentNullException.ThrowIfNull(shell);
        ArgumentNullException.ThrowIfNull(kontext);
        if (kontext.IstAdmin)
        {
            kontext.Log.Fehler("Screenshot-Lauf als Administrator verweigert.");
            return 3;
        }
        string ordner;
        try
        {
            ordner = SichereAusgabe.OrdnerSicherstellen(zielOrdner);
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or ArgumentException or NotSupportedException)
        {
            kontext.Log.Fehler("Screenshot-Lauf abgebrochen: Ausgabeordner abgelehnt.", ex);
            return DiagnoseLauf.ExitAbgelehnt;
        }

        var echt = !kontext.IstDemo;
        var code = 0;
        var uhr = Stopwatch.StartNew();
        var protokoll = new List<string>();
        var bilder = new List<string>();
        void Notieren(string text)
        {
            protokoll.Add($"{uhr.Elapsed.TotalSeconds,6:0.0} s  {text}");
            kontext.Log.Info("Screenshot-Lauf: " + text);
        }
        Task Aufnehmen(string datei) => AufnehmenAsync(fenster, ordner, datei, bilder);

        if (!echt)
        {
            kontext.Engine.ZusatzUmgebung = new Dictionary<string, string> { ["AF_MOCK_TEMPO"] = "0" };
            shell.Einstellungen.BeispielPfadeSetzen(Path.Combine(BeispielAppOrdner, "tools", "MockEngine.ps1"),
                BeispielDatenOrdner, Path.Combine(BeispielDatenOrdner, "Logs"));
        }

        fenster.WindowStartupLocation = WindowStartupLocation.Manual;
        fenster.Left = -30000;
        fenster.Top = -30000;
        fenster.Width = Breite;
        fenster.Height = Hoehe;
        fenster.ShowActivated = false;
        fenster.ShowInTaskbar = false;
        fenster.Show();
        try
        {
            await InnenflaecheSetzenAsync(fenster);
            shell.Einstellungen.Darstellung = Themen[0].Wahl;
            shell.Navigation.Zeigen(shell.Dashboard);
            foreach (var seite in kontext.Navigation.Seiten)
            {
                seite.AnzeigeVorbereiten();
            }
            await RuheAsync(fenster);

            string[]? testProjekte = echt
                ? [TestProjekte.Anlegen(Path.Combine(Path.GetTempPath(), "OnidevShield-Screenshot", "projekte"))]
                : null;

            Notieren(echt ? "Scan (echte Engine, nur lesend) …" : "Scan (MockEngine) …");
            var scan = await shell.Scan.Sitzung.AusfuehrenAsync(
                EngineAuftrag.Scan(tage: 30, schnell: false, projektPfade: testProjekte),
                ScanViewModel.Vollscan, "Scan gestartet: Vollscan, 3 Bereiche", ["Persistenz", "System", "Projekte"]);
            Notieren($"Scan: {Format.Satz(scan?.Beschreibung ?? "ohne Ergebnis")} {shell.Scan.Sitzung.Funde.Anzahl} Funde");

            await Task.Delay(1100);

            (string Pfad, bool Aktiv)[] komplettOrdner = testProjekte is { } projekte
                ? [(projekte[0], true)]
                : [(@"C:\Users\Demo\source\repos", true), (@"C:\Users\Demo\.nuget\packages", true), (@"C:\Users\Demo\.vscode\extensions", false)];
            shell.Komplett.DemoOrdnerSetzen(komplettOrdner);
            shell.Komplett.MitDefender = !echt;
            Notieren(echt ? "Complete Scan (echte Engine, Testprojekte) …" : "Complete Scan (MockEngine, mit Windows Defender) …");
            await shell.Komplett.StartenAsync();
            Notieren($"Complete Scan: {shell.Komplett.Kopfzeile} {shell.Komplett.Sitzung.Funde.Anzahl} Funde");

            var scanFunde = shell.Scan.Sitzung.Funde;
            var komplettFunde = shell.Komplett.Sitzung.Funde;

            shell.Navigation.Zeigen(shell.Scan);
            var ziel = scanFunde.Alle.FirstOrDefault(f => f.KannAktion && f.AktionTyp == AktionTyp.Datei)
                       ?? scanFunde.Alle.FirstOrDefault(f => f.KannAktion);
            if (ziel is not null)
            {
                scanFunde.Auswaehlen(f => ReferenceEquals(f, ziel));
                kontext.Toasts.Liste.Clear();
                var aktion = shell.Ablauf.AusfuehrenAsync(ziel);
                var dialog = await AufDialogWartenAsync(kontext, TimeSpan.FromSeconds(120));
                if (dialog is not null)
                {
                    dialog.Geprueft = !echt;
                    foreach (var (wahl, name) in Themen)
                    {
                        shell.Einstellungen.Darstellung = wahl;
                        await Aufnehmen($"09-dialog-quarantaene-{name}.png");
                    }
                    kontext.Dialoge.AktuellenSchliessen(!echt);
                }
                await aktion;
                Notieren(echt
                    ? $"Vorschau gezeigt und abgebrochen (nichts verändert): {ziel.Titel}"
                    : $"Quarantäne: {ziel.Titel} -> {ziel.StatusText ?? ziel.Status.ToString()}");
            }
            else
            {
                Notieren("Kein Fund mit Aktion gefunden, das Bild des Dialogs entfällt.");
            }

            ToastViewModel? erfolgsMeldung = null;
            if (!echt && scanFunde.Alle.Concat(komplettFunde.Alle)
                    .FirstOrDefault(f => f.KannAktion && f.IstBereinigen && f.Schwere != Schweregrad.Kritisch) is { } befehl)
            {
                kontext.Toasts.Liste.Clear();
                var aktion = shell.Ablauf.AusfuehrenAsync(befehl);
                if (await AufDialogWartenAsync(kontext, TimeSpan.FromSeconds(30)) is { } d)
                {
                    d.Geprueft = true;
                    kontext.Dialoge.AktuellenSchliessen(true);
                }
                await aktion;
                erfolgsMeldung = kontext.Toasts.Liste.LastOrDefault();
                Notieren($"Befehl entfernen: {befehl.Titel} -> {befehl.StatusText ?? befehl.Status.ToString()}");
            }

            foreach (var (wahl, name) in Themen)
            {
                shell.Einstellungen.Darstellung = wahl;
                kontext.Toasts.Liste.Clear();

                shell.Navigation.Zeigen(shell.Dashboard);
                await shell.Dashboard.AktualisierenAsync();
                await Aufnehmen($"01-uebersicht-{name}.png");

                shell.Navigation.Zeigen(shell.Scan);
                if (!scanFunde.Auswaehlen(f => f.Schwere == Schweregrad.Kritisch && f.KannAktion))
                {
                    scanFunde.ErstenAuswaehlen();
                }
                await Aufnehmen($"02-scan-{name}.png");

                shell.Navigation.Zeigen(shell.Komplett);
                if (!komplettFunde.Auswaehlen(f => f.HatSha256 && f.Schwere <= Schweregrad.Hoch && !f.IstDefenderTreffer)
                    && !komplettFunde.Auswaehlen(f => f.HatSha256))
                {
                    komplettFunde.ErstenAuswaehlen();
                }
                await RuheAsync(fenster);
                var komplettAnsicht = Finden<KomplettScanView>(fenster);
                komplettAnsicht?.Seite.ScrollToHome();
                await Aufnehmen($"03-complete-scan-{name}.png");
                komplettAnsicht?.Seite.ScrollToEnd();
                await Aufnehmen($"04-complete-scan-funde-{name}.png");
                komplettAnsicht?.Seite.ScrollToHome();

                shell.Navigation.Zeigen(shell.Quarantaene);
                await shell.Quarantaene.LadenAsync();
                if (erfolgsMeldung is not null)
                {
                    kontext.Toasts.Liste.Add(erfolgsMeldung);
                }
                await Aufnehmen($"05-quarantaene-{name}.png");
                kontext.Toasts.Liste.Clear();

                if (shell.Claude.SchluesselGespeichert())
                {
                    Notieren("Claude fragen: kein Bild, auf diesem PC ist ein Schlüssel von Anthropic gespeichert.");
                }
                else
                {
                    if (scanFunde.Ausgewaehlt is { } frage)
                    {
                        shell.ClaudeFragenCommand.Execute(frage);
                    }
                    else
                    {
                        shell.Navigation.Zeigen(shell.Claude);
                    }
                    await Aufnehmen($"06-claude-fragen-{name}.png");
                }

                shell.Navigation.Zeigen(shell.Einstellungen);
                await RuheAsync(fenster);
                var einstellungen = Finden<EinstellungenView>(fenster);
                einstellungen?.Seite.ScrollToHome();
                await Aufnehmen($"07-einstellungen-{name}.png");
                einstellungen?.Seite.ScrollToEnd();
                await Aufnehmen($"08-einstellungen-ueber-{name}.png");
                einstellungen?.Seite.ScrollToHome();

                if (!echt)
                {
                    shell.Navigation.Zeigen(shell.Dashboard);
                    kontext.Engine.PruefHinweisSetzen(EnginePruefErgebnis.DatenImEngineOrdner(
                        [@"Berichte\Bericht_20261206_031500.json", @"Berichte\Bericht_20261206_031500.html", @"Quarantaene\q-20261206-0001\eintrag.json"],
                        Path.Combine(BeispielAppOrdner, EngineLocator.EngineOrdner), blockiert: false));
                    await Aufnehmen($"10-hinweis-engine-ordner-{name}.png");
                    kontext.Engine.PruefHinweisSetzen(null);
                }
            }
            Notieren($"{bilder.Count} Bilder aufgenommen.");
        }
        catch (Exception ex) when (ex is not OutOfMemoryException)
        {
            Notieren("FEHLER: " + ex);
            kontext.Log.Fehler("Screenshot-Lauf fehlgeschlagen.", ex);
            code = 1;
        }
        finally
        {
            var bericht = new StringBuilder();
            bericht.AppendLine(echt
                ? "ONIDEV Shield – Screenshot-Lauf mit der echten Engine (nur lesende Modi, nichts verändert)"
                : "ONIDEV Shield – Screenshot-Lauf (Demo-Daten der MockEngine)");
            bericht.AppendLine($"Zeit: {DateTime.Now:yyyy-MM-dd HH:mm:ss}, Dauer {uhr.Elapsed.TotalSeconds:0.0} s, "
                               + $"Innenfläche {Breite}x{Hoehe} bei 96 dpi, Themen hell und dunkel");
            bericht.AppendLine(echt
                ? $"Engine: Wächter, Version {kontext.Engine.EngineVersion ?? "unbekannt"}; Datenordner im Temp-Ordner des Laufs"
                : "Engine: MockEngine (tools\\MockEngine.ps1); Datenordner im Temp-Ordner des Laufs");
            bericht.AppendLine($"Bindungsfehler: {BindungsFehlerListener.Anzahl}");
            foreach (var m in BindungsFehlerListener.Meldungen.Take(50))
            {
                bericht.AppendLine("  " + m);
            }
            bericht.AppendLine();
            bericht.AppendLine("Bilder:");
            foreach (var bild in bilder)
            {
                bericht.AppendLine("  " + bild);
            }
            bericht.AppendLine();
            bericht.AppendLine("Ablauf:");
            foreach (var zeile in protokoll)
            {
                bericht.AppendLine(zeile);
            }
            try
            {
                await using var strom = SichereAusgabe.DateiErsetzen(ordner, "zusammenfassung.txt");
                await using var schreiber = new StreamWriter(strom, new UTF8Encoding(false));
                await schreiber.WriteAsync(bericht.ToString());
            }
            catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
            {
                kontext.Log.Fehler("Zusammenfassung nicht geschrieben.", ex);
                code = DiagnoseLauf.ExitAbgelehnt;
            }
            Environment.ExitCode = code;
            fenster.Close();
        }
        return code;
    }

    private static async Task InnenflaecheSetzenAsync(Window fenster)
    {
        await RuheAsync(fenster);
        for (var i = 0; i < 3; i++)
        {
            var wurzel = (FrameworkElement)fenster.Content;
            var dx = Breite - wurzel.ActualWidth;
            var dy = Hoehe - wurzel.ActualHeight;
            if (Math.Abs(dx) < 0.5 && Math.Abs(dy) < 0.5)
            {
                return;
            }
            fenster.Width += dx;
            fenster.Height += dy;
            await RuheAsync(fenster);
        }
    }

    private static async Task<DialogViewModel?> AufDialogWartenAsync(AppKontext kontext, TimeSpan grenze)
    {
        var uhr = Stopwatch.StartNew();
        while (uhr.Elapsed < grenze)
        {
            if (kontext.Dialoge.Aktuell is { } d)
            {
                return d;
            }
            await Task.Delay(50);
        }
        return null;
    }

    private static async Task RuheAsync(Window fenster)
    {
        for (var i = 0; i < 3; i++)
        {
            fenster.UpdateLayout();
            await fenster.Dispatcher.InvokeAsync(() => { }, DispatcherPriority.ApplicationIdle);
            await Task.Delay(60);
        }
    }

    private static T? Finden<T>(DependencyObject wurzel)
        where T : DependencyObject
    {
        for (var i = 0; i < VisualTreeHelper.GetChildrenCount(wurzel); i++)
        {
            var kind = VisualTreeHelper.GetChild(wurzel, i);
            if (kind is T treffer)
            {
                return treffer;
            }
            if (Finden<T>(kind) is { } tiefer)
            {
                return tiefer;
            }
        }
        return null;
    }

    private static async Task AufnehmenAsync(Window fenster, string ordner, string datei, List<string> bilder)
    {
        await RuheAsync(fenster);

        var wurzel = (FrameworkElement)fenster.Content;
        var bild = new RenderTargetBitmap(Breite, Hoehe, 96, 96, PixelFormats.Pbgra32);
        var flaeche = new DrawingVisual();
        var ausschnitt = new Rect(0, 0, Breite, Hoehe);
        using (var dc = flaeche.RenderOpen())
        {
            dc.DrawRectangle(fenster.Background ?? Brushes.Black, null, ausschnitt);
            dc.DrawRectangle(new VisualBrush(wurzel)
            {
                Stretch = Stretch.None,
                Viewbox = ausschnitt,
                ViewboxUnits = BrushMappingMode.Absolute,
                Viewport = ausschnitt,
                ViewportUnits = BrushMappingMode.Absolute,
            }, null, ausschnitt);
        }
        bild.Render(flaeche);
        bild.Freeze();

        var encoder = new PngBitmapEncoder();
        encoder.Frames.Add(BitmapFrame.Create(bild));
        await using (var strom = SichereAusgabe.DateiErsetzen(ordner, datei))
        {
            encoder.Save(strom);
        }
        bilder.Add($"{datei} ({wurzel.ActualWidth:0}x{wurzel.ActualHeight:0})");
    }
}
#endif
