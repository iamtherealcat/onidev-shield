using System.Windows.Input;
using Onidev.Shield.Assistent.Darstellung;
using Onidev.Shield.Assistent.Gespraech;

namespace Onidev.Shield.Assistent.Oberflaeche;

public abstract class EintragViewModel : BeobachtbaresObjekt
{
    private protected EintragViewModel()
    {
    }
}

public sealed class NutzerEintragViewModel : EintragViewModel
{
    internal NutzerEintragViewModel(NutzerNachricht nachricht)
    {
        ArgumentNullException.ThrowIfNull(nachricht);
        Text = MarkdownParser.AnzeigeText(nachricht.Text);
        WiederholungsHinweis = nachricht.WiederholtMit is { } modell
            ? "Mit " + modell.Name + " wiederholt, nur für diese Antwort."
            : "";
    }

    public string Text { get; }

    public string WiederholungsHinweis { get; }

    public bool IstWiederholung => WiederholungsHinweis.Length > 0;
}

public sealed class AntwortEintragViewModel : EintragViewModel
{
    internal AntwortEintragViewModel(ClaudeAntwort antwort)
    {
        Antwort = antwort ?? throw new ArgumentNullException(nameof(antwort));
        antwort.Geaendert += _ =>
        {
            Melden(nameof(Text));
            Melden(nameof(Laeuft));
            Melden(nameof(StatusText));
            Melden(nameof(HatStatus));
        };
    }

    public string Text => Antwort.Text;

    public bool ZeigtRolle => !Antwort.IstFortsetzung;

    public string ModellHinweis => "Antwort von " + Antwort.Modell.Name;

    public bool Laeuft => Antwort.Status == AntwortStatus.Laeuft;

    public string StatusText => Antwort.Status switch
    {
        AntwortStatus.Abgebrochen => "Angehalten.",
        AntwortStatus.Abgelehnt => "Abgelehnt.",
        AntwortStatus.Fehler => "Unvollständig.",
        _ => "",
    };

    public bool HatStatus => StatusText.Length > 0;

    internal ClaudeAntwort Antwort { get; }
}

public sealed class SchrittEintragViewModel : EintragViewModel
{
    internal SchrittEintragViewModel(string text, bool istWeb)
    {
        Text = text;
        IstWeb = istWeb;
    }

    public string Text { get; }

    public bool IstWeb { get; }
}

public sealed class HinweisEintragViewModel : EintragViewModel
{
    private readonly Func<HinweisEintragViewModel, bool>? _wiederholen;
    private readonly Befehl _befehl;
    private bool _erledigt;

    internal HinweisEintragViewModel(HinweisEintrag hinweis, Func<HinweisEintragViewModel, bool>? wiederholen)
    {
        ArgumentNullException.ThrowIfNull(hinweis);
        Art = hinweis.Art;
        Text = MarkdownParser.AnzeigeText(hinweis.Text);
        Modell = hinweis.WiederholungsModell;
        Frage = hinweis.WiederholungsFrage;
        _wiederholen = Modell is not null && !string.IsNullOrWhiteSpace(Frage) ? wiederholen : null;
        _befehl = new Befehl(Wiederholen, () => HatWiederholung);
    }

    public string Text { get; }

    public bool IstFehler => Art is HinweisArt.Fehler or HinweisArt.Ablehnung;

    public bool HatWiederholung => _wiederholen is not null && !_erledigt;

    public string WiederholungsText => Modell is null ? "" : "Mit " + Modell.Name + " erneut fragen";

    public ICommand WiederholenBefehl => _befehl;

    internal HinweisArt Art { get; }

    internal AssistentModell? Modell { get; }

    internal string? Frage { get; }

    private void Wiederholen()
    {
        if (!HatWiederholung || !_wiederholen!(this))
        {
            return;
        }
        _erledigt = true;
        Melden(nameof(HatWiederholung));
        _befehl.Aktualisieren();
    }
}
