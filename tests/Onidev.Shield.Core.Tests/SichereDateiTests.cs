using System.Diagnostics;
using System.Text;
using Onidev.Shield.Core.Einstellungen;
using Onidev.Shield.Core.Infrastruktur;
using Onidev.Shield.Core.Tests.MiniTest;

namespace Onidev.Shield.Core.Tests;

public sealed class SichereDateiTests : IDisposable
{
    private readonly TestOrdner _ordner = new("SichereDatei");

    public void Dispose() => _ordner.Dispose();

    private string Pfad(params string[] teile) => Path.Combine([_ordner.Pfad, .. teile]);

    private static void JunctionOderUeberspringen(string link, string ziel)
    {
        Directory.CreateDirectory(ziel);
        if (!TestLinks.JunctionAnlegen(link, ziel))
        {
            throw new TestUebersprungen("Junction konnte nicht angelegt werden.");
        }
    }

    private static string[] Inhalt(string ordner) =>
        [.. Directory.EnumerateFileSystemEntries(ordner).Select(e => Path.GetFileName(e)).Order(StringComparer.Ordinal)];

    [Test]
    public void RundreiseOhneLinks()
    {
        var datei = Pfad("a", "b", "gui.log");
        try
        {
            SichereDatei.Anhaengen(datei, "eins\n"u8, Encoding.UTF8.Preamble);
        }
        catch (UnsichererPfadException ex)
        {
            throw new TestUebersprungen("Der Testordner liegt hinter einem Reparse-Point: " + ex.Message);
        }
        SichereDatei.Anhaengen(datei, "zwei\n"u8, Encoding.UTF8.Preamble);
        var erwartet = Encoding.UTF8.GetPreamble().Concat(Encoding.UTF8.GetBytes("eins\nzwei\n")).ToArray();
        Pruefe.Folge(erwartet, File.ReadAllBytes(datei), "Der Kopf (BOM) steht nur am Anfang.");
        Pruefe.Folge(erwartet, Pruefe.NichtNull(SichereDatei.Lesen(datei, 1000)));

        SichereDatei.Ersetzen(datei, "neu"u8);
        Pruefe.Gleich("neu", File.ReadAllText(datei));
        Pruefe.Gleich(0, Directory.GetFiles(Pfad("a", "b"), "*.tmp").Length, "Keine temporäre Datei bleibt liegen.");
        Pruefe.Enthaelt("zu groß", Pruefe.Wirft<IOException>(() => SichereDatei.Lesen(datei, 2)).Message);

        Pruefe.Null(SichereDatei.Lesen(Pfad("fehlt", "x.json"), 100));
        Pruefe.Falsch(Directory.Exists(Pfad("fehlt")));
        Pruefe.Null(SichereDatei.Lesen(Pfad("a", "fehlt.json"), 100));

        SichereDatei.OrdnerAnlegen(Pfad("o1", "o2"));
        Pruefe.Wahr(Directory.Exists(Pfad("o1", "o2")));
        SichereDatei.Ersetzen(Pfad("n", "einstellungen.json"), "{}"u8);
        Pruefe.Gleich("{}", File.ReadAllText(Pfad("n", "einstellungen.json")));
    }

    [Test]
    public void JunctionImPfadWirdNichtVerfolgt()
    {
        var ziel = Pfad("fremder-ordner");
        var link = Pfad("benutzer");
        JunctionOderUeberspringen(link, ziel);
        try
        {
            var ex = Pruefe.Wirft<UnsichererPfadException>(() => SichereDatei.Anhaengen(Path.Combine(link, "Logs", "gui.log"), "x"u8));
            Pruefe.Enthaelt("Junction", ex.Grund);
            Pruefe.Enthaelt("benutzer", ex.Message);
            Pruefe.Wirft<UnsichererPfadException>(() => SichereDatei.Ersetzen(Path.Combine(link, "einstellungen.json"), "{}"u8));
            Pruefe.Wirft<UnsichererPfadException>(() => SichereDatei.OrdnerAnlegen(Path.Combine(link, "Logs")));
            Pruefe.Wirft<UnsichererPfadException>(() => SichereDatei.OrdnerAnlegen(link));
            File.WriteAllText(Path.Combine(ziel, "einstellungen.json"), "{\"geheim\":1}");
            Pruefe.Wirft<UnsichererPfadException>(() => SichereDatei.Lesen(Path.Combine(link, "einstellungen.json"), 1000));

            Pruefe.Folge(["einstellungen.json"], Inhalt(ziel), "Im Ziel der Junction entsteht nichts.");
            Pruefe.Gleich("{\"geheim\":1}", File.ReadAllText(Path.Combine(ziel, "einstellungen.json")));
        }
        finally
        {
            TestLinks.LinkEntfernen(link);
        }
    }

