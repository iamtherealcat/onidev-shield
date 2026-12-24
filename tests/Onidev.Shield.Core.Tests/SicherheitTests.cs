using Onidev.Shield.Core.Engine;
using Onidev.Shield.Core.Infrastruktur;
using Onidev.Shield.Core.Modelle;
using Onidev.Shield.Core.Tests.MiniTest;

namespace Onidev.Shield.Core.Tests;

public sealed class SicherheitTests
{
    private const string Skript = @"C:\Program Files\ONIDEV\Shield\engine\Waechter.ps1";
    private const string Daten = @"C:\Users\Test\AppData\Local\ONIDEV\Shield";

    [Test]
    public void PowerShellPfadKommtAusDemSystemverzeichnis()
    {
        var erwartet = Path.Combine(Environment.SystemDirectory, "WindowsPowerShell", "v1.0", "powershell.exe");
        Pruefe.Gleich(erwartet, AppPfade.PowerShellPfad());
        Pruefe.Wahr(File.Exists(AppPfade.PowerShellPfad()), "powershell.exe muss im Systemverzeichnis liegen.");

        var alt = Environment.GetEnvironmentVariable("SystemRoot");
        try
        {
            Environment.SetEnvironmentVariable("SystemRoot", @"C:\Boese");
            Pruefe.Gleich(erwartet, AppPfade.PowerShellPfad());
        }
        finally
        {
            Environment.SetEnvironmentVariable("SystemRoot", alt);
        }
    }

    [Test]
    public void GefaehrlicheUmgebungsvariablenWerdenEntfernt()
    {
        string[] geerbt = ["COR_ENABLE_PROFILING", "COR_PROFILER", "COR_PROFILER_PATH", "COR_PROFILER_PATH_64", "CORECLR_ENABLE_PROFILING",
                           "CORECLR_PROFILER_PATH_32", "COMPlus_ETWEnabled", "DOTNET_STARTUP_HOOKS", "DOTNET_ADDITIONAL_DEPS",
                           "DOTNET_SHARED_STORE", "APPDOMAIN_MANAGER_ASM", "APPDOMAIN_MANAGER_TYPE"];
        var vorher = geerbt.ToDictionary(n => n, n => Environment.GetEnvironmentVariable(n));
        var windirVorher = Environment.GetEnvironmentVariable("windir");
        var modulPfadVorher = Environment.GetEnvironmentVariable("PSModulePath");
        try
        {
            foreach (var n in geerbt)
            {
                Environment.SetEnvironmentVariable(n, @"C:\boese\profiler.dll");
            }
            Environment.SetEnvironmentVariable("windir", @"C:\FalschesWindows");
            Environment.SetEnvironmentVariable("PSModulePath", @"C:\boese\Module");

            var k = new EngineKonfiguration(AppPfade.PowerShellPfad(), Skript, Daten)
            {
                Umgebung = new Dictionary<string, string>
                {
                    ["complus_GCgen0size"] = "1",
                    ["Cor_Profiler"] = "{00000000-0000-0000-0000-000000000000}",
                    ["SYSTEMROOT"] = @"C:\FalschesWindows",
                    ["psmodulepath"] = @"C:\boese\Module2",
                    ["AF_MOCK_TEMPO"] = "0",
                },
            };
            var psi = EngineArgumente.StartInfoErzeugen(k, EngineAuftrag.Status());

            foreach (var name in psi.Environment.Keys)
            {
                Pruefe.Falsch(EngineArgumente.IstGesperrteVariable(name), $"{name} darf nicht an powershell.exe gehen.");
            }
            foreach (var n in geerbt)
            {
                Pruefe.Falsch(psi.Environment.ContainsKey(n), n);
            }
            Pruefe.Falsch(psi.Environment.ContainsKey("complus_GCgen0size"));

            var windows = Path.GetDirectoryName(Environment.SystemDirectory);
            Pruefe.Gleich(windows, psi.Environment["windir"]);
            Pruefe.Gleich(windows, psi.Environment["SystemRoot"]);
            Pruefe.Gleich("0", psi.Environment["AF_MOCK_TEMPO"], "Harmlose Variablen bleiben erhalten.");
            Pruefe.NichtNull(psi.Environment["PATH"]);

            Pruefe.Gleich(EngineArgumente.ModulPfad(), psi.Environment["PSModulePath"]);
            Pruefe.Gleich(1, psi.Environment.Keys.Count(n => n.Equals("PSModulePath", StringComparison.OrdinalIgnoreCase)));
            Pruefe.Falsch(psi.Environment["PSModulePath"]!.Contains("boese", StringComparison.OrdinalIgnoreCase));
        }
        finally
        {
            foreach (var (n, w) in vorher)
            {
                Environment.SetEnvironmentVariable(n, w);
            }
            Environment.SetEnvironmentVariable("windir", windirVorher);
            Environment.SetEnvironmentVariable("PSModulePath", modulPfadVorher);
        }
    }

