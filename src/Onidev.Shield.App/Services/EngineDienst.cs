using System.Diagnostics;
using System.IO;
using System.Threading.Channels;
using System.Windows.Threading;
using Onidev.Shield.App.Infrastruktur;
using Onidev.Shield.App.Mvvm;
using Onidev.Shield.Core.Engine;
using Onidev.Shield.Core.Infrastruktur;
using Onidev.Shield.Core.Modelle;

namespace Onidev.Shield.App.Services;

public enum EngineZustand
{
    Bereit,
    Laeuft,
    Demo,
    Fehlt,
}

public sealed class EngineDienst : ObservableObject
{
    public static readonly TimeSpan StapelIntervall = TimeSpan.FromMilliseconds(50);

    public const int MaxStapel = 1500;

    private readonly SemaphoreSlim _aenderungsSperre = new(1, 1);

    private readonly CancellationTokenSource _gesamt = new();

    private readonly CancellationTokenSource _lesend = new();

    private readonly List<(Task Lauf, bool Veraendernd)> _laeufe = [];
    private readonly GuiLog _log;
    private readonly Dispatcher _dispatcher;
    private int _laufend;
    private int _aendernd;
    private bool _scanLaeuft;
    private volatile bool _beendet;
    private string? _engineVersion;
    private EnginePruefErgebnis? _pruefHinweis;

    public EngineDienst(EngineFundort fundort, string powerShellPfad, string datenOrdner, GuiLog log, Dispatcher dispatcher,
        EngineManifest? manifest = null, string? manifestOrdner = null, bool adminLauf = false)
    {
        Fundort = fundort ?? throw new ArgumentNullException(nameof(fundort));
        if (manifest is not null)
        {
            ArgumentException.ThrowIfNullOrWhiteSpace(manifestOrdner);
        }
        PowerShellPfad = powerShellPfad;
        DatenOrdner = datenOrdner;
        Datenordner = new DatenOrdnerStand(datenOrdner, pruefungNoetig: adminLauf);
        Manifest = manifest;
        ManifestOrdner = manifest is null ? null : manifestOrdner;
        _log = log;
        _dispatcher = dispatcher;
        PfadFehler = fundort.SkriptPfad is not { } skript ? null
            : EngineArgumente.EnginePfadFehler(skript)
              ?? (manifest is { IstLeer: false } && ManifestOrdner is { } ordner ? EngineArgumente.ManifestPfadFehler(ordner, manifest) : null);
        if (PfadFehler is not null)
        {
            _log.Fehler("Engine-Pfad zu lang: " + PfadFehler);
        }
    }

    public EngineFundort Fundort { get; }

    public string? PfadFehler { get; }

    public EngineManifest? Manifest { get; }

    public string? ManifestOrdner { get; }

    public string PowerShellPfad { get; }

    public string DatenOrdner { get; }

    public DatenOrdnerStand Datenordner { get; }

    public event EventHandler? DatenordnerGeaendert;

    public IReadOnlyDictionary<string, string>? ZusatzUmgebung { get; set; }

    public bool IstDemo => Fundort.IstMock;

    public bool Verfuegbar => Fundort.Vorhanden;

    public bool Laeuft => _laufend > 0;

    public bool ScanLaeuft => _scanLaeuft;

    public bool AenderungLaeuft => _aendernd > 0;

    public string? EngineVersion
    {
        get => _engineVersion;
        private set
        {
            if (Setzen(ref _engineVersion, value))
            {
                Melden(nameof(VersionText));
            }
        }
    }

    public string VersionText => EngineVersion is { Length: > 0 } v ? v : "Noch unbekannt";

    public EngineZustand Zustand => !Verfuegbar ? EngineZustand.Fehlt
        : Laeuft ? EngineZustand.Laeuft
        : IstDemo ? EngineZustand.Demo
        : EngineZustand.Bereit;

