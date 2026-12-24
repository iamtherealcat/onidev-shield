using System.Text;
using Onidev.Shield.Core.Engine;
using Onidev.Shield.Core.Infrastruktur;
using Onidev.Shield.Core.Tests.MiniTest;

namespace Onidev.Shield.Core.Tests;

public sealed class EngineManifestTests : IDisposable
{
    private readonly TestOrdner _ordner = new("Manifest");

    public void Dispose() => _ordner.Dispose();

    private string Engine => Path.Combine(_ordner.Pfad, "engine");

    private EngineManifest Anlegen(string? skriptInhalt = null)
    {
        Directory.CreateDirectory(Path.Combine(Engine, "lib"));
        File.WriteAllText(Path.Combine(Engine, "Waechter.ps1"), skriptInhalt ?? "Write-Output test", new UTF8Encoding(true));
        File.WriteAllText(Path.Combine(Engine, "lib", "Hilfe.ps1"), "Write-Output hilfe");
        var text = new StringBuilder();
        foreach (var datei in Directory.EnumerateFiles(Engine, "*", SearchOption.AllDirectories))
        {
            text.Append(EngineManifest.HashBerechnen(datei)).Append("  engine\\").Append(Path.GetRelativePath(Engine, datei)).Append('\n');
        }
        return EngineManifest.Parse(text.ToString());
    }

    private static bool Gesperrt(Action aktion)
    {
        try
        {
            aktion();
            return false;
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
            return true;
        }
    }

    [Test]
    public void PruefungSperrtDieDateienBisZurFreigabe()
    {
        var manifest = Anlegen();
        var skript = Path.Combine(Engine, "Waechter.ps1");
        var hilfe = Path.Combine(Engine, "lib", "Hilfe.ps1");
        using (var pruefung = manifest.PruefenUndSperren(Engine, skript))
        {
            Pruefe.Wahr(pruefung.StartErlaubt, pruefung.Fehler);
            Pruefe.Null(pruefung.Hinweis);
            Pruefe.Gleich(2, pruefung.AnzahlGesperrt);

            Pruefe.Gleich("Write-Output hilfe", File.ReadAllText(hilfe));
            Pruefe.Wahr(Gesperrt(() => File.AppendAllText(skript, "\nWrite-Output boese")), "Schreiben");
            Pruefe.Wahr(Gesperrt(() => File.Delete(hilfe)), "Löschen");
            Pruefe.Wahr(Gesperrt(() => File.Move(hilfe, hilfe + ".alt")), "Umbenennen");
            var neu = Path.Combine(_ordner.Pfad, "neu.ps1");
            File.WriteAllText(neu, "Write-Output boese");
            Pruefe.Wahr(Gesperrt(() => File.Copy(neu, skript, overwrite: true)), "Ersetzen");
            Pruefe.Wahr(Gesperrt(() => File.Replace(neu, skript, null)), "Ersetzen (Replace)");
            Pruefe.Enthaelt("Write-Output test", File.ReadAllText(skript));
            Pruefe.Wahr(Gesperrt(() => Directory.Move(Path.Combine(Engine, "lib"), Path.Combine(Engine, "lib2"))), "Ordner umbenennen");
            Pruefe.Wahr(Gesperrt(() => Directory.Move(Engine, Engine + "-alt")), "Engine-Ordner umbenennen");
        }

        File.AppendAllText(skript, "\nWrite-Output anders");
        File.Move(hilfe, hilfe + ".alt");
        File.Move(hilfe + ".alt", hilfe);
        using var danach = manifest.PruefenUndSperren(Engine, skript);
        Pruefe.Falsch(danach.StartErlaubt);
        Pruefe.Enthaelt("verändert: Waechter.ps1", danach.Fehler);
        Pruefe.Gleich(0, danach.AnzahlGesperrt, "Bei einem Fehler bleibt nichts gesperrt.");
        Pruefe.Wahr(!Gesperrt(() => File.AppendAllText(skript, "\n# x")));
    }

    [Test]
    public void NurDatenImEngineOrdnerSindEinHinweisOhneNeuinstallation()
    {
        var manifest = Anlegen();
        Directory.CreateDirectory(Path.Combine(Engine, "Berichte"));
        Directory.CreateDirectory(Path.Combine(Engine, "Quarantaene", "q-20261206-0001"));
        File.WriteAllText(Path.Combine(Engine, "Berichte", "Bericht_20261206_010000.json"), "{}");
        File.WriteAllText(Path.Combine(Engine, "Berichte", "Bericht_20261206_010000.html"), "<html></html>");
        File.WriteAllText(Path.Combine(Engine, "Quarantaene", "q-20261206-0001", "sicherung.json"), "{}");

        using var pruefung = manifest.PruefenUndSperren(Engine);
        Pruefe.Wahr(pruefung.StartErlaubt, pruefung.Fehler);
        Pruefe.Null(pruefung.Fehler);
        Pruefe.Gleich(3, pruefung.DatenDateien.Count);
        var hinweis = Pruefe.NichtNull(pruefung.Hinweis);
        Pruefe.Enthaelt("Berichte\\ (2 Dateien)", hinweis);
        Pruefe.Enthaelt("Quarantaene\\ (1 Datei)", hinweis);
        Pruefe.Enthaelt("startet normal", hinweis);
        Pruefe.Enthaelt("sichern", hinweis);
        Pruefe.Enthaelt("nicht nötig", hinweis);
        Pruefe.Falsch(hinweis.Contains("Bitte die Anwendung neu installieren", StringComparison.Ordinal), hinweis);
        Pruefe.Null(manifest.Pruefen(Engine), "Pruefen() (alte API) erlaubt den Start ebenfalls.");
    }

