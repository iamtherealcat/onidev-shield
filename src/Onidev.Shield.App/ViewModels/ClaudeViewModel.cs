using Onidev.Shield.App.Controls;
using Onidev.Shield.App.Mvvm;
using Onidev.Shield.App.Services;
using Onidev.Shield.Assistent;
using Onidev.Shield.Assistent.Oberflaeche;

namespace Onidev.Shield.App.ViewModels;

public sealed class ClaudeViewModel : SeiteViewModel, IDisposable
{
    private AssistentSeite? _seite;
    private bool _ladeFehler;
    private bool _entsorgt;
    private string? _fundId;
    private string? _fundTitel;

    public ClaudeViewModel(AppKontext kontext)
        : base(kontext, "Claude fragen", Glyphen.Claude, "Frag Claude, was ein Fund bedeutet und was du tun kannst.", "5")
    {
        ZurueckCommand = new RelayCommand(() =>
        {
            if (_fundId is { } id)
            {
                FundOeffnenAngefordert?.Invoke(this, id);
            }
        }, () => _fundId is not null);
    }

    public event EventHandler<string>? FundOeffnenAngefordert;

    public AssistentSeite? Seite => _seite;

    public bool HatSeite => _seite is not null;

    public bool ZeigtHinweis => _ladeFehler;

    public string HinweisTitel => "Claude fragen ließ sich nicht laden.";

    public string HinweisText =>
        "Die Details stehen im Protokoll. Zu jedem Fund findest du im Detailbereich eine Beschreibung und eine Empfehlung.";

    public bool HatFund => _fundId is not null;

    public string? FundTitel => _fundTitel;

    public RelayCommand ZurueckCommand { get; }

    public void FrageZuFund(string id, string titel)
    {
        ArgumentNullException.ThrowIfNull(id);
        _fundId = id;
        _fundTitel = string.IsNullOrWhiteSpace(titel) ? "Ohne Titel" : titel.Trim();
        SeiteSicherstellen()?.FrageZuFund(id, titel ?? string.Empty);
        MeldenAlle(nameof(HatFund), nameof(FundTitel));
        ZurueckCommand.Aktualisieren();
    }

    public void SchluesselVerwalten()
    {
        if (SeiteSicherstellen() is { } seite && seite.ViewModel.SchluesselBereichBefehl.CanExecute(null))
        {
            seite.ViewModel.SchluesselBereichBefehl.Execute(null);
        }
        Kontext.Navigation.Zeigen(this);
    }

    internal bool SchluesselGespeichert() => SeiteSicherstellen()?.ViewModel.HatSchluessel == true;

    public void Dispose()
    {
        if (_entsorgt)
        {
            return;
        }
        _entsorgt = true;
        if (_seite is { } seite)
        {
            seite.FundOeffnenAngefordert -= FundWeitergeben;
            seite.LinkOeffnenAngefordert -= LinkOeffnen;
            seite.Dispose();
        }
    }

    protected override Task BeimErstenAnzeigenAsync()
    {
        SeiteSicherstellen();
        return Task.CompletedTask;
    }

    private AssistentSeite? SeiteSicherstellen()
    {
        if (_seite is not null || _ladeFehler || _entsorgt)
        {
            return _seite;
        }
        try
        {
            var seite = AssistentFabrik.Erzeugen(Kontext.Engine.AusfuehrenAsync, () => Kontext.Engine.Datenordner.BerichteOrdner);
            seite.FundOeffnenAngefordert += FundWeitergeben;
            seite.LinkOeffnenAngefordert += LinkOeffnen;
            _seite = seite;
        }
        catch (Exception ex) when (ex is not OutOfMemoryException)
        {
            _ladeFehler = true;
            Kontext.Log.Fehler("Die Seite Claude fragen ließ sich nicht laden.", ex);
        }
        MeldenAlle(nameof(Seite), nameof(HatSeite), nameof(ZeigtHinweis));
        return _seite;
    }

    private void FundWeitergeben(string fundId) => FundOeffnenAngefordert?.Invoke(this, fundId);

    private void LinkOeffnen(Uri adresse)
    {
        if (adresse is { IsAbsoluteUri: true } && string.Equals(adresse.Scheme, Uri.UriSchemeHttps, StringComparison.OrdinalIgnoreCase))
        {
            Kontext.SystemZugriff.LinkOeffnen(adresse);
            return;
        }
        Kontext.Log.Info("Claude fragen: Link nicht geöffnet (nur https).");
        Kontext.Toasts.Zeigen("Link nicht geöffnet", "Aus Antworten öffnet die App nur Adressen mit https.", ToastArt.Warnung);
    }
}