    public string ZustandText => Zustand switch
    {
        EngineZustand.Fehlt => "Engine fehlt",
        EngineZustand.Laeuft => "Läuft",
        EngineZustand.Demo => "Demo-Daten",
        _ => "Bereit",
    };

    public string FehltText => IstDemo
        ? "Der Demo-Modus wurde angefordert, aber tools\\MockEngine.ps1 fehlt."
        : "Die Wächter-Engine fehlt. Erwartet wird " + Fundort.ErwarteterPfad
          + ". Ohne Engine kann die App nicht scannen. Installiere die App neu oder kopiere den Ordner engine vollständig neben die EXE.";

    public long EreignisseGesamt { get; private set; }

    public long StapelGesamt { get; private set; }

    public int GroessterStapel { get; private set; }

    public double LaengsterStapelMs { get; private set; }

    public void MesswerteZuruecksetzen()
    {
        EreignisseGesamt = 0;
        StapelGesamt = 0;
        GroessterStapel = 0;
        LaengsterStapelMs = 0;
    }

    public void VersionMelden(string? version)
    {
        if (!string.IsNullOrWhiteSpace(version))
        {
            EngineVersion = version.Trim();
        }
    }

    public bool ScanBeanspruchen()
    {
        if (_scanLaeuft)
        {
            return false;
        }
        _scanLaeuft = true;
        Melden(nameof(ScanLaeuft));
        return true;
    }

    public void ScanFreigeben()
    {
        if (_scanLaeuft)
        {
            _scanLaeuft = false;
            Melden(nameof(ScanLaeuft));
        }
    }

    public async Task<EngineErgebnis> AusfuehrenAsync(
        EngineAuftrag auftrag,
        Action<IReadOnlyList<EngineEreignis>>? beiStapel,
        CancellationToken abbruch = default)
    {
        ArgumentNullException.ThrowIfNull(auftrag);
        if (!Verfuegbar || Fundort.SkriptPfad is null)
        {
            return new EngineErgebnis { Modus = auftrag.Modus, StartFehler = FehltText };
        }
        if (_beendet)
        {
            return new EngineErgebnis { Modus = auftrag.Modus, Abgebrochen = true };
        }

        var veraendernd = auftrag.IstVeraendernd;
        if (veraendernd)
        {
            AendernZaehlen(+1);
        }
        try
        {
            var skript = Fundort.SkriptPfad;
            var (befund, startManifest) = await EngineDateienPruefenAsync(skript);
            if (befund is not null)
            {
                PruefHinweisSetzen(befund);
                if (befund.Blockiert)
                {
                    _log.Fehler("Engine-Prüfung fehlgeschlagen, Start verweigert: " + befund.Text);
                    return new EngineErgebnis { Modus = auftrag.Modus, StartFehler = befund.Text };
                }
                if (befund.Art != EnginePruefArt.InOrdnung)
                {
                    _log.Warnung("Engine-Prüfung: " + befund.Text);
                }
            }

            var engineOrdner = ManifestOrdner;
            var ergebnis = await LaufAsync(auftrag, beiStapel, (melden, token) =>
            {
                var konfiguration = new EngineKonfiguration(PowerShellPfad, skript, DatenOrdner)
                {
                    Umgebung = ZusatzUmgebung,
                    Manifest = startManifest,
                    EngineOrdner = startManifest is null ? null : engineOrdner,
                };
                return new EngineClient(konfiguration).AusfuehrenAsync(auftrag, melden, token);
            }, IstDemo ? "MockEngine" : "Wächter", abbruch);
            DatenordnerUebernehmen(ergebnis);
            return ergebnis;
        }
        finally
        {
            if (veraendernd)
            {
                AendernZaehlen(-1);
            }
        }
    }

    internal const string KeinManifestText =
        "Dieser Build enthält kein Engine-Manifest. Die Engine-Dateien lassen sich nicht prüfen, deshalb startet die Engine nicht.";

