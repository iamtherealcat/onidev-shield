using System.Text;
using Onidev.Shield.Core.Engine;
using Onidev.Shield.Core.Infrastruktur;
using Onidev.Shield.Core.Tests.MiniTest;

namespace Onidev.Shield.Core.Tests;

public sealed class LangerPfadTests
{
    private const string Skript = @"C:\Program Files\ONIDEV\Shield\engine\Waechter.ps1";
    private const string Daten = @"C:\Users\Test User\AppData\Local\ONIDEV\Shield";

    internal static string PfadMitLaenge(int laenge, string ende = "Waechter.ps1")
    {
        var sb = new StringBuilder(@"C:\");
        while (laenge - sb.Length - ende.Length > 20)
        {
            sb.Append(@"ordner123\");
        }
        sb.Append('x', laenge - sb.Length - ende.Length - 1).Append('\\').Append(ende);
        var pfad = sb.ToString();
        Pruefe.Gleich(laenge, pfad.Length);
        return pfad;
    }

    [Test]
    public void NormalformOhnePraefix()
    {
        Pruefe.Gleich(Skript, LangerPfad.Normalform(@"\\?\" + Skript));
        Pruefe.Gleich(@"c:\x\", LangerPfad.Normalform(@"\\?\c:\x\"));
        Pruefe.Gleich(@"C:\", LangerPfad.Normalform(@"\\?\C:\"));
        foreach (var p in new[]
                 {
                     Skript, @"\\?\UNC\server\freigabe\x", @"\\?\unc\server\x", @"\\?\Volume{00000000-0000-0000-0000-000000000000}\x",
                     @"\\.\C:\x", @"\??\C:\x", @"\\?\C:", @"\\?\C:x", @"\\?\1:\x", string.Empty,
                 })
        {
            Pruefe.Gleich(p, LangerPfad.Normalform(p), p);
        }
    }

    [Test]
    public void NormalformNurWennWindowsGleichLiest()
    {
        foreach (var p in new[]
                 {
                     @"\\?\C:\a\..\b", @"\\?\C:\a\.\b", @"\\?\C:\a.\b", @"\\?\C:\a \b", @"\\?\C:\a\b.", @"\\?\C:\a\b ",
                     "\\\\?\\C:\\a\u00A0\\b", "\\\\?\\C:\\a\\b\u0085", @"\\?\C:\a/b", @"\\?\C:\a\\b", "\\\\?\\C:\\a\tb",
                 })
        {
            Pruefe.Gleich(p, LangerPfad.Normalform(p), IdPruefung.Anzeigen(p, 80));
            Pruefe.Gleich(LangerPfadBefund.Geraeteform, LangerPfad.Pruefen(p, out _), IdPruefung.Anzeigen(p, 80));
        }
    }

    [Test]
    public void GrenzeBei260Zeichen()
    {
        var p259 = PfadMitLaenge(259);
        var p260 = PfadMitLaenge(260);
        Pruefe.Gleich(p259, LangerPfad.Normalform(@"\\?\" + p259));
        Pruefe.Gleich(@"\\?\" + p260, LangerPfad.Normalform(@"\\?\" + p260), "260 Zeichen gehen nur mit Praefix.");
        Pruefe.Gleich(LangerPfadBefund.InOrdnung, LangerPfad.Pruefen(p259, out var l259));
        Pruefe.Gleich(259, l259);
        Pruefe.Gleich(LangerPfadBefund.ZuLang, LangerPfad.Pruefen(p260, out var l260));
        Pruefe.Gleich(260, l260);
        Pruefe.Gleich(LangerPfadBefund.ZuLang, LangerPfad.Pruefen(@"\\?\" + p260, out var lLang));
        Pruefe.Gleich(260, lLang, "Gezaehlt wird die normale Form.");
        Pruefe.Gleich(p260, LangerPfad.Anzeige(@"\\?\" + p260));
        Pruefe.Gleich(@"\\?\UNC\s\x", LangerPfad.Anzeige(@"\\?\UNC\s\x"));
    }

    [Test]
    public void ArgumenteUndArbeitsordnerOhnePraefix()
    {
        using var ordner = new TestOrdner("Langpfad");
        var skript = Path.Combine(ordner.Pfad, "engine", "Waechter.ps1");
        Directory.CreateDirectory(Path.GetDirectoryName(skript)!);
        var daten = Path.Combine(ordner.Pfad, "daten");

        var args = EngineArgumente.Erzeugen(@"\\?\" + skript, @"\\?\" + daten + @"\", EngineAuftrag.Status());
        Pruefe.Gleich("-File", args[4]);
        Pruefe.Gleich(skript, args[5]);
        Pruefe.Gleich("-DatenOrdner", args[8]);
        Pruefe.Gleich(daten, args[9]);
        Pruefe.Gleich(skript, EngineArgumente.PfadNormalisieren("  \"\\\\?\\" + skript + "\" "));

        var k = new EngineKonfiguration(AppPfade.PowerShellPfad(), @"\\?\" + skript, @"\\?\" + daten);
        var psi = EngineArgumente.StartInfoErzeugen(k, EngineAuftrag.Status());
        Pruefe.Gleich(Path.GetDirectoryName(skript), psi.WorkingDirectory);
        Pruefe.Falsch(psi.ArgumentList.Any(a => a.Contains(@"\\?\", StringComparison.Ordinal)), string.Join(" ", psi.ArgumentList));
        Pruefe.Gleich("-NoProfile", psi.ArgumentList[0], "Ohne Vor-Argumente beginnt die Liste mit den Engine-Argumenten.");

        var scan = EngineArgumente.Erzeugen(skript, daten, EngineAuftrag.ProjektScan([@"\\?\" + ordner.Pfad]));
        Pruefe.Gleich(ordner.Pfad, scan[scan.ToList().IndexOf("-ProjektPfade") + 1]);
    }

    [Test]
    public void VorArgumenteStehenVorDenEngineArgumenten()
    {
        var k = new EngineKonfiguration(@"C:\Program Files\dotnet\dotnet.exe", Skript, Daten) { VorArgumente = ["exec", @"C:\x\Test.dll"] };
        var psi = EngineArgumente.StartInfoErzeugen(k, EngineAuftrag.Status());
        Pruefe.Folge(["exec", @"C:\x\Test.dll", "-NoProfile", "-NonInteractive"], psi.ArgumentList.Take(4));
    }

    [Test]
    public void ZuLangerEnginePfadStartetNicht()
    {
        var lang = PfadMitLaenge(270);
        foreach (var skript in new[] { lang, @"\\?\" + lang })
        {
            var ex = Pruefe.Wirft<ArgumentException>(() => EngineArgumente.Erzeugen(skript, Daten, EngineAuftrag.Status()));
            Pruefe.Enthaelt("Verschieb die App in einen Ordner mit kürzerem Pfad", ex.Message);
            Pruefe.Enthaelt("hier sind es 270", ex.Message);
            Pruefe.Enthaelt(lang, ex.Message, "Der Pfad steht in normaler Form in der Meldung.");
            Pruefe.Falsch(ex.Message.Contains(@"\\?\", StringComparison.Ordinal), ex.Message);
        }
        Pruefe.Null(EngineArgumente.EnginePfadFehler(@"\\?\" + PfadMitLaenge(259)));
        Pruefe.NichtNull(EngineArgumente.EnginePfadFehler(PfadMitLaenge(260)));
        var mehrdeutig = Pruefe.NichtNull(EngineArgumente.EnginePfadFehler(@"\\?\C:\Apps.\engine\Waechter.ps1"));
        Pruefe.Enthaelt("anderen Ordner", mehrdeutig);
        Pruefe.Enthaelt("Verschieb die App", mehrdeutig);
        var netz = Pruefe.Wirft<ArgumentException>(() =>
            EngineArgumente.Erzeugen(@"\\?\UNC\server\freigabe\engine\Waechter.ps1", Daten, EngineAuftrag.Status()));
        Pruefe.Enthaelt("Die Engine liegt im Netzwerk", netz.Message);
        var daten = Pruefe.Wirft<ArgumentException>(() =>
            EngineArgumente.Erzeugen(Skript, @"\\?\" + PfadMitLaenge(300, "Shield"), EngineAuftrag.Status()));
        Pruefe.Enthaelt("Pfad des Datenordners ist zu lang", daten.Message);
    }

    [Test]
    public async Task EngineClientMeldetZuLangeEngineDateiOhneStart()
    {
        var ordner = PfadMitLaenge(240, "engine");
        var manifest = EngineManifest.Parse(new string('a', 64) + "  engine\\Waechter.ps1\n"
                                            + new string('b', 64) + "  engine\\modules\\QuarantaeneBericht.ps1\n");
        Pruefe.Gleich(@"modules\QuarantaeneBericht.ps1", manifest.LaengsterEintrag);
        Pruefe.Null(EngineArgumente.EnginePfadFehler(ordner + @"\Waechter.ps1"));
        Pruefe.Null(EngineArgumente.ManifestPfadFehler(@"C:\Program Files\ONIDEV\Shield\engine", manifest));

        var k = new EngineKonfiguration(AppPfade.PowerShellPfad(), @"\\?\" + ordner + @"\Waechter.ps1", Daten)
        {
            Manifest = manifest,
            EngineOrdner = @"\\?\" + ordner,
        };
        var e = await new EngineClient(k).AusfuehrenAsync(EngineAuftrag.Status(), _ => { });
        Pruefe.Null(e.ProzessId, "Es wurde nichts gestartet.");
        Pruefe.Enthaelt("hier sind es 271", e.StartFehler);
        Pruefe.Enthaelt(@"modules\QuarantaeneBericht.ps1", e.StartFehler);
        Pruefe.Enthaelt("Die Engine konnte nicht gestartet werden: Der Installationsordner der App ist zu tief verschachtelt", e.Beschreibung);
        Pruefe.Gleich(string.Empty, EngineManifest.Parse(null).LaengsterEintrag);
    }
}
