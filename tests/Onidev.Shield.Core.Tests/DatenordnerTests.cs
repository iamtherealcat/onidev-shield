using Onidev.Shield.Core.Engine;
using Onidev.Shield.Core.Tests.MiniTest;

namespace Onidev.Shield.Core.Tests;

public sealed class DatenordnerTests : IDisposable
{
    private const string Standard = @"C:\ProgramData\ONIDEV\Shield";
    private const string Ersatz = @"C:\ProgramData\ONIDEV-0123456789abcdef\Shield";

    private readonly TestOrdner _ordner = new("Datenordner");

    public void Dispose() => _ordner.Dispose();

    private static string Meldung(string blockiert, string ersatz) =>
        $"Unsicherer Datenordner {blockiert} (Besitzer ist kein Administrator; beiseite legen fehlgeschlagen: Der Prozess kann nicht "
        + "auf die Datei zugreifen, da sie von einem anderen Prozess verwendet wird.) wurde NICHT uebernommen. Ein Programm ohne "
        + $"Adminrechte blockiert ihn vermutlich (z.B. als Arbeitsordner) - bitte pruefen. Dieser Lauf nutzt den geschuetzten Ersatzordner {ersatz}.";

    [Test]
    public void ErsatzordnerNurInGenauDieserForm()
    {
        Pruefe.Gleich(@"C:\ProgramData", ErsatzDatenOrdner.Basis(Standard));
        Pruefe.Gleich(@"C:\ProgramData", ErsatzDatenOrdner.Basis(Standard + @"\"));
        Pruefe.Null(ErsatzDatenOrdner.Basis(@"D:\Daten\Shield"), "eigener Datenordner: kein Ersatzordner");
        Pruefe.Gleich(Ersatz, ErsatzDatenOrdner.AusMeldung(Meldung(@"C:\ProgramData\ONIDEV", Ersatz), Standard));
        Pruefe.Wahr(ErsatzDatenOrdner.IstErsatz(@"c:\programdata\onidev-0123456789ABCDEF\shield", Standard));

        foreach (var falsch in new[]
                 {
                     @"C:\ProgramData\ONIDEV-0123456789abcde\Shield",
                     @"C:\ProgramData\ONIDEV-0123456789abcdef0\Shield",
                     @"C:\ProgramData\ONIDEV-0123456789abcdeg\Shield",
                     @"C:\ProgramData\ONIDEV-0123456789abcdef\Shield\Berichte",
                     @"C:\ProgramData\ONIDEV-0123456789abcdef\..\ONIDEV\Shield",
                     @"C:\ProgramData\ONIDEV.unsicher-20261206000000-0a1b2c3d\Shield",
                     @"C:\ProgramData\ONIDEV\Shield",
                     @"C:\ProgramData\x\ONIDEV-0123456789abcdef\Shield",
                     @"D:\ProgramData\ONIDEV-0123456789abcdef\Shield",
                     @"C:\Users\Test User\ONIDEV-0123456789abcdef\Shield",
                     @"\\server\ProgramData\ONIDEV-0123456789abcdef\Shield",
                 })
        {
            Pruefe.Falsch(ErsatzDatenOrdner.IstErsatz(falsch, Standard), falsch);
            Pruefe.Null(ErsatzDatenOrdner.AusMeldung(Meldung(@"C:\ProgramData\ONIDEV", falsch), Standard), falsch);
        }

        Pruefe.Falsch(ErsatzDatenOrdner.Erwaehnt(
            @"Unsicherer Datenordner wurde NICHT uebernommen, sondern beiseite gelegt: C:\ProgramData\ONIDEV -> C:\ProgramData\ONIDEV.unsicher-20261206000000-0a1b2c3d. Grund: Test"));
        Pruefe.Null(ErsatzDatenOrdner.AusMeldung(null, Standard));
        Pruefe.Null(ErsatzDatenOrdner.AusMeldung(Meldung("x", Ersatz), @"D:\Eigene\Daten"));
    }

    [Test]
    public void AlsAdminErstNachDerPruefungDurchDieEngine()
    {
        var stand = new DatenOrdnerStand(Standard, pruefungNoetig: true);
        Pruefe.Null(stand.Aktuell, "Vor dem ersten Lauf: keine Berichte (der Ordner könnte fremd angelegt sein).");
        Pruefe.Null(stand.BerichteOrdner);
        Pruefe.Gleich(DatenOrdnerStand.NochNichtGeprueft, stand.Grund);

        Pruefe.Falsch(stand.Uebernehmen(new EngineErgebnis { ExitCode = 1 }));
        Pruefe.Null(stand.Aktuell);

        var start = new StartEreignis { IstAdmin = true };
        Pruefe.Wahr(stand.Uebernehmen(new EngineErgebnis { ExitCode = 0, Start = start }));
        Pruefe.Gleich(Standard, stand.Aktuell);
        Pruefe.Null(stand.Ersatz);
        Pruefe.Gleich(Standard + @"\Berichte", stand.BerichteOrdner);
        Pruefe.Falsch(stand.Uebernehmen(new EngineErgebnis { ExitCode = 0, Start = start }), "unverändert");

        Pruefe.Wahr(stand.Uebernehmen(new EngineErgebnis { Start = start, ErsatzDatenOrdner = Ersatz, ErsatzOrdnerGemeldet = true }));
        Pruefe.Gleich(Ersatz, stand.Aktuell);
        Pruefe.Gleich(Ersatz, stand.Ersatz);
        Pruefe.Gleich(Ersatz + @"\Berichte", stand.BerichteOrdner);
        Pruefe.Null(stand.BerichtAblehnen(Ersatz + @"\Berichte\Bericht_20261206_041400.json"));
        foreach (var falsch in new[]
                 {
                     Standard + @"\Berichte\Bericht_20261206_041400.json",
                     Ersatz + @"\Berichte\unter\Bericht_20261206_041400.json",
                     @"C:\ProgramData\ONIDEV.unsicher-20261206000000-0a1b2c3d\Shield\Berichte\Bericht_20261206_041400.json",
                     Ersatz + @"\Berichte\..\..\ONIDEV\Shield\Berichte\Bericht_20261206_041400.json",
                 })
        {
            Pruefe.Enthaelt("nicht aus dem geprüften Datenordner", stand.BerichtAblehnen(falsch), falsch);
        }

        Pruefe.Wahr(stand.Uebernehmen(new EngineErgebnis { Start = start, ErsatzOrdnerGemeldet = true }));
        Pruefe.Null(stand.Aktuell);
        Pruefe.Null(stand.BerichteOrdner);
        Pruefe.Enthaelt("nicht als geschützten Ordner", stand.Grund);
        Pruefe.Enthaelt("Starte einen neuen Scan", stand.BerichtAblehnen(Ersatz + @"\Berichte\Bericht_20261206_041400.json"));
        Pruefe.Falsch(stand.Uebernehmen(new EngineErgebnis
        {
            Start = start, ErsatzDatenOrdner = @"D:\X\ONIDEV-0123456789abcdef\Shield", ErsatzOrdnerGemeldet = true,
        }), "Ein Ersatzordner unter einer anderen Basis zählt nicht.");
        Pruefe.Null(stand.Aktuell);

        Pruefe.Wahr(stand.Uebernehmen(new EngineErgebnis { Start = start }));
        Pruefe.Gleich(Standard, stand.Aktuell);
    }

    [Test]
    public void OhneAdminImmerDerStandardordner()
    {
        var standard = Path.Combine(_ordner.Pfad, "ONIDEV", "Shield");
        var stand = new DatenOrdnerStand(standard + @"\", pruefungNoetig: false);
        Pruefe.Gleich(standard, stand.Aktuell);
        Pruefe.Null(stand.Grund);
        Pruefe.Falsch(stand.Uebernehmen(new EngineErgebnis { Start = new StartEreignis { IstAdmin = false }, ErsatzOrdnerGemeldet = true }));
        Pruefe.Gleich(standard, stand.Aktuell);
        Pruefe.Null(stand.BerichtAblehnen(@"C:\woanders\Bericht.json"), "Ohne Adminrechte prüft die Engine die Lage nicht.");
    }

    [Test(Kategorie = "robust")]
    public async Task EngineMeldetDenErsatzordner()
    {
        var standard = Path.Combine(_ordner.Pfad, "ONIDEV", "Shield");
        var ersatz = Path.Combine(_ordner.Pfad, "ONIDEV-0123456789abcdef", "Shield");
        var blockiert = Path.Combine(_ordner.Pfad, "ONIDEV");

        var e = await LaufAsync(standard, Meldung(blockiert, ersatz), admin: true);
        Pruefe.Wahr(e.Erfolgreich, e.Beschreibung);
        Pruefe.Wahr(e.ErsatzOrdnerGemeldet);
        Pruefe.Gleich(ersatz, e.ErsatzDatenOrdner);
        Pruefe.Wahr(e.StartWarnungen.Any(w => w.Contains("NICHT uebernommen", StringComparison.Ordinal)), "Die Warnung steht auch bei den Hinweisen zum Start.");
        var stand = new DatenOrdnerStand(standard, pruefungNoetig: true);
        Pruefe.Wahr(stand.Uebernehmen(e));
        Pruefe.Gleich(Path.Combine(ersatz, "Berichte"), stand.BerichteOrdner);

        var ohne = await LaufAsync(standard, Meldung(blockiert, ersatz), admin: false);
        Pruefe.Wahr(ohne.ErsatzOrdnerGemeldet);
        Pruefe.Null(ohne.ErsatzDatenOrdner);

        var fremd = await LaufAsync(standard, Meldung(blockiert, @"C:\Users\Public\ONIDEV-0123456789abcdef\Shield"), admin: true);
        Pruefe.Wahr(fremd.ErsatzOrdnerGemeldet);
        Pruefe.Null(fremd.ErsatzDatenOrdner);
        var unklar = new DatenOrdnerStand(standard, pruefungNoetig: true);
        Pruefe.Wahr(unklar.Uebernehmen(fremd));
        Pruefe.Null(unklar.BerichteOrdner, "Nie aus einem ungeprüften Ordner lesen.");
    }

    private static Task<EngineErgebnis> LaufAsync(string standard, string meldung, bool admin)
    {
        var zusatz = new Dictionary<string, string>(StringComparer.Ordinal)
        {
            ["AF_TEST_TEXT"] = meldung,
            ["AF_TEST_ADMIN"] = admin ? "true" : "false",
        };
        return new EngineClient(FalscheEngine.Konfiguration("admin-ersatzordner", standard, zusatz)).AusfuehrenAsync(EngineAuftrag.Status(), _ => { });
    }
}