    private async Task<(EnginePruefErgebnis? Befund, EngineManifest? StartManifest)> EngineDateienPruefenAsync(string skript)
    {
        if (IstDemo)
        {
            return (null, null);
        }
        if (Manifest is not { IstLeer: false } manifest || ManifestOrdner is not { } ordner)
        {
            if (StartOptionen.DemoVerfuegbar)
            {
                _log.Warnung("Debug-Build ohne Engine-Manifest: Engine-Dateien werden nicht geprüft.");
                return (EnginePruefErgebnis.InOrdnung, null);
            }
            return (EnginePruefErgebnis.KeinManifest(KeinManifestText), null);
        }
        var befund = await Task.Run(() =>
        {
            try
            {
                using var pruefung = manifest.PruefenUndSperren(ordner, skript);
                return EnginePruefErgebnis.AusKern(pruefung);
            }
            catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or ArgumentException or NotSupportedException)
            {
                return EnginePruefErgebnis.Abweichung("Die Engine-Dateien konnten nicht geprüft werden: " + ex.Message);
            }
        });
        return (befund, manifest);
    }

    public EnginePruefErgebnis? PruefHinweis
    {
        get => _pruefHinweis;
        private set => Setzen(ref _pruefHinweis, value);
    }

    public void PruefHinweisSetzen(EnginePruefErgebnis? befund) =>
        PruefHinweis = befund is { Art: not EnginePruefArt.InOrdnung } ? befund : null;

    internal Task<EngineErgebnis> EinspeisenAsync(EngineAuftrag auftrag, IEnumerable<string> zeilen,
        Action<IReadOnlyList<EngineEreignis>>? beiStapel, CancellationToken abbruch = default) =>
        LaufAsync(auftrag, beiStapel, (melden, token) => Task.Run(() =>
        {
            var uhr = Stopwatch.StartNew();
            int anzahl = 0, defekt = 0;
            StartEreignis? start = null;
            EndeEreignis? ende = null;
            var module = new ScanVollstaendigkeit.Erfassung();
            foreach (var zeile in zeilen)
            {
                token.ThrowIfCancellationRequested();
                var e = EreignisParser.Parse(zeile);
                anzahl++;
                switch (e)
                {
                    case StartEreignis s: start ??= s; break;
                    case EndeEreignis en: ende = en; break;
                    case DefekteZeile: defekt++; break;
                }
                if (ende is null)
                {
                    module.Aufnehmen(e);
                }
                melden(e);
            }
            return new EngineErgebnis
            {
                Modus = auftrag.Modus, ExitCode = 0, Start = start, Ende = ende, Dauer = uhr.Elapsed,
                AnzahlEreignisse = anzahl, AnzahlDefekteZeilen = defekt, Vollstaendigkeit = module.Ergebnis(),
            };
        }, token), "Diagnose-Einspeisung", abbruch);

    private async Task<EngineErgebnis> LaufAsync(
        EngineAuftrag auftrag,
        Action<IReadOnlyList<EngineEreignis>>? beiStapel,
        Func<Action<EngineEreignis>, CancellationToken, Task<EngineErgebnis>> quelle,
        string quellName,
        CancellationToken abbruch)
    {
        var veraendernd = auftrag.IstVeraendernd;
        using var verbund = veraendernd
            ? CancellationTokenSource.CreateLinkedTokenSource(abbruch, _gesamt.Token)
            : CancellationTokenSource.CreateLinkedTokenSource(abbruch, _gesamt.Token, _lesend.Token);
        var gesperrt = false;
        if (veraendernd)
        {
            try
            {
                await _aenderungsSperre.WaitAsync(verbund.Token);
            }
            catch (OperationCanceledException)
            {
                return new EngineErgebnis { Modus = auftrag.Modus, Abgebrochen = true };
            }
            if (_beendet)
            {
                _aenderungsSperre.Release();
                return new EngineErgebnis { Modus = auftrag.Modus, Abgebrochen = true };
            }
            gesperrt = true;
        }
        else if (_beendet)
        {
            return new EngineErgebnis { Modus = auftrag.Modus, Abgebrochen = true };
        }

        _laufend++;
        ZustandMelden();
        var kanal = Channel.CreateUnbounded<EngineEreignis>(new UnboundedChannelOptions
        {
            SingleReader = true,
            SingleWriter = false,
            AllowSynchronousContinuations = false,
        });
        var verteiler = beiStapel is null
            ? Task.CompletedTask
            : Task.Run(() => VerteilenAsync(kanal.Reader, beiStapel), CancellationToken.None);

        var uhr = Stopwatch.StartNew();
        _log.Info($"Engine: {auftrag.Modus} gestartet ({quellName}).");
        EngineErgebnis ergebnis;
        var lauf = Task.CompletedTask;
        try
        {
            var schreiber = kanal.Writer;
            var token = verbund.Token;
            var aufgabe = Task.Run(() => quelle(e => schreiber.TryWrite(e), token), CancellationToken.None);
            lauf = aufgabe;
            lock (_laeufe)
            {
                _laeufe.Add((aufgabe, veraendernd));
            }
            ergebnis = await aufgabe;
        }
        catch (OperationCanceledException)
        {
            ergebnis = new EngineErgebnis { Modus = auftrag.Modus, Abgebrochen = true };
        }
        catch (Exception ex) when (ex is ArgumentException or InvalidOperationException or IOException or UnauthorizedAccessException)
        {
            ergebnis = new EngineErgebnis { Modus = auftrag.Modus, StartFehler = ex.Message };
        }
        finally
        {
            kanal.Writer.TryComplete();
            try
            {
                await verteiler;
            }
            catch (Exception ex) when (ex is TaskCanceledException or OperationCanceledException)
            {
            }
            lock (_laeufe)
            {
                _laeufe.RemoveAll(l => ReferenceEquals(l.Lauf, lauf));
            }
            if (gesperrt)
            {
                _aenderungsSperre.Release();
            }
            _laufend--;
            ZustandMelden();
        }

        if (ergebnis.Start?.Version is { } version)
        {
            VersionMelden(version);
        }
        foreach (var zeile in ergebnis.FehlerAusgabe.Take(20))
        {
            _log.Warnung($"Engine stderr ({auftrag.Modus}): {zeile}");
        }
        foreach (var hinweis in ergebnis.Hinweise)
        {
            _log.Info($"Engine ({auftrag.Modus}): {hinweis}");
        }
        var text = $"Engine: {auftrag.Modus} beendet nach {uhr.ElapsedMilliseconds} ms, Exitcode {ergebnis.ExitCode?.ToString(Infrastruktur.Format.De) ?? "–"}, " +
                   $"{ergebnis.AnzahlEreignisse} Ereignisse, {ergebnis.AnzahlDefekteZeilen} defekt. {ergebnis.Beschreibung}";
        if (ergebnis.Erfolgreich || ergebnis.Abgebrochen)
        {
            _log.Info(text);
        }
        else
        {
            _log.Warnung(text);
        }
        if (!ergebnis.Vollstaendigkeit.IstVollstaendig)
        {
            _log.Warnung($"Engine: {auftrag.Modus} unvollständig, fehlende Prüfungen: {ergebnis.Vollstaendigkeit.Details()?.ReplaceLineEndings("; ")}");
        }
        return ergebnis;
    }

    private void DatenordnerUebernehmen(EngineErgebnis ergebnis)
    {
        if (!Datenordner.Uebernehmen(ergebnis))
        {
            return;
        }
        if (Datenordner.Ersatz is { } ersatz)
        {
            _log.Warnung($"Datenordner: Die Engine nutzt den geschützten Ersatzordner {ersatz}, weil {Datenordner.Standard} blockiert ist. Berichte liest die App von dort.");
        }
        else if (Datenordner.Aktuell is { } aktuell)
        {
            _log.Info("Datenordner von der Engine geprüft: " + aktuell);
        }
        else
        {
            _log.Warnung("Datenordner: " + Datenordner.Grund + " Gespeicherte Berichte liest die App deshalb nicht.");
        }
        if (_dispatcher.CheckAccess())
        {
            DatenordnerGeaendert?.Invoke(this, EventArgs.Empty);
        }
        else
        {
            _ = _dispatcher.InvokeAsync(() => DatenordnerGeaendert?.Invoke(this, EventArgs.Empty));
        }
    }

    private async Task VerteilenAsync(ChannelReader<EngineEreignis> leser, Action<IReadOnlyList<EngineEreignis>> beiStapel)
    {
        var puffer = new List<EngineEreignis>(256);
        while (await leser.WaitToReadAsync().ConfigureAwait(false))
        {
            await Task.Delay(StapelIntervall).ConfigureAwait(false);
            while (true)
            {
                puffer.Clear();
                while (puffer.Count < MaxStapel && leser.TryRead(out var e))
                {
                    puffer.Add(e);
                }
                if (puffer.Count == 0)
                {
                    break;
                }
                var stapel = puffer.ToArray();
                try
                {
                    await _dispatcher.InvokeAsync(() => StapelAusliefern(stapel, beiStapel), DispatcherPriority.Background);
                }
                catch (Exception ex) when (ex is TaskCanceledException or OperationCanceledException or InvalidOperationException)
                {
                    return;
                }
                if (stapel.Length < MaxStapel)
                {
                    break;
                }
            }
        }
    }

    private void StapelAusliefern(EngineEreignis[] stapel, Action<IReadOnlyList<EngineEreignis>> beiStapel)
    {
        var t0 = Stopwatch.GetTimestamp();
        try
        {
            beiStapel(stapel);
        }
        catch (Exception ex) when (ex is not OutOfMemoryException)
        {
            _log.Fehler("Fehler bei der Verarbeitung von Engine-Ereignissen.", ex);
        }
        var ms = Stopwatch.GetElapsedTime(t0).TotalMilliseconds;
        EreignisseGesamt += stapel.Length;
        StapelGesamt++;
        if (stapel.Length > GroessterStapel)
        {
            GroessterStapel = stapel.Length;
        }
        if (ms > LaengsterStapelMs)
        {
            LaengsterStapelMs = ms;
        }
    }

    private void ZustandMelden() => MeldenAlle(nameof(Laeuft), nameof(Zustand), nameof(ZustandText));

    private void AendernZaehlen(int schritt)
    {
        var vorher = AenderungLaeuft;
        _aendernd = Math.Max(0, _aendernd + schritt);
        if (vorher != AenderungLaeuft)
        {
            Melden(nameof(AenderungLaeuft));
        }
    }

    public void AllesAbbrechen(TimeSpan warten, TimeSpan aenderungFrist)
    {
        _beendet = true;
        _lesend.Cancel();
        (Task Lauf, bool Veraendernd)[] offen;
        lock (_laeufe)
        {
            offen = [.. _laeufe];
        }
        var aenderungen = offen.Where(l => l.Veraendernd).Select(l => l.Lauf).ToArray();
        if (aenderungen.Length > 0)
        {
            _log.Warnung($"Beenden: Eine Änderung der Engine läuft noch, die App wartet bis zu {aenderungFrist.TotalSeconds:0} s auf ihr Ende.");
            if (!Abwarten(aenderungen, aenderungFrist))
            {
                _log.Fehler($"Beenden: Die Änderung der Engine war nach {aenderungFrist.TotalSeconds:0} s nicht fertig und wurde abgebrochen. "
                            + "Prüfe beim nächsten Start Quarantäne und Funde.");
            }
        }
        _gesamt.Cancel();
        Abwarten(offen.Select(l => l.Lauf).ToArray(), warten);
    }

    private static bool Abwarten(Task[] laeufe, TimeSpan frist)
    {
        if (laeufe.Length == 0)
        {
            return true;
        }
        try
        {
            return Task.WaitAll(laeufe, frist);
        }
        catch (AggregateException)
        {
            return true;
        }
    }
}
