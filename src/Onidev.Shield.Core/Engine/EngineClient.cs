using System.ComponentModel;
using System.Diagnostics;
using System.Globalization;
using System.IO.Pipes;
using System.Runtime.InteropServices;
using Onidev.Shield.Core.Modelle;

namespace Onidev.Shield.Core.Engine;

public sealed class EngineClient
{
    private const uint AbbruchExitCode = unchecked((uint)-1);

    public EngineClient(EngineKonfiguration konfiguration)
    {
        Konfiguration = konfiguration ?? throw new ArgumentNullException(nameof(konfiguration));
    }

    public EngineKonfiguration Konfiguration { get; }

    public async Task<EngineErgebnis> AusfuehrenAsync(
        EngineAuftrag auftrag,
        Action<EngineEreignis> beiEreignis,
        CancellationToken abbruch = default)
    {
        ArgumentNullException.ThrowIfNull(auftrag);
        ArgumentNullException.ThrowIfNull(beiEreignis);

        ProcessStartInfo startInfo;
        try
        {
            startInfo = EngineArgumente.StartInfoErzeugen(Konfiguration, auftrag);
        }
        catch (UngueltigeIdException ex)
        {
            return new EngineErgebnis { Modus = auftrag.Modus, StartFehler = ex.Message, UngueltigeIds = ex.Ids };
        }
        catch (Exception ex) when (ex is ArgumentException or InvalidOperationException)
        {
            return new EngineErgebnis { Modus = auftrag.Modus, StartFehler = ex.Message };
        }

        if (abbruch.IsCancellationRequested)
        {
            return new EngineErgebnis { Modus = auftrag.Modus, Abgebrochen = true };
        }

        var hinweise = new List<string>();
        ManifestPruefung? sperre = null;
        if (Konfiguration.Manifest is { } manifest)
        {
            try
            {
                var skript = EngineArgumente.PfadNormalisieren(Konfiguration.SkriptPfad);
                var ordner = EngineArgumente.PfadNormalisieren(
                    Konfiguration.EngineOrdner ?? Path.GetDirectoryName(Path.GetFullPath(skript)) ?? string.Empty);
                if (EngineArgumente.ManifestPfadFehler(ordner, manifest) is { } zuLang)
                {
                    return new EngineErgebnis { Modus = auftrag.Modus, StartFehler = zuLang };
                }
                sperre = await Task.Run(() => manifest.PruefenUndSperren(ordner, skript), CancellationToken.None)
                    .ConfigureAwait(false);
            }
            catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or ArgumentException or NotSupportedException)
            {
                return new EngineErgebnis { Modus = auftrag.Modus, StartFehler = "Die Engine-Dateien konnten nicht geprüft werden: " + ex.Message };
            }
            if (!sperre.StartErlaubt)
            {
                var fehler = sperre.Fehler;
                sperre.Dispose();
                return new EngineErgebnis { Modus = auftrag.Modus, StartFehler = fehler };
            }
            if (sperre.Hinweis is { } hinweis)
            {
                hinweise.Add(hinweis);
            }
        }

