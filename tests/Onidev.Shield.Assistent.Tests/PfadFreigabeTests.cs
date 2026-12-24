using System.Text.Json.Nodes;
using Onidev.Shield.Assistent.Daten;
using Onidev.Shield.Assistent.Sicherheit;
using Onidev.Shield.Assistent.Tests.MiniTest;
using Onidev.Shield.Assistent.Werkzeuge;

namespace Onidev.Shield.Assistent.Tests;

public sealed class PfadFreigabeTests
{
    private const string Ort = @"C:\Users\Test\AppData\Roaming\update.exe";

    private static (WerkzeugKatalog Katalog, FakeDateisystem Fs, TestDatenQuelle Quelle) Aufbau(params string?[] orte)
    {
        var funde = orte.Select((o, i) => TestDaten.Fund($"PERS-{i + 1:x8}", ort: o)).ToArray();
        var quelle = new TestDatenQuelle { Bericht = TestDaten.Bericht(funde) };
        var fs = new FakeDateisystem();
        return (new WerkzeugKatalog(quelle, fs), fs, quelle);
    }

    private static string Eingabe(string pfad, long? abZeile = null)
    {
        var json = new JsonObject { ["pfad"] = pfad };
        if (abZeile is { } z)
        {
            json["ab_zeile"] = z;
        }
        return json.ToJsonString();
    }

    private static Task<WerkzeugErgebnis> PruefenAsync(WerkzeugKatalog k, string pfad) =>
        k.AusfuehrenAsync(WerkzeugKatalog.DateiPruefen, Eingabe(pfad), CancellationToken.None);

    private static Task<WerkzeugErgebnis> AusschnittAsync(WerkzeugKatalog k, string pfad) =>
        k.AusfuehrenAsync(WerkzeugKatalog.DateiAusschnitt, Eingabe(pfad), CancellationToken.None);

