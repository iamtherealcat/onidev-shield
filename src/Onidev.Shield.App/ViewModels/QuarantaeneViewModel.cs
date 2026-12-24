using System.Collections.ObjectModel;
using Onidev.Shield.App.Controls;
using Onidev.Shield.App.Infrastruktur;
using Onidev.Shield.App.Mvvm;
using Onidev.Shield.App.Services;
using Onidev.Shield.Core.Engine;
using Onidev.Shield.Core.Modelle;

namespace Onidev.Shield.App.ViewModels;

public sealed class QuarantaeneEintragViewModel : ObservableObject
{
    private bool _arbeitet;

    public QuarantaeneEintragViewModel(QuarantaeneEintragEreignis e)
    {
        QuarantaeneId = e.QuarantaeneId ?? string.Empty;
        FundId = e.FundId;
        Titel = string.IsNullOrWhiteSpace(e.Titel) ? "Ohne Titel" : e.Titel.Trim();
        AktionTyp = e.AktionTyp;
        Ort = e.Ort;
        Zeitpunkt = e.Zeitpunkt;
        Wiederherstellbar = e.Wiederherstellbar != false && QuarantaeneId.Length > 0;
    }

    public string QuarantaeneId { get; }

    public string? FundId { get; }

    public string Titel { get; }

    public AktionTyp AktionTyp { get; }

    public string ArtText => AktionTyp == AktionTyp.DateiBereinigen ? "Befehl entfernt, Originaldatei gesichert" : AktionTypHelfer.Anzeige(AktionTyp);

    public string? Ort { get; }

    public bool HatOrt => !string.IsNullOrWhiteSpace(Ort);

    public DateTime? Zeitpunkt { get; }

    public string ZeitText => Format.Zeitpunkt(Zeitpunkt);

    public string ZeitKurz => Format.ZeitKompakt(Zeitpunkt);

    public bool Wiederherstellbar { get; }

    public bool Arbeitet
    {
        get => _arbeitet;
        set => Setzen(ref _arbeitet, value);
    }

    public override string ToString() => Titel;
}

public sealed class QuarantaeneViewModel : SeiteViewModel
{
    private bool _laedt;
    private string? _fehlerText;
    private bool _geladen;
    private bool _veraltet = true;
    private Task? _ladeAufgabe;

    public QuarantaeneViewModel(AppKontext kontext)
        : base(kontext, "Quarantäne", Glyphen.Quarantaene,
            "Gesicherte Funde und bereinigte Dateien. Hier stellst du sie wieder her.", "4")
    {
        AktualisierenCommand = new AsyncRelayCommand(LadenAsync, () => Kontext.Engine.Verfuegbar);
        WiederherstellenCommand = new AsyncRelayCommand(p => p is QuarantaeneEintragViewModel e ? WiederherstellenAsync(e) : Task.CompletedTask,
            p => p is QuarantaeneEintragViewModel { Wiederherstellbar: true, Arbeitet: false })
        {
            ErlaubtParallel = true,
        };
        IdKopierenCommand = new RelayCommand(p => Kontext.SystemZugriff.Kopieren((p as QuarantaeneEintragViewModel)?.QuarantaeneId, "Die Quarantäne-Id"));
        OrtKopierenCommand = new RelayCommand(p => Kontext.SystemZugriff.Kopieren((p as QuarantaeneEintragViewModel)?.Ort, "Der Ort"));
    }

    public ObservableCollection<QuarantaeneEintragViewModel> Eintraege { get; } = [];

    public AsyncRelayCommand AktualisierenCommand { get; }

    public AsyncRelayCommand WiederherstellenCommand { get; }

    public RelayCommand IdKopierenCommand { get; }

    public RelayCommand OrtKopierenCommand { get; }

    public bool Laedt
    {
        get => _laedt;
        private set => Setzen(ref _laedt, value);
    }

    public string? FehlerText
    {
        get => _fehlerText;
        private set
        {
            if (Setzen(ref _fehlerText, value))
            {
                Melden(nameof(HatFehler));
            }
        }
    }

    public bool HatFehler => _fehlerText is not null;

    public bool Geladen => _geladen;

    public bool IstLeer => _geladen && Eintraege.Count == 0 && _fehlerText is null;

    public bool HatEintraege => Eintraege.Count > 0;

    public string Kopfzeile => !_geladen || Eintraege.Count == 0
        ? Untertitel
        : Format.Anzahl(Eintraege.Count, "gesicherter Eintrag", "gesicherte Einträge") + ". " + WiederherstellText;

    public string WiederherstellText
    {
        get
        {
            var gesamt = Eintraege.Count;
            var nicht = Eintraege.Count(e => !e.Wiederherstellbar);
            if (nicht == 0)
            {
                return gesamt == 1 ? "Er lässt sich mit einem Klick wiederherstellen." : "Jeder Eintrag lässt sich mit einem Klick wiederherstellen.";
            }
            if (nicht == gesamt)
            {
                return gesamt == 1 ? "Er lässt sich nicht wiederherstellen." : "Keiner davon lässt sich wiederherstellen.";
            }
            return nicht == 1
                ? "Einer davon lässt sich nicht wiederherstellen."
                : nicht.ToString(Format.De) + " davon lassen sich nicht wiederherstellen.";
        }
    }

