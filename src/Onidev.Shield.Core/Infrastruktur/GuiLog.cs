using System.Globalization;
using System.Text;
using System.Threading.Channels;

namespace Onidev.Shield.Core.Infrastruktur;

public sealed class GuiLog : IAsyncDisposable
{
    private readonly Channel<string> _kanal = Channel.CreateUnbounded<string>(new UnboundedChannelOptions
    {
        SingleReader = true,
        SingleWriter = false,
    });

    private readonly Task _schreiber;
    private volatile string? _letzterFehler;

    public GuiLog(string ordner)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(ordner);
        Ordner = ordner;
        _schreiber = Task.Run(SchreibenAsync);
    }

    public string Ordner { get; }

    public string AktuelleDatei => Path.Combine(Ordner, $"gui-{DateTime.Now:yyyyMMdd}.log");

    public string? LetzterFehler => _letzterFehler;

    public void Info(string text) => Schreiben("INFO", text);

    public void Warnung(string text) => Schreiben("WARN", text);

    public void Fehler(string text, Exception? ausnahme = null) =>
        Schreiben("FEHLER", ausnahme is null ? text : text + Environment.NewLine + ausnahme);

    public void Schreiben(string stufe, string text)
    {
        var zeile = string.Create(CultureInfo.InvariantCulture, $"{DateTime.Now:yyyy-MM-dd HH:mm:ss.fff} [{stufe}] {text}");
        _kanal.Writer.TryWrite(zeile);
    }

    private async Task SchreibenAsync()
    {
        var puffer = new StringBuilder();
        var reader = _kanal.Reader;
        while (await reader.WaitToReadAsync().ConfigureAwait(false))
        {
            puffer.Clear();
            while (puffer.Length < 256 * 1024 && reader.TryRead(out var zeile))
            {
                puffer.AppendLine(zeile);
            }
            try
            {
                SichereDatei.Anhaengen(AktuelleDatei, Encoding.UTF8.GetBytes(puffer.ToString()), Encoding.UTF8.Preamble);
                _letzterFehler = null;
            }
            catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or ArgumentException)
            {
                _letzterFehler = ex.Message;
            }
        }
    }

    public async ValueTask DisposeAsync()
    {
        _kanal.Writer.TryComplete();
        try
        {
            await _schreiber.WaitAsync(TimeSpan.FromSeconds(2)).ConfigureAwait(false);
        }
        catch (TimeoutException)
        {
        }
    }
}