    [Test]
    public void HardlinkWirdWederErweitertNochGelesen()
    {
        var fremd = Pfad("fremd.txt");
        File.WriteAllText(fremd, "geheim");
        var log = Pfad("logs", "gui.log");
        Directory.CreateDirectory(Pfad("logs"));
        if (!TestLinks.HardlinkAnlegen(log, fremd))
        {
            throw new TestUebersprungen("Hardlink konnte nicht angelegt werden.");
        }
        var ex = Pruefe.Wirft<UnsichererPfadException>(() => SichereDatei.Anhaengen(log, "boese"u8));
        Pruefe.Enthaelt("2 Namen (Hardlink)", ex.Grund);
        Pruefe.Wirft<UnsichererPfadException>(() => SichereDatei.Lesen(log, 1000));
        Pruefe.Gleich("geheim", File.ReadAllText(fremd));

        SichereDatei.Ersetzen(log, "neu"u8);
        Pruefe.Gleich("geheim", File.ReadAllText(fremd));
        Pruefe.Gleich("neu", Encoding.UTF8.GetString(Pruefe.NichtNull(SichereDatei.Lesen(log, 100))));
    }

    [Test]
    public void DateiSymlinkWirdNichtVerfolgt()
    {
        var fremd = Pfad("fremd.txt");
        File.WriteAllText(fremd, "geheim");
        var log = Pfad("gui.log");
        if (!TestLinks.DateiSymlinkAnlegen(log, fremd))
        {
            throw new TestUebersprungen("Symlinks brauchen den Entwicklermodus oder Adminrechte.");
        }
        try
        {
            var ex = Pruefe.Wirft<UnsichererPfadException>(() => SichereDatei.Anhaengen(log, "boese"u8));
            Pruefe.Enthaelt("Symlink", ex.Grund);
            Pruefe.Wirft<UnsichererPfadException>(() => SichereDatei.Lesen(log, 1000));
            Pruefe.Gleich("geheim", File.ReadAllText(fremd));

            SichereDatei.Ersetzen(log, "neu"u8);
            Pruefe.Gleich("geheim", File.ReadAllText(fremd));
            Pruefe.Null(new FileInfo(log).LinkTarget, "Der Symlink wurde ersetzt, nicht sein Ziel.");
            Pruefe.Gleich("neu", File.ReadAllText(log));
        }
        finally
        {
            TestLinks.LinkEntfernen(log);
        }
    }

    [Test]
    public void NurVollstaendigeLokalePfade()
    {
        string[] schlecht =
        [
            @"\\server\share\gui.log", "//server/share/gui.log", @"\\?\UNC\server\share\gui.log", @"\\?\C:\x\gui.log",
            @"\\.\C:\x\gui.log", @"relativ\gui.log", @"\ohne\laufwerk.log", "C:ohne.log", @"C:\", @"C:\a\..\b.log",
            @"C:\a\.\b.log", @"C:\a\b.", @"C:\a\b ", @"C:\a\b<c", @"C:\a:b\c.log", "C:\\a\\b\0c", "https://server/x.log",
        ];
        foreach (var p in schlecht)
        {
            Pruefe.Wirft<UnsichererPfadException>(() => SichereDatei.Anhaengen(p, "x"u8), p);
            Pruefe.Wirft<UnsichererPfadException>(() => SichereDatei.Ersetzen(p, "x"u8), p);
            Pruefe.Wirft<UnsichererPfadException>(() => SichereDatei.Lesen(p, 10), p);
        }
        Pruefe.Enthaelt("UNC", Pruefe.Wirft<UnsichererPfadException>(() => SichereDatei.OrdnerAnlegen(@"\\server\share\Logs")).Grund);
        Pruefe.Wirft<ArgumentException>(() => SichereDatei.Anhaengen(" ", "x"u8));
    }

