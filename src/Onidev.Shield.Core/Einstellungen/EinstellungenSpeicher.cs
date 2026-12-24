using System.Text;
using System.Text.Json;
using Onidev.Shield.Core.Infrastruktur;

namespace Onidev.Shield.Core.Einstellungen;

public sealed class EinstellungenSpeicher
{
    public const long MaxDateiBytes = 1024 * 1024;

    public const string DefektEndung = ".defekt";

    private static readonly JsonSerializerOptions JsonOptionen = new()
    {
        WriteIndented = true,
        PropertyNamingPolicy = JsonNamingPolicy.CamelCase,
        PropertyNameCaseInsensitive = true,
        ReadCommentHandling = JsonCommentHandling.Skip,
        AllowTrailingCommas = true,
    };

    private readonly SemaphoreSlim _sperre = new(1, 1);

    public EinstellungenSpeicher(string datei)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(datei);
        Datei = datei;
    }

    public string Datei { get; }

    public string? LadeHinweis { get; private set; }

    public AppEinstellungen Laden()
    {
        LadeHinweis = null;
        byte[]? roh;
        try
        {
            roh = SichereDatei.Lesen(Datei, MaxDateiBytes);
        }
        catch (UnsichererPfadException ex)
        {
            LadeHinweis = "Die Einstellungen wurden aus Sicherheitsgründen nicht gelesen, es gelten die Standardwerte: " + ex.Message;
            return new AppEinstellungen().Normalisieren();
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or ArgumentException)
        {
            LadeHinweis = "Die Einstellungen konnten nicht gelesen werden: " + ex.Message;
            return new AppEinstellungen().Normalisieren();
        }
        if (roh is null)
        {
            return new AppEinstellungen().Normalisieren();
        }
        try
        {
            var inhalt = roh.AsSpan();
            if (inhalt.StartsWith(Encoding.UTF8.Preamble))
            {
                inhalt = inhalt[Encoding.UTF8.Preamble.Length..];
            }
            var e = JsonSerializer.Deserialize<AppEinstellungen>(Encoding.UTF8.GetString(inhalt), JsonOptionen);
            return (e ?? new AppEinstellungen()).Normalisieren();
        }
        catch (JsonException ex)
        {
            var sicherung = DefekteDateiSichern(roh);
            LadeHinweis = "Die Einstellungen waren beschädigt und wurden zurückgesetzt: " + ex.Message
                          + (sicherung is null
                              ? $" Die beschädigte Datei liegt als {Path.GetFileName(Datei)}{DefektEndung} daneben."
                              : " Die beschädigte Datei konnte nicht gesichert werden: " + sicherung);
            return new AppEinstellungen().Normalisieren();
        }
    }

    public Task<AppEinstellungen> LadenAsync() => Task.Run(Laden);

    public void Speichern(AppEinstellungen einstellungen)
    {
        ArgumentNullException.ThrowIfNull(einstellungen);
        var daten = einstellungen.Kopie().Normalisieren();
        var json = JsonSerializer.Serialize(daten, JsonOptionen);
        _sperre.Wait();
        try
        {
            SchreibenAtomar(json);
        }
        finally
        {
            _sperre.Release();
        }
    }

    public async Task SpeichernAsync(AppEinstellungen einstellungen)
    {
        ArgumentNullException.ThrowIfNull(einstellungen);
        var daten = einstellungen.Kopie().Normalisieren();
        var json = JsonSerializer.Serialize(daten, JsonOptionen);
        await _sperre.WaitAsync().ConfigureAwait(false);
        try
        {
            await Task.Run(() => SchreibenAtomar(json)).ConfigureAwait(false);
        }
        finally
        {
            _sperre.Release();
        }
    }

    private void SchreibenAtomar(string json) =>
        SichereDatei.Ersetzen(Datei, new UTF8Encoding(encoderShouldEmitUTF8Identifier: false).GetBytes(json));

    private string? DefekteDateiSichern(byte[] roh)
    {
        try
        {
            SichereDatei.Ersetzen(Datei + DefektEndung, roh);
            return null;
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or ArgumentException)
        {
            return ex.Message;
        }
    }
}