    [Test]
    public void DatenUndFremderCodeSperrenMitDatenwarnung()
    {
        var manifest = Anlegen();
        Directory.CreateDirectory(Path.Combine(Engine, "Quarantaene"));
        File.WriteAllText(Path.Combine(Engine, "Quarantaene", "q.json"), "{}");
        File.WriteAllText(Path.Combine(Engine, "lib", "Zusatz.ps1"), "Write-Output zusatz");
        File.WriteAllText(Path.Combine(Engine, "Berichte"), "x");

        using var pruefung = manifest.PruefenUndSperren(Engine);
        Pruefe.Falsch(pruefung.StartErlaubt);
        var fehler = Pruefe.NichtNull(pruefung.Fehler);
        Pruefe.Enthaelt("unbekannte Datei: lib\\Zusatz.ps1", fehler);
        Pruefe.Enthaelt("unbekannte Datei: Berichte", fehler);
        Pruefe.Enthaelt("Quarantaene\\ (1 Datei)", fehler);
        Pruefe.Enthaelt("vor einer Neuinstallation sichern", fehler);
        Pruefe.Enthaelt("neu installieren", fehler);
        Pruefe.Wahr(fehler.IndexOf("sichern", StringComparison.Ordinal) < fehler.IndexOf("neu installieren", StringComparison.Ordinal),
            "Die Datenwarnung steht vor dem Rat zur Neuinstallation.");
        Pruefe.Wahr(EngineManifest.IstDatenPfad(@"Berichte\x.json"));
        Pruefe.Wahr(EngineManifest.IstDatenPfad(@"quarantaene\a\b"));
        Pruefe.Falsch(EngineManifest.IstDatenPfad("Berichte"));
        Pruefe.Falsch(EngineManifest.IstDatenPfad(@"Berichte\"));
        Pruefe.Falsch(EngineManifest.IstDatenPfad(@"lib\Berichte\x"));
    }

    [Test]
    public void SkriptAusserhalbUndManifestPfadeAusserhalbWerdenAbgelehnt()
    {
        var manifest = Anlegen();
        using var aussen = manifest.PruefenUndSperren(Engine, Path.Combine(_ordner.Pfad, "Waechter.ps1"));
        Pruefe.Falsch(aussen.StartErlaubt);
        Pruefe.Enthaelt("nicht im geprüften Engine-Ordner", aussen.Fehler);

        File.WriteAllText(Path.Combine(_ordner.Pfad, "fremd.ps1"), "Write-Output fremd");
        var boese = EngineManifest.Parse(EngineManifest.HashBerechnen(Path.Combine(_ordner.Pfad, "fremd.ps1")) + "  engine\\..\\fremd.ps1\n"
            + string.Join("\n", manifest.Eintraege.Select(e => e.Value + "  engine\\" + e.Key)));
        using var pfad = boese.PruefenUndSperren(Engine);
        Pruefe.Falsch(pfad.StartErlaubt);
        Pruefe.Enthaelt("ungültiger Manifest-Eintrag", pfad.Fehler);

        using var fehlt = manifest.PruefenUndSperren(Path.Combine(_ordner.Pfad, "gibtsnicht"));
        Pruefe.Enthaelt("Engine-Ordner fehlt", fehlt.Fehler);
        using var leer = EngineManifest.Parse("").PruefenUndSperren(Engine);
        Pruefe.Enthaelt("kein Engine-Manifest", leer.Fehler);
    }

    [Test]
    public void VerknuepfungenImEngineOrdnerWerdenAbgelehnt()
    {
        var manifest = Anlegen();
        var ziel = Path.Combine(_ordner.Pfad, "ziel");
        Directory.CreateDirectory(ziel);
        File.WriteAllText(Path.Combine(ziel, "x.ps1"), "Write-Output x");
        var link = Path.Combine(Engine, "Berichte");
        if (!JunctionAnlegen(link, ziel))
        {
            throw new TestUebersprungen("Junction konnte nicht angelegt werden.");
        }
        try
        {
            using var pruefung = manifest.PruefenUndSperren(Engine);
            Pruefe.Falsch(pruefung.StartErlaubt);
            Pruefe.Enthaelt("Verknüpfung (nicht erlaubt): Berichte", pruefung.Fehler);
            Pruefe.Falsch((pruefung.Fehler ?? "").Contains("x.ps1", StringComparison.Ordinal), "Der Verknüpfung wird nicht gefolgt.");
        }
        finally
        {
            Directory.Delete(link);
        }

        var engineLink = Path.Combine(_ordner.Pfad, "engine-link");
        if (JunctionAnlegen(engineLink, Engine))
        {
            try
            {
                using var p = manifest.PruefenUndSperren(engineLink);
                Pruefe.Falsch(p.StartErlaubt);
                Pruefe.Enthaelt("Verknüpfung", p.Fehler);
            }
            finally
            {
                Directory.Delete(engineLink);
            }
        }
    }

    [Test(Kategorie = "e2e")]
    public async Task EngineLaeuftMitGesperrtenDateien()
    {
        var manifest = Anlegen(string.Join("\r\n",
            "param([string]$Ausgabe, [string]$DatenOrdner, [string]$Modus)",
            "$o = New-Object System.IO.StreamWriter([Console]::OpenStandardOutput(), (New-Object System.Text.UTF8Encoding($false)))",
            "$o.AutoFlush = $true",
            ". (Join-Path $PSScriptRoot 'lib\\Hilfe.ps1') | Out-Null",
            "$o.WriteLine('@@AF@@{\"typ\":\"start\",\"modus\":\"Status\",\"module\":[]}')",
            "Start-Sleep -Milliseconds 2500",
            "$o.WriteLine('@@AF@@{\"typ\":\"ende\",\"modus\":\"Status\"}')",
            "exit 0"));
        var skript = Path.Combine(Engine, "Waechter.ps1");
        var daten = Path.Combine(_ordner.Pfad, "daten");
        var konfiguration = new EngineKonfiguration(AppPfade.PowerShellPfad(), skript, daten) { Manifest = manifest, EngineOrdner = Engine };

        var gestartet = new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously);
        var lauf = new EngineClient(konfiguration).AusfuehrenAsync(EngineAuftrag.Status(), e =>
        {
            if (e is StartEreignis)
            {
                gestartet.TrySetResult();
            }
        });
        await gestartet.Task.WaitAsync(TimeSpan.FromSeconds(30));
        Pruefe.Wahr(Gesperrt(() => File.AppendAllText(skript, "\nWrite-Output boese")), "Skript während des Laufs beschreibbar.");
        Pruefe.Wahr(Gesperrt(() => File.Delete(Path.Combine(Engine, "lib", "Hilfe.ps1"))), "Modul während des Laufs löschbar.");
        Pruefe.Wahr(Gesperrt(() => Directory.Move(Engine, Engine + "-alt")), "Engine-Ordner während des Laufs umbenennbar.");
        var ergebnis = await lauf;
        Pruefe.Wahr(ergebnis.Erfolgreich, ergebnis.Beschreibung + " " + string.Join(" | ", ergebnis.FehlerAusgabe));
        Pruefe.Gleich(0, ergebnis.Hinweise.Count, string.Join(" | ", ergebnis.Hinweise));
        Pruefe.Wahr(!Gesperrt(() => File.AppendAllText(skript, "\n# danach")), "Nach dem Lauf ist die Sperre aufgehoben.");

        var gemeldet = 0;
        var abgelehnt = await new EngineClient(konfiguration).AusfuehrenAsync(EngineAuftrag.Status(), _ => gemeldet++);
        Pruefe.Enthaelt("verändert: Waechter.ps1", abgelehnt.StartFehler);
        Pruefe.Null(abgelehnt.ProzessId);
        Pruefe.Gleich(0, gemeldet);
    }

    [Test(Kategorie = "e2e")]
    public async Task DatenImEngineOrdnerErscheinenAlsHinweis()
    {
        var manifest = Anlegen(string.Join("\r\n",
            "param([string]$Ausgabe, [string]$DatenOrdner, [string]$Modus)",
            "[Console]::Out.WriteLine('@@AF@@{\"typ\":\"ende\",\"modus\":\"Status\"}')",
            "exit 0"));
        Directory.CreateDirectory(Path.Combine(Engine, "Berichte"));
        File.WriteAllText(Path.Combine(Engine, "Berichte", "Bericht_alt.json"), "{}");
        var konfiguration = new EngineKonfiguration(AppPfade.PowerShellPfad(), Path.Combine(Engine, "Waechter.ps1"), Path.Combine(_ordner.Pfad, "daten"))
        {
            Manifest = manifest,
        };
        var ergebnis = await new EngineClient(konfiguration).AusfuehrenAsync(EngineAuftrag.Status(), _ => { });
        Pruefe.Wahr(ergebnis.Erfolgreich, ergebnis.Beschreibung);
        Pruefe.Enthaelt("Berichte\\ (1 Datei)", ergebnis.Hinweise.SingleOrDefault());
    }

    private static bool JunctionAnlegen(string link, string ziel) => TestLinks.JunctionAnlegen(link, ziel);
}
