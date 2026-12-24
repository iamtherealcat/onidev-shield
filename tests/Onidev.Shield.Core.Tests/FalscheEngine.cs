using System.Diagnostics;
using System.Globalization;
using System.Text;
using System.Text.Json;
using Onidev.Shield.Core.Engine;
using Onidev.Shield.Core.Tests.MiniTest;

namespace Onidev.Shield.Core.Tests;

internal static class FalscheEngine
{
    public const string RollenVariable = "AF_TEST_ROLLE";

    private const string StartZeile =
        "@@AF@@{\"typ\":\"start\",\"version\":\"test-fake\",\"modus\":\"Status\",\"istAdmin\":false,\"zeit\":\"2026-12-06T00:00:00\",\"module\":[]}";

    public static (string Host, IReadOnlyList<string> VorArgumente) Start
    {
        get
        {
            var dll = typeof(FalscheEngine).Assembly.Location;
            if (string.IsNullOrEmpty(dll) || !File.Exists(dll))
            {
                throw new TestUebersprungen("Test-DLL nicht gefunden: " + dll);
            }
            return (DotnetHost(), ["exec", dll]);
        }
    }

    private static string DotnetHost()
    {
        if (Environment.ProcessPath is { } eigener && string.Equals(Path.GetFileName(eigener), "dotnet.exe", StringComparison.OrdinalIgnoreCase))
        {
            return eigener;
        }
        var laufzeit = Path.GetDirectoryName(typeof(object).Assembly.Location) ?? string.Empty;
        var host = Path.GetFullPath(Path.Combine(laufzeit, "..", "..", "..", "dotnet.exe"));
        return File.Exists(host) ? host : throw new TestUebersprungen("dotnet.exe (Host) nicht gefunden: " + host);
    }