    [Test]
    public void GesperrteNamenUndPraefixe()
    {
        Pruefe.Wahr(EngineArgumente.IstGesperrteVariable("COR_PROFILER_PATH_32"));
        Pruefe.Wahr(EngineArgumente.IstGesperrteVariable("coreclr_profiler"));
        Pruefe.Wahr(EngineArgumente.IstGesperrteVariable("COMPLUS_ZapDisable"));
        Pruefe.Wahr(EngineArgumente.IstGesperrteVariable("appdomain_manager_type"));
        Pruefe.Falsch(EngineArgumente.IstGesperrteVariable("psmodulepath"));
        Pruefe.Falsch(EngineArgumente.IstGesperrteVariable("PATH"));
        Pruefe.Falsch(EngineArgumente.IstGesperrteVariable("DOTNET_CLI_TELEMETRY_OPTOUT"));
        Pruefe.Wahr(EngineArgumente.IstGesperrteVariable("COR_IRGENDWAS"));
        Pruefe.Falsch(EngineArgumente.IstGesperrteVariable("CORE_X"));
        Pruefe.Falsch(EngineArgumente.IstGesperrteVariable(""));
    }

    [Test]
    public void TestmodusDerEngineGehtNieAnPowerShell()
    {
        Pruefe.Wahr(EngineArgumente.GesperrteVariablen.Contains("WAECHTER_TESTMODUS"));
        foreach (var name in new[] { "WAECHTER_TESTMODUS", "waechter_testmodus", "Waechter_TestModus", "WAECHTER_IRGENDWAS" })
        {
            Pruefe.Wahr(EngineArgumente.IstGesperrteVariable(name), name);
        }
        Pruefe.Falsch(EngineArgumente.IstGesperrteVariable("WAECHTER"));
        Pruefe.Falsch(EngineArgumente.IstGesperrteVariable("AF_MOCK_TEMPO"));
        Pruefe.Falsch(EngineArgumente.IstGesperrteVariable("WAECHTER\u200B_TESTMODUS"));

        var vorher = Environment.GetEnvironmentVariable("WAECHTER_TESTMODUS");
        try
        {
            Environment.SetEnvironmentVariable("WAECHTER_TESTMODUS", "1");
            var k = new EngineKonfiguration(AppPfade.PowerShellPfad(), Skript, Daten)
            {
                Umgebung = new Dictionary<string, string>
                {
                    ["waechter_testmodus"] = "1",
                    ["WAECHTER_DATEN"] = @"C:\boese",
                    ["Cor_Enable_Profiling"] = "1",
                    ["AF_MOCK_TEMPO"] = "0",
                },
            };
            var psi = EngineArgumente.StartInfoErzeugen(k, EngineAuftrag.Status());
            foreach (var name in psi.Environment.Keys)
            {
                Pruefe.Falsch(name.StartsWith("WAECHTER_", StringComparison.OrdinalIgnoreCase), name);
                Pruefe.Falsch(name.StartsWith("COR_", StringComparison.OrdinalIgnoreCase), name);
            }
            Pruefe.Gleich("0", psi.Environment["AF_MOCK_TEMPO"]);
        }
        finally
        {
            Environment.SetEnvironmentVariable("WAECHTER_TESTMODUS", vorher);
        }
    }