        try
        {
            return await LaufAsync(auftrag, startInfo, beiEreignis, hinweise, abbruch).ConfigureAwait(false);
        }
        finally
        {
            sperre?.Dispose();
        }
    }

    public Task<EngineErgebnis> KomplettScanAsync(
        IEnumerable<string> wurzeln,
        bool mitDefender,
        Action<EngineEreignis> beiEreignis,
        CancellationToken abbruch = default)
    {
        ArgumentNullException.ThrowIfNull(wurzeln);
        return AusfuehrenAsync(EngineAuftrag.KomplettScan(wurzeln, mitDefender), beiEreignis, abbruch);
    }

    private async Task<EngineErgebnis> LaufAsync(
        EngineAuftrag auftrag,
        ProcessStartInfo startInfo,
        Action<EngineEreignis> beiEreignis,
        List<string> hinweise,
        CancellationToken abbruch)
    {
        var k = Konfiguration;
        var uhr = Stopwatch.StartNew();

        using var job = k.OhneJobObjekt ? null : JobObjekt.Erzeugen();
        if (job is null && !k.OhneJobObjekt)
        {
            hinweise.Add($"Job-Objekt nicht verfügbar (Win32-Fehler {JobObjekt.LetzterFehler}); ein Abbruch beendet den Prozessbaum per Kill.");
        }

        using var prozess = new Process { StartInfo = startInfo, EnableRaisingEvents = true };
        try
        {
            if (!prozess.Start())
            {
                return new EngineErgebnis { Modus = auftrag.Modus, StartFehler = "Prozess wurde nicht gestartet.", Hinweise = hinweise };
            }
        }
        catch (Exception ex) when (ex is Win32Exception or InvalidOperationException or PlatformNotSupportedException)
        {
            return new EngineErgebnis
            {
                Modus = auftrag.Modus,
                StartFehler = $"{ex.Message} ({k.PowerShellPfad})",
                Hinweise = hinweise,
            };
        }

        var imJob = job is not null && job.Zuweisen(prozess);
        if (job is not null && !imJob)
        {
            hinweise.Add($"Die Engine konnte nicht in das Job-Objekt aufgenommen werden (Win32-Fehler {JobObjekt.LetzterFehler}); ein Abbruch beendet den Prozessbaum per Kill.");
        }

        int? prozessId = null;
        try
        {
            prozessId = prozess.Id;
        }
        catch (InvalidOperationException)
        {
        }

        var zustand = new LaufZustand(k, beiEreignis);
        var stdoutStrom = prozess.StandardOutput.BaseStream;
        var stderrStrom = prozess.StandardError.BaseStream;
        var pipeHandles = new[] { HandleVon(stdoutStrom), HandleVon(stderrStrom) };
        using var leserStopp = new CancellationTokenSource();
        var stdout = Task.Run(() => zustand.StdoutLesenAsync(stdoutStrom, leserStopp.Token), CancellationToken.None);
        var stderr = Task.Run(() => zustand.StderrLesenAsync(stderrStrom, leserStopp.Token), CancellationToken.None);

        using var ueberwachungStopp = new CancellationTokenSource();
        var ueberwachung = k.Zeitlimits.StillstandGrenze is { } stillstand
            ? Task.Run(() => zustand.StillstandUeberwachenAsync(stillstand, ueberwachungStopp.Token), CancellationToken.None)
            : Task.CompletedTask;

        var limit = k.Zeitlimits.Fuer(auftrag.Modus);
        using var limitQuelle = new CancellationTokenSource();
        if (limit is { } l)
        {
            limitQuelle.CancelAfter(l);
        }
        using var warten = CancellationTokenSource.CreateLinkedTokenSource(abbruch, limitQuelle.Token);

        var abgebrochen = false;
        var zeitlimit = false;
        try
        {
            await prozess.WaitForExitAsync(warten.Token).ConfigureAwait(false);
        }
        catch (OperationCanceledException)
        {
            abgebrochen = abbruch.IsCancellationRequested;
            zeitlimit = !abgebrochen;
        }

        if (imJob)
        {
            job!.Beenden(AbbruchExitCode);
        }
        else if (abgebrochen || zeitlimit)
        {
            ProzessbaumBeenden(prozess);
        }
        if (abgebrochen || zeitlimit)
        {
            try
            {
                await prozess.WaitForExitAsync(CancellationToken.None).WaitAsync(TimeSpan.FromSeconds(5)).ConfigureAwait(false);
            }
            catch (Exception ex) when (ex is TimeoutException or InvalidOperationException or SystemException)
            {
            }
        }

        await ueberwachungStopp.CancelAsync().ConfigureAwait(false);
        await ueberwachung.ConfigureAwait(false);

        var leser = Task.WhenAll(stdout, stderr);
        var zwangsweise = await LeserAuslaufenLassenAsync(leser, zustand, k.NachlaufZeit).ConfigureAwait(false);
        if (zwangsweise)
        {
            zustand.Schliessen(TimeSpan.Zero);
            await leserStopp.CancelAsync().ConfigureAwait(false);
            await LesenAbbrechenAsync(leser, pipeHandles).ConfigureAwait(false);
        }
        zustand.Schliessen(TimeSpan.FromSeconds(2));
        StromSchliessen(stdoutStrom);
        StromSchliessen(stderrStrom);

        int? exitCode = null;
        try
        {
            if (prozess.HasExited)
            {
                exitCode = prozess.ExitCode;
            }
        }
        catch (InvalidOperationException)
        {
        }

        uhr.Stop();
        return zustand.Ergebnis(auftrag.Modus, prozessId, exitCode, abgebrochen, zeitlimit, limit, uhr.Elapsed, hinweise, imJob, zwangsweise);
    }

    private static async Task<bool> LeserAuslaufenLassenAsync(Task leser, LaufZustand zustand, TimeSpan nachlauf)
    {
        if (nachlauf < TimeSpan.Zero)
        {
            nachlauf = TimeSpan.Zero;
        }
        var beginn = Stopwatch.GetTimestamp();
        var hoechstens = TimeSpan.FromTicks(Math.Max(nachlauf.Ticks * 12, TimeSpan.FromSeconds(10).Ticks));
        while (!leser.IsCompleted)
        {
            var jetzt = Stopwatch.GetTimestamp();
            var stille = Stopwatch.GetElapsedTime(Math.Max(zustand.LetzteAktivitaet, beginn), jetzt);
            if (stille >= nachlauf || Stopwatch.GetElapsedTime(beginn, jetzt) >= hoechstens)
            {
                return true;
            }
            var rest = nachlauf - stille;
            await Task.WhenAny(leser, Task.Delay(rest < TimeSpan.FromMilliseconds(10) ? TimeSpan.FromMilliseconds(10) : rest)).ConfigureAwait(false);
        }
        return false;
    }

    private static async Task LesenAbbrechenAsync(Task leser, SafeHandle?[] handles)
    {
        for (var versuch = 0; versuch < 20 && !leser.IsCompleted; versuch++)
        {
            foreach (var h in handles)
            {
                if (h is not null)
                {
                    JobObjekt.EaAbbrechen(h);
                }
            }
            await Task.WhenAny(leser, Task.Delay(50)).ConfigureAwait(false);
        }
    }

    private static void StromSchliessen(Stream strom)
    {
        try
        {
            strom.Dispose();
        }
        catch (Exception ex) when (ex is IOException or ObjectDisposedException or InvalidOperationException)
        {
        }
    }

    private static SafeHandle? HandleVon(Stream strom)
    {
        try
        {
            return strom switch
            {
                FileStream fs => fs.SafeFileHandle,
                PipeStream ps => ps.SafePipeHandle,
                _ => null,
            };
        }
        catch (Exception ex) when (ex is ObjectDisposedException or InvalidOperationException or IOException)
        {
            return null;
        }
    }

    public static void ProzessbaumBeenden(Process prozess)
    {
        ArgumentNullException.ThrowIfNull(prozess);
        try
        {
            if (!prozess.HasExited)
            {
                prozess.Kill(entireProcessTree: true);
            }
        }
        catch (Exception ex) when (ex is InvalidOperationException or Win32Exception or NotSupportedException)
        {
        }
        try
        {
            prozess.WaitForExit(5000);
        }
        catch (SystemException)
        {
        }
    }

    private sealed class LaufZustand
    {
        private static readonly CultureInfo De = CultureInfo.GetCultureInfo("de-DE");

        private readonly object _sperre = new();
        private readonly EngineKonfiguration _k;
        private readonly Action<EngineEreignis> _beiEreignis;
        private readonly FehlerPuffer _fehler;
        private readonly List<string> _startWarnungen = [];
        private readonly ScanVollstaendigkeit.Erfassung _module = new();
        private StartEreignis? _start;
        private EndeEreignis? _ende;
        private string? _letzterFehlerLog;
        private string? _ersatzOrdner;
        private bool _ersatzGemeldet;
        private bool _vorlauf;
        private int _startWarnungenAusgelassen;
        private int _anzahl;
        private int _defekt;
        private int _zuLang;
        private int _verworfenNachEnde;
        private int _stillstaende;
        private int _fehlerGemeldet;
        private bool _fehlerHinweisGemeldet;
        private bool _geschlossen;
        private int _aktiveMeldungen;
        private long _letzteAktivitaet;
        private long _laengstePause;

        public LaufZustand(EngineKonfiguration k, Action<EngineEreignis> beiEreignis)
        {
            _k = k;
            _beiEreignis = beiEreignis;
            _fehler = new FehlerPuffer(k.MaxFehlerZeilen, k.MaxFehlerZeichen);
            _letzteAktivitaet = Stopwatch.GetTimestamp();
        }

        public long LetzteAktivitaet => Volatile.Read(ref _letzteAktivitaet);

        private bool IstGeschlossen
        {
            get
            {
                lock (_sperre)
                {
                    return _geschlossen;
                }
            }
        }

        public async Task StdoutLesenAsync(Stream strom, CancellationToken stopp)
        {
            var leser = new ZeilenLeser(strom, _k.MaxZeilenBytes);
            try
            {
                while (await leser.LesenAsync(stopp).ConfigureAwait(false) is { } zeile)
                {
                    Aktivitaet();
                    if (IstGeschlossen)
                    {
                        return;
                    }
                    EngineEreignis ereignis;
                    if (zeile.ZuLang)
                    {
                        ereignis = EreignisParser.ZuLang(zeile.Text, zeile.Bytes, "Bytes", _k.MaxZeilenBytes);
                    }
                    else if (zeile.Text.Length == 0)
                    {
                        continue;
                    }
                    else
                    {
                        ereignis = EreignisParser.Parse(zeile.Text);
                    }
                    if (Annehmen(ereignis))
                    {
                        Melden(ereignis);
                    }
                }
            }
            catch (Exception ex) when (ex is IOException or ObjectDisposedException or InvalidOperationException or OperationCanceledException)
            {
            }
        }

        public async Task StderrLesenAsync(Stream strom, CancellationToken stopp)
        {
            var leser = new ZeilenLeser(strom, _k.MaxZeilenBytes);
            try
            {
                while (await leser.LesenAsync(stopp).ConfigureAwait(false) is { } zeile)
                {
                    Aktivitaet();
                    if (IstGeschlossen)
                    {
                        return;
                    }
                    var text = zeile.ZuLang
                        ? $"[Fehlerzeile mit {zeile.Bytes.ToString("N0", De)} Bytes verworfen, erlaubt {_k.MaxZeilenBytes.ToString("N0", De)}] {zeile.Text}"
                        : zeile.Text;
                    if (string.IsNullOrWhiteSpace(text))
                    {
                        continue;
                    }
                    var ereignis = EreignisParser.FehlerZeile(text);
                    TextAusgabe? melden = null;
                    lock (_sperre)
                    {
                        if (zeile.ZuLang)
                        {
                            _zuLang++;
                        }
                        _fehler.Hinzufuegen(ereignis.Text);
                        if (_fehlerGemeldet < _k.MaxFehlerZeilen)
                        {
                            _fehlerGemeldet++;
                            melden = ereignis;
                        }
                        else if (!_fehlerHinweisGemeldet)
                        {
                            _fehlerHinweisGemeldet = true;
                            melden = new TextAusgabe
                            {
                                IstFehlerAusgabe = true,
                                Text = $"… weitere Fehlerausgaben der Engine werden nicht mehr einzeln angezeigt (Obergrenze {_k.MaxFehlerZeilen.ToString("N0", De)} Zeilen).",
                            };
                        }
                    }
                    if (melden is not null)
                    {
                        Melden(melden);
                    }
                }
            }
            catch (Exception ex) when (ex is IOException or ObjectDisposedException or InvalidOperationException or OperationCanceledException)
            {
            }
        }

        public async Task StillstandUeberwachenAsync(TimeSpan grenze, CancellationToken stopp)
        {
            var intervall = TimeSpan.FromTicks(Math.Clamp(grenze.Ticks / 4, TimeSpan.FromMilliseconds(20).Ticks, TimeSpan.FromSeconds(5).Ticks));
            long? stillSeit = null;
            try
            {
                while (!stopp.IsCancellationRequested)
                {
                    await Task.Delay(intervall, stopp).ConfigureAwait(false);
                    var letzte = LetzteAktivitaet;
                    if (stillSeit is null)
                    {
                        var ohne = Stopwatch.GetElapsedTime(letzte);
                        if (ohne >= grenze)
                        {
                            stillSeit = letzte;
                            lock (_sperre)
                            {
                                _stillstaende++;
                            }
                            Melden(new StillstandEreignis { Typ = StillstandEreignis.TypName, OhneAusgabe = ohne });
                        }
                    }
                    else if (letzte != stillSeit.Value)
                    {
                        var pause = Stopwatch.GetElapsedTime(stillSeit.Value, letzte);
                        stillSeit = null;
                        Melden(new StillstandEreignis { Typ = StillstandEreignis.TypName, OhneAusgabe = pause, Beendet = true });
                    }
                }
            }
            catch (OperationCanceledException)
            {
            }
        }

        private void Aktivitaet()
        {
            var jetzt = Stopwatch.GetTimestamp();
            var pause = jetzt - Interlocked.Exchange(ref _letzteAktivitaet, jetzt);
            long bisher;
            while (pause > (bisher = Volatile.Read(ref _laengstePause))
                   && Interlocked.CompareExchange(ref _laengstePause, pause, bisher) != bisher)
            {
            }
        }

        private bool Annehmen(EngineEreignis ereignis)
        {
            lock (_sperre)
            {
                if (ereignis is DefekteZeile { ZuLang: true })
                {
                    _zuLang++;
                }
                if (_ende is not null && ereignis is not (LogEreignis or TextAusgabe))
                {
                    _verworfenNachEnde++;
                    return false;
                }
                _anzahl++;
                switch (ereignis)
                {
                    case StartEreignis s:
                        if (_start is null)
                        {
                            _start = s;
                            _vorlauf = true;
                            _module.Aufnehmen(s);
                        }
                        break;
                    case ModulEreignis m:
                        _module.Aufnehmen(m);
                        _vorlauf = false;
                        break;
                    case EndeEreignis e:
                        _ende = e;
                        _vorlauf = false;
                        break;
                    case DefekteZeile:
                        _defekt++;
                        break;
                    case LogEreignis l:
                        LogAnnehmen(l);
                        break;
                    case TextAusgabe or UnbekanntesEreignis:
                        break;
                    default:
                        _vorlauf = false;
                        break;
                }
                return true;
            }
        }

        private void LogAnnehmen(LogEreignis l)
        {
            if (l.Stufe == LogStufe.Fehler && !string.IsNullOrWhiteSpace(l.Text))
            {
                _letzterFehlerLog = l.Text;
            }
            if (!_vorlauf)
            {
                return;
            }
            l.DirektNachStart = true;
            if (l.Stufe == LogStufe.Warnung && ErsatzDatenOrdner.Erwaehnt(l.Text))
            {
                _ersatzGemeldet = true;
                if (_start?.IstAdmin == true)
                {
                    _ersatzOrdner ??= ErsatzDatenOrdner.AusMeldung(l.Text, _k.DatenOrdner);
                }
            }
            if (l.Stufe is not (LogStufe.Warnung or LogStufe.Fehler) || string.IsNullOrWhiteSpace(l.Text))
            {
                return;
            }
            var text = IdPruefung.Anzeigen(l.Text.Trim(), EngineErgebnis.MaxStartWarnungZeichen);
            if (_startWarnungen.Contains(text, StringComparer.Ordinal))
            {
                return;
            }
            if (_startWarnungen.Count < EngineErgebnis.MaxStartWarnungen)
            {
                _startWarnungen.Add(text);
            }
            else
            {
                _startWarnungenAusgelassen++;
            }
        }

        private void Melden(EngineEreignis ereignis)
        {
            lock (_sperre)
            {
                if (_geschlossen)
                {
                    return;
                }
                _aktiveMeldungen++;
            }
            try
            {
                _beiEreignis(ereignis);
            }
            catch (Exception ex) when (ex is not OutOfMemoryException)
            {
                Trace.TraceError("EngineClient: Ereignis-Empfaenger hat eine Ausnahme geworfen: " + ex);
            }
            finally
            {
                lock (_sperre)
                {
                    _aktiveMeldungen--;
                    if (_aktiveMeldungen == 0)
                    {
                        Monitor.PulseAll(_sperre);
                    }
                }
            }
        }

        public void Schliessen(TimeSpan warten)
        {
            var uhr = Stopwatch.StartNew();
            lock (_sperre)
            {
                _geschlossen = true;
                while (_aktiveMeldungen > 0)
                {
                    var rest = warten - uhr.Elapsed;
                    if (rest <= TimeSpan.Zero)
                    {
                        break;
                    }
                    Monitor.Wait(_sperre, rest);
                }
            }
        }

        public EngineErgebnis Ergebnis(EngineModus modus, int? prozessId, int? exitCode, bool abgebrochen, bool zeitlimit,
            TimeSpan? limit, TimeSpan dauer, List<string> hinweise, bool imJob, bool zwangsweise)
        {
            lock (_sperre)
            {
                return new EngineErgebnis
                {
                    Modus = modus,
                    ProzessId = prozessId,
                    ExitCode = exitCode,
                    Abgebrochen = abgebrochen,
                    ZeitlimitUeberschritten = zeitlimit,
                    Zeitlimit = limit,
                    Start = _start,
                    Ende = _ende,
                    FehlerAusgabe = _fehler.Zeilen(),
                    FehlerZeilenGesamt = _fehler.Gesamt,
                    FehlerAusgabeAusgelassen = _fehler.Ausgelassen,
                    LetzterFehlerLog = _letzterFehlerLog,
                    StartWarnungen = _startWarnungenAusgelassen == 0
                        ? _startWarnungen.ToArray()
                        : [.. _startWarnungen, $"… und {_startWarnungenAusgelassen.ToString("N0", De)} weitere Warnungen (siehe Protokoll)."],
                    Dauer = dauer,
                    AnzahlEreignisse = _anzahl,
                    AnzahlDefekteZeilen = _defekt,
                    AnzahlZuLangeZeilen = _zuLang,
                    VerworfenNachEnde = _verworfenNachEnde,
                    AnzahlStillstaende = _stillstaende,
                    LaengstePause = Stopwatch.GetElapsedTime(0, Volatile.Read(ref _laengstePause)),
                    Hinweise = hinweise.ToArray(),
                    ProzessbaumImJob = imJob,
                    LeserZwangsweiseBeendet = zwangsweise,
                    Vollstaendigkeit = _module.Ergebnis(),
                    ErsatzDatenOrdner = _ersatzOrdner,
                    ErsatzOrdnerGemeldet = _ersatzGemeldet,
                };
            }
        }
    }
}