    public static EngineKonfiguration Konfiguration(string rolle, string datenOrdner, IReadOnlyDictionary<string, string>? zusatz = null)
    {
        var umgebung = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase) { [RollenVariable] = rolle };
        if (zusatz is not null)
        {
            foreach (var (k, v) in zusatz)
            {
                umgebung[k] = v;
            }
        }
        var (host, vor) = Start;
        return new EngineKonfiguration(host, Path.Combine(datenOrdner, "schein-engine.ps1"), datenOrdner)
        {
            Umgebung = umgebung,
            VorArgumente = vor,
        };
    }

    public static int Ausfuehren(string rolle)
    {
        using var aus = Console.OpenStandardOutput();
        using var err = Console.OpenStandardError();
        try
        {
            return Rolle(rolle, aus, err);
        }
        catch (IOException)
        {
            return 3;
        }
    }

    private static int Rolle(string rolle, Stream aus, Stream err)
    {
        switch (rolle)
        {
            case "enkel-schlaeft":
                Thread.Sleep((int)Zahl("AF_TEST_ENKEL_MS", 60_000));
                return 0;

            case "enkel-schreibt":
                Thread.Sleep((int)Zahl("AF_TEST_ENKEL_MS", 800));
                for (var i = 0; i < 300; i++)
                {
                    Zeile(aus, Log("spaet " + i.ToString(CultureInfo.InvariantCulture)));
                    Thread.Sleep(100);
                }
                return 0;

            case "parameterfehler":
                Zeile(aus, Log("fehler", "Keiner der angegebenen Projektpfade ist verwendbar: Projektpfad nicht gefunden und uebersprungen: C:\\\\fehlt"));
                Zeile(err, "FEHLER: Keiner der angegebenen Projektpfade ist verwendbar: Projektpfad nicht gefunden und uebersprungen: C:\\fehlt");
                return 2;

            case "scan-modul-fehler":
            case "scan-modul-fehler-ohne-fund":
            case "scan-sauber":
                {
                    var fehler = rolle != "scan-sauber";
                    var mitFund = rolle == "scan-modul-fehler";
                    Zeile(aus, ScanStart("\"Persistenz\",\"System\""));
                    if (fehler)
                    {
                        Zeile(aus, Log("fehler", "Moduldatei nicht geladen: C:\\\\Engine\\\\modules\\\\System.ps1 - Datei fehlt."));
                        if (mitFund)
                        {
                            Zeile(aus, LadeFund("System"));
                        }
                        Zeile(aus, Log("fehler", "Moduldatei nicht geladen: C:\\\\Engine\\\\modules\\\\System.ps1 - Datei fehlt."));
                    }
                    Zeile(aus, Modul("Persistenz", "laeuft", null));
                    Zeile(aus, Modul("Persistenz", "fertig", null));
                    Zeile(aus, ModulZusammenfassung("Persistenz", fehler: false));
                    if (fehler)
                    {
                        Zeile(aus, Modul("System", "fehler", LadeText("System")));
                        Zeile(aus, ModulZusammenfassung("System", fehler: true));
                        Zeile(aus, Log("warnung", AbschlussNichtGeladen + "System"));
                    }
                    else
                    {
                        Zeile(aus, Modul("System", "laeuft", null));
                        Zeile(aus, Modul("System", "fertig", null));
                        Zeile(aus, ModulZusammenfassung("System", fehler: false));
                    }
                    var funde = mitFund ? "1" : "0";
                    Zeile(aus, ScanEnde(funde));
                    return 0;
                }

            case "scan-modul-abgebrochen":
                {
                    Zeile(aus, ScanStart("\"Persistenz\",\"System\""));
                    Zeile(aus, Modul("Persistenz", "laeuft", null));
                    Zeile(aus, Log("fehler", "Modul Persistenz abgebrochen: Testfehler (Persistenz.ps1, Zeile 1)"));
                    Zeile(aus, Modul("Persistenz", "fehler", "Testfehler (Persistenz.ps1, Zeile 1)"));
                    Zeile(aus, ModulZusammenfassung("Persistenz", fehler: true));
                    Zeile(aus, Modul("System", "laeuft", null));
                    Zeile(aus, Modul("System", "fertig", null));
                    Zeile(aus, ModulZusammenfassung("System", fehler: false));
                    Zeile(aus, Log("warnung", AbschlussAbgebrochen + "Persistenz"));
                    Zeile(aus, ScanEnde("0"));
                    return 0;
                }

            case "admin-ersatzordner":
                {
                    var admin = Environment.GetEnvironmentVariable("AF_TEST_ADMIN") is "false" ? "false" : "true";
                    Zeile(aus, "@@AF@@{\"typ\":\"start\",\"version\":\"test-fake\",\"modus\":\"Status\",\"istAdmin\":" + admin
                               + ",\"zeit\":\"2026-12-06T00:00:00\",\"module\":[]}");
                    Zeile(aus, "@@AF@@{\"typ\":\"log\",\"stufe\":\"warnung\",\"text\":"
                               + JsonSerializer.Serialize(Environment.GetEnvironmentVariable("AF_TEST_TEXT") ?? string.Empty) + "}");
                    Zeile(aus, Ende(5));
                    return 0;
                }

            case "scan-kein-modul":
                {
                    string[] module = ["Persistenz", "System", "Projekte"];
                    Zeile(aus, ScanStart("\"Persistenz\",\"System\",\"Projekte\""));
                    foreach (var m in module)
                    {
                        Zeile(aus, LadeFund(m));
                        Zeile(aus, Log("fehler", "Moduldatei nicht geladen: C:\\\\Engine\\\\modules\\\\" + m + ".ps1 - Datei fehlt."));
                    }
                    foreach (var m in module)
                    {
                        Zeile(aus, Modul(m, "fehler", LadeText(m)));
                    }
                    const string Abbruch = "Kein Modul dieses Scans konnte geladen werden (Persistenz, System, Projekte). Dein PC wurde nicht geprueft. "
                                           + "Installier die Scanner-Dateien bzw. die App neu und starte den Scan erneut.";
                    Zeile(err, "FEHLER: " + Abbruch);
                    Zeile(aus, Log("fehler", Abbruch));
                    return 1;
                }
        }

        Zeile(aus, StartZeile);
        switch (rolle)
        {
            case "riesenzeile":
                Ascii(aus, "@@AF@@{\"typ\":\"log\",\"stufe\":\"info\",\"text\":\"");
                Fuellen(aus, Zahl("AF_TEST_MB", 64) << 20);
                Ascii(aus, "\"}\r\n");
                Zeile(aus, Log("nach der riesenzeile"));
                Zeile(aus, Ende(1));
                return 0;

            case "riesenzeile-ohne-umbruch":
                Fuellen(aus, Zahl("AF_TEST_MB", 64) << 20);
                return 0;

            case "cr":
                Ascii(aus, Log("cr1") + "\r" + Log("cr2") + "\r\n\r\n" + "frei\r" + Ende(1) + "\r");
                aus.Flush();
                return 0;

            case "stderr-flut":
                {
                    var n = Zahl("AF_TEST_N", 20_000);
                    var sb = new StringBuilder();
                    for (long i = 0; i < n; i++)
                    {
                        sb.Append("Fehlerzeile ").Append(i).Append("\r\n");
                        if (sb.Length > 1 << 16)
                        {
                            Ascii(err, sb.ToString());
                            sb.Clear();
                        }
                    }
                    Ascii(err, sb.ToString());
                    Fuellen(err, 2L << 20);
                    Ascii(err, "\r\nletzte Fehlerzeile\r\n");
                    err.Flush();
                    Zeile(aus, Log("stdout laeuft weiter"));
                    Zeile(aus, Ende(1));
                    return 0;
                }

            case "haengt":
                Thread.Sleep(120_000);
                return 0;

            case "still-dann-weiter":
                Thread.Sleep((int)Zahl("AF_TEST_PAUSE_MS", 1500));
                Zeile(aus, Log("wieder da"));
                Thread.Sleep((int)Zahl("AF_TEST_DANACH_MS", 0));
                Zeile(aus, Ende(1));
                return 0;

            case "viele-zeilen":
                {
                    var n = Zahl("AF_TEST_N", 300);
                    var sb = new StringBuilder();
                    for (long i = 0; i < n; i++)
                    {
                        sb.Append(Log("Zeile " + i.ToString(CultureInfo.InvariantCulture))).Append("\r\n");
                    }
                    Ascii(aus, sb.ToString());
                    Zeile(aus, Ende(1));
                    return 0;
                }

            case "enkel-haelt-pipe":
                {
                    var id = EnkelStarten(Environment.GetEnvironmentVariable("AF_TEST_ENKEL_ROLLE") ?? "enkel-schlaeft");
                    Zeile(aus, Log("enkel=" + id.ToString(CultureInfo.InvariantCulture)));
                    Zeile(aus, Ende(1));
                    return 0;
                }

            case "kill-baum":
                {
                    var id = EnkelStarten("enkel-schlaeft");
                    Zeile(aus, Log("enkel=" + id.ToString(CultureInfo.InvariantCulture)));
                    Thread.Sleep(120_000);
                    return 0;
                }

            case "vorlauf":
                Zeile(aus, Log("warnung", "Projektpfad uebersprungen: C:\\\\a - Netzwerkpfad, nicht geprueft"));
                Zeile(aus, "freier Text im Vorlauf");
                Zeile(aus, Log("warnung", "Projektpfad uebersprungen: C:\\\\a - Netzwerkpfad, nicht geprueft"));
                Zeile(aus, Log("fehler", "Moduldatei nicht geladen: X.ps1"));
                Zeile(aus, Log("info", "Info im Vorlauf"));
                Zeile(aus, Log("warnung", "Ordner C:\\\\x\\u202Eyz uebersprungen"));
                Zeile(aus, "@@AF@@{\"typ\":\"neuerTyp\"}");
                Zeile(aus, Log("warnung", "nach dem unbekannten Ereignis"));
                Zeile(aus, "@@AF@@{\"typ\":\"modul\",\"name\":\"Projekte\",\"status\":\"laeuft\"}");
                Zeile(aus, Log("warnung", "spaeter im Lauf"));
                Zeile(aus, Ende(1));
                Zeile(aus, Log("warnung", "nach ende"));
                return 0;

            case "vorlauf-flut":
                for (var i = 0; i < Zahl("AF_TEST_N", 150); i++)
                {
                    Zeile(aus, Log("warnung", "Wurzel " + i.ToString(CultureInfo.InvariantCulture) + " uebersprungen"));
                }
                Zeile(aus, Ende(1));
                return 0;

            case "ende-dann-weiter":
                Zeile(aus, Ende(1));
                Zeile(aus, "@@AF@@{\"typ\":\"fund\",\"fund\":{\"id\":\"ENG-0000dead\",\"titel\":\"Fund NACH ende\",\"schwere\":\"Hoch\"}}");
                Zeile(aus, "@@AF@@{\"typ\":\"status\",\"istAdmin\":false,\"quarantaeneAnzahl\":1}");
                Zeile(aus, Ende(2));
                Zeile(aus, Log("log nach ende"));
                Zeile(aus, "freier Text nach ende");
                return 0;

            default:
                Zeile(err, "unbekannte Rolle: " + rolle);
                return 2;
        }
    }

    public static string Log(string text) => Log("info", text);

    public const string AbschlussNichtGeladen = "Scan unvollstaendig: nicht geladen: ";

    public const string AbschlussAbgebrochen = "Scan unvollstaendig: abgebrochen: ";

    public static string ModulZusammenfassung(string name, bool fehler) =>
        Log(fehler ? "warnung" : "info", "Modul " + name + ": 0 Fund(e) in 0 s");

    private static string ScanEnde(string funde) =>
        "@@AF@@{\"typ\":\"ende\",\"modus\":\"Scan\",\"anzahlFunde\":" + funde + ",\"zaehlung\":{\"Kritisch\":0,\"Hoch\":0,\"Mittel\":"
        + funde + ",\"Niedrig\":0,\"Info\":0},\"berichtHtml\":null,\"berichtJson\":null,\"dauerMs\":7}";

    public static string Modul(string name, string status, string? fehler) =>
        "@@AF@@{\"typ\":\"modul\",\"name\":\"" + name + "\",\"status\":\"" + status + "\",\"dauerMs\":"
        + (status == "laeuft" ? "null" : status == "fehler" ? "0" : "3") + ",\"anzahl\":" + (status == "laeuft" ? "null" : "0") + ",\"fehler\":"
        + (fehler is null ? "null" : "\"" + fehler + "\"") + "}";

    private static string ScanStart(string module) =>
        "@@AF@@{\"typ\":\"start\",\"version\":\"test-fake\",\"modus\":\"Scan\",\"istAdmin\":false,\"zeit\":\"2026-12-06T00:00:00\",\"module\":["
        + module + "]}";

    private static string LadeText(string modul) => "Moduldatei nicht geladen: modules\\\\" + modul + ".ps1 - Datei fehlt.";

    private static string LadeFund(string modul) =>
        "@@AF@@{\"typ\":\"fund\",\"fund\":{\"Id\":\"ENG-" + Convert.ToHexStringLower(Encoding.ASCII.GetBytes(modul.PadRight(8, '0')[..8]))
        + "\",\"Modul\":\"Engine\",\"Kategorie\":\"Engine-Fehler\",\"schwere\":\"Mittel\",\"Titel\":\"Moduldatei konnte nicht geladen werden: "
        + modul + ".ps1\",\"Ort\":\"C:\\\\Engine\\\\modules\\\\" + modul + ".ps1\",\"Wert\":\"Datei fehlt.\"}}";

    public static string Log(string stufe, string text) =>
        "@@AF@@{\"typ\":\"log\",\"stufe\":\"" + stufe + "\",\"text\":\"" + text + "\"}";

    private static string Ende(int dauerMs) =>
        "@@AF@@{\"typ\":\"ende\",\"modus\":\"Status\",\"anzahlFunde\":null,\"zaehlung\":null,\"berichtHtml\":null,\"berichtJson\":null,\"dauerMs\":"
        + dauerMs.ToString(CultureInfo.InvariantCulture) + "}";

    private static int EnkelStarten(string rolle)
    {
        var (host, vor) = Start;
        var psi = new ProcessStartInfo(host)
        {
            UseShellExecute = false,
            CreateNoWindow = true,
            RedirectStandardInput = true,
        };
        foreach (var a in vor)
        {
            psi.ArgumentList.Add(a);
        }
        psi.Environment[RollenVariable] = rolle;
        using var p = Process.Start(psi)!;
        return p.Id;
    }

    private static long Zahl(string name, long standard) =>
        long.TryParse(Environment.GetEnvironmentVariable(name), NumberStyles.Integer, CultureInfo.InvariantCulture, out var n) ? n : standard;

    private static void Ascii(Stream s, string text)
    {
        var b = Encoding.UTF8.GetBytes(text);
        s.Write(b, 0, b.Length);
    }

    private static void Zeile(Stream s, string text)
    {
        Ascii(s, text + "\r\n");
        s.Flush();
    }

    private static void Fuellen(Stream s, long anzahl)
    {
        var block = new byte[1 << 20];
        Array.Fill(block, (byte)'A');
        while (anzahl > 0)
        {
            var k = (int)Math.Min(anzahl, block.Length);
            s.Write(block, 0, k);
            anzahl -= k;
        }
        s.Flush();
    }
}

