using System.Collections.Concurrent;
using System.Diagnostics;
using System.Text;
using Onidev.Shield.Core.Infrastruktur;

namespace Onidev.Shield.App.Infrastruktur;

public sealed class BindungsFehlerListener : TraceListener
{
    private static int _anzahl;
    private static bool _registriert;
    private readonly GuiLog? _log;
    private readonly StringBuilder _zeile = new();

    private BindungsFehlerListener(GuiLog? log)
    {
        _log = log;
    }

    public static int Anzahl => Volatile.Read(ref _anzahl);

    public static ConcurrentQueue<string> Meldungen { get; } = new();

    public static void Registrieren(GuiLog? log)
    {
        if (_registriert)
        {
            return;
        }
        _registriert = true;
        PresentationTraceSources.Refresh();
        PresentationTraceSources.DataBindingSource.Listeners.Add(new BindungsFehlerListener(log));
        PresentationTraceSources.DataBindingSource.Switch.Level = SourceLevels.Warning;
    }

    public override void Write(string? message) => _zeile.Append(message);

    public override void WriteLine(string? message)
    {
        _zeile.Append(message);
        var text = _zeile.ToString();
        _zeile.Clear();
        Interlocked.Increment(ref _anzahl);
        if (Meldungen.Count < 200)
        {
            Meldungen.Enqueue(text);
        }
        _log?.Warnung("Binding-Fehler: " + text);
    }
}
