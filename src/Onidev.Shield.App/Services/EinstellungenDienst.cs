using System.IO;
using System.Windows.Threading;
using Onidev.Shield.Core.Einstellungen;
using Onidev.Shield.Core.Infrastruktur;

namespace Onidev.Shield.App.Services;

public sealed class EinstellungenDienst
{
    private readonly EinstellungenSpeicher? _speicher;
    private readonly GuiLog _log;
    private readonly DispatcherTimer _speicherTakt;
    private bool _geaendert;

    public EinstellungenDienst(string? datei, GuiLog log, Dispatcher dispatcher)
    {
        _speicher = datei is null ? null : new EinstellungenSpeicher(datei);
        _log = log;
        _speicherTakt = new DispatcherTimer(DispatcherPriority.Background, dispatcher) { Interval = TimeSpan.FromMilliseconds(400) };
        _speicherTakt.Tick += async (_, _) =>
        {
            _speicherTakt.Stop();
            await SpeichernAsync();
        };
    }

    public AppEinstellungen Aktuell { get; private set; } = new AppEinstellungen().Normalisieren();

    public bool Fluechtig => _speicher is null;

    public string? Datei => _speicher?.Datei;

    public event EventHandler? Geladen;

    public event EventHandler? Geaendert;

    public event EventHandler<string>? SpeicherFehler;

    public async Task LadenAsync()
    {
        if (_speicher is not null)
        {
            var geladen = await _speicher.LadenAsync();
            Aktuell = geladen;
            if (_speicher.LadeHinweis is { } hinweis)
            {
                _log.Warnung(hinweis);
            }
        }
        Geladen?.Invoke(this, EventArgs.Empty);
        Geaendert?.Invoke(this, EventArgs.Empty);
    }

    public void Uebernehmen(AppEinstellungen einstellungen)
    {
        Aktuell = (einstellungen ?? throw new ArgumentNullException(nameof(einstellungen))).Normalisieren();
        Geladen?.Invoke(this, EventArgs.Empty);
        Geaendert?.Invoke(this, EventArgs.Empty);
    }

    public Task<AppEinstellungen> DateiLesenAsync() =>
        _speicher is null ? Task.FromResult(new AppEinstellungen().Normalisieren()) : _speicher.LadenAsync();

    public string? LadeHinweis => _speicher?.LadeHinweis;

    public void Aendern(Action<AppEinstellungen> aenderung)
    {
        ArgumentNullException.ThrowIfNull(aenderung);
        aenderung(Aktuell);
        Aktuell.Normalisieren();
        _geaendert = true;
        Geaendert?.Invoke(this, EventArgs.Empty);
        if (_speicher is not null)
        {
            _speicherTakt.Stop();
            _speicherTakt.Start();
        }
    }

    private async Task SpeichernAsync()
    {
        if (_speicher is null || !_geaendert)
        {
            return;
        }
        _geaendert = false;
        try
        {
            await _speicher.SpeichernAsync(Aktuell);
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or ArgumentException)
        {
            _log.Warnung("Einstellungen konnten nicht gespeichert werden: " + ex.Message);
            SpeicherFehler?.Invoke(this, "Deine Einstellungen konnten nicht gespeichert werden und gelten nur bis zum Beenden. " + ex.Message);
        }
    }

    public void SofortSpeichern()
    {
        _speicherTakt.Stop();
        if (_speicher is null || !_geaendert)
        {
            return;
        }
        _geaendert = false;
        try
        {
            _speicher.Speichern(Aktuell);
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or ArgumentException)
        {
            _log.Warnung("Einstellungen konnten beim Beenden nicht gespeichert werden: " + ex.Message);
        }
    }
}