internal static class TestProzesse
{
    public static bool Lebt(int pid)
    {
        try
        {
            using var p = Process.GetProcessById(pid);
            return !p.HasExited;
        }
        catch (ArgumentException)
        {
            return false;
        }
        catch (InvalidOperationException)
        {
            return false;
        }
    }

    public static bool WartenBisBeendet(int pid, int ms = 3000)
    {
        var uhr = Stopwatch.StartNew();
        while (Lebt(pid))
        {
            if (uhr.ElapsedMilliseconds > ms)
            {
                return false;
            }
            Thread.Sleep(50);
        }
        return true;
    }

    public static void Beenden(int pid)
    {
        try
        {
            using var p = Process.GetProcessById(pid);
            p.Kill(entireProcessTree: true);
        }
        catch (Exception ex) when (ex is ArgumentException or InvalidOperationException or System.ComponentModel.Win32Exception)
        {
        }
    }

    public static int? EnkelId(IEnumerable<EngineEreignis> ereignisse)
    {
        foreach (var e in ereignisse)
        {
            if (e is LogEreignis { Text: { } t } && t.StartsWith("enkel=", StringComparison.Ordinal)
                && int.TryParse(t.AsSpan(6), NumberStyles.Integer, CultureInfo.InvariantCulture, out var id))
            {
                return id;
            }
        }
        return null;
    }
}
