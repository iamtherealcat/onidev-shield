using System.Runtime.CompilerServices;
using Microsoft.Win32.SafeHandles;
using Onidev.Shield.Assistent.Gespraech;
using Onidev.Shield.Assistent.Sicherheit;

namespace Onidev.Shield.Assistent.Tests;

internal sealed class FakeDateisystem : IDateisystemZugriff
{
    public const string OeffnenMeldung = "Testdateisystem: Öffnen ist hier nicht möglich.";

    private readonly Dictionary<string, FileAttributes> _eintraege = new(StringComparer.OrdinalIgnoreCase);
    private readonly Dictionary<string, uint> _tags = new(StringComparer.OrdinalIgnoreCase);
    private readonly HashSet<string> _tagFehler = new(StringComparer.OrdinalIgnoreCase);

    public Dictionary<char, LaufwerksArt> Laufwerke { get; } = [];

    public Dictionary<char, string> Subst { get; } = [];

    public Dictionary<string, string> NetzGruende { get; } = new(StringComparer.OrdinalIgnoreCase);

    public List<string> AttributPfade { get; } = [];

    public List<string> GeoeffnetePfade { get; } = [];

    public int NetzwerkGrundAufrufe { get; private set; }

    public int AttributAufrufe { get; private set; }

    public int TagAufrufe { get; private set; }

    public int LaufwerkAufrufe { get; private set; }

    public int OhneLinkOeffnungen { get; private set; }

    public int NormalOeffnungen { get; private set; }

    public int Zugriffe => NetzwerkGrundAufrufe + AttributAufrufe + TagAufrufe + OhneLinkOeffnungen + NormalOeffnungen;

    public int Oeffnungen => OhneLinkOeffnungen + NormalOeffnungen;

    public FakeDateisystem Datei(string pfad, FileAttributes attribute = FileAttributes.Archive, uint tag = 0)
    {
        OrdnerDavor(pfad);
        _eintraege[pfad] = attribute | (tag != 0 ? FileAttributes.ReparsePoint : 0);
        if (tag != 0)
        {
            _tags[pfad] = tag;
        }
        return this;
    }

    public FakeDateisystem Ordner(string pfad, FileAttributes attribute = FileAttributes.Directory, uint tag = 0)
    {
        OrdnerDavor(pfad);
        _eintraege[pfad] = attribute | FileAttributes.Directory | (tag != 0 ? FileAttributes.ReparsePoint : 0);
        if (tag != 0)
        {
            _tags[pfad] = tag;
        }
        return this;
    }

    public FakeDateisystem TagFehler(string pfad)
    {
        _tagFehler.Add(pfad);
        return this;
    }

    public string? NetzwerkGrund(string pfad)
    {
        NetzwerkGrundAufrufe++;
        return NetzGruende.TryGetValue(pfad, out var grund) ? grund : null;
    }

    public FileAttributes? AttributeLesen(string pfad)
    {
        AttributAufrufe++;
        AttributPfade.Add(pfad);
        return _eintraege.TryGetValue(pfad, out var a) ? a : null;
    }

    public uint ReparseTagLesen(string pfad)
    {
        TagAufrufe++;
        if (_tagFehler.Contains(pfad))
        {
            throw new IOException("Testdateisystem: Tag nicht lesbar.");
        }
        return _tags.TryGetValue(pfad, out var tag) ? tag : 0;
    }

    public LaufwerksArt LaufwerkPruefen(char laufwerk)
    {
        LaufwerkAufrufe++;
        return Laufwerke.TryGetValue(char.ToUpperInvariant(laufwerk), out var art) ? art : LaufwerksArt.Lokal;
    }

    public string? SubstZiel(char laufwerk) => Subst.TryGetValue(char.ToUpperInvariant(laufwerk), out var ziel) ? ziel : null;

    public SafeFileHandle OhneLinkOeffnen(string pfad)
    {
        OhneLinkOeffnungen++;
        GeoeffnetePfade.Add(pfad);
        throw new IOException(OeffnenMeldung);
    }

    public SafeFileHandle NormalOeffnen(string pfad)
    {
        NormalOeffnungen++;
        GeoeffnetePfade.Add(pfad);
        throw new IOException(OeffnenMeldung);
    }

    public (FileAttributes Attribute, uint ReparseTag) HandleInfo(SafeFileHandle handle) =>
        throw new InvalidOperationException("Testdateisystem: es gibt keine Handles.");

