using System.ComponentModel;
using Onidev.Shield.Core.Infrastruktur;
using Onidev.Shield.Core.Tests.MiniTest;

namespace Onidev.Shield.Core.Tests;

public sealed class AussenStartTests
{
    private const string Explorer = @"C:\Windows\explorer.exe";

    private sealed class ScheinStarter : IAussenStarter
    {
        public List<string> Aufrufe { get; } = [];

        public bool ShellKlappt { get; init; } = true;

        public string? ShellFehler { get; init; }

        public Exception? DirektFehler { get; init; }

        public void ShellOeffnen(string ziel)
        {
            Aufrufe.Add("direkt:" + ziel);
            if (DirektFehler is not null)
            {
                throw DirektFehler;
            }
        }

        public void ProgrammStarten(string programm, IReadOnlyList<string> argumente)
        {
            Aufrufe.Add($"programm:{programm}|{string.Join('|', argumente)}");
            if (DirektFehler is not null)
            {
                throw DirektFehler;
            }
        }

        public bool UeberDesktopShell(string ziel, string? argumente, out string? fehler)
        {
            Aufrufe.Add($"shell:{ziel}|{argumente}");
            fehler = ShellKlappt ? null : ShellFehler;
            return ShellKlappt;
        }
    }

    private static readonly string[] Ziele =
    [
        @"C:\ProgramData\ONIDEV\Shield\Berichte\Bericht.html",
        "https://github.com/iamtherealcat",
        "mailto:iamtherealcat@web.de",
        "windowsdefender://threatsettings",
        @"C:\ProgramData\ONIDEV\Shield",
    ];

    [Test]
    public void AlsAdminNurUeberDieDesktopShell()
    {
        foreach (var ziel in Ziele)
        {
            var starter = new ScheinStarter();
            var e = new AussenStart(starter, istAdmin: true).Oeffnen(ziel);
            Pruefe.Wahr(e.Geoeffnet, ziel);
            Pruefe.Gleich(AussenWeg.DesktopShell, e.Weg);
            Pruefe.Folge(["shell:" + ziel + "|"], starter.Aufrufe, "Als Admin nie ShellExecute im eigenen Prozess.");
        }

        var explorer = new ScheinStarter();
        var zeigen = new AussenStart(explorer, istAdmin: true).ImExplorerZeigen(Explorer, @"C:\Users\Test User\Bericht.html");
        Pruefe.Wahr(zeigen.Geoeffnet);
        Pruefe.Folge([@"shell:C:\Windows\explorer.exe|/select,""C:\Users\Test User\Bericht.html"""], explorer.Aufrufe);
    }

    [Test]
    public void AlsAdminOhneShellWirdNichtsGestartet()
    {
        var starter = new ScheinStarter { ShellKlappt = false, ShellFehler = "Der Windows-Desktop (Explorer) wurde nicht gefunden." };
        var aussen = new AussenStart(starter, istAdmin: true);
        var e = aussen.Oeffnen("https://github.com/iamtherealcat");
        Pruefe.Falsch(e.Geoeffnet);
        Pruefe.Gleich(AussenWeg.DesktopShell, e.Weg);
        Pruefe.Gleich("Der Windows-Desktop (Explorer) wurde nicht gefunden.", e.Fehler);

        var zeigen = aussen.ImExplorerZeigen(Explorer, @"C:\x\Bericht.html");
        Pruefe.Falsch(zeigen.Geoeffnet);
        Pruefe.Falsch(starter.Aufrufe.Any(a => a.StartsWith("direkt:", StringComparison.Ordinal) || a.StartsWith("programm:", StringComparison.Ordinal)),
            string.Join(", ", starter.Aufrufe));
        Pruefe.Gleich(2, starter.Aufrufe.Count);

        var stumm = new AussenStart(new ScheinStarter { ShellKlappt = false }, istAdmin: true).Oeffnen("https://github.com/iamtherealcat");
        Pruefe.Gleich(AussenStart.ShellAbgelehntText, stumm.Fehler);
    }

    [Test]
    public void OhneAdminDirektImEigenenProzess()
    {
        var starter = new ScheinStarter();
        var aussen = new AussenStart(starter, istAdmin: false);
        Pruefe.Wahr(aussen.Oeffnen("https://github.com/iamtherealcat").Geoeffnet);
        Pruefe.Wahr(aussen.ImExplorerZeigen(Explorer, @"C:\x y\Bericht.html").Geoeffnet);
        Pruefe.Folge(["direkt:https://github.com/iamtherealcat", @"programm:C:\Windows\explorer.exe|/select,C:\x y\Bericht.html"], starter.Aufrufe);

        var kaputt = new AussenStart(new ScheinStarter { DirektFehler = new Win32Exception(2, "Datei nicht gefunden") }, istAdmin: false);
        var e = kaputt.Oeffnen(@"C:\x\Bericht.html");
        Pruefe.Falsch(e.Geoeffnet);
        Pruefe.Gleich(AussenWeg.Direkt, e.Weg);
        Pruefe.Enthaelt("Datei nicht gefunden", e.Fehler);
    }

    [Test]
    public void NurErlaubteZiele()
    {
        foreach (var ok in new[] { "https://github.com/iamtherealcat", "mailto:iamtherealcat@web.de", "windowsdefender://threatsettings" })
        {
            Pruefe.Null(AussenStart.AdresseAblehnen(ok, out var uri), ok);
            Pruefe.NichtNull(uri, ok);
        }
        foreach (var nein in new[]
                 {
                     "http://example.invalid/", "file:///C:/Windows/System32/cmd.exe", "ms-settings:windowsupdate", "search-ms:query=x",
                     "shell:startup", "relativ/pfad", "", "   ",
                 })
        {
            Pruefe.NichtNull(AussenStart.AdresseAblehnen(nein, out var uri), "abgelehnt: " + nein);
            Pruefe.Null(uri, nein);
        }

        foreach (var ok in new[] { @"C:\B\bericht.html", @"C:\B\bericht.HTM", @"C:\B\bericht.json", @"C:\L\gui.log", @"C:\L\x.txt" })
        {
            Pruefe.Null(AussenStart.DateiAblehnen(ok), ok);
        }
        foreach (var nein in new[] { @"C:\x\setup.exe", @"C:\x\a.ps1", @"C:\x\a.lnk", @"C:\x\a.html.exe", @"C:\x\a.cmd", @"C:\x\ohne" })
        {
            Pruefe.Enthaelt("Dateiart", AussenStart.DateiAblehnen(nein), nein);
        }
        Pruefe.Enthaelt("Netzwerk", AussenStart.DateiAblehnen(@"\\server\freigabe\bericht.html"));
        Pruefe.Enthaelt("Netzwerk", AussenStart.OrtAblehnen(@"\\server\freigabe"));
        Pruefe.Null(AussenStart.OrtAblehnen(@"C:\ProgramData\ONIDEV\Shield"));
    }
}
