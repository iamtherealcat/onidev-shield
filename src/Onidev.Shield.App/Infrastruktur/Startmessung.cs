using System.Diagnostics;

namespace Onidev.Shield.App.Infrastruktur;

public static class Startmessung
{
    private static readonly TaskCompletionSource<double> ErsterFrameQuelle = new(TaskCreationOptions.RunContinuationsAsynchronously);

    public static double? ErsterFrameMs { get; private set; }

    public static double? BisOnStartupMs { get; private set; }

    public static Task<double> ErsterFrame => ErsterFrameQuelle.Task;

    public static void OnStartupErreicht() => BisOnStartupMs = SeitProzessstartMs();

    public static void ErsterFrameErreicht()
    {
        if (ErsterFrameMs is not null)
        {
            return;
        }
        var ms = SeitProzessstartMs();
        ErsterFrameMs = ms;
        ErsterFrameQuelle.TrySetResult(ms);
    }

    public static double SeitProzessstartMs()
    {
        try
        {
            using var p = Process.GetCurrentProcess();
            return (DateTime.Now - p.StartTime).TotalMilliseconds;
        }
        catch (Exception ex) when (ex is InvalidOperationException or NotSupportedException or System.ComponentModel.Win32Exception)
        {
            return double.NaN;
        }
    }
}