    private void OrdnerDavor(string pfad)
    {
        var teile = pfad[3..].Split('\\');
        var aktuell = pfad[..3];
        for (var i = 0; i < teile.Length - 1; i++)
        {
            aktuell = i == 0 ? aktuell + teile[i] : aktuell + "\\" + teile[i];
            _eintraege.TryAdd(aktuell, FileAttributes.Directory);
        }
    }
}

internal sealed class FakeTransport : IAssistentTransport
{
    public FakeSitzung Sitzung { get; set; } = new();

    public Exception? StartFehler { get; set; }

    public List<SitzungsOptionen> Starts { get; } = [];

    public GeladenesGespraech? Gespeichert { get; set; }

    public Exception? LadeFehler { get; set; }

    public TaskCompletionSource? LadeTor { get; set; }

    public int Ladungen { get; private set; }

    public Task<IAssistentSitzung> SitzungStartenAsync(SitzungsOptionen optionen, CancellationToken abbruch)
    {
        Starts.Add(optionen);
        if (StartFehler is { } fehler)
        {
            return Task.FromException<IAssistentSitzung>(fehler);
        }
        return Task.FromResult<IAssistentSitzung>(Sitzung);
    }

    public async Task<GeladenesGespraech?> GespraechLadenAsync(CancellationToken abbruch)
    {
        Ladungen++;
        if (LadeTor is { } tor)
        {
            await tor.Task.ConfigureAwait(false);
        }
        if (LadeFehler is { } fehler)
        {
            throw fehler;
        }
        return Gespeichert;
    }
}

internal sealed class FakeSitzung : IAssistentSitzung
{
    private readonly Queue<Func<CancellationToken, IAsyncEnumerable<TransportEreignis>>> _zuege = new();

    public List<SitzungsEingabe> Eingaben { get; } = [];

    public List<SitzungsOptionen> Optionen { get; } = [];

    public int Unterbrechungen { get; private set; }

    public int Loeschungen { get; private set; }

    public int Entsorgungen { get; private set; }

    public Exception? LoeschFehler { get; set; }

    public TaskCompletionSource Wartet { get; } = new(TaskCreationOptions.RunContinuationsAsynchronously);

    public int OffeneZuege => _zuege.Count;

    public FakeSitzung Zug(params TransportEreignis[] ereignisse)
    {
        _zuege.Enqueue(abbruch => Liefern(ereignisse, null, abbruch));
        return this;
    }

    public FakeSitzung ZugMitFehler(Exception fehler, params TransportEreignis[] vorher)
    {
        _zuege.Enqueue(abbruch => Liefern(vorher, fehler, abbruch));
        return this;
    }

    public FakeSitzung ZugBisAbbruch(params TransportEreignis[] vorher)
    {
        _zuege.Enqueue(abbruch => LiefernBisAbbruch(vorher, abbruch));
        return this;
    }

    public IAsyncEnumerable<TransportEreignis> SendenAsync(SitzungsEingabe eingabe, CancellationToken abbruch)
    {
        Eingaben.Add(eingabe);
        if (_zuege.Count == 0)
        {
            throw new InvalidOperationException("FakeSitzung: kein Zug mehr vorbereitet.");
        }
        return _zuege.Dequeue()(abbruch);
    }

    public Task OptionenAendernAsync(SitzungsOptionen optionen, CancellationToken abbruch)
    {
        Optionen.Add(optionen);
        return Task.CompletedTask;
    }

    public Task UnterbrechenAsync(CancellationToken abbruch)
    {
        Unterbrechungen++;
        return Task.CompletedTask;
    }

    public Task LoeschenAsync(CancellationToken abbruch)
    {
        if (LoeschFehler is { } fehler)
        {
            return Task.FromException(fehler);
        }
        Loeschungen++;
        return Task.CompletedTask;
    }

    public ValueTask DisposeAsync()
    {
        Entsorgungen++;
        return ValueTask.CompletedTask;
    }

    private static async IAsyncEnumerable<TransportEreignis> Liefern(
        TransportEreignis[] ereignisse, Exception? fehler, [EnumeratorCancellation] CancellationToken abbruch)
    {
        foreach (var e in ereignisse)
        {
            await Task.Yield();
            abbruch.ThrowIfCancellationRequested();
            yield return e;
        }
        if (fehler is not null)
        {
            await Task.Yield();
            throw fehler;
        }
    }

    private async IAsyncEnumerable<TransportEreignis> LiefernBisAbbruch(
        TransportEreignis[] vorher, [EnumeratorCancellation] CancellationToken abbruch)
    {
        foreach (var e in vorher)
        {
            await Task.Yield();
            yield return e;
        }
        Wartet.TrySetResult();
        await Task.Delay(Timeout.Infinite, abbruch);
        yield break;
    }
}
