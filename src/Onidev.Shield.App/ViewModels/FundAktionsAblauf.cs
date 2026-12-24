using Onidev.Shield.App.Infrastruktur;
using Onidev.Shield.App.Services;
using Onidev.Shield.Core.Engine;
using Onidev.Shield.Core.Infrastruktur;
using Onidev.Shield.Core.Modelle;

namespace Onidev.Shield.App.ViewModels;

public sealed class FundAktionsAblauf
{
    private readonly EngineDienst _engine;
    private readonly DialogDienst _dialoge;
    private readonly ToastDienst _toasts;
    private readonly GuiLog _log;

    public FundAktionsAblauf(EngineDienst engine, DialogDienst dialoge, ToastDienst toasts, GuiLog log)
    {
        _engine = engine;
        _dialoge = dialoge;
        _toasts = toasts;
        _log = log;
    }

    public event EventHandler? QuarantaeneGeaendert;

    public async Task AusfuehrenAsync(FundViewModel fund)
    {
        ArgumentNullException.ThrowIfNull(fund);
        if (!fund.KannAktion)
        {
            if (fund.AktionHinweis is { } hinweis)
            {
                _toasts.Zeigen("Aktion nicht möglich", hinweis, ToastArt.Info);
            }
            return;
        }

        if (_engine.Datenordner.BerichtAblehnen(fund.BerichtPfad) is { } berichtGrund)
        {
            _log.Warnung($"Aktion für {fund.Id} nicht gestartet: {berichtGrund}");
            await _dialoge.MeldenAsync("Aktion nicht möglich", berichtGrund, DialogArt.Warnung);
            return;
        }

        fund.Status = FundStatus.Arbeitet;
        var erledigt = false;
        try
        {
            VorschauEreignis? vorschau = null;
            var vorschauLauf = await _engine.AusfuehrenAsync(EngineAuftrag.Vorschau([fund.Id], fund.BerichtPfad), stapel =>
            {
                foreach (var e in stapel)
                {
                    if (e is VorschauEreignis v && (v.Id == fund.Id || (string.IsNullOrEmpty(v.Id) && vorschau is null)))
                    {
                        vorschau = v;
                    }
                }
            });

            if (vorschau is null)
            {
                await _dialoge.MeldenAsync("Keine Vorschau",
                    "Die Engine hat keine Vorschau geliefert. Ohne Vorschau wird nichts verändert.\n\n" + vorschauLauf.Beschreibung,
                    DialogArt.Fehler, FehlerDetails(vorschauLauf));
                return;
            }
            if (vorschau.Text is null)
            {
                await _dialoge.MeldenAsync("Keine Vorschau",
                    (vorschau.Fehler ?? "Die Engine kennt diesen Fund nicht.")
                    + "\n\nOhne Vorschau wird nichts verändert. Starte den Scan noch einmal und versuch es dann erneut.",
                    DialogArt.Warnung);
                return;
            }

            var bereinigen = fund.IstBereinigen || vorschau.AktionTyp == AktionTyp.DateiBereinigen;
            var dialog = new DialogViewModel
            {
                Art = DialogArt.Warnung,
                Titel = bereinigen ? "Befehl entfernen" : "In Quarantäne verschieben",
                Untertitel = vorschau.Titel ?? fund.Titel,
                Text = bereinigen
                    ? "Der versteckte Befehl wird aus der Datei entfernt. Vorher wird die Originaldatei gesichert, du kannst sie über die Quarantäne wiederherstellen."
                    : "Der Fund wird gesichert und unschädlich gemacht. Über die Quarantäne kannst du ihn jederzeit wiederherstellen.",
                OrtTitel = bereinigen ? "Datei" : "Ort",
                Ort = vorschau.Ort ?? fund.Ort,
                VorschauTitel = "Vorschau: genau das wird geändert",
                Vorschau = vorschau.Text,
                BestaetigenText = bereinigen ? "Befehl entfernen" : "In Quarantäne verschieben",
                AbbrechenText = "Abbrechen",
                PruefungNoetig = true,
            };
            if (!await _dialoge.ZeigenAsync(dialog))
            {
                _log.Info($"Aktion für {fund.Id} abgebrochen (Dialog).");
                return;
            }

            AktionEreignis? aktion = null;
            var lauf = await _engine.AusfuehrenAsync(EngineAuftrag.Quarantaene([fund.Id], fund.BerichtPfad), stapel =>
            {
                foreach (var e in stapel)
                {
                    if (e is AktionEreignis a && (a.Id == fund.Id || (string.IsNullOrEmpty(a.Id) && aktion is null)))
                    {
                        aktion = a;
                    }
                }
            });

            switch (aktion?.Ergebnis)
            {
                case AktionErgebnis.Ok:
                    erledigt = true;
                    fund.Status = FundStatus.Erledigt;
                    fund.ErgebnisText = aktion.Text;
                    _log.Info($"Aktion für {fund.Id} erledigt" + (aktion.QuarantaeneId is { } q ? $", Quarantäne-Id {q}." : "."));
                    _toasts.Zeigen(bereinigen ? "Befehl entfernt" : "In Quarantäne verschoben",
                        Format.Satz(aktion.Text ?? "Erledigt")
                        + (aktion.QuarantaeneId is not null ? " Rückgängig machen kannst du das in der Quarantäne." : string.Empty),
                        ToastArt.Erfolg);
                    QuarantaeneGeaendert?.Invoke(this, EventArgs.Empty);
                    break;
                case AktionErgebnis.Uebersprungen:
                    fund.ErgebnisText = aktion.Text;
                    _toasts.Zeigen("Übersprungen", aktion.Text ?? "Die Engine hat nichts verändert.", ToastArt.Warnung);
                    break;
                case AktionErgebnis.Fehler:
                    fund.Status = FundStatus.Fehlgeschlagen;
                    erledigt = true;
                    fund.ErgebnisText = aktion.Text ?? lauf.Beschreibung;
                    _toasts.Zeigen("Aktion fehlgeschlagen", aktion.Text ?? lauf.Beschreibung, ToastArt.Fehler);
                    break;
                default:
                    fund.Status = FundStatus.Fehlgeschlagen;
                    erledigt = true;
                    fund.ErgebnisText = lauf.Beschreibung;
                    await _dialoge.MeldenAsync("Aktion fehlgeschlagen",
                        "Die Engine hat kein Ergebnis für diesen Fund gemeldet. Ob etwas verändert wurde, siehst du in der Quarantäne.\n\n" + lauf.Beschreibung,
                        DialogArt.Fehler, FehlerDetails(lauf));
                    QuarantaeneGeaendert?.Invoke(this, EventArgs.Empty);
                    break;
            }
        }
        finally
        {
            if (!erledigt && fund.Status == FundStatus.Arbeitet)
            {
                fund.Status = FundStatus.Offen;
            }
        }
    }

    private static string? FehlerDetails(EngineErgebnis ergebnis) =>
        ergebnis.FehlerDetails() is { Length: > 0 } d ? d : null;
}
