using Onidev.Shield.Core.Engine;
using Onidev.Shield.Core.Infrastruktur;

namespace Onidev.Shield.Core.Tests;

internal sealed class TestOrdner : IDisposable
{
    public TestOrdner(string name)
    {
        Pfad = Path.Combine(Path.GetTempPath(), "OnidevShield-Tests", $"{name}-{Guid.NewGuid().ToString("N")[..8]}");
        Directory.CreateDirectory(Pfad);
    }

    public string Pfad { get; }

    public string Datei(string name) => Path.Combine(Pfad, name);

    public void Dispose()
    {
        for (var versuch = 0; versuch < 5; versuch++)
        {
            try
            {
                if (Directory.Exists(Pfad))
                {
                    Directory.Delete(Pfad, recursive: true);
                }
                return;
            }
            catch (IOException)
            {
                Thread.Sleep(100);
            }
            catch (UnauthorizedAccessException)
            {
                Thread.Sleep(100);
            }
        }
    }
}

internal static class TestLinks
{
    public static bool JunctionAnlegen(string link, string ziel) => Mklink("/J", link, ziel) && Directory.Exists(link);

    public static bool HardlinkAnlegen(string link, string ziel) => Mklink("/H", link, ziel) && File.Exists(link);

    public static bool DateiSymlinkAnlegen(string link, string ziel)
    {
        try
        {
            File.CreateSymbolicLink(link, ziel);
            return true;
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
            return false;
        }
    }

    public static void LinkEntfernen(string link)
    {
        try
        {
            if (Directory.Exists(link))
            {
                Directory.Delete(link);
            }
            else if (File.Exists(link) || new FileInfo(link).LinkTarget is not null)
            {
                File.Delete(link);
            }
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
        }
    }

    private static bool Mklink(string art, string link, string ziel)
    {
        var psi = new System.Diagnostics.ProcessStartInfo(Path.Combine(Environment.SystemDirectory, "cmd.exe"))
        {
            UseShellExecute = false,
            CreateNoWindow = true,
            RedirectStandardOutput = true,
            RedirectStandardError = true,
        };
        psi.ArgumentList.Add("/d");
        psi.ArgumentList.Add("/c");
        psi.ArgumentList.Add("mklink");
        psi.ArgumentList.Add(art);
        psi.ArgumentList.Add(link);
        psi.ArgumentList.Add(ziel);
        using var p = System.Diagnostics.Process.Start(psi);
        if (p is null)
        {
            return false;
        }
        p.StandardOutput.ReadToEnd();
        p.StandardError.ReadToEnd();
        p.WaitForExit(10_000);
        return p.ExitCode == 0;
    }
}

internal static class MockEngine
{
    public static string Pfad =>
        EngineLocator.MockSuchen(AppContext.BaseDirectory, maxEbenen: 10)
        ?? throw new InvalidOperationException("tools\\MockEngine.ps1 wurde nicht gefunden.");

    public static EngineKonfiguration Konfiguration(string datenOrdner, double tempo = 0, string? stress = null)
    {
        var umgebung = new Dictionary<string, string>
        {
            ["AF_MOCK_TEMPO"] = tempo.ToString(System.Globalization.CultureInfo.InvariantCulture),
        };
        if (stress is not null)
        {
            umgebung["AF_MOCK_STRESS"] = stress;
        }
        return new EngineKonfiguration(AppPfade.PowerShellPfad(), Pfad, datenOrdner) { Umgebung = umgebung };
    }
}