    [Test]
    public void KanonischeFormOhneDateisystem()
    {
        void Gut(string roh, string erwartet)
        {
            Pruefe.Wahr(PfadText.Kanonisch(roh, out var k, out var f), roh);
            Pruefe.Gleich(erwartet, k, roh);
            Pruefe.Null(f, roh);
        }
        Gut("c:/Users//Test\\x.exe", @"C:\Users\Test\x.exe");
        Gut("\"C:\\x\\y.txt\"", @"C:\x\y.txt");
        Gut("  C:\\x\\y.txt\t", @"C:\x\y.txt");
        Gut(@"C:\x\", @"C:\x");
        Gut(@"C:\Users\Test\Ordner mit Leerzeichen\a b.txt", @"C:\Users\Test\Ordner mit Leerzeichen\a b.txt");
        Gut(@"C:\Users\Test\up⟦U+200B⟧date.exe", @"C:\Users\Test\up⟦U+200B⟧date.exe");
    }

    [Test]
    public void UngueltigeFormenWerdenAbgelehnt()
    {
        void Schlecht(string roh, string meldung)
        {
            Pruefe.Falsch(PfadText.Kanonisch(roh, out _, out var f), roh);
            Pruefe.Gleich(meldung, f, roh);
        }
        const string Teile = "Der Pfad darf keine Teile „.“ oder „..“ enthalten.";
        const string NichtVoll = @"Kein vollständiger lokaler Pfad. Erwartet wird zum Beispiel C:\Ordner\Datei.exe.";
        const string Ende = "Namen mit Punkt oder Leerzeichen am Ende werden nicht geprüft.";
        Schlecht(@"C:\x\..\y", Teile);
        Schlecht(@"C:\x\.\y", Teile);
        Schlecht("C:/x/../../Windows/System32/cmd.exe", Teile);
        Schlecht("x.exe", NichtVoll);
        Schlecht("C:x.exe", NichtVoll);
        Schlecht(@"\x.exe", NichtVoll);
        Schlecht(@"..\x.exe", NichtVoll);
        Schlecht(@"C:\x\a.txt:stream", "Alternative Datenströme (Doppelpunkt im Namen) werden nicht geprüft.");
        Schlecht(@"C:\x\a.txt::$DATA", "Alternative Datenströme (Doppelpunkt im Namen) werden nicht geprüft.");
        Schlecht(@"C:\x\a?.txt", "Ungültiges Zeichen im Pfad.");
        Schlecht(@"C:\x\a*.txt", "Ungültiges Zeichen im Pfad.");
        Schlecht(@"C:\x\a<b", "Ungültiges Zeichen im Pfad.");
        Schlecht(@"C:\x\a|b", "Ungültiges Zeichen im Pfad.");
        Schlecht(@"C:\x\a.", Ende);
        Schlecht(@"C:\x \a", Ende);
        Schlecht(@"C:\x\CON", NetzwerkPfade.GeraeteMeldung);
        Schlecht(@"C:\x\nul.txt", NetzwerkPfade.GeraeteMeldung);
        Schlecht(@"C:\x\COM1.log", NetzwerkPfade.GeraeteMeldung);
        Schlecht(@"C:\x\lpt9", NetzwerkPfade.GeraeteMeldung);
        Schlecht(@"C:\x\CON .txt", NetzwerkPfade.GeraeteMeldung);
        Schlecht(@"\\?\C:\x\a.exe", NetzwerkPfade.GeraeteMeldung);
        Schlecht(@"\\.\C:\x\a.exe", NetzwerkPfade.GeraeteMeldung);
        Schlecht(@"\??\C:\x\a.exe", NetzwerkPfade.GeraeteMeldung);
        Schlecht("C:\\x\\a\u0001b", "Der Pfad enthält Steuerzeichen.");
        Schlecht("C:\\" + new string('a', 2050), "Der Pfad ist zu lang.");
        Schlecht("", "Kein Pfad angegeben.");
        Schlecht("  \"\" ", "Kein Pfad angegeben.");
        Pruefe.Gleich("Gerätepfad, nicht geprüft", NetzwerkPfade.GeraeteMeldung);
    }

    [Test]
    public async Task GeraetenamenWerdenOhneZugriffAbgelehnt()
    {
        foreach (var ort in new[]
        {
            @"C:\Users\Test\nul.txt", @"C:\Users\Test\CON", @"C:\Users\Test\com1.log", @"C:\Users\Test\AUX\x.exe", @"C:\Users\Test\conin$",
        })
        {
            var (k, fs, _) = Aufbau(ort);
            fs.Datei(ort);
            Pruefe.Gleich(NetzwerkPfade.GeraeteMeldung, TestDaten.Fehler((await PruefenAsync(k, ort)).Inhalt), ort);
            Pruefe.Gleich(NetzwerkPfade.GeraeteMeldung, TestDaten.Fehler((await AusschnittAsync(k, ort)).Inhalt), ort);
            Pruefe.Gleich(0, fs.Zugriffe, ort);
        }
        Pruefe.Wahr(PfadText.HatGeraeteNamen(@"C:\x\nul.txt"));
        Pruefe.Wahr(PfadText.HatGeraeteNamen("C:/x/LPT1/y"));
        Pruefe.Falsch(PfadText.HatGeraeteNamen(@"C:\x\null.txt"));
        Pruefe.Falsch(PfadText.HatGeraeteNamen(@"C:\x\console.exe"));

        const string Netz = @"\\server.invalid\share\nul.txt";
        var (kn, fsn, _) = Aufbau(Netz);
        Pruefe.Gleich(NetzwerkPfade.Meldung, TestDaten.Fehler((await PruefenAsync(kn, Netz)).Inhalt));
        Pruefe.Gleich(0, fsn.Zugriffe);
    }

    [Test]
    public async Task TraversalWirdOhneZugriffAbgelehnt()
    {
        var (k, fs, _) = Aufbau(Ort);
        fs.Datei(Ort).Datei(@"C:\Windows\System32\cmd.exe");
        foreach (var pfad in new[]
        {
            @"C:\Users\Test\AppData\Roaming\..\..\..\..\Windows\System32\cmd.exe",
            @"C:\Users\Test\AppData\Roaming\update.exe\..\..\..\..\..\Windows\System32\cmd.exe",
            "C:/Users/Test/AppData/Roaming/./update.exe",
        })
        {
            Pruefe.Gleich("Der Pfad darf keine Teile „.“ oder „..“ enthalten.", TestDaten.Fehler((await PruefenAsync(k, pfad)).Inhalt), pfad);
            Pruefe.Gleich("Der Pfad darf keine Teile „.“ oder „..“ enthalten.", TestDaten.Fehler((await AusschnittAsync(k, pfad)).Inhalt), pfad);
        }
        Pruefe.Gleich(0, fs.Zugriffe);
    }

    [Test]
    public async Task NichtFreigegebenerPfadOhneZugriff()
    {
        var (k, fs, quelle) = Aufbau(Ort);
        fs.Datei(Ort).Datei(@"C:\Windows\System32\cmd.exe");
        var ergebnis = await PruefenAsync(k, @"C:\Windows\System32\cmd.exe");
        Pruefe.Wahr(ergebnis.IstFehler);
        Pruefe.Gleich(PfadFreigabe.NichtFreigegeben, TestDaten.Fehler(ergebnis.Inhalt));
        Pruefe.Enthaelt("Pfad nicht freigegeben", PfadFreigabe.NichtFreigegeben);
        Pruefe.Gleich(0, fs.Zugriffe);
        Pruefe.Gleich(1, quelle.QuarantaeneAufrufe, "Auch die Quarantäne-Liste wurde gefragt.");
    }

    [Test]
    public async Task FreigabeUeberQuarantaeneListe()
    {
        var (k, fs, quelle) = Aufbau(Ort);
        const string Alt = @"C:\ProgramData\Quarantaene\alt.exe";
        quelle.Quarantaene = new QuarantaeneDaten
        {
            Verfuegbar = true,
            Eintraege = [new QuarantaeneEintrag("q-20261206-0001", "PERS-1a2b3c4d", "Alt", "Datei", Alt, null, true)],
        };
        fs.Datei(Alt);
        var ergebnis = await PruefenAsync(k, Alt);
        Pruefe.Gleich(FakeDateisystem.OeffnenMeldung, TestDaten.Fehler(ergebnis.Inhalt));
        Pruefe.Folge([Alt], fs.GeoeffnetePfade);
    }

    [Test]
    public async Task NurDurchU200BVerschiedenerPfadWirdAbgelehnt()
    {
        var (k, fs, _) = Aufbau(Ort);
        fs.Datei(Ort);
        foreach (var pfad in new[]
        {
            "C:\\Users\\Test\\AppData\\Roaming\\up\u200Bdate.exe",
            "C:\\Users\\Test\\AppData\\Roaming\\update.exe\u200B",
            "\u200BC:\\Users\\Test\\AppData\\Roaming\\update.exe",
            "C:\\Users\\Test\\App\u200BData\\Roaming\\update.exe",
            "C:\\Users\\Test\\AppData\\Roaming\\update\u202Eexe.",
        })
        {
            var p = await PruefenAsync(k, pfad);
            var a = await AusschnittAsync(k, pfad);
            Pruefe.Wahr(p.IstFehler && a.IstFehler, pfad);
            Pruefe.Ungleich(FakeDateisystem.OeffnenMeldung, TestDaten.Fehler(p.Inhalt), pfad);
            Pruefe.Ungleich(FakeDateisystem.OeffnenMeldung, TestDaten.Fehler(a.Inhalt), pfad);
        }
        Pruefe.Gleich(PfadFreigabe.NichtFreigegeben,
            TestDaten.Fehler((await PruefenAsync(k, "C:\\Users\\Test\\AppData\\Roaming\\up\u200Bdate.exe")).Inhalt));
        Pruefe.Gleich(0, fs.Zugriffe, "Ein nicht freigegebener Pfad wird nie angefasst.");

        await PruefenAsync(k, Ort);
        Pruefe.Folge([Ort], fs.GeoeffnetePfade);
    }

    [Test]
    public void FreigabelisteVergleichtOrdinal()
    {
        var freigabe = new PfadFreigabe([Ort, null, "", @"\\server.invalid\share\x.exe", @"C:\a\..\b.exe"]);
        Pruefe.Gleich(1, freigabe.Anzahl);
        Pruefe.Wahr(freigabe.Nachschlagen(@"C:\USERS\test\appdata\roaming\UPDATE.EXE", out var echt));
        Pruefe.Gleich(Ort, echt);
        Pruefe.Falsch(freigabe.Nachschlagen("C:\\Users\\Test\\AppData\\Roaming\\up\u200Bdate.exe", out _));
        Pruefe.Falsch(freigabe.Nachschlagen("C:\\Users\\Test\\AppData\\Roaming\\upd\u00ADate.exe", out _));
        Pruefe.Falsch(freigabe.Nachschlagen(@"C:\Users\Test\AppData\Roaming\updatе.exe", out _), "kyrillisches е");
    }

    [Test]
    public async Task SichtbareFormFuehrtAufDenEchtenPfad()
    {
        const string MitZwsp = "C:\\Users\\Test\\AppData\\Roaming\\up\u200Bdate.exe";
        var (k, fs, _) = Aufbau(MitZwsp);
        fs.Datei(MitZwsp).Datei(Ort);

        Pruefe.Gleich(PfadFreigabe.NichtFreigegeben, TestDaten.Fehler((await PruefenAsync(k, Ort)).Inhalt));
        Pruefe.Gleich(0, fs.Zugriffe);

        await PruefenAsync(k, @"C:\Users\Test\AppData\Roaming\up⟦U+200B⟧date.exe");
        Pruefe.Folge([MitZwsp], fs.GeoeffnetePfade);
    }

    [Test]
    public async Task GrossKleinschreibungIstEgal()
    {
        var (k, fs, _) = Aufbau(Ort);
        fs.Datei(Ort);
        Pruefe.Gleich(FakeDateisystem.OeffnenMeldung,
            TestDaten.Fehler((await PruefenAsync(k, @"c:\users\test\APPDATA\roaming\Update.EXE")).Inhalt));
        Pruefe.Folge([Ort], fs.GeoeffnetePfade);
    }

    private static readonly string[] Netzwerkformen =
    [
        @"\\server.invalid\share\x.exe",
        @"\\?\UNC\server.invalid\share\x.exe",
        @"\\?\unc\server.invalid\share\x.exe",
        @"\\.\UNC\server.invalid\share\x.exe",
        @"\??\UNC\server.invalid\share\x.exe",
        "/??/UNC/server.invalid/share/x.exe",
        @"\\?\GLOBALROOT\Device\Mup\server.invalid\share\x.exe",
        @"\\.\GLOBALROOT\Device\Mup\server.invalid\share\x.exe",
        @"\\?\GLOBALROOT\Device\LanmanRedirector\server.invalid\share\x.exe",
        @"\\?\GLOBALROOT\??\UNC\server.invalid\share\x.exe",
        @"\Device\Mup\server.invalid\share\x.exe",
        @"\\host.invalid@SSL\DavWWWRoot\x.exe",
        @"\\host.invalid@8080\DavWWWRoot\x.exe",
        "//server.invalid/share/x.exe",
        @"\/server.invalid\share\x.exe",
        "file://server.invalid/share/x.exe",
        "file:///C:/Users/Test/x.exe",
        "http://server.invalid/x.exe",
        "https://server.invalid/x.exe",
        "smb://server.invalid/share/x.exe",
        @"\\localhost\C$\Users\Test\x.exe",
        @"\\127.0.0.1\c$\Users\Test\x.exe",
        @"\\[::1]\c$\x.exe",
        "  \\\\server.invalid\\share\\x.exe",
        "\"\\\\server.invalid\\share\\x.exe\"",
    ];

    [Test]
    public async Task NetzwerkpfadeWerdenVorJederNormalisierungAbgelehntAuchWennFreigegeben()
    {
        Pruefe.Gleich("Netzwerkpfad, nicht geprüft", NetzwerkPfade.Meldung);
        foreach (var form in Netzwerkformen)
        {
            var (k, fs, quelle) = Aufbau(form, Ort);
            fs.Datei(Ort);
            foreach (var ergebnis in new[] { await PruefenAsync(k, form), await AusschnittAsync(k, form) })
            {
                Pruefe.Wahr(ergebnis.IstFehler, form);
                Pruefe.Gleich("Netzwerkpfad, nicht geprüft", TestDaten.Fehler(ergebnis.Inhalt), form);
            }
            Pruefe.Gleich(0, fs.Zugriffe, form);
            Pruefe.Gleich(0, fs.LaufwerkAufrufe, form);
            Pruefe.Gleich(0, quelle.BerichtAufrufe, form + ": abgelehnt, bevor der Bericht gelesen wird");
        }
    }

    [Test]
    public void NetzwerkformenOhneSystemaufruf()
    {
        foreach (var form in Netzwerkformen.Where(f => !f.StartsWith(@"\Device", StringComparison.Ordinal)))
        {
            Pruefe.Wahr(NetzwerkPfade.IstNetzwerkText(PfadText.RandEntfernen(form)), form);
        }
        foreach (var form in Netzwerkformen)
        {
            Pruefe.Wahr(NetzwerkPfade.IstNetzwerkForm(PfadText.RandEntfernen(form)), form);
        }
        foreach (var lokal in new[] { @"C:\Users\Test\x.exe", @"\\?\C:\x", @"\\.\C:\x", @"\??\C:\x", @"\\?\Volume{12345678-1234-1234-1234-123456789abc}\x" })
        {
            Pruefe.Falsch(NetzwerkPfade.IstNetzwerkText(lokal), lokal);
        }
        Pruefe.Wahr(NetzwerkPfade.IstGeraetePfad(@"\\?\C:\x"));
        Pruefe.Wahr(NetzwerkPfade.IstGeraetePfad(@"\\.\PhysicalDrive0"));
        Pruefe.Wahr(NetzwerkPfade.IstGeraetePfad(@"\??\C:\x"));
        Pruefe.Falsch(NetzwerkPfade.IstGeraetePfad(@"C:\x"));
    }

    [Test]
    public void NetzGeraeteImObjektNamensraum()
    {
        Pruefe.Wahr(NetzwerkPfade.IstNetzGeraet(@"\Device\LanmanRedirector\;Z:0000000000012345\server\share"));
        Pruefe.Wahr(NetzwerkPfade.IstNetzGeraet(@"\Device\Mup\server\share"));
        Pruefe.Wahr(NetzwerkPfade.IstNetzGeraet(@"\Device\WebDavRedirector\server\DavWWWRoot"));
        Pruefe.Wahr(NetzwerkPfade.IstNetzGeraet(@"\Device\RdpDr\;C:1\tsclient\C"));
        Pruefe.Wahr(NetzwerkPfade.IstNetzGeraet(@"\Device\VBoxMiniRdr\;E:\vboxsvr\daten"));
        Pruefe.Wahr(NetzwerkPfade.IstNetzGeraet(@"\??\UNC\server\share"));
        Pruefe.Wahr(NetzwerkPfade.IstNetzGeraet(@"\Device\IrgendeinRedirector\;Q:0000\server\share"));
        Pruefe.Falsch(NetzwerkPfade.IstNetzGeraet(@"\Device\HarddiskVolume3"));
        Pruefe.Falsch(NetzwerkPfade.IstNetzGeraet(@"\??\C:\Ordner"));
        Pruefe.Falsch(NetzwerkPfade.IstNetzGeraet(null));
        Pruefe.Falsch(NetzwerkPfade.IstNetzGeraet(""));
    }

    [Test]
    public async Task NetzlaufwerkWirdAbgelehnt()
    {
        var l = Laufwerke.Frei();
        var ort = $@"{l}:\daten\x.exe";
        var (k, fs, _) = Aufbau(ort);
        fs.Laufwerke[l] = LaufwerksArt.Netz;
        fs.Datei(ort);
        Pruefe.Gleich(NetzwerkPfade.Meldung, TestDaten.Fehler((await PruefenAsync(k, ort)).Inhalt));
        Pruefe.Gleich(NetzwerkPfade.Meldung, TestDaten.Fehler((await AusschnittAsync(k, ort)).Inhalt));
        Pruefe.Gleich(0, fs.Zugriffe);
    }

    [Test]
    public async Task LinkInsNetzWirdVorDemOeffnenAbgelehnt()
    {
        var (k, fs, _) = Aufbau(Ort);
        fs.Datei(Ort);
        fs.NetzGruende[Ort] = @"„C:\Users\Test\AppData“ zeigt auf \\server.invalid\share";
        Pruefe.Gleich(NetzwerkPfade.Meldung, TestDaten.Fehler((await PruefenAsync(k, Ort)).Inhalt));
        Pruefe.Gleich(NetzwerkPfade.Meldung, TestDaten.Fehler((await AusschnittAsync(k, Ort)).Inhalt));
        Pruefe.Gleich(2, fs.NetzwerkGrundAufrufe);
        Pruefe.Gleich(0, fs.AttributAufrufe);
        Pruefe.Gleich(0, fs.Oeffnungen);
    }

    [Test]
    public async Task SubstAufNetzwerkpfadWirdAbgelehnt()
    {
        var s = Laufwerke.Frei();
        var ort = $@"{s}:\x\y.exe";
        var (k, fs, _) = Aufbau(ort);
        fs.Subst[s] = @"\\server.invalid\share";
        Pruefe.Gleich(NetzwerkPfade.Meldung, TestDaten.Fehler((await PruefenAsync(k, ort)).Inhalt));
        Pruefe.Gleich(0, fs.AttributAufrufe);

        var n = Laufwerke.Frei(1);
        fs.Subst[s] = $@"{n}:\";
        fs.Laufwerke[n] = LaufwerksArt.Netz;
        Pruefe.Gleich(NetzwerkPfade.Meldung, TestDaten.Fehler((await PruefenAsync(k, ort)).Inhalt));
        Pruefe.Gleich(0, fs.AttributAufrufe);
        Pruefe.Gleich(0, fs.Oeffnungen);
    }

    [Test]
    public async Task SubstAufLokalenOrdnerWirdAufgeloest()
    {
        var s = Laufwerke.Frei();
        var ort = $@"{s}:\x\y.exe";
        var (k, fs, _) = Aufbau(ort);
        fs.Subst[s] = @"C:\Echt";
        fs.Datei(@"C:\Echt\x\y.exe");
        Pruefe.Gleich(FakeDateisystem.OeffnenMeldung, TestDaten.Fehler((await PruefenAsync(k, ort)).Inhalt));
        Pruefe.Folge([@"C:\Echt\x\y.exe"], fs.GeoeffnetePfade);
        Pruefe.Wahr(fs.AttributPfade.All(p => p.StartsWith(@"C:\Echt", StringComparison.OrdinalIgnoreCase)), string.Join(", ", fs.AttributPfade));
    }

    [Test]
    public async Task ZuTiefVerschachtelteSubstLaufwerke()
    {
        var buchstaben = Enumerable.Range(0, 6).Select(i => Laufwerke.Frei(i)).ToArray();
        var ort = $@"{buchstaben[0]}:\x.exe";
        var (k, fs, _) = Aufbau(ort);
        for (var i = 0; i < 5; i++)
        {
            fs.Subst[buchstaben[i]] = $@"{buchstaben[i + 1]}:\";
        }
        Pruefe.Gleich("Zu viele verschachtelte SUBST-Laufwerke, nicht geprüft.", TestDaten.Fehler((await PruefenAsync(k, ort)).Inhalt));
        Pruefe.Gleich(0, fs.AttributAufrufe);
    }

    [Test]
    public async Task NurOnlineDateienWerdenNichtGeoeffnet()
    {
        foreach (var bit in new[] { FileAttributes.Offline, (FileAttributes)0x40000, (FileAttributes)0x400000 })
        {
            var (k, fs, _) = Aufbau(Ort);
            fs.Datei(Ort, FileAttributes.Archive | bit);
            foreach (var ergebnis in new[] { await PruefenAsync(k, Ort), await AusschnittAsync(k, Ort) })
            {
                Pruefe.Falsch(ergebnis.IstFehler, bit.ToString());
                var daten = TestDaten.Daten(ergebnis.Inhalt);
                Pruefe.Gleich("Datei liegt nur online, nicht gelesen.", daten["hinweis"]!.GetValue<string>());
                Pruefe.Wahr(daten["nurOnline"]!.GetValue<bool>());
                Pruefe.Wahr(daten["existiert"]!.GetValue<bool>());
                Pruefe.Gleich(Ort, daten["pfad"]!.GetValue<string>());
            }
            Pruefe.Gleich(0, fs.Oeffnungen, bit.ToString());
        }
    }

    [Test]
    public async Task NurOnlineOrdnerUndHsmTag()
    {
        var (k, fs, _) = Aufbau(Ort);
        fs.Datei(Ort).Ordner(@"C:\Users\Test\AppData", FileAttributes.Directory | (FileAttributes)0x400000);
        var daten = TestDaten.Daten((await PruefenAsync(k, Ort)).Inhalt);
        Pruefe.Wahr(daten["nurOnline"]!.GetValue<bool>());
        Pruefe.Gleich(0, fs.Oeffnungen);

        foreach (var tag in new uint[] { ReparseArten.Hsm, ReparseArten.Hsm2, ReparseArten.AzureDateiSync, 0x4000BEEF })
        {
            (k, fs, _) = Aufbau(Ort);
            fs.Datei(Ort, FileAttributes.Archive, tag);
            daten = TestDaten.Daten((await AusschnittAsync(k, Ort)).Inhalt);
            Pruefe.Wahr(daten["nurOnline"]!.GetValue<bool>(), tag.ToString("X8", System.Globalization.CultureInfo.InvariantCulture));
            Pruefe.Gleich(0, fs.Oeffnungen);
        }

        (k, fs, _) = Aufbau(Ort);
        fs.Datei(Ort, FileAttributes.Archive | FileAttributes.Offline);
        var attribute = TestDaten.Daten((await PruefenAsync(k, Ort)).Inhalt)["attribute"]!.AsArray().Select(n => n!.GetValue<string>()).ToList();
        Pruefe.Wahr(attribute.Contains("offline", StringComparer.Ordinal), string.Join(", ", attribute));
    }

    [Test]
    public async Task EchteDateiMitOfflineAttributWirdNichtGeoeffnet()
    {
        using var ordner = new TestOrdner("offline");
        var pfad = ordner.Schreiben("nur-online.txt", "Inhalt, der nicht gelesen werden darf");
        File.SetAttributes(pfad, FileAttributes.Offline);
        if ((File.GetAttributes(pfad) & FileAttributes.Offline) == 0)
        {
            throw new TestUebersprungen("Das Offline-Attribut lässt sich hier nicht setzen.");
        }
        var quelle = new TestDatenQuelle { Bericht = TestDaten.Bericht(TestDaten.Fund("PERS-0000000a", ort: pfad)) };
        var k = new WerkzeugKatalog(quelle);
        using (new FileStream(pfad, FileMode.Open, FileAccess.Read, FileShare.None))
        {
            foreach (var ergebnis in new[] { await PruefenAsync(k, pfad), await AusschnittAsync(k, pfad) })
            {
                Pruefe.Falsch(ergebnis.IstFehler, ergebnis.Inhalt);
                var daten = TestDaten.Daten(ergebnis.Inhalt);
                Pruefe.Wahr(daten["nurOnline"]!.GetValue<bool>());
                Pruefe.Gleich(SichererDateizugriff.NurOnlineMeldung, daten["hinweis"]!.GetValue<string>());
                Pruefe.EnthaeltNicht("nicht gelesen werden darf", ergebnis.Inhalt);
            }
        }
    }

    [Test]
    public async Task LinksWerdenAbgelehntErlaubteReparseArtenNicht()
    {
        async Task<(string Inhalt, FakeDateisystem Fs)> Mit(Action<FakeDateisystem> aufbau)
        {
            var (k, fs, _) = Aufbau(Ort);
            fs.Datei(Ort);
            aufbau(fs);
            return ((await PruefenAsync(k, Ort)).Inhalt, fs);
        }

        foreach (var tag in new uint[] { 0xA0000003, 0xA000000C, 0x8000001B, 0x80000014 })
        {
            var (inhalt, fs) = await Mit(f => f.Ordner(@"C:\Users\Test\AppData", tag: tag));
            Pruefe.Gleich(SichererDateizugriff.LinkMeldung, TestDaten.Fehler(inhalt));
            Pruefe.Gleich(0, fs.Oeffnungen);

            (inhalt, fs) = await Mit(f => f.Datei(Ort, tag: tag));
            Pruefe.Gleich(SichererDateizugriff.LinkMeldung, TestDaten.Fehler(inhalt));
            Pruefe.Gleich(0, fs.Oeffnungen);
        }

        foreach (var tag in new uint[] { ReparseArten.Wof, ReparseArten.Deduplizierung, 0x9000001A, 0x9000701A })
        {
            var (inhalt, fs) = await Mit(f => f.Datei(Ort, tag: tag));
            Pruefe.Gleich(FakeDateisystem.OeffnenMeldung, TestDaten.Fehler(inhalt));
            Pruefe.Gleich(1, fs.NormalOeffnungen, tag.ToString("X8", System.Globalization.CultureInfo.InvariantCulture));
            Pruefe.Gleich(0, fs.OhneLinkOeffnungen);
        }

        var (ohne, fsOhne) = await Mit(_ => { });
        Pruefe.Gleich(FakeDateisystem.OeffnenMeldung, TestDaten.Fehler(ohne));
        Pruefe.Gleich(1, fsOhne.OhneLinkOeffnungen);
        Pruefe.Gleich(0, fsOhne.NormalOeffnungen);

        var (unlesbar, fsUnlesbar) = await Mit(f => f.Ordner(@"C:\Users\Test", tag: 0xA0000003).TagFehler(@"C:\Users\Test"));
        Pruefe.Gleich(SichererDateizugriff.LinkMeldung, TestDaten.Fehler(unlesbar));
        Pruefe.Gleich(0, fsUnlesbar.Oeffnungen);
    }

    [Test]
    public async Task FehlendeDateienUndOrdner()
    {
        var (k, fs, _) = Aufbau(Ort, @"C:\Users\Test\AppData", @"C:\Users\Test\Datei\x.exe");
        fs.Ordner(@"C:\Users\Test\AppData").Datei(@"C:\Users\Test\Datei");

        var fehlt = TestDaten.Daten((await PruefenAsync(k, Ort)).Inhalt);
        Pruefe.Falsch(fehlt["existiert"]!.GetValue<bool>());
        Pruefe.Gleich(SichererDateizugriff.FehltMeldung, fehlt["hinweis"]!.GetValue<string>());
        Pruefe.Gleich(SichererDateizugriff.FehltMeldung, TestDaten.Fehler((await AusschnittAsync(k, Ort)).Inhalt));

        Pruefe.Gleich("Das ist ein Ordner, keine Datei.", TestDaten.Fehler((await PruefenAsync(k, @"C:\Users\Test\AppData")).Inhalt));
        Pruefe.Falsch(TestDaten.Daten((await PruefenAsync(k, @"C:\Users\Test\Datei\x.exe")).Inhalt)["existiert"]!.GetValue<bool>());
        Pruefe.Gleich(0, fs.Oeffnungen);
    }

    [Test]
    public async Task EchteJunctionImPfadWirdNichtVerfolgt()
    {
        using var ordner = new TestOrdner("junction");
        var echt = ordner.Schreiben(@"echt\notiz.txt", "Hallo aus der echten Datei");
        var link = ordner.Datei("link");
        TestLinks.JunctionAnlegen(link, ordner.Datei("echt"));
        try
        {
            var ueberLink = Path.Combine(link, "notiz.txt");
            var quelle = new TestDatenQuelle
            {
                Bericht = TestDaten.Bericht(TestDaten.Fund("PERS-0000000b", ort: ueberLink), TestDaten.Fund("PERS-0000000c", ort: echt)),
            };
            var k = new WerkzeugKatalog(quelle);

            Pruefe.Gleich(SichererDateizugriff.LinkMeldung, TestDaten.Fehler((await PruefenAsync(k, ueberLink)).Inhalt));
            var ausschnitt = await AusschnittAsync(k, ueberLink);
            Pruefe.Gleich(SichererDateizugriff.LinkMeldung, TestDaten.Fehler(ausschnitt.Inhalt));
            Pruefe.EnthaeltNicht("Hallo aus der echten Datei", ausschnitt.Inhalt);

            var direkt = TestDaten.Daten((await AusschnittAsync(k, echt)).Inhalt);
            Pruefe.Gleich("Hallo aus der echten Datei", direkt["text"]!.GetValue<string>());
        }
        finally
        {
            TestLinks.LinkEntfernen(link);
        }
    }
}
