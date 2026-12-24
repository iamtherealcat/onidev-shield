using System.Text;
using Onidev.Shield.Core.Einstellungen;
using Onidev.Shield.Core.Infrastruktur;
using Onidev.Shield.Core.Tests.MiniTest;

namespace Onidev.Shield.Core.Tests;

public sealed class GuiSchutzTests : IDisposable
{
    private static readonly string[] Geschuetzt = [@"C:\Program Files", @"C:\Program Files (x86)"];

    private readonly TestOrdner _ordner = new("GuiSchutz");

    public void Dispose() => _ordner.Dispose();

    [Test]
    public void DefekteEinstellungenWerdenGesichertUndGemeldet()
    {
        var datei = _ordner.Datei("einstellungen.json");
        File.WriteAllText(datei, "{ kaputt");
        var speicher = new EinstellungenSpeicher(datei);
        var e = speicher.Laden();
        Pruefe.Gleich(AppEinstellungen.TageStandard, e.ScanTage);
        Pruefe.Enthaelt("beschädigt und wurden zurückgesetzt", speicher.LadeHinweis);
        Pruefe.Enthaelt("liegt als einstellungen.json.defekt daneben", speicher.LadeHinweis);
        Pruefe.Gleich("{ kaputt", File.ReadAllText(datei + EinstellungenSpeicher.DefektEndung));

        File.Delete(datei + EinstellungenSpeicher.DefektEndung);
        Directory.CreateDirectory(datei + EinstellungenSpeicher.DefektEndung);
        var zweiter = new EinstellungenSpeicher(datei);
        zweiter.Laden();
        Pruefe.Enthaelt("konnte nicht gesichert werden", zweiter.LadeHinweis);
        Pruefe.Wahr(Directory.Exists(datei + EinstellungenSpeicher.DefektEndung), "Der Ordner bleibt, wie er ist.");
        Pruefe.Falsch(Directory.EnumerateFiles(_ordner.Pfad, "*.tmp").Any(), "Keine Reste der temporären Datei.");
    }

    [Test]
    public void NotLogNurOhneAdminrechte()
    {
        var ordner = Path.Combine(_ordner.Pfad, "temp", "OnidevShield");
        var datei = NotLog.Schreiben(ordner, "Start fehlgeschlagen: IOException Benutzerordner", istAdmin: false, out var fehler);
        Pruefe.Null(fehler);
        Pruefe.Gleich(Path.Combine(ordner, NotLog.DateiName), datei);
        NotLog.Schreiben(ordner, "zweiter Fehler", istAdmin: false, out _);
        var zeilen = File.ReadAllLines(datei!, Encoding.UTF8);
        Pruefe.Gleich(2, zeilen.Length);
        Pruefe.Enthaelt("[FEHLER] Start fehlgeschlagen: IOException Benutzerordner", zeilen[0]);
        Pruefe.Enthaelt("[FEHLER] zweiter Fehler", zeilen[1]);

        var admin = Path.Combine(_ordner.Pfad, "admin");
        Pruefe.Null(NotLog.Schreiben(admin, "x", istAdmin: true, out var adminGrund));
        Pruefe.Enthaelt("Administratorrechten", adminGrund);
        Pruefe.Falsch(Directory.Exists(admin));

        Pruefe.Null(NotLog.Schreiben(@"\\server\freigabe", "x", istAdmin: false, out var netz));
        Pruefe.NichtNull(netz);
    }

    [Test]
    public void AdminNeustartNurAusGeschuetztemOrdner()
    {
        foreach (var ok in new[]
                 {
                     @"C:\Program Files\ONIDEV\Shield\", @"C:\Program Files\ONIDEV\Shield", @"c:\program files (x86)\ONIDEV\Shield\",
                     @"\\?\C:\Program Files\ONIDEV\Shield\",
                 })
        {
            Pruefe.Wahr(InstallationsOrt.IstGeschuetzt(ok, Geschuetzt), ok);
            Pruefe.Null(InstallationsOrt.NeustartAblehnen(ok, Geschuetzt), ok);
            Pruefe.Null(InstallationsOrt.AdminWarnung(ok, Geschuetzt), ok);
        }
        foreach (var nein in new[]
                 {
                     @"C:\Users\Test User\Downloads\ONIDEV-SHIELD\", @"C:\Program FilesX\ONIDEV\", @"C:\ProgramData\ONIDEV\Shield\",
                     @"C:\Program Files\..\Users\Test User\App\", @"D:\Program Files\ONIDEV\Shield\", @"\\server\Program Files\ONIDEV\",
                 })
        {
            Pruefe.Falsch(InstallationsOrt.IstGeschuetzt(nein, Geschuetzt), nein);
            var text = Pruefe.NichtNull(InstallationsOrt.NeustartAblehnen(nein, Geschuetzt), nein);
            Pruefe.Enthaelt("Mit Administratorrechten startet sie von dort nicht", text);
            Pruefe.Enthaelt(InstallationsOrt.Empfehlung, text);
            Pruefe.Enthaelt("Installiere die App nach", text);
        }
        var meldung = InstallationsOrt.NeustartAblehnen(@"C:\Users\Test User\Downloads\ONIDEV-SHIELD\", Geschuetzt);
        Pruefe.Enthaelt(@"(C:\Users\Test User\Downloads\ONIDEV-SHIELD)", meldung);
        Pruefe.Falsch(InstallationsOrt.IstGeschuetzt(@"C:\Program Files\ONIDEV\Shield", ["", null]));
        Pruefe.Enthaelt("Installiere sie für die Nutzung mit Administratorrechten",
            InstallationsOrt.AdminWarnung(@"C:\Users\x\App", Geschuetzt));
    }
}