    public IEnumerable<QuarantaeneEintragViewModel> Neueste(int anzahl) => Eintraege.Take(anzahl);

    public event EventHandler? ListeGeaendert;

    public event EventHandler? Geaendert;

    public void AlsVeraltetMarkieren()
    {
        _veraltet = true;
        if (IstAktiv)
        {
            _ = SicherAusfuehren(LadenAsync);
        }
    }

    public Task BeiBedarfLadenAsync() => _veraltet ? LadenAsync() : Task.CompletedTask;

    protected override Task BeimErstenAnzeigenAsync() => BeiBedarfLadenAsync();

    protected override Task BeimErneutAnzeigenAsync() => BeiBedarfLadenAsync();

    public Task LadenAsync()
    {
        if (_ladeAufgabe is { IsCompleted: false } laufend)
        {
            return laufend;
        }
        _ladeAufgabe = LadenIntern();
        return _ladeAufgabe;
    }

    private async Task LadenIntern()
    {
        if (!Kontext.Engine.Verfuegbar)
        {
            return;
        }
        Laedt = true;
        _veraltet = false;
        try
        {
            var liste = new List<QuarantaeneEintragViewModel>();
            var ergebnis = await Kontext.Engine.AusfuehrenAsync(EngineAuftrag.QuarantaeneListe(), stapel =>
            {
                foreach (var e in stapel)
                {
                    if (e is QuarantaeneEintragEreignis q)
                    {
                        liste.Add(new QuarantaeneEintragViewModel(q));
                    }
                }
            });
            Eintraege.Clear();
            foreach (var e in liste.OrderByDescending(e => e.Zeitpunkt ?? DateTime.MinValue))
            {
                Eintraege.Add(e);
            }
            FehlerText = ergebnis.Erfolgreich ? null : "Die Quarantäne ließ sich nicht abfragen. " + ergebnis.Beschreibung;
            if (!ergebnis.Erfolgreich)
            {
                _veraltet = true;
            }
            _geladen = true;
        }
        finally
        {
            Laedt = false;
            MeldenAlle(nameof(IstLeer), nameof(HatEintraege), nameof(Geladen), nameof(Kopfzeile));
            ListeGeaendert?.Invoke(this, EventArgs.Empty);
        }
    }

    private async Task WiederherstellenAsync(QuarantaeneEintragViewModel eintrag)
    {
        var bereinigt = eintrag.AktionTyp == AktionTyp.DateiBereinigen;
        var ja = await Kontext.Dialoge.ZeigenAsync(new DialogViewModel
        {
            Art = DialogArt.Frage,
            Titel = "Wiederherstellen",
            Untertitel = eintrag.Titel,
            Text = bereinigt
                ? "Die Originaldatei wird zurückgeschrieben, der entfernte Befehl ist danach wieder enthalten. Stell sie nur wieder her, wenn du sicher bist, dass sie harmlos ist."
                : "Der Eintrag wird an seinen ursprünglichen Ort zurückgeschrieben und ist danach wieder aktiv. Stell ihn nur wieder her, wenn du sicher bist, dass er harmlos ist.",
            OrtTitel = "Ursprünglicher Ort",
            Ort = eintrag.Ort,
            BestaetigenText = "Wiederherstellen",
            AbbrechenText = "Abbrechen",
        });
        if (!ja)
        {
            return;
        }

        eintrag.Arbeitet = true;
        WiederherstellenCommand.Aktualisieren();
        try
        {
            AktionEreignis? aktion = null;
            var lauf = await Kontext.Engine.AusfuehrenAsync(EngineAuftrag.Wiederherstellen([eintrag.QuarantaeneId]), stapel =>
            {
                foreach (var e in stapel)
                {
                    if (e is AktionEreignis a && string.Equals(a.QuarantaeneId ?? a.Id, eintrag.QuarantaeneId, StringComparison.Ordinal))
                    {
                        aktion = a;
                    }
                }
            });
            switch (aktion?.Ergebnis)
            {
                case AktionErgebnis.Ok:
                    Kontext.Toasts.Zeigen("Wiederhergestellt", aktion.Text ?? eintrag.Titel, ToastArt.Erfolg);
                    break;
                case AktionErgebnis.Uebersprungen:
                    Kontext.Toasts.Zeigen("Übersprungen", aktion.Text ?? "Die Engine hat nichts verändert.", ToastArt.Warnung);
                    break;
                case AktionErgebnis.Fehler:
                    Kontext.Toasts.Zeigen("Wiederherstellen fehlgeschlagen", aktion.Text ?? lauf.Beschreibung, ToastArt.Fehler);
                    break;
                default:
                    await Kontext.Dialoge.MeldenAsync("Wiederherstellen fehlgeschlagen",
                        "Die Engine hat kein Ergebnis für diesen Eintrag gemeldet. Ob etwas verändert wurde, zeigt die aktualisierte Liste.\n\n"
                        + lauf.Beschreibung,
                        DialogArt.Fehler, lauf.FehlerDetails() is { Length: > 0 } d ? d : null);
                    break;
            }
            Geaendert?.Invoke(this, EventArgs.Empty);
        }
        finally
        {
            eintrag.Arbeitet = false;
            WiederherstellenCommand.Aktualisieren();
        }
        _veraltet = true;
        await LadenAsync();
    }
}