    [Test]
    public async Task GuiDateienFolgenKeinerJunction()
    {
        var ziel = Pfad("fremder-ordner");
        var benutzer = Pfad("benutzer");
        JunctionOderUeberspringen(benutzer, ziel);
        try
        {
            var pfade = new AppPfade(Pfad("daten"), benutzer);
            pfade.Anlegen();
            Pruefe.Enthaelt("Sicherheitsgründen", pfade.Warnung);

            var speicher = new EinstellungenSpeicher(pfade.EinstellungenDatei);
            Pruefe.Wirft<UnsichererPfadException>(() => speicher.Speichern(new AppEinstellungen()));
            File.WriteAllText(Path.Combine(ziel, "einstellungen.json"), "{ kaputt");
            Pruefe.NichtNull(speicher.Laden());
            Pruefe.Enthaelt("Sicherheitsgründen", speicher.LadeHinweis);

            await using (var log = new GuiLog(pfade.LogsOrdner))
            {
                log.Info("Test");
                var uhr = Stopwatch.StartNew();
                while (log.LetzterFehler is null && uhr.ElapsedMilliseconds < 5000)
                {
                    await Task.Delay(20);
                }
                Pruefe.Enthaelt("Sicherheitsgründen", log.LetzterFehler);
            }

            Pruefe.Folge(["einstellungen.json"], Inhalt(ziel));
            Pruefe.Gleich("{ kaputt", File.ReadAllText(Path.Combine(ziel, "einstellungen.json")));
        }
        finally
        {
            TestLinks.LinkEntfernen(benutzer);
        }
    }

    [Test]
    public async Task GuiDateienAlsHardlink()
    {
        var benutzer = Pfad("benutzer");
        var logs = Path.Combine(benutzer, "Logs");
        Directory.CreateDirectory(logs);
        var fremdeEinstellungen = Pfad("fremd.json");
        File.WriteAllText(fremdeEinstellungen, "{\"geheim\":true}");
        var datei = Path.Combine(benutzer, "einstellungen.json");
        if (!TestLinks.HardlinkAnlegen(datei, fremdeEinstellungen))
        {
            throw new TestUebersprungen("Hardlink konnte nicht angelegt werden.");
        }

        var speicher = new EinstellungenSpeicher(datei);
        speicher.Laden();
        Pruefe.Enthaelt("Hardlink", speicher.LadeHinweis);
        speicher.Speichern(new AppEinstellungen());
        Pruefe.Gleich("{\"geheim\":true}", File.ReadAllText(fremdeEinstellungen));
        var neu = new EinstellungenSpeicher(datei);
        neu.Laden();
        Pruefe.Null(neu.LadeHinweis, "Nach dem Speichern ist es eine eigene Datei.");

        var fremdesLog = Pfad("fremd.log");
        File.WriteAllText(fremdesLog, "geheim");
        await using var log = new GuiLog(logs);
        if (!TestLinks.HardlinkAnlegen(log.AktuelleDatei, fremdesLog))
        {
            throw new TestUebersprungen("Hardlink konnte nicht angelegt werden.");
        }
        log.Info("boese");
        var uhr = Stopwatch.StartNew();
        while (log.LetzterFehler is null && uhr.ElapsedMilliseconds < 5000)
        {
            await Task.Delay(20);
        }
        Pruefe.Enthaelt("Hardlink", log.LetzterFehler);
        Pruefe.Gleich("geheim", File.ReadAllText(fremdesLog));
    }

    [Test]
    public async Task GuiLogSchreibtOhneLinks()
    {
        var logs = Pfad("benutzer", "Logs");
        await using (var log = new GuiLog(logs))
        {
            log.Info("erste Zeile");
            log.Warnung("zweite Zeile");
        }
        var dateien = Directory.GetFiles(logs, "gui-*.log");
        Pruefe.Gleich(1, dateien.Length);
        var bytes = File.ReadAllBytes(dateien[0]);
        Pruefe.Wahr(bytes.AsSpan().StartsWith(Encoding.UTF8.Preamble), "UTF-8 mit BOM");
        var text = File.ReadAllText(dateien[0]);
        Pruefe.Enthaelt("[INFO] erste Zeile", text);
        Pruefe.Enthaelt("[WARN] zweite Zeile", text);
    }
}
