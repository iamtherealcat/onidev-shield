using System.Collections.ObjectModel;
using System.Globalization;
using System.Text;

namespace Onidev.Shield.Assistent.Gespraech;

internal sealed class GespraechsVerlauf
{
    private readonly List<VerlaufEintrag> _eintraege = [];

    public GespraechsVerlauf()
    {
        Eintraege = _eintraege.AsReadOnly();
    }

    public ReadOnlyCollection<VerlaufEintrag> Eintraege { get; }

    public event Action<VerlaufEintrag>? EintragHinzugefuegt;

    internal void Hinzufuegen(VerlaufEintrag eintrag)
    {
        ArgumentNullException.ThrowIfNull(eintrag);
        _eintraege.Add(eintrag);
        EintragHinzugefuegt?.Invoke(eintrag);
    }
}

internal abstract class VerlaufEintrag
{
    public DateTimeOffset Zeit { get; } = DateTimeOffset.Now;
}

internal sealed class NutzerNachricht(string text, AssistentModell? wiederholtMit = null) : VerlaufEintrag
{
    public string Text { get; } = text;

    public AssistentModell? WiederholtMit { get; } = wiederholtMit;
}

internal enum AntwortStatus
{
    Laeuft,
    Fertig,
    Abgebrochen,
    Abgelehnt,
    Fehler,
}

internal sealed class ClaudeAntwort(AssistentModell modell, bool istFortsetzung) : VerlaufEintrag
{
    private readonly object _sperre = new();
    private readonly StringBuilder _puffer = new();
    private string _text = "";

    public AssistentModell Modell { get; } = modell;

    public bool IstFortsetzung { get; } = istFortsetzung;

    public string Text => _text;

    public AntwortStatus Status { get; private set; } = AntwortStatus.Laeuft;

    public event Action<ClaudeAntwort>? Geaendert;

    internal void Puffern(string text)
    {
        if (string.IsNullOrEmpty(text))
        {
            return;
        }
        lock (_sperre)
        {
            _puffer.Append(text);
        }
    }

    internal bool HatPuffer
    {
        get
        {
            lock (_sperre)
            {
                return _puffer.Length > 0;
            }
        }
    }

    internal bool PufferUebernehmen()
    {
        string neu;
        lock (_sperre)
        {
            if (_puffer.Length == 0)
            {
                return false;
            }
            neu = _puffer.ToString();
            _puffer.Clear();
        }
        _text += neu;
        Geaendert?.Invoke(this);
        return true;
    }

    internal void StatusSetzen(AntwortStatus status)
    {
        PufferUebernehmen();
        if (Status == status)
        {
            return;
        }
        Status = status;
        Geaendert?.Invoke(this);
    }
}

internal sealed class WerkzeugSchritt(string text, bool istServerWerkzeug) : VerlaufEintrag
{
    public string Text { get; } = text;

    public bool IstServerWerkzeug { get; } = istServerWerkzeug;
}

internal enum HinweisArt
{
    Info,
    Fehler,
    Ablehnung,
    Abgebrochen,
}

internal sealed class HinweisEintrag(HinweisArt art, string text) : VerlaufEintrag
{
    public HinweisArt Art { get; } = art;

    public string Text { get; } = text;

    public AssistentModell? WiederholungsModell { get; init; }

    public string? WiederholungsFrage { get; init; }
}

internal sealed class TokenVerbrauch
{
    private static readonly CultureInfo Deutsch = CultureInfo.GetCultureInfo("de-DE");

    public long Eingabe { get; private set; }

    public long Ausgabe { get; private set; }

    public long CacheLesen { get; private set; }

    public long CacheSchreiben { get; private set; }

    public bool Leer => Eingabe == 0 && Ausgabe == 0 && CacheLesen == 0 && CacheSchreiben == 0;

    internal void Addieren(NutzungEreignis n)
    {
        ArgumentNullException.ThrowIfNull(n);
        Eingabe += Math.Max(0, n.Eingabe);
        Ausgabe += Math.Max(0, n.Ausgabe);
        CacheLesen += Math.Max(0, n.CacheLesen);
        CacheSchreiben += Math.Max(0, n.CacheSchreiben);
    }

    public string Text()
    {
        if (Leer)
        {
            return "";
        }
        var eingabe = Eingabe + CacheLesen + CacheSchreiben;
        return "Verbrauch dieses Gesprächs: " + eingabe.ToString("N0", Deutsch) + " Tokens Eingabe, "
            + Ausgabe.ToString("N0", Deutsch) + " Tokens Ausgabe";
    }
}
