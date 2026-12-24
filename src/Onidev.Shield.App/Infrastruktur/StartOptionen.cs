using System.IO;
using Onidev.Shield.Core.Infrastruktur;

namespace Onidev.Shield.App.Infrastruktur;

public sealed class StartOptionen
{
    public static bool DemoVerfuegbar =>
#if DEBUG
        true;
#else
        false;
#endif

    public string? ScreenshotOrdner { get; init; }

    public string? DiagnoseOrdner { get; init; }

    public bool Mock { get; init; }

    public string? MockPfad { get; init; }

    public bool Echt { get; init; }

    public IReadOnlyList<string> Hinweise { get; init; } = [];

    public bool IstEntwicklungslauf => ScreenshotOrdner is not null || DiagnoseOrdner is not null;

    public static StartOptionen Lesen(IReadOnlyList<string> argumente) => Lesen(argumente, AdminInfo.IstAdmin());

    public static StartOptionen Lesen(IReadOnlyList<string> argumente, bool istAdmin)
    {
        ArgumentNullException.ThrowIfNull(argumente);
        string? screenshot = null;
        string? diagnose = null;
        string? mockPfad = null;
        var mock = false;
        var echt = false;
        var hinweise = new List<string>();
        for (var i = 0; i < argumente.Count; i++)
        {
            var a = argumente[i].Trim();
            if (a.Equals("--screenshot", StringComparison.OrdinalIgnoreCase))
            {
                screenshot = Wert(argumente, ref i) ?? Path.Combine(AppContext.BaseDirectory, "screenshots");
            }
            else if (a.Equals("--diagnose", StringComparison.OrdinalIgnoreCase))
            {
                diagnose = Wert(argumente, ref i) ?? Path.Combine(Path.GetTempPath(), "OnidevShield-Diagnose", "ergebnisse");
            }
            else if (a.Equals("--mock", StringComparison.OrdinalIgnoreCase))
            {
                mock = true;
                mockPfad = Wert(argumente, ref i);
            }
            else if (a.Equals("--echt", StringComparison.OrdinalIgnoreCase))
            {
                echt = true;
            }
        }

        var entwickler = mock || echt || screenshot is not null || diagnose is not null;
        if (!DemoVerfuegbar)
        {
            if (mock)
            {
                hinweise.Add("Der Schalter --mock wurde ignoriert: Release-Builds enthalten keine MockEngine.");
            }
            if (screenshot is not null)
            {
                hinweise.Add("Der Schalter --screenshot ist nur in Debug-Builds verfügbar.");
            }
            if (diagnose is not null)
            {
                hinweise.Add("Der Schalter --diagnose ist nur in Debug-Builds verfügbar.");
            }
            entwickler = false;
        }
        else if (entwickler && istAdmin)
        {
            hinweise.Add("Entwickler-Schalter (--mock, --screenshot, --diagnose) sind als Administrator gesperrt und wurden ignoriert.");
            entwickler = false;
        }

        if (!entwickler)
        {
            return new StartOptionen { Hinweise = hinweise };
        }
        if (screenshot is not null && !echt)
        {
            mock = true;
        }
        if (mock && echt)
        {
            hinweise.Add("--echt und --mock zusammen: es gilt --mock (Demo-Daten).");
            echt = false;
        }

        return new StartOptionen
        {
            ScreenshotOrdner = screenshot is null ? null : Path.GetFullPath(screenshot),
            DiagnoseOrdner = diagnose is null ? null : Path.GetFullPath(diagnose),
            Mock = mock,
            MockPfad = mockPfad is null ? null : Path.GetFullPath(mockPfad),
            Echt = echt && screenshot is not null,
            Hinweise = hinweise,
        };
    }

    private static string? Wert(IReadOnlyList<string> argumente, ref int i)
    {
        if (i + 1 < argumente.Count && !argumente[i + 1].StartsWith("--", StringComparison.Ordinal))
        {
            i++;
            return argumente[i].Trim().Trim('"');
        }
        return null;
    }
}