    [Test]
    public void ModulPfadIstDasSystemverzeichnis()
    {
        const string modul = @"C:\Windows\System32\WindowsPowerShell\v1.0\Modules";
        Pruefe.Gleich(modul, EngineArgumente.ModulPfadFuer(@"C:\Windows\System32", null));
        Pruefe.Gleich(modul, EngineArgumente.ModulPfadFuer(@"C:\Windows\System32\", @"%ProgramFiles%\WindowsPowerShell\Modules;" + modul));
        Pruefe.Gleich(modul + "\\", EngineArgumente.ModulPfadFuer(@"C:\Windows\System32", @"c:\windows\SYSTEM32\WindowsPowerShell\v1.0\Modules"));
        Pruefe.Gleich(modul, EngineArgumente.ModulPfadFuer(@"C:\Windows\System32", modul + "\\"));

        var echt = EngineArgumente.ModulPfad();
        Pruefe.Wahr(echt.TrimEnd('\\').Equals(Path.Combine(Environment.SystemDirectory, "WindowsPowerShell", "v1.0", "Modules"), StringComparison.OrdinalIgnoreCase), echt);
        Pruefe.Falsch(echt.Contains(';', StringComparison.Ordinal));
    }

    [Test]
    public void ExpandierenWieWindows()
    {
        var u = new Dictionary<string, string?>(StringComparer.OrdinalIgnoreCase) { ["SystemRoot"] = @"C:\Windows", ["leer"] = "" };
        Pruefe.Gleich(@"C:\Windows\system32\WindowsPowerShell\v1.0\Modules\",
            EngineArgumente.Expandieren(@"%SystemRoot%\system32\WindowsPowerShell\v1.0\Modules\", u));
        Pruefe.Gleich(@"C:\Windows;C:\Windows", EngineArgumente.Expandieren("%SYSTEMROOT%;%systemroot%", u));
        Pruefe.Gleich(@"%unbekannt%\x", EngineArgumente.Expandieren(@"%unbekannt%\x", u));
        Pruefe.Gleich("100% sicher", EngineArgumente.Expandieren("100% sicher", u));
        Pruefe.Gleich("x", EngineArgumente.Expandieren("%leer%x", u));
        Pruefe.Gleich("%%", EngineArgumente.Expandieren("%%", u));

        var streng = new Dictionary<string, string?>(StringComparer.Ordinal) { ["SystemRoot"] = @"D:\Win" };
        Pruefe.Gleich(@"D:\Win\x", EngineArgumente.Expandieren(@"%SYSTEMROOT%\x", streng));
    }

    [Test]
    public void BekannteOrdnerMuessenAbsolutSein()
    {
        Pruefe.Gleich(@"C:\Users\Test\AppData\Local", AppPfade.Gesichert(@"C:\Users\Test\AppData\Local", "LocalApplicationData"));
        Pruefe.Gleich(@"\\server\freigabe\profil", AppPfade.Gesichert(@"\\server\freigabe\profil", "LocalApplicationData"));
        foreach (var schlecht in new string?[] { null, "", "  ", @"relativ\ordner", @"\ohne\laufwerk", "C:relativ" })
        {
            var ex = Pruefe.Wirft<InvalidOperationException>(() => AppPfade.Gesichert(schlecht, "LocalApplicationData"), schlecht ?? "null");
            Pruefe.Enthaelt("LocalApplicationData", ex.Message);
        }
        Pruefe.Wahr(Path.IsPathFullyQualified(AppPfade.BenutzerDatenOrdner));
        Pruefe.Wahr(Path.IsPathFullyQualified(AppPfade.AdminDatenOrdner));
    }

    [Test(Kategorie = "e2e")]
    public async Task PowerShellLaedtKeineModuleAusDemBenutzerordner()
    {
        using var ordner = new TestOrdner("PSModulePath");
        var skript = ordner.Datei("ModulPfad.ps1");
        File.WriteAllText(skript, string.Join("\r\n",
            "param([string]$Ausgabe, [string]$DatenOrdner, [string]$Modus)",
            "$o = New-Object System.IO.StreamWriter([Console]::OpenStandardOutput(), (New-Object System.Text.UTF8Encoding($false)))",
            "$o.AutoFlush = $true",
            "$o.WriteLine('@@AF@@' + (ConvertTo-Json -Compress -InputObject ([ordered]@{ typ = 'log'; stufe = 'info'; text = [string]$env:PSModulePath })))",
            "$o.WriteLine('@@AF@@{\"typ\":\"ende\",\"modus\":\"Status\"}')",
            "exit 0"), new System.Text.UTF8Encoding(encoderShouldEmitUTF8Identifier: true));

        var vorher = Environment.GetEnvironmentVariable("PSModulePath");
        EngineErgebnis ergebnis;
        var logs = new System.Collections.Concurrent.ConcurrentQueue<string>();
        try
        {
            Environment.SetEnvironmentVariable("PSModulePath", Path.Combine(ordner.Pfad, "boese"));
            ergebnis = await new EngineClient(new EngineKonfiguration(AppPfade.PowerShellPfad(), skript, ordner.Pfad))
                .AusfuehrenAsync(EngineAuftrag.Status(), e =>
                {
                    if (e is LogEreignis { Text: { } t })
                    {
                        logs.Enqueue(t);
                    }
                });
        }
        finally
        {
            Environment.SetEnvironmentVariable("PSModulePath", vorher);
        }

        Pruefe.Wahr(ergebnis.Erfolgreich, ergebnis.Beschreibung + " " + string.Join(" | ", ergebnis.FehlerAusgabe));
        var modulPfad = Pruefe.NichtNull(logs.SingleOrDefault());
        var eintraege = modulPfad.Split(';', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries);
        var dokumente = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.MyDocuments), "WindowsPowerShell", "Modules");
        var system = Path.Combine(Environment.SystemDirectory, "WindowsPowerShell", "v1.0", "Modules");
        Pruefe.Falsch(eintraege.Any(e => e.TrimEnd('\\').Equals(dokumente, StringComparison.OrdinalIgnoreCase)), "Dokumente-Ordner im PSModulePath: " + modulPfad);
        Pruefe.Falsch(modulPfad.Contains("boese", StringComparison.OrdinalIgnoreCase), modulPfad);
        Pruefe.Wahr(eintraege.Any(e => e.TrimEnd('\\').Equals(system, StringComparison.OrdinalIgnoreCase)), modulPfad);
        var programme = Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles);
        foreach (var e in eintraege)
        {
            Pruefe.Wahr(e.StartsWith(programme, StringComparison.OrdinalIgnoreCase) || e.StartsWith(Environment.SystemDirectory, StringComparison.OrdinalIgnoreCase),
                "Unerwarteter Moduleintrag: " + e);
        }
        Console.WriteLine("          PSModulePath in der Engine: " + modulPfad);
    }

    [Test]
    public void DatenordnerNachRechtestufe()
    {
        var lokal = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "ONIDEV", "Shield");
        var gemeinsam = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.CommonApplicationData), "ONIDEV", "Shield");

        var benutzer = AppPfade.Standard(istAdmin: false);
        Pruefe.Gleich(lokal, benutzer.DatenOrdner);
        Pruefe.Gleich(Path.Combine(lokal, "Logs"), benutzer.LogsOrdner);

        var admin = AppPfade.Standard(istAdmin: true);
        Pruefe.Gleich(gemeinsam, admin.DatenOrdner);
        Pruefe.Gleich(Path.Combine(gemeinsam, "Berichte"), admin.BerichteOrdner);
        Pruefe.Gleich(Path.Combine(lokal, "Logs"), admin.LogsOrdner);
        Pruefe.Gleich(Path.Combine(lokal, "einstellungen.json"), admin.EinstellungenDatei);
    }

    [Test]
    public void AnlegenErzeugtNurGuiOrdner()
    {
        using var ordner = new TestOrdner("Pfade");
        var pfade = new AppPfade(Path.Combine(ordner.Pfad, "engine-daten"), Path.Combine(ordner.Pfad, "benutzer"));
        pfade.Anlegen();
        Pruefe.Wahr(Directory.Exists(pfade.LogsOrdner));
        Pruefe.Falsch(Directory.Exists(pfade.DatenOrdner), "Den Engine-Datenordner legt nur die Engine an (Admin-ACL).");
    }

    [Test]
    public void OptionaleFundFelder()
    {
        var e = EreignisParser.Parse("@@AF@@{\"Typ\":\"fund\",\"Fund\":{\"Id\":\"PERS-0123456789abcdef\",\"Schwere\":\"Info\",\"Titel\":\"OneDrive\"," +
                                     "\"Name\":\"OneDrive\",\"SchwereRang\":3,\"Punkte\":12.5,\"Whitelist\":\"Microsoft-signiert\",\"Daten\":{\"intern\":[1,2]}}}");
        var f = Pruefe.NichtNull(Pruefe.IstTyp<FundEreignis>(e).Fund);
        Pruefe.Gleich("PERS-0123456789abcdef", f.Id);
        Pruefe.Gleich("OneDrive", f.Name);
        Pruefe.Gleich(3, f.SchwereRang);
        Pruefe.Gleich(12.5, f.Punkte);
        Pruefe.Wahr(f.IstBekannt);

        var ohne = Pruefe.NichtNull(Pruefe.IstTyp<FundEreignis>(EreignisParser.Parse(
            "@@AF@@{\"typ\":\"fund\",\"fund\":{\"id\":\"X\",\"whitelist\":null}}")).Fund);
        Pruefe.Falsch(ohne.IstBekannt);
        Pruefe.Null(ohne.SchwereRang);
    }

    [Test]
    public void EngineManifestErkenntAenderungen()
    {
        using var ordner = new TestOrdner("Manifest");
        var engine = Path.Combine(ordner.Pfad, "engine");
        Directory.CreateDirectory(Path.Combine(engine, "lib"));
        File.WriteAllText(Path.Combine(engine, "Waechter.ps1"), "Write-Output test");
        File.WriteAllText(Path.Combine(engine, "lib", "Hilfe.ps1"), "Write-Output hilfe");
        var text = $"{EngineManifest.HashBerechnen(Path.Combine(engine, "Waechter.ps1"))}  engine\\Waechter.ps1\r\n" +
                   $"{EngineManifest.HashBerechnen(Path.Combine(engine, "lib", "Hilfe.ps1")).ToUpperInvariant()}  engine/lib/Hilfe.ps1\n";
        var manifest = EngineManifest.Parse(text);
        Pruefe.Gleich(2, manifest.Eintraege.Count);
        Pruefe.Null(manifest.Pruefen(engine), "Unveraenderte Engine ist gueltig.");

        File.WriteAllText(Path.Combine(engine, "lib", "Zusatz.ps1"), "Write-Output zusatz");
        Pruefe.Enthaelt("unbekannte Datei: lib\\Zusatz.ps1", manifest.Pruefen(engine) ?? "");
        File.Delete(Path.Combine(engine, "lib", "Zusatz.ps1"));

        File.AppendAllText(Path.Combine(engine, "Waechter.ps1"), "\nWrite-Output anders");
        Pruefe.Enthaelt("verändert: Waechter.ps1", manifest.Pruefen(engine) ?? "");

        File.Delete(Path.Combine(engine, "lib", "Hilfe.ps1"));
        Pruefe.Enthaelt("fehlt: lib\\Hilfe.ps1", manifest.Pruefen(engine) ?? "");

        Pruefe.NichtNull(EngineManifest.Parse("").Pruefen(engine), "Ohne Manifest keine Freigabe.");
        Pruefe.Wahr(EngineManifest.AusRessource(typeof(SicherheitTests).Assembly).IstLeer);
    }

    [Test]
    public void SchwereRangVerfeinertDieSortierung()
    {
        var a = new Fund { Id = "a", SchwereText = "Hoch", Titel = "A", SchwereRang = 1 };
        var b = new Fund { Id = "b", SchwereText = "Hoch", Titel = "B", SchwereRang = 7 };
        var c = new Fund { Id = "c", SchwereText = "Kritisch", Titel = "C", SchwereRang = 0 };
        var d = new Fund { Id = "d", SchwereText = "Hoch", Titel = "D" };
        var sortiert = FundVergleicher.Sortiert([a, b, c, d]);
        Pruefe.Folge(["c", "b", "a", "d"], sortiert.Select(f => f.Id));
    }
}
